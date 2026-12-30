--!strict
--[[
	Input: mouse, touch and gamepad -> one intent, the fork tip target (table space) + HOLD (ui-engineer).
	Bound only while seated. The maths is in InputMap / DuelMath (pure, tests/21).
	  Mouse    the tip follows the cursor projected onto the table; left button (or Space) stabs
	  Touch    drag anywhere moves the tip relatively; a finger on the STAB button stabs; a second free finger
	           never moves the aim (InputMap's touch rules)
	  Gamepad  left stick moves the tip (screen directions); RT stabs

	Input.new(): Input
	Input.bind(inp, stabButton: GuiObject?)   Input.unbind(inp)   (unbind also lets go of everything)
	Input.step(inp, dt, ctx)   ctx = { camLocal: CFrame (table space), fov, w, h, T, side }; updates inp.x, inp.z
	Input.reset(inp, x, z)     put the aim somewhere (sitting down: the pivot's front)
	Test seams (the same paths the devices use):
	Input.mouse(inp, px, py)  Input.button(inp, down)  Input.touch(inp, kind, id, x, y, onStab?)  Input.stickTo(inp, x, y)
	Input.trigger(inp, value)
	inp fields: x, z, hold, device ("Keyboard" | "Touch" | "Gamepad"), touchState, moved (aim moved since reset)
]]

local UserInputService = game:GetService("UserInputService")

local InputMap = require(script.Parent.InputMap)
local DuelMath = require(script.Parent.DuelMath)

local Input = {}

export type Input = { [string]: any }

function Input.new(): Input
	return {
		x = 0,
		z = -6,
		hold = false,
		device = if UserInputService.TouchEnabled and not UserInputService.MouseEnabled then "Touch" else "Keyboard",
		touchState = InputMap.touchNew(),
		mousePx = nil,
		mouseDown = false,
		keyDown = false,
		trig = 0,
		stick = Vector2.zero,
		dragPx = Vector2.zero,
		conns = {},
		moved = 0,
		stabButton = nil,
	}
end

function Input.reset(inp: Input, x: number, z: number)
	inp.x, inp.z = x, z
	inp.mousePx = nil
	inp.dragPx = Vector2.zero
	inp.moved = 0
end

local function setDevice(inp: Input, d: string?)
	if d then
		inp.device = d
	end
end

function Input.mouse(inp: Input, px: number, py: number)
	setDevice(inp, "Keyboard")
	inp.mousePx = Vector2.new(px, py)
end

function Input.button(inp: Input, down: boolean)
	inp.mouseDown = down
end

function Input.trigger(inp: Input, v: number)
	setDevice(inp, "Gamepad")
	inp.trig = v
end

function Input.stickTo(inp: Input, x: number, y: number)
	if math.abs(x) + math.abs(y) > 0.2 then
		setDevice(inp, "Gamepad")
	end
	inp.stick = Vector2.new(x, y)
end

-- kind: "began" | "moved" | "ended"
function Input.touch(inp: Input, kind: string, id: any, x: number, y: number, onStab: boolean?, viewH: number?)
	setDevice(inp, "Touch")
	local st = inp.touchState
	if kind == "began" then
		InputMap.touchBegan(st, id, x, y, onStab == true)
	elseif kind == "moved" then
		local dx, dy = InputMap.touchMoved(st, id, x, y, viewH or 800)
		inp.dragPx += Vector2.new(dx, dy) * InputMap.Defaults.touch
	else
		InputMap.touchEnded(st, id)
	end
	inp.mousePx = nil
end

local function onStabButton(inp: Input, x: number, y: number): boolean
	local b = inp.stabButton
	if not b or not b.Visible then
		return false
	end
	local p, s = b.AbsolutePosition, b.AbsoluteSize
	-- InputObject.Position for touches is in GUI space (below the top bar), like AbsolutePosition
	local gx, gy = x, y
	local pad = 12
	return gx >= p.X - pad and gx <= p.X + s.X + pad and gy >= p.Y - pad and gy <= p.Y + s.Y + pad
end

function Input.bind(inp: Input, stabButton: GuiObject?)
	Input.unbind(inp)
	inp.stabButton = stabButton
	local c = inp.conns
	table.insert(
		c,
		UserInputService.InputChanged:Connect(function(io: InputObject, _gp: boolean)
			if io.UserInputType == Enum.UserInputType.MouseMovement then
				local m = UserInputService:GetMouseLocation()
				Input.mouse(inp, m.X, m.Y)
			elseif io.KeyCode == Enum.KeyCode.Thumbstick1 then
				Input.stickTo(inp, io.Position.X, io.Position.Y)
			elseif io.KeyCode == Enum.KeyCode.ButtonR2 then
				Input.trigger(inp, io.Position.Z)
			end
		end)
	)
	table.insert(
		c,
		UserInputService.InputBegan:Connect(function(io: InputObject, gp: boolean)
			if io.UserInputType == Enum.UserInputType.MouseButton1 and not gp then
				setDevice(inp, "Keyboard")
				Input.button(inp, true)
			elseif io.KeyCode == Enum.KeyCode.Space and not gp then
				inp.keyDown = true
			elseif io.KeyCode == Enum.KeyCode.ButtonR2 then
				Input.trigger(inp, 1)
			end
		end)
	)
	table.insert(
		c,
		UserInputService.InputEnded:Connect(function(io: InputObject, _gp: boolean)
			if io.UserInputType == Enum.UserInputType.MouseButton1 then
				Input.button(inp, false)
			elseif io.KeyCode == Enum.KeyCode.Space then
				inp.keyDown = false
			elseif io.KeyCode == Enum.KeyCode.ButtonR2 then
				Input.trigger(inp, 0)
			elseif io.KeyCode == Enum.KeyCode.Thumbstick1 then
				Input.stickTo(inp, 0, 0)
			end
		end)
	)
	local function vh(): number
		local cam = workspace.CurrentCamera
		return if cam then cam.ViewportSize.Y else 800
	end
	table.insert(
		c,
		UserInputService.TouchStarted:Connect(function(io: InputObject, gp: boolean)
			local p = io.Position
			local stab = onStabButton(inp, p.X, p.Y)
			if gp and not stab then
				return -- a touch on some other button (Leave, Rematch) never aims
			end
			Input.touch(inp, "began", io, p.X, p.Y, stab, vh())
		end)
	)
	table.insert(
		c,
		UserInputService.TouchMoved:Connect(function(io: InputObject, _gp: boolean)
			Input.touch(inp, "moved", io, io.Position.X, io.Position.Y, nil, vh())
		end)
	)
	table.insert(
		c,
		UserInputService.TouchEnded:Connect(function(io: InputObject, _gp: boolean)
			Input.touch(inp, "ended", io, 0, 0, nil, vh())
		end)
	)
end

function Input.unbind(inp: Input)
	for _, k in inp.conns do
		k:Disconnect()
	end
	inp.conns = {}
	inp.touchState = InputMap.touchNew()
	inp.mouseDown, inp.keyDown, inp.trig = false, false, 0
	inp.stick = Vector2.zero
	inp.dragPx = Vector2.zero
	inp.hold = false
end

function Input.step(inp: Input, dt: number, ctx: { [string]: any })
	local T, side = ctx.T, ctx.side
	local nx, nz = inp.x, inp.z
	if inp.device == "Keyboard" and inp.mousePx then
		local o, d = DuelMath.ray(ctx.camLocal, ctx.fov, ctx.w, ctx.h, inp.mousePx.X, inp.mousePx.Y)
		local x, z = DuelMath.onTable(o, d)
		if x and z then
			nx, nz = x, z
		end
	end
	local drag = inp.dragPx
	if drag.Magnitude > 0 then
		local dx, dz = DuelMath.dragDelta(ctx.camLocal, drag.X, drag.Y, ctx.h, 1)
		nx, nz = nx + dx, nz + dz
		inp.dragPx = Vector2.zero
	end
	if inp.stick.Magnitude > 0 then
		local sx, sy = InputMap.stick(inp.stick.X, inp.stick.Y, dt)
		if sx ~= 0 or sy ~= 0 then
			local dx, dz = DuelMath.dragDelta(ctx.camLocal, sx * ctx.h, sy * ctx.h, ctx.h, InputMap.Defaults.stick)
			nx, nz = nx + dx, nz + dz
		end
	end
	nx, nz = DuelMath.clampAim(T, side, nx, nz)
	inp.moved += math.abs(nx - inp.x) + math.abs(nz - inp.z)
	inp.x, inp.z = nx, nz
	inp.hold = inp.mouseDown or inp.keyDown or inp.trig >= InputMap.TriggerOn or InputMap.touchHold(inp.touchState)
end

return Input
