--!strict
--[[
	Control/Input: every player input for the bird (contract §4.2; copied from game 004).
	Desktop: WASD steer (camera-relative), hold Space = FLAP, Shift or a double-tap of a direction key = DASH,
	H = HOME, E = interact. Gamepad: left stick, hold A = FLAP, X (or RB) = DASH, Y = HOME. Touch: thumbstick + the
	FLAP / DASH buttons (Control/Buttons calls Input.flapBegin / Input.requestDash).

	Input.Start()
	Input.move(): Vector3            camera-relative world XZ, |move| <= 1
	Input.flapHeld(): boolean        Input.takeFlapPress(): boolean (true once per press)
	Input.takeDash(): boolean        true once per DASH request
	Input.flapBegin(obj?) / Input.flapEnd(obj?)   a touch FLAP press (held until THAT InputObject ends)
	Input.requestDash()
	Input.dashBegin(obj?) / Input.dashEnd(obj?) / Input.dashHeld(): boolean   DASH held (Shift / X / RB / the DASH
	                                 button; a double-tap only dashes): Pilot tucks into the Dive (decision 38)
	Input.home: BindableEvent        H / Y / the HOME button (G5 wires the remote)
	Input.interact: BindableEvent    E / click while perched (UI listens)
	Input.lastDevice(): "Keyboard" | "Gamepad" | "Touch"
]]
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local Config = require(game:GetService("ReplicatedStorage").Shared.Config)

local Input = {}

Input.home = Instance.new("BindableEvent")
Input.interact = Instance.new("BindableEvent")

local controls: any = nil
local flapKeys: { [any]: boolean } = {}
local flapPress = false
local dashKeys: { [any]: boolean } = {}
local dashReq = false
local lastTap: { [Enum.KeyCode]: number } = {}
local device = "Keyboard"
local backFwd: Vector3? = nil

local DIR_KEYS = {
	[Enum.KeyCode.W] = true,
	[Enum.KeyCode.A] = true,
	[Enum.KeyCode.S] = true,
	[Enum.KeyCode.D] = true,
	[Enum.KeyCode.Up] = true,
	[Enum.KeyCode.Down] = true,
	[Enum.KeyCode.Left] = true,
	[Enum.KeyCode.Right] = true,
}

function Input.lastDevice(): string
	return device
end

function Input.flapBegin(obj: any)
	flapKeys[obj or "button"] = true
	flapPress = true
end

function Input.flapEnd(obj: any)
	flapKeys[obj or "button"] = nil
end

function Input.flapHeld(): boolean
	return next(flapKeys) ~= nil
end

function Input.takeFlapPress(): boolean
	local p = flapPress
	flapPress = false
	return p
end

function Input.requestDash()
	dashReq = true
end

function Input.dashBegin(obj: any)
	dashKeys[obj or "button"] = true
end

function Input.dashEnd(obj: any)
	dashKeys[obj or "button"] = nil
end

function Input.dashHeld(): boolean
	return next(dashKeys) ~= nil
end

function Input.takeDash(): boolean
	local d = dashReq
	dashReq = false
	return d
end

function Input.move(): Vector3
	local raw = Vector3.zero
	if controls then
		local ok, v = pcall(function()
			return controls:GetMoveVector()
		end)
		if ok and typeof(v) == "Vector3" then
			raw = v
		end
	end
	if raw.Magnitude < 0.05 then
		backFwd = nil
		return Vector3.zero
	end
	local cam = workspace.CurrentCamera
	local look = cam.CFrame.LookVector
	local fwd = Vector3.new(look.X, 0, look.Z)
	fwd = if fwd.Magnitude > 1e-3 then fwd.Unit else Vector3.new(0, 0, -1)
	-- the chase cam follows the heading: while steering backwards keep the frame from when it started
	if raw.Z > 0.3 then
		backFwd = backFwd or fwd
		fwd = backFwd :: Vector3
	else
		backFwd = nil
	end
	local right = Vector3.new(-fwd.Z, 0, fwd.X)
	local v = right * raw.X + fwd * -raw.Z
	if v.Magnitude > 1 then
		v = v.Unit
	end
	return v
end

local function isFlapKey(io: InputObject): boolean
	return io.KeyCode == Enum.KeyCode.Space or io.KeyCode == Enum.KeyCode.ButtonA
end

function Input.Start()
	local player = Players.LocalPlayer
	task.spawn(function()
		local ok, res = pcall(function()
			local pm = player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule", 10)
			return pm and (require(pm :: ModuleScript) :: any):GetControls()
		end)
		if ok then
			controls = res
		end
	end)
	UserInputService.LastInputTypeChanged:Connect(function(t)
		if t == Enum.UserInputType.Touch then
			device = "Touch"
		elseif t.Name:find("Gamepad") then
			device = "Gamepad"
		elseif t == Enum.UserInputType.Keyboard or t.Name:find("Mouse") then
			device = "Keyboard"
		end
	end)
	UserInputService.InputBegan:Connect(function(io, processed)
		if isFlapKey(io) then
			if not UserInputService:GetFocusedTextBox() then
				Input.flapBegin(io.KeyCode)
			end
			return
		end
		if processed then
			return
		end
		local kc = io.KeyCode
		if kc == Enum.KeyCode.LeftShift or kc == Enum.KeyCode.RightShift or kc == Enum.KeyCode.ButtonX or kc == Enum.KeyCode.ButtonR1 then
			Input.requestDash()
			Input.dashBegin(kc)
		elseif kc == Enum.KeyCode.H or kc == Enum.KeyCode.ButtonY then
			Input.home:Fire()
		elseif kc == Enum.KeyCode.E then
			Input.interact:Fire()
		elseif DIR_KEYS[kc] then
			local now = os.clock()
			if lastTap[kc] and now - lastTap[kc] <= Config.Dash.DoubleTap then
				Input.requestDash()
				lastTap[kc] = nil
			else
				lastTap[kc] = now
			end
		end
	end)
	UserInputService.InputEnded:Connect(function(io)
		flapKeys[io] = nil
		flapKeys[io.KeyCode] = nil
		dashKeys[io] = nil
		dashKeys[io.KeyCode] = nil
	end)
	UserInputService.WindowFocusReleased:Connect(function()
		table.clear(flapKeys)
		table.clear(dashKeys)
	end)
end

return Input
