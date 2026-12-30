--!strict
-- 12_camera (ui-engineer): the fair camera on five screens (portrait and landscape phones, a small phone, a tablet,
-- a desktop), the mirror rule (sim +x is screen right: mouse right, drag right and stick right all move the fork
-- right ON SCREEN, checked by projecting through the camera CFrame) and the HUD slots on every kit device.
local RS = game:GetService("ReplicatedStorage")
local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local CamMath = require(Client.CamMath) :: any
local Plane = require(Client.Plane) :: any
local InputMap = require(Client.InputMap) :: any
local HudSlots = require(Client.HudSlots) :: any
local HudLayout = require(RS.Lib.Kit.UI.HudLayout) :: any
local Theme = require(RS.Shared.Theme) :: any
local Tuning = require(RS.Shared.Fork.Tuning) :: any
local Sim = require(RS.Shared.Fork.Sim) :: any
local Course = require(RS.Shared.Fork.Course) :: any

local SCREENS = {
	{ name = "portrait phone", w = 390, h = 844 },
	{ name = "landscape phone", w = 844, h = 390 },
	{ name = "small phone", w = 667, h = 375 },
	{ name = "tablet", w = 1024, h = 768 },
	{ name = "desktop", w = 1920, h = 1080 },
}

local cfg = CamMath.config(Theme, Tuning)

local function settle(st: any, mode: string, cx: number, cy: number, tx: number, ty: number, w: number, h: number, seconds: number)
	for _ = 1, math.floor(seconds * 60) do
		CamMath.step(cfg, st, 1 / 60, mode, cx, cy, tx, ty, w, h)
	end
end

for _, s in SCREENS do
	test("12 framing on a " .. s.name .. " (" .. s.w .. "x" .. s.h .. ")", function()
		for _, mode in { "rest", "hang", "fall" } do
			local cx, cy = 20, 60
			local st = CamMath.new(cfg, cx, cy)
			for _, side in { 1, -1, 1 } do
				local tx, ty = cx + side * Tuning.ReachMax, cy + 1
				-- the instant after the fork swings to the other side (transient), then settled
				for _, secs in { 0.05, 3 } do
					settle(st, mode, cx, cy, tx, ty, s.w, s.h, secs)
					local halfW, halfH = CamMath.view(st, s.w, s.h)
					local u, v = CamMath.screen(st, cx, cy, s.w, s.h)
					local tu = CamMath.screen(st, tx, ty, s.w, s.h)
					local above = st.y + halfH - cy
					local tag = string.format("%s %s side %d after %.2fs: ", s.name, mode, side, secs)
					expect(above >= cfg.minAbove - 1e-6, tag .. "only " .. above .. " studs above the chair")
					expect(u >= 0.1 and u <= 0.9 and v >= 0.1 and v <= 0.9, tag .. string.format("chair at %.2f, %.2f", u, v))
					expect(tu >= 0.0 and tu <= 1.0, tag .. string.format("fork tip at full reach off screen (u %.2f)", tu))
					expect(2 * halfW >= cfg.minWidth - 1e-6, tag .. "narrower than the fork's reach needs")
				end
			end
			local _, v = CamMath.screen(st, cx, cy, s.w, s.h)
			if mode == "rest" then
				local want = if math.min(s.w, s.h) <= 500 and s.w > s.h then Theme.Camera.ChairScreenYPhone else Theme.Camera.ChairScreenY
				expect(math.abs(v - want) < 0.02 or s.h > s.w, s.name .. string.format(" rest: chair at %.2f of the height, want %.2f", v, want))
			end
		end
	end)
end

test("12 falling: the chair stays on screen at the speed cap and the ground below shows", function()
	for _, s in SCREENS do
		local cx, cy = 0, 300
		local st = CamMath.new(cfg, cx, cy)
		settle(st, "rest", cx, cy, cx + 4, cy, s.w, s.h, 2)
		local minV, maxV = 1, 0
		for _ = 1, 150 do
			cy -= Tuning.ChairSpeedCap / 60
			CamMath.step(cfg, st, 1 / 60, "fall", cx, cy, cx + 4, cy, s.w, s.h)
			local _, v = CamMath.screen(st, cx, cy, s.w, s.h)
			minV, maxV = math.min(minV, v), math.max(maxV, v)
		end
		local _, halfH = CamMath.view(st, s.w, s.h)
		local _, v = CamMath.screen(st, cx, cy, s.w, s.h)
		expect(minV >= 0.1 and maxV <= 0.9, s.name .. string.format(" chair left the middle while falling (%.2f..%.2f)", minV, maxV))
		expect(v * 2 * halfH >= 20, s.name .. string.format(" only %.1f studs visible below a falling chair", v * 2 * halfH))
	end
end)

