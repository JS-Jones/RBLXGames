--!strict
--[[
	Control/Buttons: the touch buttons Control owns (contract §4.3): pigeon FLAP + DASH (cooldown wipe, charge pips,
	a flash when a charge is back), turret FIRE (cooldown wipe) + ZOOM (toggle). Touch-only devices. Each is placed
	with Lib.Kit.UI.HudLayout.bind(button, "FlapBtn" | "DashBtn" | "FireBtn" | "ZoomBtn", UI.HudSlots.slots,
	UI.HudSlots.opts) so the HUD overlap check sees them (ui-engineer's slot list; a local copy if UI is missing).
	Ability buttons and BARRAGE are UI/Abilities (they listen to Input.abilityRequested).

	Buttons.Start()
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Theme = require(ReplicatedStorage.Shared.Theme)
local Content = require(ReplicatedStorage.Shared.Content)
local HudLayout = require(ReplicatedStorage.Lib.Kit.UI.HudLayout)
local Rules = require(ReplicatedStorage.Shared.Rules)

local Input = require(script.Parent.Input)
local Pilot = require(script.Parent.Pilot)
local Aim = require(script.Parent.Aim)

local Buttons = {}

local player = Players.LocalPlayer
local UI = Theme.UI

local FALLBACK_SLOTS = {
	{ name = "DashBtn", anchor = "BR", w = 104, h = 104, group = "pDash", phone = { w = 80, h = 80 } },
	{ name = "ZoomBtn", anchor = "BR", w = 88, h = 88, group = "tZoom", phone = { w = 68, h = 68 } },
	{ name = "FireBtn", anchor = "BR", w = 128, h = 128, row = true, group = "tFire", phone = { w = 96, h = 96 } },
	{ name = "FlapBtn", anchor = "BR", w = 128, h = 128, group = "pFlap", phone = { w = 96, h = 96 } },
}

local function slots(): (any, any)
	local ui = script.Parent.Parent:FindFirstChild("UI")
	local mod = ui and ui:FindFirstChild("HudSlots")
	if mod and mod:IsA("ModuleScript") then
		local ok, res = pcall(require, mod)
		if ok and type(res) == "table" and res.slots then
			return res.slots, res.opts
		end
	end
	return FALLBACK_SLOTS, { exclusive = { { "pDash", "tZoom" }, { "pDash", "tFire" }, { "pFlap", "tZoom" }, { "pFlap", "tFire" } } }
end

local function round(parent: Instance, name: string, color: Color3, stroke: Color3, thick: number): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundColor3 = color
	f.BackgroundTransparency = 0.1
	f.Active = true
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.5, 0)
	c.Parent = f
	local s = Instance.new("UIStroke")
	s.Color = stroke
	s.Thickness = thick
	s.Parent = f
	f.Parent = parent
	return f
end

local function label(parent: Instance, text: string, color: Color3): TextLabel
	local t = Instance.new("TextLabel")
	t.Name = "Label"
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(0.86, 0.36)
	t.Position = UDim2.fromScale(0.07, 0.32)
	t.Font = UI.Font
	t.TextScaled = true
	t.Text = text
	t.TextColor3 = color
	t.ZIndex = 3
	t.Parent = parent
	return t
end

local function wipeOf(parent: Instance, color: Color3, transparency: number): Frame
	local w = Instance.new("Frame")
	w.Name = "Wipe"
	w.BackgroundColor3 = color
	w.BackgroundTransparency = transparency
	w.AnchorPoint = Vector2.new(0, 1)
	w.Position = UDim2.fromScale(0, 1)
	w.Size = UDim2.fromScale(1, 0)
	w.ZIndex = 2
	local wc = Instance.new("UICorner")
	wc.CornerRadius = UDim.new(0.5, 0)
	wc.Parent = w
	w.Parent = parent
	return w
end

local function pressed(f: Frame, fn: (InputObject) -> ())
	f.InputBegan:Connect(function(io)
		if io.UserInputType == Enum.UserInputType.Touch or io.UserInputType == Enum.UserInputType.MouseButton1 then
			fn(io)
		end
	end)
end

function Buttons.Start()
	local gui = Instance.new("ScreenGui")
	gui.Name = "ControlButtons"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.DisplayOrder = 5
	gui.Parent = player:WaitForChild("PlayerGui")
	local sl, opts = slots()

	local FB, DB, XB = UI.FlapButton, UI.DashButton, UI.FireButton
	local flap = round(gui, "FlapBtn", FB.Color, FB.Stroke, UI.StrokeThickness)
	label(flap, Content.Buttons.Flap, FB.Text)
	local dash = round(gui, "DashBtn", DB.Color, DB.Stroke, DB.StrokeThickness)
	local dashLabel = label(dash, Content.Buttons.Dash, DB.Icon)
	local dashWipe = wipeOf(dash, DB.Cooldown, DB.CooldownTransparency)
	local fire = round(gui, "FireBtn", XB.Color, XB.Stroke, UI.StrokeThickness)
	label(fire, Content.Buttons.Fire, XB.Text)
	local fireWipe = wipeOf(fire, DB.Cooldown, DB.CooldownTransparency)
	local zoom = round(gui, "ZoomBtn", DB.Color, XB.Stroke, UI.StrokeThickness)
	local zoomLabel = label(zoom, Content.Buttons.Zoom, XB.Stroke)
	for _, pair in { { flap, "FlapBtn" }, { dash, "DashBtn" }, { fire, "FireBtn" }, { zoom, "ZoomBtn" } } do
		HudLayout.bind(pair[1], pair[2], sl, opts)
	end
	local pips = Instance.new("Frame")
	pips.Name = "Pips"
	pips.BackgroundTransparency = 1
	pips.Size = UDim2.fromScale(1, 0.14)
	pips.Position = UDim2.fromScale(0, 0.74)
	pips.ZIndex = 3
	local pl = Instance.new("UIListLayout")
	pl.FillDirection = Enum.FillDirection.Horizontal
	pl.HorizontalAlignment = Enum.HorizontalAlignment.Center
	pl.Padding = UDim.new(0.04, 0)
	pl.Parent = pips
	pips.Parent = dash

	pressed(flap, function(io)
		Input.flapBegin(io)
		flap.BackgroundTransparency = 0.35
	end)
	-- the hold ends only when THAT touch ends (a thumbstick release must not end the flap)
	UserInputService.InputEnded:Connect(function(io)
		Input.flapEnd(io)
		if not Input.flapHeld() then
			flap.BackgroundTransparency = 0.1
		end
	end)
	pressed(dash, function()
		Input.requestDash()
	end)
	pressed(fire, function()
		Aim.fire()
	end)
	pressed(zoom, function()
		Aim.toggleZoom()
	end)

	local shownPips = -1
	local wasCharges = -1
	RunService.RenderStepped:Connect(function()
		local touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
		local s = player:GetAttribute("PigeonState")
		local turret = s == "turret"
		local flying = s == nil or s == "free" or s == "nest" or s == "fly" or s == "crossed"
		gui.Enabled = touch and (flying or turret)
		if not gui.Enabled then
			return
		end
		flap.Visible = not turret
		dash.Visible = not turret
		fire.Visible = turret
		zoom.Visible = turret
		local now = workspace:GetServerTimeNow()
		if turret then
			local readyAt = tonumber(workspace:GetAttribute("TurretReadyAt")) or 0
			local cd = tonumber(workspace:GetAttribute("TurretCooldown")) or 2
			local live = workspace:GetAttribute("MatchPhase") == "Crossing"
			fireWipe.Size = UDim2.fromScale(1, if not live then 1 else math.clamp((readyAt - now) / math.max(0.05, cd), 0, 1))
			zoomLabel.TextTransparency = if Aim.zoomed() then 0 else 0.3
			return
		end
		local d = Pilot.dashState()
		local charges, nextAt = Rules.dashState(d, now)
		local frac = if charges >= d.max then 0 else math.clamp((nextAt - now) / math.max(0.05, d.cooldown), 0, 1)
		dashWipe.Size = UDim2.fromScale(1, if charges > 0 then 0 else frac)
		dashLabel.TextTransparency = if charges > 0 then 0 else 0.4
		if d.max ~= shownPips then
			shownPips = d.max
			for _, c in pips:GetChildren() do
				if c:IsA("Frame") then
					c:Destroy()
				end
			end
			if d.max > 1 then
				for k = 1, d.max do
					local p = Instance.new("Frame")
					p.Name = "Pip" .. k
					p.Size = UDim2.fromScale(1, 1)
					p.SizeConstraint = Enum.SizeConstraint.RelativeYY
					p.BackgroundColor3 = DB.ChargePip
					local pc = Instance.new("UICorner")
					pc.CornerRadius = UDim.new(0.5, 0)
					pc.Parent = p
					p.ZIndex = 3
					p.Parent = pips
				end
			end
		end
		for k = 1, d.max do
			local p = pips:FindFirstChild("Pip" .. k)
			if p and p:IsA("Frame") then
				p.BackgroundTransparency = if k <= charges then 0 else 0.7
			end
		end
		if wasCharges >= 0 and charges > wasCharges then
			dash.BackgroundColor3 = DB.Stroke
			task.delay(0.12, function()
				dash.BackgroundColor3 = DB.Color
			end)
		end
		wasCharges = charges
	end)
end

return Buttons
