--!strict
--[[
	Table/TouchControls: the mobile controls (design/contract.md 4.2; GDD 8; Theme.UI.Sizes). Owner: gameplay-engineer.
	- The FLIP button (bottom right; 36% of the screen height, clamped 140-200 px). It reads HOLD while the ball sits
	  in the plunger. It presses on InputBegan (the same-frame flip) and tracks every touch InputObject separately.
	- Touch zones outside any GUI: the right 40% of the screen is FLIP, the left 40% is a dynamic nudge stick that
	  appears where the thumb lands.
	Only built on touch devices. Nothing is touched at require time.

	TouchControls.init()
	TouchControls.update(dt)          -- label, pressed look, idle pulse, visibility
	TouchControls.pulse(seconds)      -- the plunger-idle prompt: the FLIP button breathes for `seconds`
	TouchControls.setEnabled(enabled) -- UI panels open: hide the controls and drop their touches
]]

local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Theme = require(Shared:WaitForChild("Theme"))
local Content = require(Shared:WaitForChild("Content"))
local HudKit = require(ReplicatedStorage:WaitForChild("Lib"):WaitForChild("HudKit"))

local Ctx = require(script.Parent.Ctx)
local Input = require(script.Parent.Input)

local TouchControls = {}

local UI = Theme.UI
local S = UI.Sizes

local enabled = true
local inited = false
local screen: ScreenGui? = nil
local flipBtn: TextButton? = nil
local flipScale: UIScale? = nil
local stickBase: Frame? = nil
local stickKnob: Frame? = nil
local stickInput: InputObject? = nil
local stickOrigin = Vector2.zero
local touches: { [InputObject]: boolean } = {}
local pulseUntil = 0
local buttonDown = 0

local function viewport(): Vector2
	local cam = workspace.CurrentCamera
	return if cam then cam.ViewportSize else Vector2.new(1280, 720)
end

local function stickRadius(): number
	return S.StickBase / 2
end

local function resetStick()
	stickInput = nil
	Ctx.touchStickX, Ctx.touchStickY = 0, 0
	if stickBase then
		stickBase.Visible = false
	end
end

local function releaseTouches()
	for io in touches do
		Input.release(io)
	end
	table.clear(touches)
	buttonDown = 0
	resetStick()
end

local function pressTouch(io: InputObject)
	if not enabled then
		return
	end
	touches[io] = true
	Input.press(io)
end

local function releaseTouch(io: InputObject)
	if touches[io] then
		touches[io] = nil
		Input.release(io)
	end
end

local function build()
	local gui = HudKit.screen("BTP_Touch")
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 5
	screen = gui

	local btn = Instance.new("TextButton")
	btn.Name = "Flip"
	btn.AnchorPoint = Vector2.new(1, 1)
	btn.BackgroundColor3 = UI.Colors.Accent
	btn.BackgroundTransparency = 0.15
	btn.AutoButtonColor = false
	btn.Font = UI.Font
	btn.Text = Content.Buttons.Flip
	btn.TextColor3 = UI.Colors.AccentText
	btn.TextScaled = true
	btn.Visible = false
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = btn
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = UI.Stroke.Flip
	stroke.Color = UI.Colors.TextStroke
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = btn
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0.18, 0)
	pad.PaddingRight = UDim.new(0.18, 0)
	pad.PaddingTop = UDim.new(0.3, 0)
	pad.PaddingBottom = UDim.new(0.3, 0)
	pad.Parent = btn
	local scale = Instance.new("UIScale")
	scale.Parent = btn
	flipScale = scale
	btn.InputBegan:Connect(function(io: InputObject)
		if io.UserInputType == Enum.UserInputType.Touch or io.UserInputType == Enum.UserInputType.MouseButton1 then
			if io.UserInputType == Enum.UserInputType.Touch then
				pressTouch(io)
			else
				Input.press(btn)
			end
			buttonDown += 1
		end
	end)
	btn.InputEnded:Connect(function(io: InputObject)
		if io.UserInputType == Enum.UserInputType.Touch then
			if touches[io] then
				buttonDown = math.max(0, buttonDown - 1)
			end
			releaseTouch(io)
		elseif io.UserInputType == Enum.UserInputType.MouseButton1 then
			Input.release(btn)
			buttonDown = math.max(0, buttonDown - 1)
		end
	end)
	btn.Parent = gui
	flipBtn = btn

	local base = Instance.new("Frame")
	base.Name = "StickBase"
	base.AnchorPoint = Vector2.new(0.5, 0.5)
	base.Size = UDim2.fromOffset(S.StickBase, S.StickBase)
	base.BackgroundColor3 = UI.Colors.StickBase
	base.BackgroundTransparency = S.StickBaseTransparency
	base.Visible = false
	base.Active = false
	local bc = Instance.new("UICorner")
	bc.CornerRadius = UDim.new(0.5, 0)
	bc.Parent = base
	local knob = Instance.new("Frame")
	knob.Name = "Knob"
	knob.AnchorPoint = Vector2.new(0.5, 0.5)
	knob.Position = UDim2.fromScale(0.5, 0.5)
	knob.Size = UDim2.fromOffset(S.StickKnob, S.StickKnob)
	knob.BackgroundColor3 = UI.Colors.StickBase
	knob.BackgroundTransparency = S.StickKnobTransparency
	knob.Active = false
	local kc = Instance.new("UICorner")
	kc.CornerRadius = UDim.new(0.5, 0)
	kc.Parent = knob
	knob.Parent = base
	base.Parent = gui
	stickBase = base
	stickKnob = knob
