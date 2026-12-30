--!strict
-- 11_input (ui-engineer): every device maps to the same quantised aim + HOLD. InputMap is pure, so this runs
-- headless: relative mouse and drag scaled by viewport height, the stick's deadzone and curve, and multi-touch.
local RS = game:GetService("ReplicatedStorage")
local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local InputMap = require(Client.InputMap) :: any
local Sim = require(RS.Shared.Fork.Sim) :: any
local Course = require(RS.Shared.Fork.Course) :: any
local Tuning = require(RS.Shared.Fork.Tuning) :: any

local function near(a: number, b: number, eps: number?): boolean
	return math.abs(a - b) <= (eps or 1e-6)
end

test("11 relative mouse: right is +x, screen-down is -y, scaled by viewport height", function()
	local ax, ay = InputMap.relative(0, 0, 100, 0, 1000, 1, false, 9)
	expect(near(ax, 0.1 * InputMap.StudsPerScreen) and ay == 0, "right moves +x by StudsPerScreen per screen height")
	ax, ay = InputMap.relative(0, 0, 0, 100, 1000, 1, false, 9)
	expect(ax == 0 and ay < 0, "moving the mouse down aims down")
	ax, ay = InputMap.relative(0, 0, 0, 100, 1000, 1, true, 9)
	expect(ay > 0, "invert flips up and down")
	local a1 = InputMap.relative(0, 0, 72, 0, 720, 1, false, 9)
	local a2 = InputMap.relative(0, 0, 216, 0, 2160, 1, false, 9)
	expect(near(a1, a2), "the same fraction of the screen gives the same aim on 720p and 4K")
	local s2 = InputMap.relative(0, 0, 72, 0, 720, 2, false, 9)
	expect(near(s2, 2 * a1), "sensitivity scales linearly")
	local cx, cy = InputMap.relative(8, 0, 5000, 0, 1000, 1, false, 9)
	expect(near(math.sqrt(cx * cx + cy * cy), 9 + InputMap.ReachMargin), "the aim never leaves the reach circle")
	local nx, ny = InputMap.relative(1, 2, 0 / 0, 5, 1000, 1, false, 9)
	expect(nx == 1 and ny == 2, "NaN input is ignored")
end)

test("11 stick: absolute, radial deadzone 0.15 keeps the aim, precision curve from ReachMin to ReachMax", function()
	local ax, ay = InputMap.stick(0.1, 0.05, 4, 1, 2.5, 9)
	expect(ax == 4 and ay == 1, "inside the deadzone the aim stays put")
	ax, ay = InputMap.stick(0.16, 0, 4, 1, 2.5, 9)
	expect(ax > 2.5 and ax < 2.7 and near(ay, 0), "just outside the deadzone: about ReachMin, pointing right")
	ax, ay = InputMap.stick(1, 0, 0, 0, 2.5, 9)
	expect(near(ax, 9) and near(ay, 0), "full right = ReachMax to the right")
	ax, ay = InputMap.stick(0, -1, 0, 0, 2.5, 9)
	expect(near(ax, 0) and near(ay, -9), "full down = ReachMax down")
	ax, ay = InputMap.stick(1, 1, 0, 0, 2.5, 9)
	expect(near(math.sqrt(ax * ax + ay * ay), 9), "a diagonal is clamped to the unit circle")
	expect(InputMap.curve(0) == 0 and near(InputMap.curve(1), 1), "the curve maps 0..1 to 0..1")
	local prev = -1
	for i = 0, 20 do
		local v = InputMap.curve(i / 20)
		expect(v > prev, "the curve is monotonic")
		prev = v
	end
	expect(InputMap.curve(0.25) < 0.25, "the curve is gentler than linear near the centre (precision)")
end)

test("11 touch: a second finger never moves the aim", function()
	local st = InputMap.touchNew()
	InputMap.touchBegan(st, "A", 500, 300, false)
	local dx, dy = InputMap.touchMoved(st, "A", 520, 300, 800)
	expect(dx == 20 and dy == 0, "the first free finger aims")
	InputMap.touchBegan(st, "B", 100, 100, false)
	dx, dy = InputMap.touchMoved(st, "B", 300, 200, 800)
	expect(dx == 0 and dy == 0, "a second free finger does nothing")
	dx, dy = InputMap.touchMoved(st, "A", 530, 310, 800)
	expect(dx == 10 and dy == 10, "the aim finger keeps working, from its OWN last position")
	expect(not InputMap.touchHold(st), "no HOLD without the HOLD finger")
end)

