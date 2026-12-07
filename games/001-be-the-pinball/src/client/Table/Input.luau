--!strict
--[[
	Table/Input: keyboard, mouse and gamepad input -> the sim (design/contract.md 4.2, frame order step 1).
	Owner: gameplay-engineer (WP-Table).

	FLIP is event-driven: InputBegan/InputEnded call Sim.setFlip at once, so the flipper target is set before this
	frame's Sim.advance (the same-frame flip). Every held source (a key, the mouse button, a gamepad trigger, each touch
	InputObject) is tracked separately; the sim sees "down" while any source is held.
	Keyboard: Space / LMB = FLIP, WASD / arrows = nudge. Gamepad: A / R2 / L2 = FLIP, left stick = nudge.
	Touch is TouchControls' job; it calls Input.press / Input.release with its InputObjects and writes the stick to
	Ctx.touchStickX/Y.

	Input.init()                 -- connects UserInputService (call after Ctx.setup)
	Input.press(source: any)     -- a FLIP source went down (ignored while input is disabled)
	Input.release(source: any)   -- that source went up
	Input.isHeld(): boolean
	Input.update(dt)             -- the nudge vector -> Sim.setNudge; marks activity for AFK (Play "Input", <= 1/s)
	Input.releaseAll()           -- drops every held source and the nudge (also on focus loss and the Roblox menu)
	Input.onReleaseAll(fn)       -- TouchControls clears its touches and stick here
	Input.onPress(fn): () -> ()  -- called on every FLIP press (Nest uses it for early egg cracks)
]]

local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Sim = require(Shared:WaitForChild("Sim"))

local Ctx = require(script.Parent.Ctx)

local Input = {}

local held: { [any]: boolean } = {}
local keysDown: { [Enum.KeyCode]: boolean } = {}
local padStick = Vector2.zero
local lastActivitySent = -math.huge
local pressFns: { () -> () } = {}
local releaseAllFns: { () -> () } = {}
local inited = false

local FLIP_KEYS: { [Enum.KeyCode]: boolean } = {
	[Enum.KeyCode.Space] = true,
	[Enum.KeyCode.ButtonA] = true,
	[Enum.KeyCode.ButtonR2] = true,
	[Enum.KeyCode.ButtonL2] = true,
}

local NUDGE_KEYS: { [Enum.KeyCode]: Vector2 } = {
	[Enum.KeyCode.W] = Vector2.new(0, 1),
	[Enum.KeyCode.Up] = Vector2.new(0, 1),
	[Enum.KeyCode.S] = Vector2.new(0, -1),
	[Enum.KeyCode.Down] = Vector2.new(0, -1),
	[Enum.KeyCode.A] = Vector2.new(-1, 0),
	[Enum.KeyCode.Left] = Vector2.new(-1, 0),
	[Enum.KeyCode.D] = Vector2.new(1, 0),
	[Enum.KeyCode.Right] = Vector2.new(1, 0),
}

local function anyHeld(): boolean
	return next(held) ~= nil
end

local function apply()
	Sim.setFlip(Ctx.sim, anyHeld())
end

function Input.press(source: any)
	if source == nil or not Ctx.inputEnabled then
		return
	end
	Ctx.lastInputAt = os.clock()
	if held[source] then
		return
	end
	local wasHeld = anyHeld()
	held[source] = true
	if not wasHeld then
		apply()
		for _, fn in table.clone(pressFns) do
			local ok, err = pcall(fn)
			if not ok then
				Ctx.warnOnce("input:onPress", "onPress handler failed: " .. tostring(err))
			end
		end
	end
end

function Input.release(source: any)
	if source == nil or not held[source] then
		return
	end
	held[source] = nil
	if not anyHeld() then
		apply()
	end
end

function Input.isHeld(): boolean
	return anyHeld()
end

function Input.onPress(fn: () -> ()): () -> ()
	table.insert(pressFns, fn)
	return function()
		local i = table.find(pressFns, fn)
		if i then
			table.remove(pressFns, i)
		end
	end
end

function Input.onReleaseAll(fn: () -> ())
	table.insert(releaseAllFns, fn)
end

function Input.releaseAll()
	for _, fn in releaseAllFns do
		pcall(fn)
	end
	table.clear(held)
	table.clear(keysDown)
	padStick = Vector2.zero
	Ctx.touchStickX, Ctx.touchStickY = 0, 0
	Sim.setFlip(Ctx.sim, false)
	Sim.setNudge(Ctx.sim, 0, 0)
end

function Input.init()
	if inited then
		return
	end
	inited = true
	UserInputService.InputBegan:Connect(function(io: InputObject, processed: boolean)
		if processed then
			return
		end
		local t = io.UserInputType
		if t == Enum.UserInputType.MouseButton1 then
			Input.press("Mouse1")
		elseif t == Enum.UserInputType.Keyboard or string.sub(t.Name, 1, 7) == "Gamepad" then
			local k = io.KeyCode
			if FLIP_KEYS[k] then
				Input.press(k)
			elseif NUDGE_KEYS[k] and Ctx.inputEnabled then
				keysDown[k] = true
				Ctx.lastInputAt = os.clock()
			end
		end
	end)
	UserInputService.InputEnded:Connect(function(io: InputObject)
		local t = io.UserInputType
		if t == Enum.UserInputType.MouseButton1 then
			Input.release("Mouse1")
		elseif t == Enum.UserInputType.Keyboard or string.sub(t.Name, 1, 7) == "Gamepad" then
			local k = io.KeyCode
			if FLIP_KEYS[k] then
				Input.release(k)
			end
			keysDown[k] = nil
			if k == Enum.KeyCode.Thumbstick1 then
				padStick = Vector2.zero
			end
		end
	end)
	UserInputService.InputChanged:Connect(function(io: InputObject)
		if io.KeyCode == Enum.KeyCode.Thumbstick1 then
			local p = io.Position
			padStick = Vector2.new(p.X, p.Y)
		end
	end)
	-- a lost window focus or the Roblox menu never leaves the flippers stuck up (touches included)
	UserInputService.WindowFocusReleased:Connect(Input.releaseAll)
	GuiService.MenuOpened:Connect(Input.releaseAll)
end

-- drops touch sources whose InputObject already ended (a missed InputEnded must never hold a flipper up)
local function sweepEnded()
	local dropped = false
	for source in held do
		if typeof(source) == "Instance" and (source :: Instance):IsA("InputObject") then
			local st = (source :: InputObject).UserInputState
			if st == Enum.UserInputState.End or st == Enum.UserInputState.Cancel then
				held[source] = nil
				dropped = true
			end
		end
	end
	if dropped and not anyHeld() then
		apply()
	end
end

function Input.update(_dt: number)
	sweepEnded()
	local sx, sy = 0, 0
	if Ctx.inputEnabled then
		for k in keysDown do
			local v = NUDGE_KEYS[k]
			if v then
				sx += v.X
				sy += v.Y
			end
		end
		if padStick.Magnitude > 0.05 then
			sx += padStick.X
			sy += padStick.Y
		end
		sx += Ctx.touchStickX
		sy += Ctx.touchStickY
	end
	local m = math.sqrt(sx * sx + sy * sy)
	if m > 1 then
		sx, sy = sx / m, sy / m
	end
	Sim.setNudge(Ctx.sim, sx, sy)
	if Ctx.sim.nudging then
		local now = os.clock()
		Ctx.lastInputAt = now
		if Ctx.inGame and now - lastActivitySent >= 1 then
			lastActivitySent = now
			Ctx.play("Input")
		end
	end
end

return Input
