--!strict
--[[
	Input: mouse, touch and gamepad -> one aim offset + HOLD (ui-engineer). The maths is InputMap (pure, tested).

	Mouse: locked to the centre (MouseBehavior.LockCenter, re-applied every frame because Roblox's own scripts reset
	it), relative movement scaled by the viewport height and the mouse sensitivity; the left button holds. M (or Left
	Alt) frees the cursor; clicking the world locks it again (that click doesn't hold). Losing window focus releases
	HOLD. Roblox's Esc menu frees the cursor by itself.
	Touch: one finger drags anywhere (relative), the HOLD button (Hud) holds; multi-touch rules in InputMap. Roblox's
	thumbstick and jump button are hidden.
	Gamepad: right stick absolute (deadzone 0.15, precision curve), RT (or R1) holds.

	Input.Start(opts)        opts { reach: () -> (number, number) (ReachMin, ReachMax) }
	Input.update(): (ax, ay) applies this frame's mouse / stick movement; call once per frame before the sim
	Input.hold(): boolean    HOLD is down on any device (a press shorter than one input block is kept by `pressed`)
	Input.pressed: boolean   a HOLD press happened since the caller last cleared it
	Input.setAim(ax, ay)     (after an obstacle jump or a correction)
	Input.device: string     "Keyboard" | "Touch" | "Gamepad", the last used
	Input.onDevice(fn)       fn(device) on every change
	Input.settings           { mouse, touch, stick, invert } (sensitivities, InputMap.Defaults)
	Input.setCursorFree(on) / Input.cursorFree / Input.setHoldButton(gui) / Input.uiOpen (true frees the cursor)
]]

local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")

local InputMap = require(script.Parent.InputMap)

local Input = {}

Input.settings = table.clone(InputMap.Defaults)
Input.device = "Keyboard"
Input.cursorFree = false
Input.uiOpen = false
Input.pressed = false

local aimX, aimY = 3, 1.5
local mouseDX, mouseDY = 0, 0
local mouseDown = false
local padDown: { [Enum.KeyCode]: boolean } = {}
local stickX, stickY = 0, 0
local touch = InputMap.touchNew()
local touchDX, touchDY = 0, 0
local holdButton: GuiObject? = nil
local deviceFns: { (string) -> () } = {}
local reachFn: () -> (number, number) = function()
	return 2.5, 9
end
local started = false

local function setDevice(d: string?)
	if d and d ~= Input.device then
		Input.device = d
		for _, fn in deviceFns do
			task.spawn(fn, d)
		end
	end
end

function Input.onDevice(fn: (string) -> ())
	table.insert(deviceFns, fn)
end

function Input.setHoldButton(gui: GuiObject?)
	holdButton = gui
end

function Input.setCursorFree(on: boolean)
	Input.cursorFree = on
end

function Input.setAim(ax: number, ay: number)
	aimX, aimY = ax, ay
end

function Input.hold(): boolean
	return mouseDown or InputMap.touchHold(touch) or next(padDown) ~= nil
end

local function viewH(): number
	local cam = workspace.CurrentCamera
	return if cam then cam.ViewportSize.Y else 720
end

local function onHoldButton(x: number, y: number): boolean
	local b = holdButton
	if not b or not b.Visible then
		return false
	end
	local p, s = b.AbsolutePosition, b.AbsoluteSize
	local r = math.max(s.X, s.Y) / 2 * 1.15
	local cx, cy = p.X + s.X / 2, p.Y + s.Y / 2
	return (x - cx) ^ 2 + (y - cy) ^ 2 <= r * r
end

local function hideTouchControls()
	pcall(function()
		(GuiService :: any).TouchControlsEnabled = false
	end)
	task.spawn(function()
		local lp = Players.LocalPlayer
		local ps = lp and lp:FindFirstChild("PlayerScripts")
		local pm = ps and ps:WaitForChild("PlayerModule", 10)
		if pm and pm:IsA("ModuleScript") then
			pcall(function()
				local controls = (require(pm) :: any):GetControls()
				controls:Disable()
			end)
		end
	end)
end

function Input.update(): (number, number)
	local lo, hi = reachFn()
	local h = viewH()
	local s = Input.settings
	if mouseDX ~= 0 or mouseDY ~= 0 then
		aimX, aimY = InputMap.relative(aimX, aimY, mouseDX, mouseDY, h, s.mouse, s.invert, hi)
		mouseDX, mouseDY = 0, 0
	end
	if touchDX ~= 0 or touchDY ~= 0 then
		aimX, aimY = InputMap.relative(aimX, aimY, touchDX, touchDY, h, s.touch, s.invert, hi)
		touchDX, touchDY = 0, 0
	end
	if stickX ~= 0 or stickY ~= 0 then
		local sy = if s.invert then -stickY else stickY
		aimX, aimY = InputMap.stick(stickX * s.stick, sy * s.stick, aimX, aimY, lo, hi)
	end
	-- the mouse lock, every frame (the camera and Roblox's menus reset it)
	local free = Input.cursorFree or Input.uiOpen or Input.device ~= "Keyboard"
	if started then
		UserInputService.MouseBehavior = if free then Enum.MouseBehavior.Default else Enum.MouseBehavior.LockCenter
		UserInputService.MouseIconEnabled = free or Input.device ~= "Keyboard"
	end
	return aimX, aimY
end

local HOLD_KEYS = { [Enum.KeyCode.ButtonR2] = true, [Enum.KeyCode.ButtonR1] = true }

function Input.Start(opts: { reach: (() -> (number, number))? }?)
	if opts and opts.reach then
		reachFn = opts.reach
	end
	if started then
		return
	end
	started = true
	if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled and not UserInputService.MouseEnabled then
		setDevice("Touch")
	elseif UserInputService.GamepadEnabled and not UserInputService.KeyboardEnabled then
		setDevice("Gamepad")
	end
	hideTouchControls()
	UserInputService.LastInputTypeChanged:Connect(function(t)
		setDevice(InputMap.device(t.Name))
	end)
	UserInputService.InputBegan:Connect(function(io, processed)
		local ut = io.UserInputType
		if ut == Enum.UserInputType.Touch then
			local x, y = io.Position.X, io.Position.Y
			local onBtn = onHoldButton(x, y)
			if processed and not onBtn then
				return
			end
			InputMap.touchBegan(touch, io, x, y, onBtn)
			if onBtn then
				Input.pressed = true
			end
			setDevice("Touch")
		elseif ut == Enum.UserInputType.MouseButton1 then
			if processed then
				return
			end
			if Input.cursorFree and not Input.uiOpen then
				Input.cursorFree = false -- this click only takes the mouse back
				return
			end
			if Input.uiOpen then
				return
			end
			mouseDown = true
			Input.pressed = true
		elseif ut == Enum.UserInputType.Keyboard then
			if processed then
				return
			end
			if io.KeyCode == Enum.KeyCode.M or io.KeyCode == Enum.KeyCode.LeftAlt then
				Input.cursorFree = not Input.cursorFree
				if Input.cursorFree then
					mouseDown = false
				end
			end
		elseif string.sub(ut.Name, 1, 7) == "Gamepad" then
			if HOLD_KEYS[io.KeyCode] then
				padDown[io.KeyCode] = true
				Input.pressed = true
			end
		end
	end)
	UserInputService.InputChanged:Connect(function(io, _processed)
		local ut = io.UserInputType
		if ut == Enum.UserInputType.MouseMovement then
			if not (Input.cursorFree or Input.uiOpen) then
				mouseDX += io.Delta.X
				mouseDY += io.Delta.Y
			end
		elseif ut == Enum.UserInputType.Touch then
			local dx, dy = InputMap.touchMoved(touch, io, io.Position.X, io.Position.Y, viewH())
			touchDX += dx
			touchDY += dy
		elseif io.KeyCode == Enum.KeyCode.Thumbstick2 then
			stickX, stickY = io.Position.X, io.Position.Y
		end
	end)
	UserInputService.InputEnded:Connect(function(io, _processed)
		local ut = io.UserInputType
		if ut == Enum.UserInputType.Touch then
			InputMap.touchEnded(touch, io)
		elseif ut == Enum.UserInputType.MouseButton1 then
			mouseDown = false
		elseif HOLD_KEYS[io.KeyCode] then
			padDown[io.KeyCode] = nil
		elseif io.KeyCode == Enum.KeyCode.Thumbstick2 then
			stickX, stickY = 0, 0
		end
	end)
	UserInputService.WindowFocusReleased:Connect(function()
		mouseDown = false
		table.clear(padDown)
		touch = InputMap.touchNew()
	end)
	UserInputService.GamepadDisconnected:Connect(function()
		table.clear(padDown)
		stickX, stickY = 0, 0
	end)
end

return Input
