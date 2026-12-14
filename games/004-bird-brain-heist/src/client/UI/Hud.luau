--!strict
--[[
	Hud: the always-on HUD (ui-engineer; GDD §12, style.md "HUD in the crossing"). Every element is a HudSlots slot.
	- Kit RoundHud (lives off): its "Top" column (lobby / kit countdown / results timer + objective) -> Clock, shown
	  outside a match; its "Right" column (match Crumbs + Crumbs balance) -> Crumbs.
	- MatchBar (in a match): "ROUND 4/10" chip (phase colour) | the phase / crossing timer (LaserRed + pulse at
	  <= 10 s of the Crossing) | "7 LEFT" with a magenta pigeon dot; the objective line underneath.
	- Status: lobby "Waiting for 1 more player..." / "NEXT TURRET: name" / "YOU'RE THE TURRET!"; the spectate bar
	  (◀ WATCHING: name ▶) while out; "Match in progress" for late joiners.
	- Build: shield bubbles (pigeon) + owned card chips with stacks (tap = tooltip); the turret's upgrade chips.
	- Board: the kit live board (TR; hidden on phones).

	Hud.Start()   Hud.screen: ScreenGui?   Hud.objective(): string
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Ctx = require(script.Parent.Ctx)
local Style = require(script.Parent.Style)
local HudSlots = require(script.Parent.HudSlots)
local HudMath = require(script.Parent.HudMath)
local CardArt = require(script.Parent.CardArt)

local Hud = {}
Hud.screen = nil :: ScreenGui?

type Map = { [string]: any }

local Content = Ctx.Content
local Theme = Ctx.Theme
local UI = Theme.UI
local C = Theme.Colors

local HudLayout: any = nil
local HudKit: any = nil
local Tooltip: any = nil
local RoundHud: any = nil

local function bind(gui: GuiObject, name: string)
	HudLayout.bind(gui, name, HudSlots.slots, HudSlots.opts)
end

local function objectiveText(): string
	local nextId = tonumber(Ctx.wattr("TurretNext")) or 0
	return HudMath.objective(Content, {
		kitPhase = Ctx.kitPhase(),
		phase = Ctx.phase(),
		turret = Ctx.isTurret(),
		state = Ctx.state(),
		waiting = Ctx.wattr("KitWaiting") == true,
		nextIsMe = nextId ~= 0 and nextId == Ctx.player.UserId,
	})
end
Hud.objective = objectiveText

local function decode(v: any): { [string]: number }
	if type(v) ~= "string" or v == "" then
		return {}
	end
	local ok, t = pcall(HttpService.JSONDecode, HttpService, v)
	return if ok and type(t) == "table" then t else {}
end

-- MatchBar ---------------------------------------------------------------------------------------------------------------
local function buildMatchBar(screen: ScreenGui): () -> ()
	local H = UI.Hud
	local root = Instance.new("Frame")
	root.Name = "MatchBar"
	root.BackgroundTransparency = 1
	root.Visible = false
	root.Parent = screen
	bind(root, "MatchBar")

	local bar = Style.panel(root, { Name = "Bar", Size = UDim2.fromScale(1, 0.66) })
	local roundChip = Instance.new("Frame")
	roundChip.Name = "Round"
	roundChip.BackgroundColor3 = Theme.Phase.Draft
	roundChip.BorderSizePixel = 0
	roundChip.Position = UDim2.new(0, 6, 0.14, 0)
	roundChip.Size = UDim2.new(0.34, -6, 0.72, 0)
	Style.corner(roundChip, 10)
	roundChip.Parent = bar
	local roundText = Style.text(roundChip, "", {
		Position = UDim2.fromScale(0.05, 0.08),
		Size = UDim2.fromScale(0.9, 0.84),
	}, UI.Font, 30)

	local timer = Style.text(bar, "", {
		Name = "Timer",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.3, 0.92),
		TextColor3 = H.Timer,
	}, UI.Font, 52)
	local timerScale = Instance.new("UIScale")
	timerScale.Parent = timer

	local left = Instance.new("Frame")
	left.Name = "Left"
	left.BackgroundTransparency = 1
	left.AnchorPoint = Vector2.new(1, 0)
	left.Position = UDim2.new(1, -6, 0.14, 0)
	left.Size = UDim2.new(0.34, -6, 0.72, 0)
	left.Parent = bar
	local dot = Instance.new("Frame")
	dot.Name = "PigeonDot"
	dot.BackgroundColor3 = H.FlockIcon
	dot.BorderSizePixel = 0
	dot.AnchorPoint = Vector2.new(0, 0.5)
	dot.Position = UDim2.fromScale(0, 0.5)
	dot.Size = UDim2.fromScale(0.7, 0.7)
	local ar = Instance.new("UIAspectRatioConstraint")
	ar.AspectRatio = 1
	ar.Parent = dot
	Style.round(dot)
	Style.stroke(dot, C.Ink, 2)
	dot.Parent = left
	local leftText = Style.text(left, "", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.fromScale(1, 0.5),
		Size = UDim2.fromScale(0.72, 0.9),
		TextXAlignment = Enum.TextXAlignment.Right,
	}, UI.Font, 30)

	local obj = Style.text(root, "", {
		Name = "Objective",
		Position = UDim2.fromScale(0, 0.7),
		Size = UDim2.fromScale(1, 0.3),
		TextColor3 = C.White,
	}, UI.FontBody, 22)

	local lastRound = -1
	local lastWhole = -1
	local lastAlive = -1
	local lastPhase = ""
	return function()
		local phase = Ctx.phase()
		local show = phase ~= ""
		root.Visible = show
		if not show then
			lastPhase = ""
			return
		end
		local now = Ctx.now()
		local round = Ctx.round()
		if round ~= lastRound then
			lastRound = round
			roundText.Text = string.format(Content.Hud.Round, math.max(round, 1))
			HudKit.pop(roundChip, 1.15)
		end
		if phase ~= lastPhase then
			lastPhase = phase
			roundChip.BackgroundColor3 = Theme.Phase[phase] or Theme.Phase.Crossing
			roundText.TextColor3 = if phase == "Countdown" or phase == "Recap" then C.Ink else C.White
			roundText.TextStrokeTransparency = if phase == "Countdown" or phase == "Recap" then 1 else 0
		end
		local endsAt = if phase == "Crossing"
			then (tonumber(Ctx.wattr("CrossEndsAt")) or tonumber(Ctx.wattr("PhaseEndsAt")) or now)
			else (tonumber(Ctx.wattr("PhaseEndsAt")) or now)
		local secs = endsAt - now
		local whole = math.max(0, math.ceil(secs))
		local warn = phase == "Crossing" and secs <= H.TimerWarnAt
		if whole ~= lastWhole then
			lastWhole = whole
			timer.Text = string.format(Content.Hud.Timer, HudMath.clock(whole))
			if warn and whole > 0 then
				timerScale.Scale = 1.3
				Style.tween(timerScale, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
				Ctx.sound("Tick", { volume = 0.4 })
			end
		end
		timer.TextColor3 = if warn then H.TimerWarn else H.Timer
		local alive = tonumber(Ctx.wattr("FlockAlive")) or 0
		if alive ~= lastAlive then
			if alive < lastAlive and lastAlive >= 0 then
				HudKit.pop(left, 1.3)
			end
			lastAlive = alive
			leftText.Text = string.format(Content.Hud.Left, alive)
		end
		obj.Text = objectiveText()
	end
end

-- Status (lobby line / spectate bar) -------------------------------------------------------------------------------------------
local function spectateTarget(): Player?
	local cam = workspace.CurrentCamera
	local subj = cam and cam.CameraSubject
	if not subj then
		return nil
	end
	local model = if subj:IsA("Humanoid") then subj.Parent else subj:FindFirstAncestorOfClass("Model")
	local p = model and Players:GetPlayerFromCharacter(model)
	if p and p ~= Ctx.player then
		return p
	end
	return nil
end

local function flyers(): { Player }
	local out = {}
	for _, p in Players:GetPlayers() do
		local st = p:GetAttribute("PigeonState")
		if p ~= Ctx.player and (st == "fly" or st == "crossed" or st == "nest") and p.Character then
			table.insert(out, p)
		end
	end
	table.sort(out, function(a, b)
		return a.UserId < b.UserId
	end)
	return out
end

local function spectateStep(dir: number)
	-- Control/Cam owns the spectate camera; ask it first, else move the camera subject ourselves
	local Cam = Ctx.control("Cam")
	if Cam then
		for _, fname in { "spectate", "cycle", "spectateStep" } do
			local fn = Cam[fname]
			if type(fn) == "function" then
				local ok = pcall(fn, dir)
				if ok then
					return
				end
			end
		end
	end
	local list = flyers()
	if #list == 0 then
		return
	end
	local cur = spectateTarget()
	local i = (cur and table.find(list, cur)) or 0
	local nextP = list[((i - 1 + dir) % #list) + 1]
	local hum = nextP.Character and nextP.Character:FindFirstChildOfClass("Humanoid")
	local cam = workspace.CurrentCamera
	if hum and cam then
		cam.CameraSubject = hum
	end
end

local function buildStatus(screen: ScreenGui): () -> ()
	local root = Instance.new("Frame")
	root.Name = "Status"
	root.BackgroundTransparency = 1
	root.Visible = false
	root.Parent = screen
	bind(root, "Status")

	local line = Style.panel(root, { Name = "Line", Size = UDim2.fromScale(1, 1) })
	local lineText = Style.text(line, "", {
		Position = UDim2.fromScale(0.04, 0.12),
		Size = UDim2.fromScale(0.92, 0.76),
	}, UI.Font, 26)

	local spec = Instance.new("Frame")
	spec.Name = "Spectate"
	spec.BackgroundTransparency = 1
	spec.Size = UDim2.fromScale(1, 1)
	spec.Visible = false
	spec.Parent = root
	local function arrow(text: string, x: number, dir: number)
		local b = Style.button(spec, {
			Name = if dir < 0 then "Prev" else "Next",
			AnchorPoint = Vector2.new(x, 0.5),
			Position = UDim2.fromScale(x, 0.5),
			Size = UDim2.new(0, 48, 1, 0),
			BackgroundColor3 = UI.Primary,
		})
		local cons = Instance.new("UISizeConstraint")
		cons.MinSize = Vector2.new(44, 40)
		cons.Parent = b
		Style.corner(b, 10)
		Style.stroke(b, C.Ink, 3)
		Style.text(b, text, { Size = UDim2.fromScale(0.8, 0.8), Position = UDim2.fromScale(0.1, 0.1) }, UI.Font, 28)
		b.Activated:Connect(function()
			Style.press(b)
			Ctx.sound("Click", { volume = 0.4 })
			spectateStep(dir)
		end)
	end
	arrow(Content.Buttons.PrevPigeon, 0, -1)
	arrow(Content.Buttons.NextPigeon, 1, 1)
	local specPanel = Style.panel(spec, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.new(1, -110, 1, 0),
	})
	local specText = Style.text(specPanel, "", {
		Position = UDim2.fromScale(0.04, 0.1),
		Size = UDim2.fromScale(0.92, 0.8),
	}, UI.FontBody, 22)

	local lastText = ""
	return function()
		local kp = Ctx.kitPhase()
		local st = Ctx.state()
		local inMatch = Ctx.inMatch()
		local text: string? = nil
		local spectating = false
		if inMatch and not Ctx.isTurret() and (st == "out" or st == "spectate") then
			spectating = true
		elseif not inMatch and (kp == "Lobby" or kp == "Countdown") then
			local nextId = tonumber(Ctx.wattr("TurretNext")) or 0
			local np = if nextId ~= 0 then Players:GetPlayerByUserId(nextId) else nil
			text = HudMath.lobbyText(Content, {
				waiting = Ctx.wattr("KitWaiting") == true,
				players = #Players:GetPlayers(),
				min = Ctx.cfg("Rounds.minPlayers", 2),
				nextId = nextId,
				myId = Ctx.player.UserId,
				nextName = np and Ctx.Format.name(np.DisplayName, 12),
			})
		elseif kp == "Playing" and not inMatch then
			text = string.format(Content.Lobby.MatchRunning, math.max(1, Ctx.round()))
		end
		spec.Visible = spectating
		line.Visible = text ~= nil
		root.Visible = spectating or text ~= nil
		if spectating then
			local p = spectateTarget()
			specText.Text = if p
				then string.format(Content.Hud.Spectating, Ctx.Format.name(p.DisplayName, 12))
				else (if st == "spectate" then Content.Lobby.JoinNextMatch else Content.Hud.Out)
		end
		if text and text ~= lastText then
			lastText = text
			lineText.Text = text
			local me = text == Content.Lobby.YouAreNext
			lineText.TextColor3 = if me then UI.TurretSide else C.White
			HudKit.pop(line, 1.08)
		end
	end
end

-- Build (shields + chips) -------------------------------------------------------------------------------------------------
local function buildBuild(screen: ScreenGui): () -> ()
	local root = Instance.new("Frame")
	root.Name = "Build"
	root.BackgroundTransparency = 1
	root.Visible = false
	root.Parent = screen
	bind(root, "Build")
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.Padding = UDim.new(0, 6)
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = root

	local key = ""
	local shieldKey = ""
	local shieldsFrame = Instance.new("Frame")
	shieldsFrame.Name = "Shields"
	shieldsFrame.BackgroundTransparency = 1
	shieldsFrame.LayoutOrder = 0
	shieldsFrame.Size = UDim2.new(0, 0, 1, 0)
	shieldsFrame.AutomaticSize = Enum.AutomaticSize.X
	shieldsFrame.Parent = root
	local sl = Instance.new("UIListLayout")
	sl.FillDirection = Enum.FillDirection.Horizontal
	sl.Padding = UDim.new(0, 3)
	sl.VerticalAlignment = Enum.VerticalAlignment.Center
	sl.Parent = shieldsFrame
	local chipNodes: { Instance } = {}
	local lastShields = -1

	local function rebuildShields(have: number, max: number)
		for _, ch in shieldsFrame:GetChildren() do
			if ch:IsA("GuiObject") then
				ch:Destroy()
			end
		end
		for i = 1, max do
			local b = Instance.new("Frame")
			b.Name = "Shield" .. i
			b.Size = UDim2.new(0.62, 0, 0.62, 0)
			b.SizeConstraint = Enum.SizeConstraint.RelativeYY
			b.BackgroundColor3 = Theme.Fx.Shield.Color
			b.BackgroundTransparency = if i <= have then 0.1 else 0.85
			b.BorderSizePixel = 0
			Style.round(b)
			Style.stroke(b, C.Ink, 2)
			b.Parent = shieldsFrame
		end
	end

	return function()
		local inMatch = Ctx.inMatch()
		local turret = Ctx.isTurret()
		local st = Ctx.state()
		local show = inMatch and (turret or st == "nest" or st == "fly" or st == "crossed")
		root.Visible = show
		if not show then
			return
		end
		-- shields (pigeons)
		local smax = if turret then 0 else math.clamp(tonumber(Ctx.attr("ShieldsMax")) or 0, 0, 6)
		local have = if turret then 0 else math.clamp(tonumber(Ctx.attr("Shields")) or 0, 0, smax)
		local sk = smax .. ":" .. have
		if sk ~= shieldKey then
			shieldKey = sk
			rebuildShields(have, smax)
			if have < lastShields and lastShields >= 0 then
				HudKit.pop(shieldsFrame, 1.4)
			end
			lastShields = have
		end
		-- chips
		local raw = if turret then Ctx.wattr("TurretCards") else Ctx.attr("Cards")
		local k = (if turret then "T" else "P") .. tostring(raw)
		if k == key then
			return
		end
		key = k
		for _, n in chipNodes do
			n:Destroy()
		end
		table.clear(chipNodes)
		local chips = HudMath.chips(Content, decode(raw), Ctx.Cards)
		local cam = workspace.CurrentCamera
		local small = cam ~= nil and math.min(cam.ViewportSize.X, cam.ViewportSize.Y) <= 500
		local maxChips = if small then 4 else 6
		for i, c in chips do
			if i > maxChips then
				break
			end
			local chip = CardArt.chip(root, c, c.n, {
				LayoutOrder = i,
				Size = UDim2.new(0.82, 0, 0.82, 0),
				SizeConstraint = Enum.SizeConstraint.RelativeYY,
			})
			table.insert(chipNodes, chip)
			if Tooltip then
				pcall(Tooltip.attach, chip, function()
					return c.name .. (if c.n > 1 then "  x" .. c.n else ""), c.desc
				end)
			end
		end
	end
end

function Hud.Start()
	local KitUI = Ctx.Lib:WaitForChild("Kit"):WaitForChild("UI")
	HudLayout = require(KitUI:WaitForChild("HudLayout")) :: any
	HudKit = require(Ctx.Lib:WaitForChild("HudKit")) :: any
	RoundHud = require(KitUI:WaitForChild("RoundHud")) :: any
	local okT, T = pcall(require, KitUI:WaitForChild("Tooltip"))
	if okT then
		Tooltip = T
		pcall(T.init, Ctx.KitTheme)
	end

	local kit = Ctx.kit
	local ok, err = pcall(RoundHud.Start, kit, {
		objective = objectiveText(),
		lives = false,
		score = true,
		coins = true,
		bigCountdown = 3,
		lastSeconds = 10,
		goBanner = false,
	})
	if not ok then
		warn("[DSP] RoundHud: " .. tostring(err))
	end
	local kitTop: GuiObject? = nil
	local kgui = RoundHud.screen
	if kgui then
		local top = kgui:FindFirstChild("Top")
		if top and top:IsA("GuiObject") then
			kitTop = top
			bind(top, "Clock")
			-- our own Status slot carries the lobby line; the kit's queued/out line would spill out of the slot
			local status = top:FindFirstChild("Status")
			if status then
				status.Parent = nil
			end
		end
		local right = kgui:FindFirstChild("Right")
		if right and right:IsA("GuiObject") then
			bind(right, "Crumbs")
		end
	end

	local screen = Style.screen("DSPHud", 6, false)
	Hud.screen = screen

	local okB, errB = pcall(function()
		local Leaderboard = require(KitUI:WaitForChild("Leaderboard")) :: any
		Leaderboard.Start(kit, {
			rows = 5,
			phases = { Playing = true, Results = true },
			surface = true,
		})
		if Leaderboard.frame then
			bind(Leaderboard.frame, "Board")
		end
	end)
	if not okB then
		warn("[DSP] Leaderboard: " .. tostring(errB))
	end

	local steps: { () -> () } = {}
	local function add(name: string, fn: (ScreenGui) -> () -> ())
		local okS, res = pcall(fn, screen)
		if okS then
			table.insert(steps, res)
		else
			warn("[DSP] Hud." .. name .. ": " .. tostring(res))
		end
	end
	add("MatchBar", buildMatchBar)
	add("Status", buildStatus)
	add("Build", buildBuild)

	local acc = 0
	local lastObjective = ""
	RunService.RenderStepped:Connect(function(dt: number)
		for i, fn in steps do
			local okF, e = pcall(fn)
			if not okF then
				Ctx.warnOnce("Hud.step" .. i, e)
			end
		end
		acc += dt
		if acc > 0.2 then
			acc = 0
			local top = kitTop
			if top then
				top.Visible = not Ctx.inMatch()
			end
			local o = objectiveText()
			if o ~= lastObjective then
				lastObjective = o
				pcall(RoundHud.setObjective, o)
			end
		end
	end)
end

return Hud
