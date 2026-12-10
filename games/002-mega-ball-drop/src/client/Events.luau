--!strict
--[[
	Events (client): the server-wide co-op events (contract §1.10; GDD §10), all read from workspace attributes so a
	late joiner sees the same thing.
	- Golden Hour: "GOLDEN HOUR IN 3:42" always on the HUD (top right, under SHOP); "GOLDEN HOUR 0:45" in gold while it
	  runs (GoldenFrom / GoldenUntil). A 10 s warning toast, a start banner + GoldenHourStart sound + a warm screen
	  tint (Theme.Lighting.GoldenHour), and Fx GoldenEnd { jackpots } -> "Server jackpots: N". No winner screen.
	- Hype Meter: a thin bar under the Tickets counter ("HYPE 42%", Hype / HypeTarget) and the world meter's Fill
	  part scaled to match (World.HypeMeter.Fill).
	- FEVER (FeverEndsAt): "FEVER 0:24" timer, start banner + FeverStart sound, a pink/gold neon edge strobe, a hotter
	  grade (Theme.Lighting.Fever) and the music sped up 8%; "FEVER over" toast at the end.

	Events.Start()
]]

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Ctx = require(script.Parent.Ctx)
local FallMath = require(script.Parent.FallMath)
local Audio = require(script.Parent.Fall.Audio)
local Fx = require(script.Parent.Fall.Fx)
local Kit = Ctx.Lib:WaitForChild("Kit")
local Widgets = require(Kit:WaitForChild("UI"):WaitForChild("Widgets")) :: any
local Feedback = require(Kit:WaitForChild("UI"):WaitForChild("Feedback")) :: any
local HudKit = require(Ctx.Lib:WaitForChild("HudKit")) :: any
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
local warned: number? = nil
local feverOn = false
local strobeAt = 0
local strobeFlip = false
local lastHype = -1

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
	end
	local tw = if feverOn then (L.Fever and L.Fever.Tween or 1) else (L.GoldenHour and L.GoldenHour.Tween or 3)
	TweenService:Create(g, TweenInfo.new(tw), target):Play()
end

local function goldenStep(now: number)
	local from, untilT = attr("GoldenFrom"), attr("GoldenUntil")
	local l = goldenLabel
	local on = type(from) == "number" and type(untilT) == "number" and now >= from and now < untilT
	if on ~= goldenOn then
		goldenOn = on
		setGrade()
		if on then
			Feedback.banner(Content.Announce.GoldenHourStart, Theme.Colors.Gold, 2.6)
			Audio.play("GoldenHourStart", 1, 0.7)
			local gui = Fx.screen
			if gui then
				HudKit.confetti(gui, 40, { Theme.Colors.Gold, Theme.Colors.Flash })
			end
		end
	end
	if not l then
		return
	end
	if on then
		l.Text = FallMath.fill(Content.Hud.GoldenHourLeft, clock((untilT :: number) - now))
		l.TextColor3 = Theme.Colors.Gold
		l.Visible = true
	elseif type(from) == "number" and from > now then
		local left = from - now
		l.Text = FallMath.fill(Content.Hud.GoldenHourIn, clock(left))
		l.TextColor3 = if left <= 10 then Theme.Colors.Gold else Theme.Colors.Flash
		l.Visible = true
		if left <= 10 and warned ~= from then
			warned = from
			Feedback.toast(Content.Announce.GoldenHourSoon, "gold", 3)
		end
	else
		l.Visible = false
	end
end

local function feverStep(now: number)
	local ends = attr("FeverEndsAt")
	local on = type(ends) == "number" and now < ends
	if on ~= feverOn then
		feverOn = on
		setGrade()
		if on then
			Feedback.banner(Content.Announce.FeverStart, Theme.Colors.Pink, 2.4)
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
		l.Visible = on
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
	goldenLabel = timer(8 + 2 * (UI.ButtonHeight + 8))
	local fl = timer(8 + 2 * (UI.ButtonHeight + 8) + 34)
	fl.TextColor3 = Theme.Colors.Pink
	feverLabel = fl

	-- Hype bar under the Tickets counter
	local bar, setBar = HudKit.bar(gui, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 62),
		Size = UDim2.fromOffset(200, 14),
	}, Theme.Colors.Pink)
	hypeBar = bar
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
	Ctx.on("Fx:GoldenEnd", function(p: any)
		local n = if type(p) == "table" then tonumber(p.jackpots) or 0 else 0
		Feedback.banner(FallMath.fill(Content.Announce.GoldenHourEnd, n), Theme.Colors.Gold, 2.6)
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
			goldenStep(now)
			hypeStep()
		end
	end)
end

return Events
