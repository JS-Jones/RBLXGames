--!strict
-- 04_course: course data, the validator, tunnelling at top speed and resting stability (advisor step 4).
local RS = game:GetService("ReplicatedStorage")
local Fork = RS.Shared.Fork
local Sim = require(Fork.Sim)
local Course = require(Fork.Course)
local Collide = require(Fork.Collide)
local Tuning = require(Fork.Tuning)

test("the M0 course loads from JSON and validates with no errors", function()
	local c = Course.get("test")
	local v = Course.validate(c)
	print(string.format("[course] test: %d polygons, %d obstacles, %d errors, %d warnings", #c.polys, #c.obstacles, #v.errors, #v.warnings))
	for _, w in v.warnings do
		print("[course]   warning: " .. w)
	end
	for _, e in v.errors do
		print("[course]   ERROR: " .. e)
	end
	expect(#v.errors == 0, "the test course has errors")
	local ids = {}
	for _, o in c.obstacles do
		ids[o.id] = true
	end
	for _, want in { "cake", "flat", "ledge", "glass", "chimney", "overhang" } do
		expect(ids[want], "missing obstacle " .. want)
	end
end)

test("the validator catches bad polygons and cracks", function()
	local bad = Course.load({ name = "bad", chair = { 0, 0 }, aim = { 3, 0 }, polys = {
		{ id = "thin", class = "grip", surface = "wood", points = { { 0, 0 }, { 10, 0 }, { 10, 1 }, { 0, 1 } } },
		{ id = "concave", class = "grip", surface = "wood", points = { { 20, 0 }, { 30, 0 }, { 25, 2 }, { 30, 8 }, { 20, 8 } } },
		{ id = "odd", class = "sticky", surface = "jelly", points = { { 40, 0 }, { 45, 0 }, { 45, 5 }, { 40, 5 } } },
		{ id = "crackA", class = "grip", surface = "wood", points = { { 50, 0 }, { 55, 0 }, { 55, 5 }, { 50, 5 } } },
		{ id = "crackB", class = "grip", surface = "wood", points = { { 55.3, 0 }, { 60, 0 }, { 60, 5 }, { 55.3, 5 } } },
		{ id = "cw", class = "grip", surface = "wood", points = { { 70, 0 }, { 70, 5 }, { 75, 5 }, { 75, 0 } } },
	} })
	local v = Course.validate(bad)
	local text = table.concat(v.errors, " | ") .. " || " .. table.concat(v.warnings, " | ")
	print("[course] bad course: " .. text)
	expect(text:find("thin") ~= nil, "thin polygon not caught")
	expect(text:find("concave") ~= nil, "concave polygon not caught")
	expect(text:find("jelly") ~= nil and text:find("sticky") ~= nil, "unknown surface/class not caught")
	expect(text:find("crack") ~= nil, "crack not caught")
	expect(text:find("cw:") == nil, "a clockwise polygon should be accepted (stored counter-clockwise)")
end)

-- every chair circle and fork head centre outside every polygon
local function insideAny(s: any): boolean
	local w = s.world
	for _, ci in s.t.ChairCircles do
		local x = s.cx + ci.x * s.cc - ci.y * s.cs
		local y = s.cy + ci.x * s.cs + ci.y * s.cc
		if Collide.inside(w, x, y, 0) then
			return true
		end
	end
	return Collide.inside(w, s.tx, s.ty, 0) ~= nil
end

test("no tunnelling: the chair and the tine hit every test-course edge at top speed and never end up inside", function()
	local c = Course.get("test")
	local fails, shots = 0, 0
	for _, p in c.polys do
		local v = p.verts
		local m = #v // 2
		for k = 1, m do
			local k2 = k % m + 1
			local ax, ay, bx, by = v[2 * k - 1], v[2 * k], v[2 * k2 - 1], v[2 * k2]
			local ex, ey = bx - ax, by - ay
			local len = math.sqrt(ex * ex + ey * ey)
			local nx, ny = ey / len, -ex / len
			for _, u in { 0.1, 0.5, 0.9 } do
				for _, slant in { -0.6, 0, 0.6 } do
					local px, py = ax + ex * u + nx * 5, ay + ey * u + ny * 5
					local start = table.clone(c)
					start.chair, start.aim = { x = px, y = py }, { x = -nx * 3, y = -ny * 3 }
					local s = Sim.new(start)
					if insideAny(s) then
						continue -- the start pose overlaps other terrain
					end
					local dx, dy = -nx + slant * ex / len, -ny + slant * ey / len
					local dl = math.sqrt(dx * dx + dy * dy)
					s.cvx, s.cvy = dx / dl * Tuning.ChairSpeedCap, dy / dl * Tuning.ChairSpeedCap
					s.tvx, s.tvy = s.cvx + dx / dl * Tuning.TipSpeedCap * 0.9, s.cvy + dy / dl * Tuning.TipSpeedCap * 0.9
					shots += 1
					for _ = 1, 120 do
						Sim.setInput(s, -nx * 3, -ny * 3, false)
						Sim.step(s)
						if insideAny(s) then
							fails += 1
							break
						end
					end
				end
			end
		end
	end
	print(string.format("[course] tunnelling: %d top-speed shots, %d ended inside terrain", shots, fails))
	expect(shots > 100, "too few shots")
	expect(fails == 0, fails .. " tunnelling failures")
end)

test("resting stability: flat floor, the table, a 30 degree wood slope", function()
	local slope = Course.load({ name = "slope", chair = { 0, 0 }, aim = { 3, 0 }, polys = {
		{ id = "floor", class = "grip", surface = "wood", points = { { -40, -2 }, { 40, -2 }, { 40, 0 }, { -40, 0 } } },
		{ id = "table", class = "grip", surface = "wood", points = { { 10, 0 }, { 18, 0 }, { 18, 2.6 }, { 10, 2.6 } } },
		{ id = "slope", class = "grip", surface = "wood", points = { { 20, 0 }, { 40, 0 }, { 40, 11.547 } } },
	} })
	for _, case in { { "floor", 0, 3.2 }, { "table", 14, 5.8 }, { "slope", 32, 8.2 } } do
		local start = table.clone(slope)
		start.chair, start.aim = { x = case[2], y = case[3] }, { x = -3, y = 2 }
		local s = Sim.new(start)
		for _ = 1, 240 * 3 do
			Sim.setInput(s, -3, 2, false)
			Sim.step(s)
		end
		local sp = math.sqrt(s.cvx * s.cvx + s.cvy * s.cvy)
		local x0, y0 = s.cx, s.cy
		for _ = 1, 240 * 10 do
			Sim.setInput(s, -3, 2, false)
			Sim.step(s)
		end
		local drift = math.sqrt((s.cx - x0) ^ 2 + (s.cy - y0) ^ 2)
		print(string.format("[course] resting on the %s: speed after 3 s %.5f, drift over 10 s %.5f studs, tilt sin %.3f", case[1], sp, drift, s.cs))
		expect(sp < 0.01, case[1] .. ": still moving")
		expect(drift < 0.05, case[1] .. ": drifted")
	end
end)
