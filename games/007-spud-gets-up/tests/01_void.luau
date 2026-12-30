--!strict
-- 01_void: the fork sim with no terrain (advisor step 1): free fall, the drive's limits, internal forces only.
local RS = game:GetService("ReplicatedStorage")
local Fork = RS.Shared.Fork
local Sim = require(Fork.Sim)
local Course = require(Fork.Course)
local Tuning = require(Fork.Tuning)

local void = Course.load({ name = "void", chair = { 0, 0 }, aim = { 4, 0 }, polys = {} })

test("free fall: the chair and the fork fall together at g", function()
	local s = Sim.new(void)
	for _ = 1, 120 do
		Sim.setInput(s, 4, 0, false)
		Sim.step(s)
	end
	local t = 120 * Tuning.Step
	local want = -0.5 * Tuning.Gravity * t * t
	print(string.format("[void] after %.2f s: y %.4f (want %.4f), vy %.3f, fork length %.4f", t, s.cy, want, s.cvy, math.sqrt((s.tx - s.cx) ^ 2 + (s.ty - s.cy) ^ 2)))
	-- semi-implicit Euler runs g*t*Step/2 ahead of the exact parabola
	expect(math.abs(s.cy - want) < 0.07, "fall distance off: " .. s.cy)
	expect(math.abs(s.cvy + Tuning.Gravity * t) < 0.1, "fall speed off: " .. s.cvy)
end)

test("speed caps: a long fall tops out at ChairSpeedCap", function()
	local s = Sim.new(void)
	for _ = 1, 240 * 4 do
		Sim.setInput(s, 4, 0, false)
		Sim.step(s)
	end
	local sp = math.sqrt(s.cvx * s.cvx + s.cvy * s.cvy)
	expect(sp <= Tuning.ChairSpeedCap + 1e-6, "chair speed " .. sp)
	expect(sp > Tuning.ChairSpeedCap - 0.5, "never reached the cap: " .. sp)
end)

test("drive: momentum changes only by gravity (equal and opposite forces), length stays in the stops", function()
	local s = Sim.new(void)
	local mc, mt, g = Tuning.ChairMass, Tuning.TipMass, Tuning.Gravity
	local minL, maxL = math.huge, 0
	local worst = 0
	local maxRel = 0
	for i = 1, 240 * 3 do
		-- sweep the aim around in a fast circle-ish path using only arithmetic
		local k = (i // 4) % 64
		local ax = if k < 16 then -4 + k * 0.8 elseif k < 32 then 8.8 - (k - 16) * 0.2 elseif k < 48 then 5.6 - (k - 32) * 0.8 else -7.2 + (k - 48) * 0.2
		local ay = if k < 32 then 6 - k * 0.375 else -6 + (k - 32) * 0.375
		Sim.setInput(s, ax, ay, false)
		local p0x = mc * s.cvx + mt * s.tvx
		local p0y = mc * s.cvy + mt * s.tvy
		Sim.step(s)
		local p1x = mc * s.cvx + mt * s.tvx
		local p1y = mc * s.cvy + mt * s.tvy
		local ex = math.abs(p1x - p0x)
		local ey = math.abs(p1y - p0y + (mc + mt) * g * Tuning.Step)
		local cap = math.sqrt(s.cvx * s.cvx + s.cvy * s.cvy) >= Tuning.ChairSpeedCap - 1e-6
		if not cap then
			worst = math.max(worst, ex, ey)
		end
		local L = math.sqrt((s.tx - s.cx) ^ 2 + (s.ty - s.cy) ^ 2)
		minL, maxL = math.min(minL, L), math.max(maxL, L)
		maxRel = math.max(maxRel, math.sqrt((s.tvx - s.cvx) ^ 2 + (s.tvy - s.cvy) ^ 2))
	end
	print(string.format("[void] momentum error %.2e, fork length %.3f..%.3f, max tip speed rel. chair %.1f", worst, minL, maxL, maxRel))
	expect(worst < 1e-6, "momentum not conserved: " .. worst)
	expect(minL >= Tuning.HardMin - 1e-6 and maxL <= Tuning.HardMax + 1e-6, "fork length left the stops")
	expect(maxRel <= Tuning.TipSpeedCap + 1e-6, "tip speed cap broken")
end)

test("drive: the fork reaches its aim and settles (no ringing)", function()
	-- the chair pinned, so the fork can come to rest (its own weight sags it by g / DriveOmega^2)
	local s = Sim.new(void, { mode = "pinned" })
	for _ = 1, 240 do
		Sim.setInput(s, -6, 5, false)
		Sim.step(s)
	end
	local ox, oy = s.tx - s.cx, s.ty - s.cy
	local rel = math.sqrt((s.tvx - s.cvx) ^ 2 + (s.tvy - s.cvy) ^ 2)
	print(string.format("[void] fork offset after 1 s: %.3f, %.3f (aim -6, 5), rel speed %.4f", ox, oy, rel))
	expect(math.abs(ox + 6) < 0.1 and math.abs(oy - 5) < 0.1, "fork didn't reach the aim")
	expect(rel < 0.01, "fork still moving")
end)

test("drive target speed limits: angular <= DriveAngSpeed, linear <= DriveLinSpeed", function()
	local s = Sim.new(void)
	local maxW, maxV = 0, 0
	local px, py = s.dx, s.dy
	for i = 1, 480 do
		local flip = (i // 40) % 2 == 0
		Sim.setInput(s, if flip then 9 else -2.5, if flip then 0 else 0.1, false)
		Sim.step(s)
		local l0 = math.sqrt(px * px + py * py)
		local l1 = math.sqrt(s.dx * s.dx + s.dy * s.dy)
		local cr = (px * s.dy - py * s.dx) / (l0 * l1)
		maxW = math.max(maxW, math.abs(cr) / Tuning.Step)
		maxV = math.max(maxV, math.abs(l1 - l0) / Tuning.Step)
		px, py = s.dx, s.dy
	end
	print(string.format("[void] drive target max turn %.2f rad/s, max extend %.2f studs/s", maxW, maxV))
	expect(maxW <= Tuning.DriveAngSpeed + 0.01, "turned too fast")
	expect(maxV <= Tuning.DriveLinSpeed + 0.01, "extended too fast")
end)
