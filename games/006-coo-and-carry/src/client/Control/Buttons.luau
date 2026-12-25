--!strict
--[[
	Control/Buttons: the touch flight buttons (contract §2, §4): FLAP (hold) and DASH (cooldown wipe, a flash when it
	is back). Touch-only devices. Each is placed with Lib.Kit.UI.HudLayout.bind(button, "FlapBtn" | "DashBtn",
	UI.HudSlots.slots, UI.HudSlots.opts) so the HUD overlap check sees them (ui-engineer's slot list; a local copy
	until it exists). HomeBtn and SnatchBtn (SNATCH overlays DASH's spot, never shown together) are built and bound to
	their HudSlots now and stay hidden; G4 (Snatch) and G5 (HOME) wire their actions and visibility.

	Buttons.Start()
	Buttons.home, Buttons.snatch: Frame?      the hidden buttons (set by Start)
	Buttons.setSnatch(on)  Buttons.setHome(on)   show / hide (SNATCH hides DASH while shown)
	Buttons.onSnatch, Buttons.onHome: (() -> ())?   the press actions (G4 / G5)
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Theme = require(ReplicatedStorage.Shared.Theme)
local Content = require(ReplicatedStorage.Shared.Content)
local Config = require(ReplicatedStorage.Shared.Config)
local HudLayout = require(ReplicatedStorage.Lib.Kit.UI.HudLayout)
local Rules = require(ReplicatedStorage.Shared.Rules)

local Input = require(script.Parent.Input)
local Pilot = require(script.Parent.Pilot)

local Buttons = {}

Buttons.home = nil :: Frame?
Buttons.snatch = nil :: Frame?
Buttons.onSnatch = nil :: (() -> ())?
Buttons.onHome = nil :: (() -> ())?

local dashFrame: Frame? = nil
local snatchOn = false

function Buttons.setSnatch(on: boolean)
	snatchOn = on
	if Buttons.snatch then
		(Buttons.snatch :: Frame).Visible = on
	end
	if dashFrame then
		(dashFrame :: Frame).Visible = not on
	end
end

function Buttons.setHome(on: boolean)
	if Buttons.home then
		(Buttons.home :: Frame).Visible = on
	end
end

local player = Players.LocalPlayer
local UI = Theme.UI

local FALLBACK_SLOTS = {
	{ name = "HomeBtn", anchor = "BR", w = Config.Buttons.Home, h = Config.Buttons.Home, phone = { w = 52, h = 52 } },
	{ name = "DashBtn", anchor = "BR", w = Config.Buttons.Dash, h = Config.Buttons.Dash, row = true, group = "dash", phone = { w = 80, h = 80 } },
	{ name = "SnatchBtn", anchor = "BR", w = Config.Buttons.Dash, h = Config.Buttons.Dash, row = true, group = "snatch", phone = { w = 80, h = 80 } },
	{ name = "FlapBtn", anchor = "BR", w = Config.Buttons.Flap, h = Config.Buttons.Flap, phone = { w = 100, h = 100 } },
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
	return FALLBACK_SLOTS, nil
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

local function pressed(f: Frame, fn: (InputObject) -> ())
	f.InputBegan:Connect(function(io)
		if io.UserInputType == Enum.UserInputType.Touch or io.UserInputType == Enum.UserInputType.MouseButton1 then
			fn(io)
		end
	end)
end

function Buttons.Start()
	if not player then
		return -- headless (no LocalPlayer)
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "ControlButtons"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.DisplayOrder = 5
	gui.Parent = player:WaitForChild("PlayerGui")
	local sl, opts = slots()

	local FB, DB = UI.FlapButton, UI.DashButton
	local flap = round(gui, "FlapBtn", FB.Color, FB.Stroke, FB.StrokeThickness)
	label(flap, Content.Buttons.Flap, FB.Glyph)
	local dash = round(gui, "DashBtn", DB.Color, DB.Stroke, DB.StrokeThickness)
	local dashLabel = label(dash, Content.Buttons.Dash, DB.Glyph)
	local wipe = Instance.new("Frame")
	wipe.Name = "Wipe"
	wipe.BackgroundColor3 = DB.Cooldown
	wipe.BackgroundTransparency = DB.CooldownTransparency
	wipe.AnchorPoint = Vector2.new(0, 1)
	wipe.Position = UDim2.fromScale(0, 1)
	wipe.Size = UDim2.fromScale(1, 0)
	wipe.ZIndex = 2
	local wc = Instance.new("UICorner")
	wc.CornerRadius = UDim.new(0.5, 0)
	wc.Parent = wipe
	wipe.Parent = dash
	local HB = UI.HomeButton
	local home = round(gui, "HomeBtn", HB.Color, HB.Stroke, HB.StrokeThickness)
	label(home, Content.Buttons.Home, HB.Glyph)
	home.Visible = false
	local snatch = round(gui, "SnatchBtn", DB.Color, DB.Stroke, DB.StrokeThickness)
	label(snatch, Content.Buttons.Snatch, DB.Glyph)
	snatch.Visible = false
	Buttons.home = home
	Buttons.snatch = snatch
	dashFrame = dash
	HudLayout.bind(flap, "FlapBtn", sl, opts)
	HudLayout.bind(dash, "DashBtn", sl, opts)
	HudLayout.bind(home, "HomeBtn", sl, opts)
	HudLayout.bind(snatch, "SnatchBtn", sl, opts)
	pressed(home, function()
		local fn = Buttons.onHome
		if fn then
			fn()
		end
	end)
	pressed(snatch, function(io)
		local fn = Buttons.onSnatch
		if fn then
			fn()
		end
		Input.dashBegin(io) -- keep holding SNATCH = the Dive after the lunge (core gate)
	end)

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
	pressed(dash, function(io)
		Input.requestDash()
		Input.dashBegin(io) -- keep holding = the Dive (Input's InputEnded lets go of THAT touch)
	end)

	local wasReady = true
	RunService.RenderStepped:Connect(function()
		gui.Enabled = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
		dash.Visible = not snatchOn
		if not gui.Enabled then
			return
		end
		local now = workspace:GetServerTimeNow()
		local d = Pilot.dashState()
		local charges, nextAt = Rules.dashState(d, now)
		local ready = charges > 0
		local frac = if ready then 0 else math.clamp((nextAt - now) / math.max(0.05, d.cooldown), 0, 1)
		wipe.Size = UDim2.fromScale(1, frac)
		dashLabel.TextTransparency = if ready then 0 else 0.4
		if ready and not wasReady then
			dash.BackgroundColor3 = DB.Stroke
			task.delay(0.12, function()
				dash.BackgroundColor3 = DB.Color
			end)
		end
		wasReady = ready
		local st = Pilot.stamina()
		flap.BackgroundTransparency = if st.puffed then 0.55 elseif Input.flapHeld() then 0.35 else 0.1
	end)
end

return Buttons
