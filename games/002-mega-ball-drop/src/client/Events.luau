--!strict
--[[
	Events (client): the server-wide co-op events (contract §1.10; GDD §10), all read from workspace attributes so a
	late joiner sees the same thing.
	- Rotating events (rev 7): Golden Hour -> Ball Rain -> Ring Rush, from EventKind / EventFrom / EventUntil (the
	  current or NEXT window). A pill under SHOP: "RING RUSH IN 3:42", or "BALL RAIN 0:45" in the event colour while it
	  runs, with the next event under it. A 10 s warning toast, a start banner + sound + edge flash + confetti, a
	  screen grade per event (Golden warm, Rain blue, Rush violet), decorative falling balls during Ball Rain, and Fx
	  EventEnd { kind, count } -> the results banner ("Rings threaded: 42"). Bus "ServerEvent" (kind?) on changes.
	- Hype Meter: a thin bar under the Tickets counter ("HYPE 42%", Hype / HypeTarget) and the world meter's Fill
	  part scaled to match (World.HypeMeter.Fill).
	- FEVER (FeverEndsAt): "FEVER 0:24" timer, start banner + FeverStart sound, a pink/gold neon edge strobe, a hotter
	  grade (Theme.Lighting.Fever) and the music sped up 8%; "FEVER over" toast at the end.

	Events.Start()
]]

local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Ctx = require(script.Parent.Ctx)
local FallMath = require(script.Parent.FallMath)
local Audio = require(script.Parent.Fall.Audio)
local Fx = require(script.Parent.Fall.Fx)
local Tooltip = require(script.Parent.Tooltip)
local Kit = Ctx.Lib:WaitForChild("Kit")
local Widgets = require(Kit:WaitForChild("UI"):WaitForChild("Widgets")) :: any
local Feedback = require(Kit:WaitForChild("UI"):WaitForChild("Feedback")) :: any
local HudKit = require(Ctx.Lib:WaitForChild("HudKit")) :: any
local HudLayout = require(script.Parent.HudLayout)
local Sfx = require(Ctx.Lib:WaitForChild("Sfx")) :: any

local Theme = Ctx.Theme
local Content = Ctx.Content
local Format = Ctx.Format
local UI = Theme.UI
local LocalPlayer = Players.LocalPlayer

local Events = {}

local goldenLabel: TextLabel? = nil
local feverLabel: TextLabel? = nil
local hypeSet: ((number) -> ())? = nil
local hypeText: TextLabel? = nil
local hypeBar: Frame? = nil
local grade: ColorCorrectionEffect? = nil
local meterFill: BasePart? = nil
local meterBase: { size: Vector3, cf: CFrame }? = nil

local goldenOn = false
local activeKind: string? = nil
local nextLabel: TextLabel? = nil
local eventPill: Frame? = nil
local warned: number? = nil
local feverOn = false
local strobeAt = 0
local strobeFlip = false
local lastHype = -1
local BANNER_SECONDS = 5 -- owner playtest #2: event banners stay on screen long enough to read
type Chip = { button: TextButton, label: TextLabel }
local chips: { [string]: Chip } = {}

local function attr(name: string): any
	return workspace:GetAttribute(name)
end