test("11 touch: HOLD thumb + aim thumb, in either order, and sliding off the button", function()
	local st = InputMap.touchNew()
	InputMap.touchBegan(st, "H", 80, 700, true)
	expect(InputMap.touchHold(st), "a finger on the HOLD button holds")
	local dx, dy = InputMap.touchMoved(st, "H", 300, 500, 800)
	expect(dx == 0 and dy == 0 and InputMap.touchHold(st), "the HOLD finger never aims, and sliding off keeps holding")
	InputMap.touchBegan(st, "A", 600, 400, false)
	dx = InputMap.touchMoved(st, "A", 640, 400, 800)
	expect(dx == 40, "the aim finger aims while HOLD is down")
	InputMap.touchEnded(st, "H")
	expect(not InputMap.touchHold(st), "lifting the HOLD finger releases")
	dx = InputMap.touchMoved(st, "A", 650, 400, 800)
	expect(dx == 10, "the aim finger is unaffected by the HOLD finger lifting")
	-- aim first, then HOLD
	local s2 = InputMap.touchNew()
	InputMap.touchBegan(s2, 1, 600, 400, false)
	InputMap.touchBegan(s2, 2, 80, 700, true)
	expect(InputMap.touchHold(s2) and s2.aim == 1, "aim then HOLD: both work")
	-- two fingers on the button: HOLD until both lift
	InputMap.touchBegan(s2, 3, 90, 710, true)
	InputMap.touchEnded(s2, 2)
	expect(InputMap.touchHold(s2), "still holding while another finger is on the button")
	InputMap.touchEnded(s2, 3)
	expect(not InputMap.touchHold(s2), "released when the last HOLD finger lifts")
end)

test("11 touch: the aim finger lifts, another takes over without a jump", function()
	local st = InputMap.touchNew()
	InputMap.touchBegan(st, "A", 500, 300, false)
	InputMap.touchBegan(st, "B", 50, 50, false) -- far away
	InputMap.touchBegan(st, "C", 700, 700, false)
	InputMap.touchMoved(st, "B", 60, 50, 800) -- moves while not aiming: only its own baseline changes
	InputMap.touchEnded(st, "A")
	expect(st.aim == "B", "the oldest remaining free finger takes over")
	local dx, dy = InputMap.touchMoved(st, "B", 65, 52, 800)
	expect(dx == 5 and dy == 2, "the take-over moves only by B's own movement, no jump to A's position")
	dx = InputMap.touchMoved(st, "C", 900, 700, 800)
	expect(dx == 0, "C still does nothing")
	InputMap.touchEnded(st, "B")
	InputMap.touchEnded(st, "C")
	expect(st.aim == nil, "no fingers, no aim finger")
	InputMap.touchBegan(st, "D", 10, 10, false)
	expect(st.aim == "D", "a new finger aims")
end)

test("11 touch: unknown, repeated and glitched touches are safe", function()
	local st = InputMap.touchNew()
	local dx, dy = InputMap.touchMoved(st, "ghost", 400, 400, 800)
	expect(dx == 0 and dy == 0, "a move without a began does nothing")
	InputMap.touchEnded(st, "ghost")
	InputMap.touchBegan(st, "A", 100, 100, false)
	InputMap.touchBegan(st, "A", 700, 700, false) -- a repeated began must not reset the baseline
	dx = InputMap.touchMoved(st, "A", 110, 100, 800)
	expect(dx == 10, "a repeated began is ignored")
	dx, dy = InputMap.touchMoved(st, "A", 2000, 100, 800)
	expect(near(math.sqrt(dx * dx + dy * dy), InputMap.MaxTouchJump * 800), "one event never moves more than MaxTouchJump of the screen")
end)

test("11 devices and quantisation match the sim", function()
	expect(InputMap.device("Touch") == "Touch", "touch")
	expect(InputMap.device("Gamepad1") == "Gamepad", "gamepad")
	expect(InputMap.device("MouseMovement") == "Keyboard" and InputMap.device("MouseButton1") == "Keyboard", "mouse")
	expect(InputMap.device("Keyboard") == "Keyboard", "keyboard")
	expect(InputMap.device("Focus") == nil, "other kinds don't switch the hints")
	local s = Sim.new(Course.get("test"))
	for _, a in { { 3.01, -2.49 }, { -8.99, 9.4 }, { 0.015, 0.016 }, { 9.5, -9.5 } } do
		Sim.setInput(s, a[1], a[2], true)
		local qx, qy = InputMap.quantise(a[1], a[2], Tuning.AimQuant, Tuning.ReachMax)
		expect(s.pAimX == qx and s.pAimY == qy, "quantise matches Sim.setInput for " .. a[1] .. ", " .. a[2])
	end
end)
