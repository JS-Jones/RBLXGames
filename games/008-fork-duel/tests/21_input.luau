--!strict
-- 21_input (ui-engineer): every device gives the same intent (a tip target + HOLD). InputMap is pure and Input has
-- test seams that run the same code the devices do, so this runs headless: two-finger touch, STAB, the stick + RT,
-- the mouse under the cursor, and "screen-down = towards you" on BOTH sides of the table.
local RS = game:GetService("ReplicatedStorage")
local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local InputMap = require(Client.InputMap) :: any
local Input = require(Client.Input) :: any
local DuelMath = require(Client.DuelMath) :: any
local Config = require(RS.Shared.Config) :: any

local T = DuelMath.table(Config.Table)

local function near(a: number, b: number, eps: number?): boolean
	return math.abs(a - b) <= (eps or 1e-6)
end

local function ctxFor(side: number, w: number, h: number): any
	local eye, look, fov = DuelMath.frame(T, side, w, h)
	return { camLocal = DuelMath.camCFrame(eye, look), fov = fov, w = w, h = h, T = T, side = side }
end

test("21 touch: a second finger never moves the aim, and the take-over never jumps", function()
	local st = InputMap.touchNew()
	InputMap.touchBegan(st, "A", 500, 300, false)
	local dx, dy = InputMap.touchMoved(st, "A", 520, 300, 800)
	expect(dx == 20 and dy == 0, "the first free finger aims")
	InputMap.touchBegan(st, "B", 100, 100, false)
	dx, dy = InputMap.touchMoved(st, "B", 300, 200, 800)
	expect(dx == 0 and dy == 0, "a second free finger does nothing")
	dx, dy = InputMap.touchMoved(st, "A", 530, 310, 800)
	expect(dx == 10 and dy == 10, "the aim finger keeps working from its own last position")
	InputMap.touchEnded(st, "A")
	expect(st.aim == "B", "the other finger takes over")
	dx, dy = InputMap.touchMoved(st, "B", 305, 202, 800)
	expect(dx == 5 and dy == 2, "and moves only by its own movement: no jump to where A was")
	dx, dy = InputMap.touchMoved(st, "B", 2000, 202, 800)
	expect(near(math.sqrt(dx * dx + dy * dy), InputMap.MaxTouchJump * 800), "one event never moves more than MaxTouchJump")
	local g = InputMap.touchNew()
	InputMap.touchMoved(g, "ghost", 1, 1, 800)
	InputMap.touchEnded(g, "ghost")
	expect(g.aim == nil, "unknown touches are harmless")
end)

test("21 touch: STAB thumb + aim thumb in either order; sliding off STAB keeps holding", function()
	local inp = Input.new()
	Input.touch(inp, "began", "S", 800, 380, true, 400)
	local ctx = ctxFor(1, 844, 390)
	Input.reset(inp, 0, -5)
	Input.step(inp, 1 / 60, ctx)
	expect(inp.hold, "a finger on STAB holds")
	expect(inp.device == "Touch", "touch switches the device (hints)")
	Input.touch(inp, "moved", "S", 600, 200, nil, 400)
	Input.step(inp, 1 / 60, ctx)
	expect(inp.hold and near(inp.x, 0) and near(inp.z, -5), "the STAB finger never aims, and sliding off keeps holding")
	Input.touch(inp, "began", "A", 300, 200, false, 400)
	Input.touch(inp, "moved", "A", 340, 200, nil, 400)
	Input.step(inp, 1 / 60, ctx)
	expect(inp.hold and math.abs(inp.x) > 0.1, "the aim finger aims while STAB is down")
	Input.touch(inp, "ended", "S", 0, 0, nil, 400)
	Input.step(inp, 1 / 60, ctx)
	expect(not inp.hold, "lifting STAB releases")
	-- aim first, then STAB
	local i2 = Input.new()
	Input.touch(i2, "began", 1, 300, 200, false, 400)
	Input.touch(i2, "began", 2, 800, 380, true, 400)
	Input.step(i2, 1 / 60, ctx)
	expect(i2.hold and i2.touchState.aim == 1, "aim then STAB: both work")
end)

