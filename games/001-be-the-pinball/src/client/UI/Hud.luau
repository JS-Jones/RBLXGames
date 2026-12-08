--!strict
--[[
	UI.Hud: the always-on HUD (style.md "The mobile HUD: exactly 5 always-on items"). This module owns 3 of the 5:
	the score with the multiplier chip, the balls-left pips and the thin cycle bar (hidden in game 1). FLIP and the
	stick belong to WP-Table (Table/TouchControls). Everything else here appears only when it applies:
	  - the LANTERN button (charges > 0, from the hub after game 3), above FLIP;
	  - the crown edge arrow while you are GIANT;
	  - the potion timer ring (a BillboardGui on your own orb);
	  - the AFK tag.

	Hud.Start()
	Hud.bump()  -- pops the score (used by Events on big scores)
]]

local ContextActionService = game:GetService("ContextActionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Content = require(Shared:WaitForChild("Content"))
local Theme = require(Shared:WaitForChild("Theme"))

local Ctx = require(script.Parent.Ctx)
local Feed = require(script.Parent.Feed)
local Format = require(script.Parent.Format)
local Juice = require(script.Parent.Juice)
local Kit = require(script.Parent.Kit)

local UI = Theme.UI
local C = UI.Colors
local S = UI.Sizes

local Hud = {}

local screen: ScreenGui
local cluster: Frame
local scoreLabel: TextLabel
local chip: Frame
local chipLabel: TextLabel
local pipRow: Frame
local pips: { Frame } = {}
local cycleBar: Frame
local cycleFill: Frame
local cycleLabel: TextLabel
local lantern: TextButton
local lanternCount: TextLabel
local arrow: Frame
local arrowPointer: Frame
local afkTag: Frame
local ring: BillboardGui
local ringDots: { Frame } = {}
local meter: Frame
local meterFill: Frame
local meterWindow: Frame

local scoreShown = 0
local scoreTarget = 0
local scoreValue: NumberValue = Instance.new("NumberValue")
local totalBalls = 3
local multiplier = 1
local phase = "Calm"
local phaseEndsAt = 0
local sizeDuration = 10
local lanternCooldownUntil = 0
local CHARGE_METER_W = 22 -- px; slim, so it never covers the launch lane

---------------------------------------------------------------------------------------------------------------------
-- Score and chip
---------------------------------------------------------------------------------------------------------------------
local function setScore(v: number, animate: boolean)
	if type(v) ~= "number" then
		return
	end
	scoreTarget = v
	if animate and v > scoreShown then
		TweenService:Create(scoreValue, TweenInfo.new(0.35, Enum.EasingStyle.Quad), { Value = v }):Play()
	else
		scoreValue.Value = v
	end
end

function Hud.bump()
	Juice.Pop(scoreLabel, 1.18)
end

local function setMultiplier(m: number)
	if type(m) ~= "number" then
		return
	end
	local changed = m ~= multiplier
	multiplier = m
	chipLabel.Text = Format.fill(Content.Hud.Multiplier, m)
	if m > 1 then
		chip.BackgroundColor3 = C.Accent
		chip.BackgroundTransparency = 0
		chipLabel.TextColor3 = C.AccentText
	else
		chip.BackgroundColor3 = C.Panel
		chip.BackgroundTransparency = UI.PanelTransparency
		chipLabel.TextColor3 = C.TextDim
	end
	if changed then
		Juice.Pop(chip, 1.35)
	end
end

local function setBalls(left: number?)
	local l = if type(left) == "number" then left else (Ctx.attr("Balls") or 0)
	local total = math.max(totalBalls, l, 1)
	for i, pip in pips do
		pip.Visible = i <= total
		-- live balls are the left-most pips
		local live = i <= l
		pip.BackgroundColor3 = if live then C.Pip else C.PipSpent
		local st = pip:FindFirstChildOfClass("UIStroke")
		if st then
			st.Transparency = if live then 0 else 0.7
		end
	end
end

---------------------------------------------------------------------------------------------------------------------
-- Cycle bar
---------------------------------------------------------------------------------------------------------------------
local PHASE_SPAN = {
	Calm = { 0, Config.Cycle.SurgeStart },
	Surge = { Config.Cycle.SurgeStart, Config.Cycle.SurgeEnd },
	Rising = { Config.Cycle.SurgeEnd, Config.Cycle.RampageStart },
	Rampage = { Config.Cycle.RampageStart, Config.Cycle.SnapshotAt },
	Podium = { Config.Cycle.SnapshotAt, Config.Cycle.PodiumEnd },
}

local function nextMedalText(): string
	local pts = Ctx.attr("CyclePoints")
	local my = if type(pts) == "number" then pts else 0
	for _, m in Config.Cycle.Medals do
		if my < m.points then
			local medal = (Content.Medals :: any)[m.id]
			return Format.fill(Content.Cycle.NextMedal, medal and medal.Name or m.id, Format.commas(m.points - my))
		end
	end
	return Content.Cycle.AllMedals
end
Hud.nextMedalText = nextMedalText

local function cycleText(): (string, number)
	local endsAt = phaseEndsAt
	local gs = Ctx.gameState("PhaseEndsAt")
	if type(gs) == "number" and gs > 0 then
		endsAt = gs
	end
	local left = math.max(0, endsAt - Ctx.serverNow())
	local shown = phase
	if shown == "Rampage" and Ctx.isGame1() then
		shown = "Rising"
	end
	local bar = (Content.Cycle.Bar :: any)[shown] or Content.Cycle.Bar.Calm
	local text = Format.fill(bar, Format.countdown(left, Content.Cycle.Countdown)) .. "  ·  " .. nextMedalText()
	local span = PHASE_SPAN[phase] or PHASE_SPAN.Calm
	local dur = math.max(1, span[2] - span[1])
	return text, 1 - math.clamp(left / dur, 0, 1)
end

local function updateCycleBar()
	-- rev 4 (GDD 26.1): the round countdown (UI.Round) replaces the cycle bar
	local show = false
	cycleBar.Visible = show
	if not show then
		return
	end
	local text, frac = cycleText()
	cycleLabel.Text = text
	cycleFill.Size = UDim2.fromScale(math.max(0.02, frac), 1)
	local col = (UI.PhaseColors :: any)[phase] or UI.PhaseColors.Calm
	if phase == "Rampage" then
		local pulse = 0.5 + 0.5 * math.sin(os.clock() * 8)
		col = col:Lerp(C.Text, pulse * 0.35)
	end
	cycleFill.BackgroundColor3 = col
	-- in the hub, the bar moves over the table (left of the hub card)
	cycleBar.Position = if Ctx.hubVisible then UDim2.new(0.29, 0, 0, 0) else UDim2.new(0.5, 0, 0, 0)
end

---------------------------------------------------------------------------------------------------------------------
-- Layout
---------------------------------------------------------------------------------------------------------------------
local function layout()
	local size = screen.AbsoluteSize
	local scoreH = math.clamp(math.floor(size.Y * UI.TextSize.ScoreOfHeight), UI.TextSize.ScoreMin, UI.TextSize.ScoreMax)
	scoreLabel.Size = UDim2.new(0, math.floor(scoreH * 5.2), 0, scoreH)
	local tc = scoreLabel:FindFirstChildOfClass("UITextSizeConstraint")
	if tc then
		tc.MaxTextSize = scoreH
	end
	local chipH = math.floor(scoreH * 0.62)
	chip.Size = UDim2.fromOffset(math.floor(chipH * 1.7), chipH)
	chip.Position = UDim2.new(0.5, math.floor(scoreH * 2.6) + 6, 0, math.floor((scoreH - chipH) / 2))
	pipRow.Position = UDim2.new(0.5, 0, 0, scoreH + 4)
	-- the score cluster stacks under the round countdown
	local top = Ctx.countdownBottom
	cluster.Position = UDim2.fromOffset(0, top)
	local barTop = scoreH + 4 + S.BallPip + 6
	cycleBar.Size = UDim2.new(S.CycleBarWidthScale, 0, 0, S.CycleBarHeight)
	cycleBar.Position = UDim2.new(cycleBar.Position.X.Scale, 0, 0, 0)
	local holder = cycleBar.Parent :: Frame
	holder.Position = UDim2.new(0, 0, 0, barTop)
	local inGame = Ctx.inGame
	local bottom = 4
	if inGame then
		bottom = barTop
	end
	if cycleBar.Visible then
		bottom = barTop + S.CycleBarHeight
	end
	Ctx.hudBottom = top + bottom + 6
	cluster.Visible = inGame
	-- the LANTERN sits above FLIP, on FLIP's vertical axis
	local d = math.clamp(size.Y * S.FlipOfHeight, S.FlipMin, S.FlipMax)
	lantern.Position = UDim2.new(1, -(S.FlipMargin + d / 2), 1, -(S.FlipMargin + d + 12))
	-- the charge meter stands just left of FLIP (the same spot on desktop), as tall as FLIP
	meter.Size = UDim2.fromOffset(CHARGE_METER_W, math.floor(d))
	meter.Position = UDim2.new(1, -(S.FlipMargin + d + 14), 1, -S.FlipMargin)
end

---------------------------------------------------------------------------------------------------------------------
-- LANTERN
---------------------------------------------------------------------------------------------------------------------
local lanternBound = false
local function useLantern()
	if os.clock() < lanternCooldownUntil then
		Feed.toast(Content.Toasts.LanternWait, C.Lantern)
		return
	end
	Juice.Pop(lantern, 0.9)
	Ctx.play("LanternUse")
	Ctx.input()
end

local function updateLantern()
	local charges = Ctx.attr("Lanterns")
	local n = if type(charges) == "number" then charges else 0
	local show = Ctx.inGame and not Ctx.isGame1() and Ctx.unlocked("lantern") and n > 0
	lantern.Visible = show
	Ctx.lanternVisible = show
	lanternCount.Text = Format.fill(Content.Hud.LanternCharges, n)
	local cooling = os.clock() < lanternCooldownUntil
	lantern.BackgroundTransparency = if cooling then 0.55 else 0
	if show and not lanternBound then
		lanternBound = true
		ContextActionService:BindAction("BTP_Lantern", function(_, state)
			if state == Enum.UserInputState.Begin then
				useLantern()
			end
			return Enum.ContextActionResult.Sink
		end, false, Enum.KeyCode.L, Enum.KeyCode.ButtonY)
	elseif not show and lanternBound then
		lanternBound = false
		ContextActionService:UnbindAction("BTP_Lantern")
	end
end

---------------------------------------------------------------------------------------------------------------------
-- Crown edge arrow (while GIANT) and the potion timer ring
---------------------------------------------------------------------------------------------------------------------
local function updateArrow()
	local holder = Ctx.gameState("CrownHolder")
	local giant = Ctx.attr("Size") == "Giant"
	if not Ctx.inGame or not giant or type(holder) ~= "number" or holder == 0 or Ctx.isMe(holder) or Ctx.isGame1() then
		arrow.Visible = false
		return
	end
	local rb = Ctx.tableCall("GetRemoteBall", holder)
	local world: Vector3? = nil
	if type(rb) == "table" and rb.state ~= "Tunnel" and rb.state ~= "Nest" then
		world = Ctx.toWorld(rb.x, rb.y, (rb.radius or 4) + 8)
	end
	if not world then
		arrow.Visible = false
		return
	end
	local fx = Juice.screen
	if not fx then
		return
	end
	local size = fx.AbsoluteSize
	local p, inFront = Ctx.project(world :: Vector3)
	local margin = S.CrownArrow * 0.75
	local centre = size / 2
	local onScreen = inFront and p.X > margin and p.X < size.X - margin and p.Y > margin and p.Y < size.Y - margin
	arrow.Visible = true
	if onScreen then
		arrow.Position = UDim2.fromOffset(p.X, p.Y - S.CrownArrow * 0.9)
		arrowPointer.Rotation = 180 -- points down at the crowned orb
		return
	end
	local dir = p - centre
	if not inFront then
		dir = -dir
	end
	if dir.Magnitude < 1 then
		dir = Vector2.new(0, -1)
	end
	local half = centre - Vector2.new(margin, margin)
	local scale = math.min(
		if math.abs(dir.X) > 1e-3 then half.X / math.abs(dir.X) else math.huge,
		if math.abs(dir.Y) > 1e-3 then half.Y / math.abs(dir.Y) else math.huge
	)
	local pos = centre + dir * scale
	arrow.Position = UDim2.fromOffset(pos.X, pos.Y)
	arrowPointer.Rotation = math.deg(math.atan2(dir.Y, dir.X)) + 90
end

local function updateRing()
	local size = Ctx.attr("Size")
	local endsAt = Ctx.attr("SizeEndsAt")
	local orb = if Ctx.inGame then Ctx.orbPart(nil) else nil
	if (size ~= "Giant" and size ~= "Shrink") or not orb or type(endsAt) ~= "number" or endsAt <= 0 then
		ring.Enabled = false
		return
	end
	ring.Adornee = orb
	local radius = if size == "Giant" then Config.Ball.GiantRadius else Config.Ball.ShrinkRadius
	local studs = radius * 2 + (if size == "Giant" then 5 else 3)
	ring.Size = UDim2.fromScale(studs, studs)
	ring.Enabled = true
	local left = math.max(0, endsAt - Ctx.serverNow())
	local frac = math.clamp(left / math.max(1, sizeDuration), 0, 1)
	local lit = math.ceil(frac * #ringDots)
	local col = if size == "Giant" then Theme.Colors.Grow else Theme.Colors.Shrink
	local blinkOff = left <= Config.Potion.WarningTime and (os.clock() * 4) % 1 < 0.5
	for i, dot in ringDots do
		dot.BackgroundColor3 = col
		dot.BackgroundTransparency = if i <= lit and not blinkOff then 0.05 else 0.85
	end
end

-- The plunger charge meter (GDD 5.6: 0 -> 1, with the skill-shot window in green). Shown only in the plunger.
local function updateMeter()
	local pl = Ctx.plunger()
	local show = pl.inPlunger and Ctx.inGame and not Ctx.hubVisible and not Ctx.panelOpen
	meter.Visible = show
	if not show then
		return
	end
	local charge = if pl.charging then math.clamp(pl.charge, 0, 1) else 0
	meterFill.Size = UDim2.fromScale(1, charge)
	local win = pl.window
	local inWin = false
	if win then
		local lo, hi = math.clamp(win[1], 0, 1), math.clamp(win[2], 0, 1)
		meterWindow.Visible = true
		meterWindow.Position = UDim2.fromScale(0, 1 - hi)
		meterWindow.Size = UDim2.fromScale(1, math.max(0.01, hi - lo))
		inWin = pl.charging and charge >= lo and charge <= hi
	else
		meterWindow.Visible = false
	end
	meterFill.BackgroundColor3 = if inWin then C.Accent elseif charge >= 1 then C.Text else C.Pip
end

---------------------------------------------------------------------------------------------------------------------
-- Build
---------------------------------------------------------------------------------------------------------------------
local function build()
	screen = Kit.screen("BTP_Hud", 5, false)

	cluster = Instance.new("Frame")
	cluster.Name = "Cluster"
	cluster.BackgroundTransparency = 1
	cluster.Size = UDim2.fromScale(1, 1)
	cluster.Visible = false
	cluster.Parent = screen

	scoreLabel = Kit.text(cluster, "0", {
		Name = "Score",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 0),
	}, { size = UI.TextSize.ScoreMax, stroke = UI.Stroke.TextBig })

	chip = Instance.new("Frame")
	chip.Name = "Multiplier"
	chip.BorderSizePixel = 0
	chip.AnchorPoint = Vector2.new(0, 0)
	Kit.round(chip)
	Kit.stroke(chip, C.TextStroke, 2, 0.2)
	chipLabel = Kit.text(chip, "x1", { Size = UDim2.fromScale(0.86, 0.86), Position = UDim2.fromScale(0.07, 0.07) }, {
		size = 30,
	})
	chip.Parent = cluster

	pipRow = Instance.new("Frame")
	pipRow.Name = "Balls"
	pipRow.BackgroundTransparency = 1
	pipRow.AnchorPoint = Vector2.new(0.5, 0)
	pipRow.Size = UDim2.fromOffset(5 * (S.BallPip + 8), S.BallPip)
	Kit.list(pipRow, 8, true)
	for i = 1, 5 do
		local pip = Instance.new("Frame")
		pip.Name = "Pip" .. i
		pip.LayoutOrder = i
		pip.BorderSizePixel = 0
		pip.Size = UDim2.fromOffset(S.BallPip, S.BallPip)
		pip.BackgroundColor3 = C.Pip
		Kit.round(pip)
		Kit.stroke(pip, Theme.Colors.White, 2, 0)
		pip.Parent = pipRow
		pips[i] = pip
	end
	pipRow.Parent = cluster

	local barHolder = Instance.new("Frame")
	barHolder.Name = "CycleHolder"
	barHolder.BackgroundTransparency = 1
	barHolder.Size = UDim2.new(1, 0, 0, S.CycleBarHeight)
	barHolder.Parent = screen
	cycleBar = Instance.new("Frame")
	cycleBar.Name = "CycleBar"
	cycleBar.AnchorPoint = Vector2.new(0.5, 0)
	cycleBar.BackgroundColor3 = C.Panel
	cycleBar.BackgroundTransparency = UI.PanelTransparency
	cycleBar.BorderSizePixel = 0
	cycleBar.ClipsDescendants = true
	cycleBar.Visible = false
	Kit.round(cycleBar)
	Kit.stroke(cycleBar, C.TextStroke, 2, 0.3)
	local maxW = Instance.new("UISizeConstraint")
	maxW.MaxSize = Vector2.new(S.CycleBarMaxWidth, S.CycleBarHeight)
	maxW.Parent = cycleBar
	cycleFill = Instance.new("Frame")
	cycleFill.Name = "Fill"
	cycleFill.BorderSizePixel = 0
	cycleFill.BackgroundTransparency = 0.25
	cycleFill.Size = UDim2.fromScale(0, 1)
	Kit.round(cycleFill)
	cycleFill.Parent = cycleBar
	cycleLabel = Kit.text(cycleBar, "", {
		Size = UDim2.new(1, -12, 1, -2),
		Position = UDim2.fromOffset(6, 1),
		ZIndex = 2,
	}, { size = UI.TextSize.Small, body = true })
	cycleBar.Parent = barHolder

	-- LANTERN (contextual)
	lantern = Kit.button(screen, Content.Lantern.Button, useLantern, "Lantern", {
		Name = "Lantern",
		AnchorPoint = Vector2.new(0.5, 1),
		Size = UDim2.fromOffset(S.Lantern, S.Lantern),
		Visible = false,
	})
	Kit.round(lantern)
	local lc = lantern:FindFirstChildOfClass("UITextSizeConstraint")
	if lc then
		lc.MaxTextSize = 16
	end
	local pip = Instance.new("Frame")
	pip.Name = "Count"
	pip.AnchorPoint = Vector2.new(0.5, 0.5)
	pip.Position = UDim2.fromScale(0.88, 0.12)
	pip.Size = UDim2.fromOffset(30, 30)
	pip.BackgroundColor3 = C.Accent
	pip.BorderSizePixel = 0
	pip.ZIndex = 3
	Kit.round(pip)
	Kit.stroke(pip, C.TextStroke, 2, 0)
	lanternCount = Kit.text(pip, "x1", { ZIndex = 4, Size = UDim2.fromScale(0.8, 0.8), Position = UDim2.fromScale(0.1, 0.1) }, {
		size = 16,
		color = C.AccentText,
		stroke = 0,
	})
	pip.Parent = lantern

	-- crown arrow (on the FX layer, IgnoreGuiInset, so projected points line up)
	local fx = Juice.screen :: ScreenGui
	arrow = Instance.new("Frame")
	arrow.Name = "CrownArrow"
	arrow.AnchorPoint = Vector2.new(0.5, 0.5)
	arrow.Size = UDim2.fromOffset(S.CrownArrow, S.CrownArrow)
	arrow.BackgroundTransparency = 1
	arrow.Visible = false
	arrow.ZIndex = 30
	arrowPointer = Instance.new("Frame")
	arrowPointer.Name = "Pointer"
	arrowPointer.BackgroundTransparency = 1
	arrowPointer.Size = UDim2.fromScale(1, 1)
	arrowPointer.ZIndex = 30
	local tip = Instance.new("Frame")
	tip.AnchorPoint = Vector2.new(0.5, 0.5)
	tip.Position = UDim2.fromScale(0.5, 0.02)
	tip.Size = UDim2.fromScale(0.42, 0.42)
	tip.Rotation = 45
	tip.BackgroundColor3 = C.Crown
	tip.BorderSizePixel = 0
	tip.ZIndex = 30
	Kit.stroke(tip, C.TextStroke, 2, 0)
	tip.Parent = arrowPointer
	arrowPointer.Parent = arrow
	local disc = Instance.new("Frame")
	disc.AnchorPoint = Vector2.new(0.5, 0.5)
	disc.Position = UDim2.fromScale(0.5, 0.5)
	disc.Size = UDim2.fromScale(0.82, 0.82)
	disc.BackgroundColor3 = C.Crown
	disc.BorderSizePixel = 0
	disc.ZIndex = 31
	Kit.round(disc)
	Kit.stroke(disc, C.TextStroke, 3, 0)
	Kit.text(disc, Content.Hud.CrownArrow, { ZIndex = 32, Size = UDim2.fromScale(0.86, 0.5), Position = UDim2.fromScale(0.07, 0.25) }, {
		size = 14,
		color = C.AccentText,
		stroke = 0,
	})
	disc.Parent = arrow
	arrow.Parent = fx

	-- plunger charge meter
	meter = Instance.new("Frame")
	meter.Name = "ChargeMeter"
	meter.AnchorPoint = Vector2.new(1, 1)
	meter.BackgroundColor3 = C.Panel
	meter.BackgroundTransparency = UI.PanelTransparency
	meter.BorderSizePixel = 0
	meter.ClipsDescendants = true
	meter.Visible = false
	Kit.round(meter)
	Kit.stroke(meter, C.TextStroke, 2, 0.2)
	meterWindow = Instance.new("Frame")
	meterWindow.Name = "Window"
	meterWindow.BackgroundColor3 = C.Accent
	meterWindow.BackgroundTransparency = 0.45
	meterWindow.BorderSizePixel = 0
	meterWindow.ZIndex = 2
	meterWindow.Visible = false
	meterWindow.Parent = meter
	meterFill = Instance.new("Frame")
	meterFill.Name = "Fill"
	meterFill.AnchorPoint = Vector2.new(0, 1)
	meterFill.Position = UDim2.fromScale(0, 1)
	meterFill.Size = UDim2.fromScale(1, 0)
	meterFill.BackgroundColor3 = C.Pip
	meterFill.BackgroundTransparency = 0.1
	meterFill.BorderSizePixel = 0
	meterFill.ZIndex = 3
	meterFill.Parent = meter
	meter.Parent = screen

	-- AFK tag
	afkTag = Instance.new("Frame")
	afkTag.Name = "Afk"
	afkTag.AnchorPoint = Vector2.new(0, 0)
	afkTag.Position = UDim2.fromOffset(UI.Padding.Screen, 8)
	afkTag.Size = UDim2.fromOffset(72, 32)
	afkTag.BackgroundColor3 = C.Danger
	afkTag.BorderSizePixel = 0
	afkTag.Visible = false
	Kit.round(afkTag)
	Kit.text(afkTag, Content.Hud.Afk, { Size = UDim2.fromScale(0.8, 0.8), Position = UDim2.fromScale(0.1, 0.1) }, { size = 20 })
	afkTag.Parent = screen

	-- potion timer ring (BillboardGui in PlayerGui, adorned to the own orb)
	ring = Instance.new("BillboardGui")
	ring.Name = "BTP_PotionRing"
	ring.AlwaysOnTop = true
	ring.LightInfluence = 0
	ring.ResetOnSpawn = false
	ring.Enabled = false
	ring.Size = UDim2.fromScale(28, 28)
	for i = 1, 12 do
		local a = (i - 1) / 12 * math.pi * 2
		local dot = Instance.new("Frame")
		dot.AnchorPoint = Vector2.new(0.5, 0.5)
		dot.Position = UDim2.fromScale(0.5 + 0.46 * math.sin(a), 0.5 - 0.46 * math.cos(a))
		dot.Size = UDim2.fromScale(0.09, 0.09)
		dot.BorderSizePixel = 0
		Kit.round(dot)
		dot.Parent = ring
		ringDots[i] = dot
	end
	ring.Parent = screen.Parent
end

function Hud.Start()
	build()
	scoreValue.Changed:Connect(function(v)
		scoreShown = v
		scoreLabel.Text = Format.fill(Content.Hud.Score, Format.commas(v))
	end)

	Ctx.on("GameStart", function(p)
		Ctx.inGame = true
		totalBalls = if type(p.balls) == "number" then p.balls else Config.Game.BallsPerGame
		setScore(0, false)
		setMultiplier(1)
		setBalls(totalBalls)
		layout()
		if not Ctx.isGame1() and Ctx.gamesPlayed() >= 1 then
			local best = Ctx.attr("Best")
			if type(best) == "number" and best > 0 then
				Feed.toast(Format.fill(Content.Hud.Best, Format.commas(best)), C.Gold)
			end
		end
	end)
	Ctx.on("BallReady", function(p)
		if type(p.totalBalls) == "number" then
			totalBalls = p.totalBalls
		end
		setBalls(p.ballsLeft)
	end)
	-- rev 4: no pip change on the local Drain (a ball save keeps the ball); the server's Balls attribute is the truth
	Ctx.on("ExtraBall", function()
		totalBalls += 1
		setBalls(nil)
		Juice.Pop(pipRow, 1.3)
	end)
	Ctx.on("ScoreUpdate", function(p)
		-- p.mult is the EFFECTIVE multiplier of that award (ROAR x GIANT x Surge), not the ROAR chip: never shown here
		setScore(p.score, true)
	end)
	Ctx.on("RoarComplete", function(p)
		setMultiplier(p.newMultiplier)
	end)
	Ctx.on("LaneState", function(p)
		setMultiplier(p.multiplier)
	end)
	Ctx.on("GameState", function(p)
		if type(p.inGame) == "boolean" then
			Ctx.inGame = p.inGame
		end
		setScore(p.score, false)
		setMultiplier(p.multiplier)
		setBalls(p.ballsLeft)
		layout()
	end)
	Ctx.on("GameOver", function(p)
		setScore(p.score, false)
		setBalls(0)
	end)
	Ctx.on("CyclePhase", function(p)
		if type(p.phase) == "string" then
			phase = p.phase
		end
		if type(p.endsAt) == "number" then
			phaseEndsAt = p.endsAt
		end
	end)
	Ctx.on("PotionGrow", function(p)
		if Ctx.isMe(p.player) and type(p.duration) == "number" then
			sizeDuration = p.duration
		end
	end)
	Ctx.on("PotionShrink", function(p)
		if Ctx.isMe(p.player) and type(p.duration) == "number" then
			sizeDuration = p.duration
		end
	end)
	Ctx.on("PotionMegaGrow", function(p)
		if Ctx.isMe(p.player) and type(p.duration) == "number" then
			sizeDuration = p.duration
		end
	end)
	Ctx.on("LanternUse", function()
		lanternCooldownUntil = os.clock() + Config.Lantern.Cooldown
	end)
	Ctx.on("AfkOn", function()
		afkTag.Visible = true
	end)
	Ctx.on("AfkOff", function()
		afkTag.Visible = false
	end)

	-- attributes are the authority when events are missed
	local plr = Ctx.Player
	plr:GetAttributeChangedSignal("Score"):Connect(function()
		local v = plr:GetAttribute("Score")
		if type(v) == "number" and v ~= scoreTarget then
			setScore(v, true)
		end
	end)
	plr:GetAttributeChangedSignal("Multiplier"):Connect(function()
		local v = plr:GetAttribute("Multiplier")
		if type(v) == "number" then
			setMultiplier(v)
		end
	end)
	-- GDD 26.2: a lost ball pops (x1.4) and greys out; the drain sound comes from the loss event itself
	local prevBalls = plr:GetAttribute("Balls")
	plr:GetAttributeChangedSignal("Balls"):Connect(function()
		local v = plr:GetAttribute("Balls")
		local was = prevBalls
		prevBalls = v
		setBalls(nil)
		if type(v) == "number" and type(was) == "number" and v < was then
			local pip = pips[math.clamp(v + 1, 1, #pips)]
			if pip then
				Juice.Pop(pip, 1.4)
			end
		end
	end)
	plr:GetAttributeChangedSignal("InGame"):Connect(function()
		local v = plr:GetAttribute("InGame")
		if type(v) == "boolean" then
			Ctx.inGame = v
			layout()
		end
	end)
	plr:GetAttributeChangedSignal("Afk"):Connect(function()
		afkTag.Visible = plr:GetAttribute("Afk") == true
	end)
	plr:GetAttributeChangedSignal("Size"):Connect(function()
		if plr:GetAttribute("Size") == "Giant" and Ctx.inGame and not Ctx.isGame1() then
			-- GIANT is when the jackpot matters: slide it in
			local jp = Ctx.gameState("Jackpot")
			if type(jp) == "number" and jp > 0 then
				Feed.toast(Format.fill(Content.Hud.Jackpot, Format.commas(jp)), C.Crown)
			end
		end
	end)
	Ctx.listen("HubShown", function()
		layout()
	end)
	screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)

	local inGame = plr:GetAttribute("InGame")
	Ctx.inGame = inGame == true
	local cp = Ctx.gameState("CyclePhase")
	if type(cp) == "string" then
		phase = cp
	end
	setMultiplier(1)
	layout()

	-- 4 Hz: cycle bar text and lantern state; every frame: arrow and ring
	task.spawn(function()
		while screen.Parent do
			local ok, err = pcall(function()
				updateCycleBar()
				updateLantern()
				layout()
			end)
			if not ok then
				Ctx.warnOnce("hudTick", tostring(err))
			end
			task.wait(0.25)
		end
	end)
	RunService.RenderStepped:Connect(function()
		local ok, err = pcall(function()
			updateArrow()
			updateRing()
			updateMeter()
		end)
		if not ok then
			Ctx.warnOnce("hudFrame", tostring(err))
		end
	end)
end

return Hud
