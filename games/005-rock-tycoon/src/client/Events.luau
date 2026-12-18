--!strict
--[[
	Events (client, Rock Tycoon): the solo events (Kit Events: Rich Rocks, Double Smelt, Gold Hour), the FEVER meter
	and the Starter boost timer. Everything reads workspace / player attributes, so a rejoin shows the same thing.
	- event  (HUD slot, TR)  "GOLD HOUR IN 3:12" (dim) or "GOLD HOUR 1:45" in the event colour while it runs; tap = the
	         event's tooltip (Content.Events[kind].Tip). 10 s warning toast; start banner + sound + edge flash;
	         end: "Gold Hour cash: $1.2M" when the server sends a count.
	- fever  (HUD slot, TR)  the hype bar (KitHype / KitHypeTarget), "FEVER 0:24" with a pulsing pink/gold fill
	         while KitFeverEndsAt is ahead; start banner + FeverStart; "FEVER over" toast.
	- boost  (HUD slot, TR)  "x2 CASH 12:34" while KitBoostLeft > 0 (Starter Bundle); hidden otherwise.
	Bus out: "EventGrade"(kind?) (Gold Hour / Double Smelt screen grades, Zones applies them), "FeverGrade"(on).

	Events.Start()
	Events.chipText(kind, now, from, untilT, active): string   PURE (QA)
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Ctx = require(script.Parent.Ctx)
local FallMath = require(script.Parent.FallMath)
local Hud = require(script.Parent.Hud)
local Audio = require(script.Parent.Fall.Audio)
local Fx = require(script.Parent.Fall.Fx)
local KitUI = Ctx.Lib:WaitForChild("Kit"):WaitForChild("UI")
local Feedback = require(KitUI:WaitForChild("Feedback")) :: any
local Tooltip = require(KitUI:WaitForChild("Tooltip")) :: any
local HudKit = require(Ctx.Lib:WaitForChild("HudKit")) :: any

local Theme = Ctx.Theme
local Content = Ctx.Content
local Format = Ctx.Format
local C = Theme.Colors
local UI = Theme.UI
local LocalPlayer = Players.LocalPlayer

local Events = {}

local EVENT_COLOR: { [string]: Color3 } = {
	RichRocks = Theme.Areas.Quarry.Accent,
	DoubleSmelt = UI.Factory,
	GoldHour = C.Gold,
}

local function ev(kind: string): any
	local e = Content.Events[kind]
	return if type(e) == "table" then e else nil
end

local function nameOf(kind: string): string
	local e = ev(kind)
	return if e and type(e.Name) == "string" then e.Name else kind
end

function Events.chipText(kind: string, now: number, from: number, untilT: number, active: boolean): string
	local nm = string.upper(nameOf(kind))
	if active and now < untilT then
		return FallMath.fill(Content.Events.Left, { nm, Format.clock(math.max(0, untilT - now)) })
	end
	return FallMath.fill(Content.Events.Next, { nm, Format.clock(math.max(0, from - now)) })
end

local function wattr(name: string, default: any): any
	return Ctx.attr(workspace, name, default)
end

local function corner(f: GuiObject, r: number?)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r or UI.Radius)
	c.Parent = f
end

local function stroke(f: GuiObject, color: Color3?, th: number?): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color or UI.StrokeColor
	s.Thickness = th or 2
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = f
	return s
end

local function text(parent: Instance, max: number, color: Color3?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = UI.Font
	l.TextColor3 = color or C.Flash
	l.TextScaled = true
	l.TextStrokeTransparency = 0
	l.TextStrokeColor3 = UI.TextStroke
	l.Text = ""
	local c = Instance.new("UITextSizeConstraint")
	c.MaxTextSize = max
	c.Parent = l
	l.Parent = parent
	return l
end

-- Event chip ----------------------------------------------------------------------------------------------------------
local function buildEvent()
	local f = Instance.new("TextButton")
	f.Name = "EventChip"
	f.Text = ""
	f.AutoButtonColor = false
	f.BackgroundColor3 = UI.PanelColor
	f.BackgroundTransparency = UI.PanelTransparency
	f.Visible = false
	corner(f, 18)
	local st = stroke(f, UI.StrokeColor, 2)
	f.Parent = Hud.screen
	Hud.slot(f, "event")
	local l = text(f, 22)
	l.Size = UDim2.new(1, -36, 1, -6)
	l.Position = UDim2.fromOffset(8, 3)
	local info = text(f, 18, C.Flash)
	info.Font = UI.FontBody
	info.Text = Content.Tooltip.Info
	info.AnchorPoint = Vector2.new(1, 0.5)
	info.Position = UDim2.new(1, -6, 0.5, 0)
	info.Size = UDim2.fromOffset(22, 22)
	info.BackgroundTransparency = 0.3
	info.BackgroundColor3 = UI.StrokeColor
	corner(info, 999)
	Tooltip.attach(f, function()
		local kind = wattr("KitEventKind", "")
		local e = ev(kind)
		return nameOf(kind), e and e.Tip or nil
	end)

	local lastActive = false
	local lastKind = ""
	local warned = ""
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.25 then
			return
		end
		acc = 0
		local kind = wattr("KitEventKind", "")
		local from = wattr("KitEventFrom", 0)
		local untilT = wattr("KitEventUntil", 0)
		local active = wattr("KitEventActive", false) == true
		local now = Ctx.now()
		if kind == "" or untilT <= 0 then
			f.Visible = false
			return
		end
		f.Visible = true
		l.Text = Events.chipText(kind, now, from, untilT, active)
		local col = EVENT_COLOR[kind] or C.Gold
		l.TextColor3 = if active then col else C.Flash
		st.Color = if active then col else UI.StrokeColor
		f.BackgroundTransparency = if active then 0.02 else UI.PanelTransparency
		-- 10 s warning, once per window
		local key = kind .. tostring(math.floor(from))
		if not active and from - now <= 10 and from - now > 0 and warned ~= key then
			warned = key
			Feedback.toast(FallMath.fill(Content.Events.Soon, nameOf(kind)), "info", 3)
		end
		if active ~= lastActive or kind ~= lastKind then
			if active and not lastActive then
				local e = ev(kind)
				Feedback.banner(e and e.Start or nameOf(kind), col, 2.5)
				Audio.play(kind, 1, 0.7) -- AudioIds.Sfx.RichRocks / DoubleSmelt / GoldHour
				pcall(Fx.edgeFlash, col, 0.6, 0.3)
				HudKit.pop(f, 1.2)
			end
			lastActive = active
			lastKind = kind
			Ctx.emit("EventGrade", if active then kind else nil)
		end
	end)
	Ctx.kit.client.on("ServerEvent", function(p: any)
		if type(p) ~= "table" or p.on ~= false then
			return
		end
		local e = ev(tostring(p.kind))
		local n = tonumber(p.count) or 0
		if e and type(e.Result) == "string" and n > 0 then
			Feedback.toast(FallMath.fill(e.Result, Format.short(n)), "gold", 4)
		end
	end)
end

-- FEVER meter -----------------------------------------------------------------------------------------------------------
local function buildFever()
	local f = Instance.new("Frame")
	f.Name = "Fever"
	f.BackgroundColor3 = UI.PanelColor
	f.BackgroundTransparency = UI.PanelTransparency
	corner(f, 10)
	local st = stroke(f, UI.StrokeColor, 2)
	f.Parent = Hud.screen
	Hud.slot(f, "fever")
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.BorderSizePixel = 0
	fill.BackgroundColor3 = Theme.Combo[2].color
	fill.Size = UDim2.fromScale(0, 1)
	corner(fill, 10)
	fill.Parent = f
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(Theme.Combo[2].color, C.Gold)
	g.Parent = fill
	local l = text(f, 18)
	l.Size = UDim2.new(1, -8, 1, -2)
	l.Position = UDim2.fromOffset(4, 1)
	l.ZIndex = 2
	Tooltip.attach(f, function()
		return Content.Events.Fever.Name, Content.Events.Fever.Tip
	end)
	local wasFever = false
	local lastPct = -1
	RunService.Heartbeat:Connect(function()
		local now = Ctx.now()
		local endsAt = wattr("KitFeverEndsAt", 0)
		local on = endsAt > now
		if on then
			l.Text = FallMath.fill(Content.Events.Left, { Content.Events.Fever.Name, Format.clock(endsAt - now) })
			fill.Size = UDim2.fromScale(math.clamp((endsAt - now) / Ctx.cfg("Events.FeverSeconds", 30), 0, 1), 1)
			local pulse = 0.5 + 0.5 * math.sin(os.clock() * 8)
			st.Color = C.Gold:Lerp(Theme.Combo[2].color, pulse)
		else
			local hype = wattr("KitHype", 0)
			local tgt = math.max(1, wattr("KitHypeTarget", 15))
			local pct = math.clamp(hype / tgt, 0, 1)
			if math.abs(pct - lastPct) > 0.001 then
				if lastPct >= 0 and pct > lastPct then
					HudKit.pop(f, 1.08)
				end
				lastPct = pct
				TweenService:Create(fill, TweenInfo.new(0.25), { Size = UDim2.fromScale(pct, 1) }):Play()
			end
			l.Text = Content.Events.Fever.Name .. " " .. tostring(math.floor(pct * 100)) .. "%"
			st.Color = UI.StrokeColor
		end
		if on ~= wasFever then
			wasFever = on
			Ctx.emit("FeverGrade", on)
			if on then
				Feedback.banner(Content.Events.Fever.Start, Theme.Combo[2].color, 2.5)
				Audio.play("FeverStart", 1, 0.7)
				pcall(Fx.edgeFlash, C.Gold, 0.5, 0.3)
				HudKit.pop(f, 1.25)
			else
				lastPct = -1
				Feedback.toast(Content.Events.Fever.End, "info", 3)
			end
		end
	end)
end

-- Boost timer (Starter Bundle x2 Cash) ----------------------------------------------------------------------------------
local function buildBoost()
	local f = Instance.new("Frame")
	f.Name = "Boost"
	f.BackgroundColor3 = UI.Buy
	f.BackgroundTransparency = 0.05
	f.Visible = false
	corner(f, 14)
	stroke(f, C.Flash, 2)
	f.Parent = Hud.screen
	Hud.slot(f, "boost")
	local l = text(f, 20, C.Flash)
	l.Size = UDim2.new(1, -8, 1, -4)
	l.Position = UDim2.fromOffset(4, 2)
	Tooltip.attach(f, function()
		return Content.Robux.Starter.Line2, Content.Robux.Boost.Tip
	end)
	local function refresh()
		local left = tonumber(LocalPlayer:GetAttribute("KitBoostLeft")) or 0
		f.Visible = left > 0
		if left > 0 then
			l.Text = FallMath.fill(Content.Robux.Boost.Hud, Format.clock(left))
		end
	end
	LocalPlayer:GetAttributeChangedSignal("KitBoostLeft"):Connect(refresh)
	refresh()
end

function Events.Start()
	local function safe(name: string, fn: () -> ())
		local ok, err = pcall(fn)
		if not ok then
			Ctx.report("Events." .. name, err)
		end
	end
	safe("event", buildEvent)
	safe("fever", buildFever)
	safe("boost", buildBoost)
end

return Events
