--!strict
--[[
	Input: mouse, touch and gamepad into one screen cursor and one grab flag (gameplay engineer).
	- Mouse: the cursor is the mouse; hold the left button to grab.
	- Touch: drag anywhere (relative, so a touch-down never makes the hand jump; a second finger is ignored);
	  hold the GRAB button to grab.
	- Gamepad: left stick moves the cursor; hold R2 or A to grab; Y resets.
	- Keyboard: R resets (also a button on screen).

	Input.Start(opts): Input   opts { onReset: () -> () }
	input:Update(dt)           per frame (gamepad cursor)
	input.cursor: Vector2      viewport pixels
	input:Grabbing(): boolean
	input.touchGrab: boolean   set by the GRAB button
	input.direct: boolean      touch only: the finger itself is the cursor and the button (the acts)
	input.device: "mouse" | "touch" | "pad"
]]

local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local InputMap = require(Shared:WaitForChild("InputMap"))
local Config = require(Shared:WaitForChild("Config"))

local Input = {}
Input.__index = Input

export type Input = typeof(setmetatable({} :: {
	cursor: Vector2,
	mouseDown: boolean,
	padDown: boolean,
	touchGrab: boolean,
	stick: Vector2,
	device: string,
	touch: InputMap.Touch,
	lastTouch: { [any]: Vector2 },
	direct: boolean,
	touching: boolean,
}, Input))

local function viewport(): Vector2
	local cam = workspace.CurrentCamera
	return if cam then cam.ViewportSize else Vector2.new(1280, 720)
end

function Input.Start(opts: { onReset: () -> () }): Input
	local vp = viewport()
	local self = setmetatable({
		cursor = Vector2.new(vp.X * 0.55, vp.Y * 0.55),
		mouseDown = false,
		padDown = false,
		touchGrab = false,
		stick = Vector2.zero,
		device = if UserInputService.TouchEnabled and not UserInputService.MouseEnabled then "touch" else "mouse",
		touch = InputMap.newTouch(),
		lastTouch = {},
		direct = false,
		touching = false,
	}, Input)

	UserInputService.InputBegan:Connect(function(io: InputObject, gp: boolean)
		local t = io.UserInputType
		if t == Enum.UserInputType.MouseButton1 and not gp then
			self.mouseDown = true
			self.device = "mouse"
		elseif t == Enum.UserInputType.Touch then
			self.device = "touch"
			if self.touch:began(io, gp) then
				self.touching = true
				if self.direct then
					self.cursor = InputMap.clamp(InputMap.touchAt(io.Position, GuiService:GetGuiInset()), viewport())
				end
			end
			self.lastTouch[io] = Vector2.new(io.Position.X, io.Position.Y)
		elseif t == Enum.UserInputType.Keyboard and not gp then
			if io.KeyCode == Enum.KeyCode.R then
				opts.onReset()
			end
		elseif string.sub(t.Name, 1, 7) == "Gamepad" then
			self.device = "pad"
			if io.KeyCode == Enum.KeyCode.ButtonR2 or io.KeyCode == Enum.KeyCode.ButtonA then
				self.padDown = true
			elseif io.KeyCode == Enum.KeyCode.ButtonY then
				opts.onReset()
			end
		end
	end)
	UserInputService.InputEnded:Connect(function(io: InputObject)
		local t = io.UserInputType
		if t == Enum.UserInputType.MouseButton1 then
			self.mouseDown = false
		elseif t == Enum.UserInputType.Touch then
			if self.touch.id == io then
				self.touching = false
			end
			self.touch:ended(io)
			self.lastTouch[io] = nil
		elseif string.sub(t.Name, 1, 7) == "Gamepad" then
			if io.KeyCode == Enum.KeyCode.ButtonR2 or io.KeyCode == Enum.KeyCode.ButtonA then
				self.padDown = false
			end
		end
	end)
	UserInputService.InputChanged:Connect(function(io: InputObject)
		local t = io.UserInputType
		if t == Enum.UserInputType.MouseMovement then
			self.device = "mouse"
			local m = UserInputService:GetMouseLocation()
			self.cursor = InputMap.clamp(m, viewport())
		elseif t == Enum.UserInputType.Touch then
			local now = Vector2.new(io.Position.X, io.Position.Y)
			local last = self.lastTouch[io] or now
			self.lastTouch[io] = now
			local d = self.touch:moved(io, now - last)
			if self.direct then
				if self.touch.id == io then
					self.cursor = InputMap.clamp(InputMap.touchAt(io.Position, GuiService:GetGuiInset()), viewport())
				end
			elseif d.Magnitude > 0 then
				self.cursor = InputMap.touchMove(self.cursor, d, Config.TouchGain, viewport())
			end
		elseif io.KeyCode == Enum.KeyCode.Thumbstick1 then
			self.device = "pad"
			self.stick = Vector2.new(io.Position.X, io.Position.Y)
		end
	end)
	return self
end

function Input.Update(self: Input, dt: number)
	if self.device == "pad" then
		self.cursor = InputMap.padMove(self.cursor, self.stick, dt, Config.PadSpeed, viewport())
	end
	self.cursor = InputMap.clamp(self.cursor, viewport())
end

function Input.Grabbing(self: Input): boolean
	return self.mouseDown or self.padDown or self.touchGrab or self.direct and self.touching
end

return Input