test("12 zoom never cuts and the camera never rotates", function()
	local st = CamMath.new(cfg, 0, 10)
	local h0 = st.h
	CamMath.step(cfg, st, 1 / 60, "fall", 0, 10, 4, 10, 1920, 1080)
	expect(st.h > h0 and st.h - h0 < 10, "the zoom eases (no cut)")
	for _, p in { { 0, 0, 50 }, { 100, -40, 170 }, { -3, 900, 90 } } do
		local cf = Plane.cameraCFrame(p[1], p[2], p[3])
		expect(cf.LookVector:FuzzyEq(Vector3.zAxis, 1e-6) and cf.UpVector:FuzzyEq(Vector3.yAxis, 1e-6), "the camera always looks +Z with +Y up")
	end
	local d = CamMath.dist(cfg, 50)
	expect(math.abs(2 * d * math.tan(math.rad(cfg.fov) / 2) - 50) < 1e-6, "dist shows exactly h studs vertically")
end)

local function screenX(cf: CFrame, x: number, y: number): number
	return cf:PointToObjectSpace(Plane.point(x, y, 0)).X -- camera space: +X is screen right
end

test("12 mirror rule: sim +x is screen right, +y is up, Spud and the course face the camera", function()
	local cf = Plane.cameraCFrame(0, 0, 90)
	expect(screenX(cf, 1, 0) > screenX(cf, 0, 0), "sim +x shows on the right")
	expect(cf:PointToObjectSpace(Plane.point(0, 1, 0)).Y > cf:PointToObjectSpace(Plane.point(0, 0, 0)).Y, "sim +y shows up")
	-- a +theta (counter-clockwise) chair rotation shows counter-clockwise on screen
	local th = 0.3
	local rot = CFrame.Angles(0, 0, Plane.chairAngle(math.cos(th), math.sin(th)))
	local p = cf:VectorToObjectSpace(rot:VectorToWorldSpace(Vector3.new(-1, 0, 0))) -- the chair's sim +x axis
	expect(p.X > 0.9 and p.Y > 0.25, "the chair's +x axis turns up (counter-clockwise) on screen")
	-- the fork's world angle points where the sim direction points on screen
	local a = Plane.dirAngle(1, 1)
	local dir = cf:VectorToObjectSpace(Vector3.new(math.cos(a), math.sin(a), 0))
	expect(dir.X > 0.6 and dir.Y > 0.6, "a fork aimed up-right draws up-right")
	-- Spud's front (-Z of the rig) and every surface's front face (z = -3) look at the camera
	expect(cf.LookVector:Dot(Vector3.new(0, 0, -1)) < -0.99, "Spud's front faces the camera")
	expect(cf.Position.Z < Theme.PlayPlane.SurfaceFront, "the camera is in front of the play surfaces' front face")
end)

test("12 mouse right, drag right and stick right move the fork right ON SCREEN", function()
	local course = Course.get("test")
	local function tipAfter(ax: number, ay: number): (number, number)
		local s = Sim.new(course, { mode = "pinned" })
		for _ = 1, 90 do
			Sim.setInput(s, ax, ay, false)
			for _ = 1, Tuning.InputEvery do
				Sim.step(s)
			end
		end
		return s.tx, s.ty
	end
	local cf = Plane.cameraCFrame(course.chair.x, course.chair.y + 8, 90)
	local ax0, ay0 = -2, 5 -- start aiming up-left, clear of the table
	local x0, y0 = tipAfter(ax0, ay0)
	local function check(name: string, ax: number, ay: number)
		local x1, y1 = tipAfter(ax, ay)
		expect(ax > ax0, name .. ": the aim moved +x")
		expect(screenX(cf, x1, y1) > screenX(cf, x0, y0) + 0.5, name .. string.format(": the fork moved %.2f on screen (want right)", screenX(cf, x1, y1) - screenX(cf, x0, y0)))
	end
	local mx, my = InputMap.relative(ax0, ay0, 120, 0, 1000, 1, false, Tuning.ReachMax)
	check("mouse right", mx, my)
	local tx, ty = InputMap.relative(ax0, ay0, 90, 0, 844, InputMap.Defaults.touch, false, Tuning.ReachMax)
	check("drag right", tx, ty)
	local sx, sy = InputMap.stick(0.7, 0.7, ax0, ay0, Tuning.ReachMin, Tuning.ReachMax)
	check("stick up-right", sx, sy)
	local rx, ry = InputMap.stick(1, 0, ax0, ay0, Tuning.ReachMin, Tuning.ReachMax)
	check("stick right", rx, ry)
end)

test("12 HUD slots never overlap on any kit device", function()
	local problems = HudLayout.check(HudSlots)
	expect(#problems == 0, table.concat(problems, "; "))
	for _, s in HudSlots do
		local w = (s.phone and s.phone.w) or s.w
		local h = (s.phone and s.phone.h) or s.h
		expect(math.min(w, h) >= Theme.UI.MinTouch or s.name == "Try" or s.name == "Controls" or s.name == "Status", s.name .. " is smaller than the 44 px touch rule on phones")
	end
end)
