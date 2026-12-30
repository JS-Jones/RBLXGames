--!strict
-- 03_shaft: the fork head (tine + neck) and the shaft capsule with the swept-wedge test (advisor step 3).
local RS = game:GetService("ReplicatedStorage")
local Fork = RS.Shared.Fork
local Sim = require(Fork.Sim)
local Course = require(Fork.Course)
local Collide = require(Fork.Collide)
local Tuning = require(Fork.Tuning)

local course = Course.load({ name = "posts", chair = { 0, 2.9 }, aim = { 3, 3 }, polys = {
	{ id = "floor", class = "grip", surface = "wood", points = { { -30, -2 }, { 30, -2 }, { 30, 0 }, { -30, 0 } } },
	{ id = "post", class = "grip", surface = "wood", points = { { 3.5, 0 }, { 5, 0 }, { 5, 5 }, { 3.5, 5 } } },
	{ id = "spike", class = "slip", surface = "metal", points = { { -6, 0 }, { -4, 0 }, { -5, 4 } } },
	{ id = "beam", class = "grip", surface = "wood", points = { { -3, 7 }, { 3, 7 }, { 3, 8.6 }, { -3, 8.6 } } },
} })

local seed = 12345
local function rnd(): number
	seed = (seed * 1103515245 + 12345) % 2147483648
	return seed / 2147483648
end

-- every terrain vertex, for the crossing check
local verts = {}
for _, p in course.polys do
	for k = 1, #p.verts // 2 do
		table.insert(verts, { p.verts[2 * k - 1], p.verts[2 * k] })
	end
end

local function side(ax: number, ay: number, bx: number, by: number, vx: number, vy: number): (number, number)
	local dx, dy = bx - ax, by - ay
	local len2 = dx * dx + dy * dy
	local u = ((vx - ax) * dx + (vy - ay) * dy) / len2
	return dx * (vy - ay) - dy * (vx - ax), u
end

test("wedge: no terrain corner ever passes through the shaft, the tine or the neck (fast random sweeps)", function()
	local crossings, deepest, steps = 0, 0, 0
	for run = 1, 60 do
		local s = Sim.new(course, { mode = if run % 2 == 0 then "pinned" else "free" })
		local ax, ay = 3, 3
		for _ = 1, 200 do
			if rnd() < 0.2 then
				ax, ay = (rnd() * 2 - 1) * 9, (rnd() * 2 - 1) * 9
			end
			local hold = rnd() < 0.3
			Sim.setInput(s, ax, ay, hold)
			for _ = 1, Tuning.InputEvery do
				local fx, fy = s.tx - s.cx, s.ty - s.cy
				local fl = math.sqrt(fx * fx + fy * fy)
				local s0 = (fl - Tuning.NeckBack) / fl
				local pax, pay, pbx, pby = s.cx, s.cy, s.cx + fx * s0, s.cy + fy * s0
				Sim.step(s)
				steps += 1
				fx, fy = s.tx - s.cx, s.ty - s.cy
				fl = math.sqrt(fx * fx + fy * fy)
				s0 = (fl - Tuning.NeckBack) / fl
				local bx, by = s.cx + fx * s0, s.cy + fy * s0
				for _, v in verts do
					local d0, u0 = side(pax, pay, pbx, pby, v[1], v[2])
					local d1, u1 = side(s.cx, s.cy, bx, by, v[1], v[2])
					if u0 > 0.02 and u0 < 0.98 and u1 > 0.02 and u1 < 0.98 and d0 * d1 < 0 and math.abs(d0) > 1e-6 and math.abs(d1) > 1e-6 then
						crossings += 1
					end
				end
				-- the tine and neck centres never sink into terrain
				for _, p in { { s.tx, s.ty }, { bx, by } } do
					local list = Collide.query(s.world, p[1], p[2], p[1], p[2])
					for _, i in list do
						local d = Collide.pointPoly(s.world, i, p[1], p[2])
						deepest = math.max(deepest, -d)
					end
				end
			end
		end
	end
	print(string.format("[shaft] %d steps of random sweeps: %d corner crossings, deepest head centre %.3f studs inside", steps, crossings, deepest))
	expect(crossings == 0, crossings .. " corners passed through the shaft")
	expect(deepest <= 0, "a fork head centre went inside terrain")
end)

test("the shaft hangs over a corner: the fork can't sink through the post's top corner", function()
	local s = Sim.new(course, { mode = "pinned" })
	-- reach over the post, then aim low beyond it: the shaft must rest on the corner (3.5, 5)
	for _ = 1, 40 do
		Sim.setInput(s, 5.5, 6.8, false)
		for _ = 1, 4 do
			Sim.step(s)
		end
	end
	for _ = 1, 60 do
		Sim.setInput(s, 8, -2.5, false)
		for _ = 1, 4 do
			Sim.step(s)
		end
	end
	-- the line from the pivot to the tip passes above the corner
	local d = side(s.cx, s.cy, s.tx, s.ty, 3.5, 5)
	print(string.format("[shaft] tip rests at (%.2f, %.2f), the corner is %s the shaft", s.tx, s.ty, if d < 0 then "under" else "ABOVE"))
	expect(d < 0, "the shaft passed under the corner")
	expect(s.tx > 5, "the tip came back over")
end)
