--!strict
--[[
	Control/Buttons: the pigeon's touch buttons (contract §4.3). FLAP sits exactly where Roblox's (hidden, JumpPower 0)
	jump button was, 1.3x its size on phones (Config.Buttons.Flap on bigger screens); DASH sits to its left with a
	cooldown wipe, charge pips and a flash when a charge is back. Touch-only devices; FIRE / ZOOM join in step 4.
	Placement comes from Lib.Kit.UI.HudLayout's touch zones, so HudLayout BR slots (stacked above the jump zone) never
	overlap them. QA / ui-engineer: Buttons.rects(w, h, small) is pure and returns { Flap, Dash } rects for checks.

	Buttons.Start()
	Buttons.rects(w, h, small): { [string]: { x, y, w, h } }
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local Theme = require(ReplicatedStorage.Shared.Theme)
local Content = require(ReplicatedStorage.Shared.Content)
local HudLayout = require(ReplicatedStorage.Lib.Kit.UI.HudLayout)
local Rules = require(ReplicatedStorage.Shared.Rules)

local Input = require(script.Parent.Input)
local Pilot = require(script.Parent.Pilot)

local Buttons = {}

local player = Players.LocalPlayer
local UI = Theme.UI

function Buttons.rects(w: number, h: number, small: boolean?): { [string]: { x: number, y: number, w: number, h: number } }
	local L = HudLayout.compute({}, w, h, { touch = true, small = small })
	local j = L.zones.jump
	local flap = if L.small then math.floor(j.w * 1.3) else Config.Buttons.Flap
	local dash = math.floor(flap * Config.Buttons.Dash / Config.Buttons.Flap)
	local cx, cy = j.x + j.w / 2, j.y + j.h / 2
	local fx = math.min(cx - flap / 2, w - flap - 6)
	local fy = math.min(cy - flap / 2, h - flap - 6)
	local gap = if L.small then 10 else 16
	return {
		Flap = { x = math.floor(fx), y = math.floor(fy), w = flap, h = flap },
		Dash = { x = math.floor(fx - gap - dash), y = math.floor(fy + flap - dash), w = dash, h = dash },
	}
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
	t.Size = UDim2.fromScale(0.86, 0.4)
	t.Position = UDim2.fromScale(0.07, 0.3)
	t.Font = UI.Font
	t.TextScaled = true
	t.Text = text
	t.TextColor3 = color
	t.ZIndex = 3
	t.Parent = parent
	return t
end

function Buttons.Start()
	local gui = Instance.new("ScreenGui")
	gui.Name = "ControlButtons"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.DisplayOrder = 5
	gui.Parent = player:WaitForChild("PlayerGui")

	local FB, DB = UI.FlapButton, UI.DashButton
	local flap = round(gui, "Flap", FB.Color, FB.Stroke, UI.StrokeThickness)
	label(flap, Content.Buttons.Flap, FB.Text)
	local dash = round(gui, "Dash", DB.Color, DB.Stroke, DB.StrokeThickness)
	local dashLabel = label(dash, Content.Buttons.Dash, DB.Icon)
	-- cooldown wipe: an ink disc that drains downward as the charge refills
	local wipe = Instance.new("Frame")
	wipe.Name = "Wipe"
	wipe.BackgroundColor3 = DB.Cooldown
	wipe.BackgroundTransparency = DB.CooldownTransparency
	wipe.AnchorPoint = Vector2.new(0, 1)
	wipe.Position = UDim2.fromScale(0, 1)
	wipe.Size = UDim2.fromScale(1, 0)
	wipe.ZIndex = 2
	wipe.ClipsDescendants = true
	local wc = Instance.new("UICorner")
	wc.CornerRadius = UDim.new(0.5, 0)
	wc.Parent = wipe
	wipe.Parent = dash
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

	local function place()
		local size = gui.AbsoluteSize
		local small = math.min(size.X, size.Y + 58) <= 500
		local r = Buttons.rects(size.X, size.Y, small)
		flap.Position = UDim2.fromOffset(r.Flap.x, r.Flap.y)
		flap.Size = UDim2.fromOffset(r.Flap.w, r.Flap.h)
		dash.Position = UDim2.fromOffset(r.Dash.x, r.Dash.y)
		dash.Size = UDim2.fromOffset(r.Dash.w, r.Dash.h)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
	place()

	flap.InputBegan:Connect(function(io)
		if io.UserInputType == Enum.UserInputType.Touch or io.UserInputType == Enum.UserInputType.MouseButton1 then
			Input.flapBegin(io)
			flap.BackgroundTransparency = 0.35
		end
	end)
	-- the hold ends only when THAT touch ends (a thumbstick release must not end the flap)
	UserInputService.InputEnded:Connect(function(io)
		Input.flapEnd(io)
		if not Input.flapHeld() then
			flap.BackgroundTransparency = 0.1
		end
	end)
	dash.InputBegan:Connect(function(io)
		if io.UserInputType == Enum.UserInputType.Touch or io.UserInputType == Enum.UserInputType.MouseButton1 then
			Input.requestDash()
		end
	end)

	local shownPips = -1
	local wasCharges = -1
	RunService.RenderStepped:Connect(function()
		local touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
		local s = player:GetAttribute("PigeonState")
		local flying = s == nil or s == "free" or s == "nest" or s == "fly" or s == "crossed"
		gui.Enabled = touch and flying and player:GetAttribute("Role") ~= "turret"
		if not gui.Enabled then
			return
		end
		local d = Pilot.dashState()
		local now = workspace:GetServerTimeNow()
		local charges, nextAt = Rules.dashState(d, now)
		local frac = if charges >= d.max then 0 else math.clamp((nextAt - now) / math.max(0.05, d.cooldown), 0, 1)
		wipe.Size = UDim2.fromScale(1, if charges > 0 then 0 else frac)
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
			-- a charge is back: a quick flash of the ring
			dash.BackgroundColor3 = DB.Stroke
			task.delay(0.12, function()
				dash.BackgroundColor3 = DB.Color
			end)
		end
		wasCharges = charges
	end)
end

return Buttons