local function clock(sec: number): string
	sec = math.max(0, math.ceil(sec))
	return string.format("%d:%02d", sec // 60, sec % 60)
end

local function setGrade()
	local g = grade
	if not g then
		return
	end
	local target = { TintColor = Color3.new(1, 1, 1), Saturation = 0 }
	local L = Theme.Lighting
	if feverOn and L.Fever and L.Fever.ColorCorrection then
		target.TintColor = L.Fever.ColorCorrection.TintColor or target.TintColor
		target.Saturation = (L.Fever.ColorCorrection.Saturation or 0) - (L.Base.ColorCorrection.Saturation or 0)
	elseif goldenOn and L.GoldenHour and L.GoldenHour.ColorCorrection then
		target.TintColor = L.GoldenHour.ColorCorrection.TintColor or target.TintColor
		target.Saturation = (L.GoldenHour.ColorCorrection.Saturation or 0) - (L.Base.ColorCorrection.Saturation or 0)
	elseif activeKind == "BallRain" then
		target.TintColor = Color3.new(1, 1, 1):Lerp(Theme.Colors.Peg, 0.12)
		target.Saturation = 0.1
	elseif activeKind == "RingRush" then
		target.TintColor = Color3.new(1, 1, 1):Lerp(Theme.Colors.Violet, 0.12)
		target.Saturation = 0.1
	end
	local tw = if feverOn then (L.Fever and L.Fever.Tween or 1) else (L.GoldenHour and L.GoldenHour.Tween or 3)
	TweenService:Create(g, TweenInfo.new(tw), target):Play()
end

local EV = Content.Events
local EVENT_COLOR = { GoldenHour = Theme.Colors.Gold, BallRain = Theme.Colors.Peg, RingRush = Theme.Colors.Violet }

local function evWords(kind: string?): any
	local e = kind and EV[kind]
	return if type(e) == "table" then e else { Name = tostring(kind or ""), Start = "", Result = "%s" }
end

local function evName(kind: string?): string
	return string.upper(evWords(kind).Name or "")
end

-- The full description of an event (Content.Events[k].Desc when the narrative adds one, else its start line).
local function evDesc(kind: string?): string
	local w = evWords(kind)
	return w.Desc or w.Start or ""
end

local function feverName(): string
	return (string.gsub(FallMath.fill(Content.Hud.FeverLeft, ""), "%s+$", ""))
end

local function ringSlowName(): string
	local n = Content.ShopItems and Content.ShopItems.ability_ringslow
	return string.upper(if type(n) == "string" then n else "")
end

local function ringSlowDesc(): string
	local d = Content.AbilityDesc and Content.AbilityDesc.ability_ringslow
	return if type(d) == "string" then d else ""
end

local function nextKind(kind: string): string
	local order = (Ctx.Config.Events and Ctx.Config.Events.Order) or { "GoldenHour", "BallRain", "RingRush" }
	local i = table.find(order, kind) or 0
	return order[(i % #order) + 1]
end

-- Ball Rain: decorative balls rain around you (client only, anchored, no collisions).
local rainAt = 0
local function rainStep()
	if os.clock() - rainAt < 0.12 then
		return
	end
	rainAt = os.clock()
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local focus = cam.Focus.Position
	local p = Instance.new("Part")
	p.Shape = Enum.PartType.Ball
	p.Size = Vector3.one * (1.5 + math.random() * 1.5)
	p.Material = Enum.Material.SmoothPlastic
	local bins = Theme.Bins or { Theme.Colors.Peg }
	p.Color = bins[math.random(1, #bins)]
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	local start = focus + Vector3.new(math.random(-50, 50), 45 + math.random() * 15, math.random(-50, 50))
	p.Position = start
	p.Parent = workspace
	local t = 1.6 + math.random() * 0.6
	TweenService:Create(p, TweenInfo.new(t, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = start - Vector3.new(0, 60, 0) }):Play()
	Debris:AddItem(p, t)
end

local function eventStep(now: number)
	local kind, from, untilT = attr("EventKind"), attr("EventFrom"), attr("EventUntil")
	if type(kind) ~= "string" or type(from) ~= "number" or type(untilT) ~= "number" then
		kind = nil
	end
	local on = kind ~= nil and now >= from and now < untilT
	local active: string? = if on then kind else nil
	if active ~= activeKind then
		activeKind = active
		goldenOn = active == "GoldenHour"
		setGrade()
		Ctx.emit("ServerEvent", active)
		if active then
			local color = EVENT_COLOR[active] or Theme.Colors.Gold
			local w = evWords(active)
			Feedback.banner(w.Start or evName(active), color, BANNER_SECONDS, w.Desc)
			if active == "GoldenHour" then
				Audio.play("GoldenHourStart", 1, 0.7)
			else
				Audio.play("AbilityActivate", if active == "BallRain" then 1.1 else 0.9, 0.7)
				Audio.play("Fanfare", 1, 0.4)
			end
			Fx.edgeFlash(color, 0.6, 0.4)
			local gui = Fx.screen
			if gui then
				HudKit.confetti(gui, 40, { color, Theme.Colors.Flash })
			end
		end
	end
	if active == "BallRain" then
		rainStep()
	end
	local l, n, pill = goldenLabel, nextLabel, eventPill
	if not l or not n or not pill then
		return
	end
	if active then
		local color = EVENT_COLOR[active] or Theme.Colors.Gold
		l.Text = string.format(EV.Left, evName(active), clock((untilT :: number) - now))
		l.TextColor3 = Theme.Colors.Flash
		pill.BackgroundColor3 = color:Lerp(Theme.Colors.Backboard, 0.35)
		pill.Visible = true
		local nk = nextKind(active)
		local at = (untilT :: number) + Ctx.cfg("Golden.Results", 5) + Ctx.cfg("Golden.Lobby", 240)
		n.Text = string.format(EV.Next, evName(nk), clock(at - now))
		n.Visible = true
	elseif kind and (from :: number) > now then
		local left = (from :: number) - now
		local color = EVENT_COLOR[kind] or Theme.Colors.Gold
		l.Text = string.format(EV.Next, evName(kind), clock(left))
		l.TextColor3 = if left <= 10 then color else Theme.Colors.Flash
		pill.BackgroundColor3 = Theme.UI.PanelColor
		pill.Visible = true
		n.Visible = false
		if left <= 10 and warned ~= from then
			warned = from
			Feedback.toast(string.format(EV.Soon, evWords(kind).Name or ""), "gold", 3)
			Audio.play("Click", 1.3, 0.5)
		end
	else
		pill.Visible = false
		n.Visible = false
	end
end

local function feverStep(now: number)
	local ends = attr("FeverEndsAt")
	local on = type(ends) == "number" and now < ends
	if on ~= feverOn then
		feverOn = on
		setGrade()
		if on then
			Feedback.banner(Content.Announce.FeverStart, Theme.Colors.Pink, BANNER_SECONDS)
			Audio.play("FeverStart", 1, 0.8)
			pcall(Sfx.SetMusic, { speed = 1.08, fade = 0.5 })
			local gui = Fx.screen
			if gui then
				HudKit.confetti(gui, 50, { Theme.Colors.Pink, Theme.Colors.Gold })
			end
		else
			Feedback.toast(Content.Announce.FeverEnd, "info", 2.5)
			pcall(Sfx.SetMusic, { speed = 1, fade = 1 })
		end
	end
	local l = feverLabel
	if l then
		l.Visible = on -- owner 2026-12-14: the FEVER countdown stays (only the status chips are gone)
		if on then
			l.Text = FallMath.fill(Content.Hud.FeverLeft, clock((ends :: number) - now))
		end
	end
	-- Neon strobe on the screen edges while FEVER runs (gentle: 0.85 transparent, twice a second).
	if on and os.clock() - strobeAt > 0.5 and not Ctx.reducedMotion() then
		strobeAt = os.clock()
		strobeFlip = not strobeFlip
		Fx.edgeFlash(if strobeFlip then Theme.Colors.Pink else Theme.Colors.Gold, 0.85, 0.2)
	end
end

-- Persistent effect chips: one small icon per running server-wide effect, each with its hover/tap description.
local function chipsStep(now: number)
	local ev = chips.Event
	if ev then
		ev.button.Visible = activeKind ~= nil
		if activeKind then
			local color = EVENT_COLOR[activeKind] or Theme.Colors.Gold
			ev.label.Text = evName(activeKind)
			ev.button.BackgroundColor3 = color:Lerp(Theme.Colors.Backboard, 0.35)
		end
	end
	local fc = chips.Fever
	if fc then
		fc.button.Visible = feverOn
	end
	local rs = chips.RingSlow
	if rs then
		local from, untilT = attr("SlowFrom"), attr("SlowUntil")
		rs.button.Visible = type(from) == "number" and type(untilT) == "number" and now >= from and now < untilT
	end
end

local function hypeStep()
	local hype = tonumber(attr("Hype")) or 0
	local target = math.max(1, tonumber(attr("HypeTarget")) or 12)
	local frac = if feverOn then 1 else math.clamp(hype / target, 0, 1)
	if frac == lastHype then
		return
	end
	local rising = frac > lastHype and lastHype >= 0
	lastHype = frac
	if hypeSet then
		hypeSet(frac)
	end
	local t = hypeText
	if t then
		t.Text = if feverOn then FallMath.fill(Content.Hud.FeverLeft, "") else FallMath.fill(Content.Hud.Hype, math.floor(frac * 100))
	end
	if rising and hypeBar then
		HudKit.pop(hypeBar, 1.08)
	end
	-- The world meter
	local fill, base = meterFill, meterBase
	if fill and base then
		local h = math.max(0.05, base.size.Y * frac)
		fill.Size = Vector3.new(base.size.X, h, base.size.Z)
		fill.CFrame = base.cf * CFrame.new(0, (h - base.size.Y) / 2, 0)
	end
end

-- QA-16: World.HypeMeter (world-builder, Models/Gym: Neon "Fill" 3 x 58 x 2, scaled from the bottom). Binds whenever it
-- appears (built late, streamed in, or rebuilt), not only within the first 30 s.
local function bindMeter(m: Instance)
	local f = m:FindFirstChild("Fill", true)
	if not f then
		f = m:WaitForChild("Fill", 10)
	end
	if f and f:IsA("BasePart") and f ~= meterFill then
		meterFill = f
		meterBase = { size = f.Size, cf = f.CFrame }
		lastHype = -1
	end
end

local function findMeter()
	task.spawn(function()
		local world = workspace:WaitForChild("World", 120)
		if not world then
			return
		end
		world.ChildAdded:Connect(function(c: Instance)
			if c.Name == "HypeMeter" then
				task.spawn(bindMeter, c)
			end
		end)
		local m = world:FindFirstChild("HypeMeter")
		if m then
			bindMeter(m)
		end
	end)
end

function Events.Start()
	local gui = Widgets.screen("MBDEvents", 6, false)
	local function timer(y: number): TextLabel
		local l = Widgets.text(gui, "", {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -12, 0, y),
			Size = UDim2.fromOffset(240, 32),
			TextXAlignment = Enum.TextXAlignment.Right,
			Visible = false,
		}, { max = UI.TextSizes.Body })
		l.Font = UI.Font
		return l
	end
	-- The event line: a pill under SHOP ("RING RUSH IN 3:42" / "BALL RAIN 0:45" in the event colour), the next event
	-- under it while one runs, then FEVER.
	local y0 = 8 + 2 * (UI.ButtonHeight + 8)
	local pill = Instance.new("Frame")
	pill.Name = "EventPill"
	pill.AnchorPoint = Vector2.new(1, 0)
	pill.Position = UDim2.new(1, -12, 0, y0)
	pill.Size = UDim2.fromOffset(250, 34)
	pill.BackgroundColor3 = UI.PanelColor
	pill.BackgroundTransparency = 0.15
	pill.Visible = false
	HudKit.corner(pill, 12)
	pill.Parent = gui
	eventPill = pill
	HudLayout.bind(pill, "eventPill")
	local gl = Widgets.text(pill, "", {
		Position = UDim2.fromOffset(10, 2),
		Size = UDim2.new(1, -20, 1, -4),
		TextXAlignment = Enum.TextXAlignment.Right,
	}, { max = UI.TextSizes.Body })
	gl.Font = UI.Font
	goldenLabel = gl
	local nl = timer(y0 + 36)
	nl.Size = UDim2.fromOffset(250, 22)
	nl.TextColor3 = Theme.Colors.TextDim or Theme.Colors.Metal
	local ntc = nl:FindFirstChildOfClass("UITextSizeConstraint")
	if ntc then
		ntc.MaxTextSize = UI.TextSizes.Small
	end
	nextLabel = nl
	HudLayout.bind(nl, "eventNext")
	local fl = timer(y0 + 60)
	fl.TextColor3 = Theme.Colors.Pink
	feverLabel = fl
	HudLayout.bind(fl, "fever")
	-- Hover / tap the event pill: what the running (or next) event does.
	Tooltip.attach(pill, function()
		local kind = activeKind or attr("EventKind")
		if type(kind) ~= "string" then
			return nil, nil
		end
		return evWords(kind).Name, evDesc(kind)
	end)

	-- Effect chips (right edge, under the FEVER timer): stay while the effect runs.
	local tray = Instance.new("Frame")
	tray.Name = "EffectChips"
	tray.BackgroundTransparency = 1
	tray.AnchorPoint = Vector2.new(1, 0)
	tray.Position = UDim2.new(1, -12, 0, y0 + 90)
	tray.Size = UDim2.fromOffset(250, UI.MinTouch)
	local lay = Instance.new("UIListLayout")
	lay.FillDirection = Enum.FillDirection.Horizontal
	lay.HorizontalAlignment = Enum.HorizontalAlignment.Right
	lay.SortOrder = Enum.SortOrder.LayoutOrder
	lay.Padding = UDim.new(0, 6)
	lay.Parent = tray
	tray.Visible = false -- owner 2026-12-14: no GOLDEN HOUR / FEVER / effect status chips (the events still run)
	tray.Parent = gui
	HudLayout.bind(tray, "chips")
	-- patch 4: on narrow phones HudLayout puts the chips in the top band left of Tickets; there they fill from the
	-- left and clip at the band's edge instead of spilling over the stats panel
	local function alignChips()
		local cam = workspace.CurrentCamera
		local leftSide = cam ~= nil and tray.AbsolutePosition.X < cam.ViewportSize.X * 0.4
		lay.HorizontalAlignment = if leftSide then Enum.HorizontalAlignment.Left else Enum.HorizontalAlignment.Right
		tray.ClipsDescendants = leftSide
	end
	tray:GetPropertyChangedSignal("AbsolutePosition"):Connect(alignChips)
	alignChips()
	local function chip(id: string, order: number, text: string, color: Color3, get: () -> (string?, string?))
		local b = Instance.new("TextButton")
		b.Name = "Chip_" .. id
		b.AutoButtonColor = false
		b.Text = ""
		b.LayoutOrder = order
		b.Size = UDim2.fromOffset(0, UI.MinTouch)
		b.AutomaticSize = Enum.AutomaticSize.X
		b.BackgroundColor3 = color:Lerp(Theme.Colors.Backboard, 0.35)
		b.BackgroundTransparency = 0.1
		b.Visible = false
		HudKit.corner(b, UI.MinTouch // 2)
		local st = HudKit.stroke(b, color, 2, 0)
		st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		local pad = Instance.new("UIPadding")
		pad.PaddingLeft = UDim.new(0, 12)
		pad.PaddingRight = UDim.new(0, 12)
		pad.Parent = b
		local l = Instance.new("TextLabel")
		l.Name = "Text"
		l.BackgroundTransparency = 1
		l.Size = UDim2.fromScale(0, 1)
		l.AutomaticSize = Enum.AutomaticSize.X
		l.Font = UI.Font
		l.TextSize = UI.TextSizes.Small
		l.TextColor3 = Theme.Colors.Flash
		l.Text = text
		local ts = Instance.new("UIStroke")
		ts.Color = UI.TextStroke
		ts.Thickness = 1.5
		ts.Parent = l
		l.Parent = b
		b.Parent = tray
		Tooltip.attach(b, get)
		chips[id] = { button = b, label = l }
	end
	chip("Event", 1, "", Theme.Colors.Gold, function()
		if not activeKind then
			return nil, nil
		end
		return evWords(activeKind).Name, evDesc(activeKind)
	end)
	chip("Fever", 2, feverName(), Theme.Colors.Pink, function()
		return feverName(), Content.Announce.FeverStart
	end)
	chip("RingSlow", 3, ringSlowName(), Theme.Colors.Peg, function()
		return ringSlowName(), ringSlowDesc()
	end)

	-- Hype bar under the Tickets counter
	local bar, setBar = HudKit.bar(gui, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 62),
		Size = UDim2.fromOffset(200, 14),
	}, Theme.Colors.Pink)
	hypeBar = bar
	HudLayout.bind(bar, "hype")
	hypeSet = setBar
	local ht = Widgets.text(bar, "", {
		Size = UDim2.fromScale(1, 1),
		ZIndex = 5,
	}, { max = 12, body = true })
	hypeText = ht

	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "MBDEventsCC"
	cc.Parent = Lighting
	grade = cc

	findMeter()
	-- owner patch 3: every jackpot goes to chat for everyone (each client posts the server's broadcast locally).
	-- REQUEST for game-designer: Content.Announce.JackpotChat ("%s" name, "%s" amount); fallback below.
	Ctx.on("Fx:Jackpot", function(p: any)
		if type(p) ~= "table" then
			return
		end
		local fmt = (Content.Announce :: any).JackpotChat or "💥 JACKPOT! %s just hit x1,000 for %s Tickets!"
		local name = Format.name(tostring(p.name or ""), 20)
		local amount = Format.short(tonumber(p.amount) or 0)
		local ok, text = pcall(string.format, fmt, name, amount)
		if not ok then
			return
		end
		task.spawn(function()
			pcall(function()
				local TextChatService = game:GetService("TextChatService")
				local channels = TextChatService:FindFirstChild("TextChannels")
				local sys = channels and channels:FindFirstChild("RBXSystem")
				if sys and sys:IsA("TextChannel") then
					local gold = Theme.Colors.Gold
					sys:DisplaySystemMessage(string.format('<font color="#%s"><b>%s</b></font>', gold:ToHex(), text))
				end
			end)
		end)
	end)
	Ctx.on("Fx:EventEnd", function(p: any)
		if type(p) ~= "table" or type(p.kind) ~= "string" then
			return
		end
		local n = tonumber(p.count) or 0
		local color = EVENT_COLOR[p.kind] or Theme.Colors.Gold
		Feedback.banner(string.format(evWords(p.kind).Result or "%s", Format.commas(n)), color, BANNER_SECONDS, evName(p.kind))
		Audio.play("CoinRoll", 1, 0.5)
	end)
	Ctx.on("Fx:Supersize", function(p: any)
		if type(p) == "table" and p.userId ~= LocalPlayer.UserId then
			Feedback.toast(FallMath.fill(Content.Announce.Supersized, { Format.name(tostring(p.name or ""), 12), tonumber(p.level) or 1 }), "gold", 3.5)
		end
	end)
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		local now = Ctx.now()
		feverStep(now)
		if acc >= 0.2 then
			acc = 0
			eventStep(now)
			chipsStep(now)
			hypeStep()
		end
	end)
end

return Events