end

function TouchControls.init()
	if inited then
		return
	end
	inited = true
	if not UserInputService.TouchEnabled then
		return
	end
	task.spawn(function()
		local ok, err = pcall(build)
		if not ok then
			Ctx.warnOnce("touch:build", "TouchControls build failed: " .. tostring(err))
		end
	end)
	UserInputService.InputBegan:Connect(function(io: InputObject, processed: boolean)
		if processed or io.UserInputType ~= Enum.UserInputType.Touch or not enabled then
			return
		end
		local w = viewport().X
		local x = io.Position.X
		if x >= w * 0.6 then
			pressTouch(io)
		elseif x <= w * 0.4 and stickInput == nil and Ctx.inGame then
			stickInput = io
			stickOrigin = Vector2.new(io.Position.X, io.Position.Y)
			Ctx.lastInputAt = os.clock()
			if stickBase then
				stickBase.Position = UDim2.fromOffset(stickOrigin.X, stickOrigin.Y)
				stickBase.Visible = true
			end
			if stickKnob then
				stickKnob.Position = UDim2.fromScale(0.5, 0.5)
			end
		end
	end)
	UserInputService.InputChanged:Connect(function(io: InputObject)
		if io ~= stickInput then
			return
		end
		local d = Vector2.new(io.Position.X, io.Position.Y) - stickOrigin
		local r = stickRadius()
		if d.Magnitude > r then
			d = d.Unit * r
		end
		-- screen +y is down; table +y is up-table
		Ctx.touchStickX, Ctx.touchStickY = d.X / r, -d.Y / r
		if stickKnob then
			stickKnob.Position = UDim2.new(0.5, d.X, 0.5, d.Y)
		end
	end)
	UserInputService.InputEnded:Connect(function(io: InputObject)
		if io.UserInputType ~= Enum.UserInputType.Touch then
			return
		end
		if touches[io] then
			releaseTouch(io)
		end
		if io == stickInput then
			resetStick()
		end
	end)
end

function TouchControls.pulse(seconds: number)
	pulseUntil = os.clock() + math.max(0, seconds)
end

function TouchControls.setEnabled(on: boolean)
	enabled = on == true
	if not enabled then
		releaseTouches()
	end
end

function TouchControls.update(_dt: number)
	local btn = flipBtn
	if not btn or not screen then
		return
	end
	local sim = Ctx.sim
	local show = enabled and (Ctx.inGame or sim.state == "Nest" or sim.state == "Tunnel")
	btn.Visible = show
	if not show then
		if next(touches) ~= nil or stickInput then
			releaseTouches()
		end
		return
	end
	local vp = viewport()
	local d = math.clamp(vp.Y * S.FlipOfHeight, S.FlipMin, S.FlipMax)
	btn.Size = UDim2.fromOffset(d, d)
	btn.Position = UDim2.new(1, -S.FlipMargin, 1, -S.FlipMargin)
	btn.Text = if sim.state == "Plunger" then Content.Buttons.Hold else Content.Buttons.Flip
	local s = 1
	if buttonDown > 0 or Input.isHeld() then
		s = UI.Motion.PressScale
	elseif os.clock() < pulseUntil and sim.state == "Plunger" then
		s = 1 + 0.08 * (0.5 + 0.5 * math.sin(os.clock() * math.pi * 2 * 1.5))
	end
	if flipScale then
		flipScale.Scale = s
	end
end

return TouchControls