for _, side in { 1, 2 } do
	test("21 side " .. side .. ": drag right = right on screen, drag down = towards your own seat", function()
		for _, sz in { { 390, 844 }, { 844, 390 }, { 1920, 1080 } } do
			local w, h = sz[1], sz[2]
			local ctx = ctxFor(side, w, h)
			local inp = Input.new()
			Input.reset(inp, 0, 0)
			local u0 = DuelMath.project(ctx.camLocal, ctx.fov, w, h, Vector3.new(inp.x, 0, inp.z))
			Input.touch(inp, "began", "A", 100, 100, false, h)
			Input.touch(inp, "moved", "A", 100 + h * 0.1, 100, nil, h)
			Input.step(inp, 1 / 60, ctx)
			local u1 = DuelMath.project(ctx.camLocal, ctx.fov, w, h, Vector3.new(inp.x, 0, inp.z))
			expect(u1 > u0 + 1, string.format("%dx%d: drag right moved the tip right on screen (%.1f -> %.1f)", w, h, u0, u1))
			local z0 = inp.z
			Input.touch(inp, "moved", "A", 100 + h * 0.1, 100 + h * 0.1, nil, h)
			Input.step(inp, 1 / 60, ctx)
			local towards = DuelMath.sgn(side) * (inp.z - z0)
			expect(towards > 0.5, string.format("%dx%d: drag down pulls towards your seat (dz %.2f)", w, h, inp.z - z0))
			-- the stick: down = towards you as well, right = right on screen
			local g = Input.new()
			Input.reset(g, 0, 0)
			Input.stickTo(g, 0, -1)
			for _ = 1, 20 do
				Input.step(g, 1 / 60, ctx)
			end
			expect(DuelMath.sgn(side) * g.z > 0.5 and g.device == "Gamepad", "stick down pulls towards you")
			Input.stickTo(g, 1, 0)
			local gu0 = DuelMath.project(ctx.camLocal, ctx.fov, w, h, Vector3.new(g.x, 0, g.z))
			for _ = 1, 10 do
				Input.step(g, 1 / 60, ctx)
			end
			local gu1 = DuelMath.project(ctx.camLocal, ctx.fov, w, h, Vector3.new(g.x, 0, g.z))
			expect(gu1 > gu0, "stick right moves right on screen")
		end
	end)

	test("21 side " .. side .. ": the mouse tip lands under the cursor", function()
		local w, h = 1920, 1080
		local ctx = ctxFor(side, w, h)
		for _, p in { Vector3.new(0, DuelMath.TipY, 0), Vector3.new(2.5, DuelMath.TipY, 1), Vector3.new(-3, DuelMath.TipY, DuelMath.sgn(side) * 5) } do
			local px, py = DuelMath.project(ctx.camLocal, ctx.fov, w, h, p)
			local inp = Input.new()
			Input.mouse(inp, px, py)
			Input.step(inp, 1 / 60, ctx)
			local cx, cz = DuelMath.clampAim(T, side, p.X, p.Z)
			expect(near(inp.x, cx, 0.01) and near(inp.z, cz, 0.01), string.format("cursor over (%.1f, %.1f) aimed (%.2f, %.2f)", p.X, p.Z, inp.x, inp.z))
		end
		local inp = Input.new()
		Input.mouse(inp, w / 2, 2)
		Input.step(inp, 1 / 60, ctx)
		local pz = DuelMath.sgn(side) * T.PivotZ
		expect(math.sqrt(inp.x ^ 2 + (inp.z - pz) ^ 2) <= T.Reach + 1e-6, "a cursor far away clamps to the reach ring")
		Input.button(inp, true)
		Input.step(inp, 1 / 60, ctx)
		expect(inp.hold, "the left button stabs")
		Input.button(inp, false)
		Input.trigger(inp, 0.8)
		Input.step(inp, 1 / 60, ctx)
		expect(inp.hold, "RT stabs")
		Input.trigger(inp, 0.1)
		Input.step(inp, 1 / 60, ctx)
		expect(not inp.hold, "a light RT doesn't")
		Input.unbind(inp)
		expect(not inp.hold and inp.trig == 0, "unbinding lets go of everything")
	end)
end

test("21 devices and the stick curve", function()
	expect(InputMap.device("Touch") == "Touch" and InputMap.device("Gamepad1") == "Gamepad", "touch, gamepad")
	expect(InputMap.device("MouseButton1") == "Keyboard" and InputMap.device("Focus") == nil, "mouse; other kinds ignored")
	local x, y = InputMap.stick(0.1, 0.05, 1 / 60)
	expect(x == 0 and y == 0, "inside the deadzone nothing moves")
	local prev = -1
	for i = 0, 20 do
		local v = InputMap.curve(i / 20)
		expect(v > prev, "the curve is monotonic")
		prev = v
	end
	expect(InputMap.curve(0.25) < 0.25, "gentler than linear near the centre")
end)
