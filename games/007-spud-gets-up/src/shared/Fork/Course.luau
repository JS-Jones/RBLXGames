--!strict
--[[
	Fork/Course: loads, compiles and validates course data. Owner: gameplay-engineer.
	The data lives in JSON, one file per zone: src/shared/Course/zone<N>.json, plus test.json (the M0 course). Rojo
	turns each into a ModuleScript (ReplicatedStorage.Shared.Course.<name>), so the simulation, the tests and the
	Python mesh builder all read the same file.

	JSON SCHEMA (x right, y up, studs, the play plane z = 0)
	{
	  "name": "test",                       -- the module name
	  "title": "...",                       -- human label
	  "chair": [x, y],                      -- the chair's centre of mass at the start (rests 2.05 above a floor)
	  "aim": [ax, ay],                      -- the fork head's start offset from the chair
	  "cakes": [[x, y], ...],               -- cake centres (rest 0.5 above a top surface)
	  "polys": [                            -- CONVEX polygons; any winding (stored counter-clockwise)
	    { "id": "ledge",                    -- unique within the file
	      "class": "grip",                  -- grip | slip | rot | spring | root  (what HOLD does; Theme.Surfaces key)
	      "surface": "wood",                -- wood | soil | fabric | glass | metal | wet | rot | spring  (friction,
	                                        --   Tuning.Materials; the art pattern)
	      "points": [[x, y], ...] }         -- 3+ points, at least Course.MinThickness thick in every direction
	  ],
	  "obstacles": [                        -- test and bot sections (optional)
	    { "id": "ledge", "mode": "pinned"?, "chair": [x, y], "aim": [ax, ay],
	      "goal": [minX, minY, maxX, maxY] | "cake",     -- the chair's centre inside the box, or every cake eaten
	      "path": [[x, y], ...] }           -- waypoints the bot's search scores progress along
	  ]
	}

	Course.load(json): Data               -- Data = { name, polys = { Collide.Poly }, chair, aim, cakes, obstacles,
	                                         world (compiled on first Sim.new) }
	Course.get(name): Data                -- require(Shared.Course[name]) then load (cached)
	Course.validate(data): { errors: { string }, warnings: { string } }
	    errors: not convex, degenerate, thinner than MinThickness, unknown surface or class, duplicate id
	    warnings: cracks narrower than the tine (a tine could wedge), and the advisor's "ladder check": grip surface
	              points under ReachMax apart that climb more than LadderRise studs with no slip, overhang or dynamic
	              feature within reach
	Course.start(data, obstacleId): (Data, obstacle)  -- a copy of the course whose chair/aim start at that obstacle
	Course.inGoal(obstacle, sim): boolean
]]

local Tuning = require(script.Parent.Tuning)

local Course = {}

Course.MinThickness = 1.5
Course.LadderRise = 15

export type Data = { [string]: any }

local CLASSES = { grip = true, slip = true, rot = true, spring = true, root = true }

local cache: { [string]: Data } = {}

local function xy(p: any): { x: number, y: number }
	return { x = p[1], y = p[2] }
end

function Course.load(json: any): Data
	local polys = {}
	for _, p in json.polys do
		local pts = p.points
		local area = 0
		for k = 1, #pts do
			local a, b = pts[k], pts[k % #pts + 1]
			area += a[1] * b[2] - b[1] * a[2]
		end
		local verts = {}
		if area >= 0 then
			for k = 1, #pts do
				table.insert(verts, pts[k][1])
				table.insert(verts, pts[k][2])
			end
		else
			for k = #pts, 1, -1 do
				table.insert(verts, pts[k][1])
				table.insert(verts, pts[k][2])
			end
		end
		table.insert(polys, { verts = verts, mat = p.surface, class = p.class, id = p.id })
	end
	local cakes = {}
	for _, c in json.cakes or {} do
		table.insert(cakes, xy(c))
	end
	local obstacles = {}
	for _, o in json.obstacles or {} do
		local path = {}
		for _, w in o.path or {} do
			table.insert(path, xy(w))
		end
		table.insert(obstacles, {
			id = o.id,
			mode = o.mode or "free",
			chair = xy(o.chair),
			aim = xy(o.aim),
			goal = o.goal,
			path = path,
		})
	end
	return {
		name = json.name,
		title = json.title,
		polys = polys,
		chair = xy(json.chair),
		aim = xy(json.aim),
		cakes = cakes,
		obstacles = obstacles,
	}
end

function Course.get(name: string): Data
	local c = cache[name]
	if c then
		return c
	end
	local folder = (script.Parent.Parent :: any):FindFirstChild("Course")
	assert(folder, "Shared.Course folder missing")
	local mod = folder:FindFirstChild(name)
	assert(mod, "no course " .. name)
	c = Course.load(require(mod) :: any)
	cache[name] = c
	return c
end

function Course.start(data: Data, obstacleId: string): (Data, any)
	for _, o in data.obstacles do
		if o.id == obstacleId then
			local copy = table.clone(data)
			copy.chair = o.chair
			copy.aim = o.aim
			return copy, o
		end
	end
	error("no obstacle " .. obstacleId)
end

function Course.inGoal(o: any, sim: any): boolean
	local g = o.goal
	if g == "cake" then
		for i = 1, sim.nCakes do
			if sim.cakes[(i - 1) * 8 + 5] ~= 1 then
				return false
			end
		end
		return true
	end
	return sim.cx >= g[1] and sim.cy >= g[2] and sim.cx <= g[3] and sim.cy <= g[4]
end

-- distance from point to convex polygon (0 inside)
local function pointPolyDist(v: { number }, x: number, y: number): number
	local m = #v // 2
	local inside = true
	local best = math.huge
	for k = 1, m do
		local k2 = k % m + 1
		local ax, ay, bx, by = v[2 * k - 1], v[2 * k], v[2 * k2 - 1], v[2 * k2]
		local ex, ey = bx - ax, by - ay
		if ex * (y - ay) - ey * (x - ax) < 0 then
			inside = false
		end
		local t = math.clamp(((x - ax) * ex + (y - ay) * ey) / (ex * ex + ey * ey), 0, 1)
		local dx, dy = x - (ax + ex * t), y - (ay + ey * t)
		best = math.min(best, math.sqrt(dx * dx + dy * dy))
	end
	return if inside then 0 else best
end

local function polyDist(a: { number }, b: { number }): number
	local best = math.huge
	for k = 1, #a // 2 do
		best = math.min(best, pointPolyDist(b, a[2 * k - 1], a[2 * k]))
	end
	for k = 1, #b // 2 do
		best = math.min(best, pointPolyDist(a, b[2 * k - 1], b[2 * k]))
	end
	return best
end

function Course.validate(data: Data): { errors: { string }, warnings: { string } }
	local errors, warnings = {}, {}
	local ids = {}
	for _, p in data.polys do
		local v = p.verts
		local m = #v // 2
		local id = tostring(p.id)
		if ids[id] then
			table.insert(errors, id .. ": duplicate id")
		end
		ids[id] = true
		if not Tuning.Materials[p.mat] then
			table.insert(errors, id .. ": unknown surface " .. tostring(p.mat))
		end
		if p.class and not CLASSES[p.class] then
			table.insert(errors, id .. ": unknown class " .. tostring(p.class))
		end
		if m < 3 then
			table.insert(errors, id .. ": fewer than 3 points")
			continue
		end
		-- convex and counter-clockwise: every turn is a left turn
		for k = 1, m do
			local k2, k3 = k % m + 1, (k + 1) % m + 1
			local ax, ay = v[2 * k2 - 1] - v[2 * k - 1], v[2 * k2] - v[2 * k]
			local bx, by = v[2 * k3 - 1] - v[2 * k2 - 1], v[2 * k3] - v[2 * k2]
			if ax * by - ay * bx <= 1e-9 then
				table.insert(errors, id .. ": not convex at point " .. k2)
				break
			end
		end
		-- thickness: the width along every edge normal
		local minW = math.huge
		for k = 1, m do
			local k2 = k % m + 1
			local ex, ey = v[2 * k2 - 1] - v[2 * k - 1], v[2 * k2] - v[2 * k]
			local len = math.sqrt(ex * ex + ey * ey)
			local nx, ny = ey / len, -ex / len
			local depth = 0
			for j = 1, m do
				depth = math.max(depth, -(nx * (v[2 * j - 1] - v[2 * k - 1]) + ny * (v[2 * j] - v[2 * k])))
			end
			minW = math.min(minW, depth)
		end
		if minW < Course.MinThickness then
			table.insert(errors, string.format("%s: %.2f studs thick (min %.1f)", id, minW, Course.MinThickness))
		end
	end
	-- cracks a tine could wedge into
	local polys = data.polys
	for i = 1, #polys do
		for j = i + 1, #polys do
			local d = polyDist(polys[i].verts, polys[j].verts)
			if d > 1e-3 and d < 2 * Tuning.TipRadius then
				table.insert(warnings, string.format("crack %.2f studs between %s and %s", d, polys[i].id, polys[j].id))
			end
		end
	end
	-- ladder check: grip surface points (every 1.5 studs on edges that don't face down)
	local pts = {}
	local blockers = {}
	for _, p in polys do
		local v = p.verts
		local m = #v // 2
		local class = p.class or (Tuning.Materials[p.mat] and Tuning.Materials[p.mat].kind) or "grip"
		for k = 1, m do
			local k2 = k % m + 1
			local ax, ay, bx, by = v[2 * k - 1], v[2 * k], v[2 * k2 - 1], v[2 * k2]
			local ex, ey = bx - ax, by - ay
			local len = math.sqrt(ex * ex + ey * ey)
			local ny = -ex / len
			local n = math.max(1, math.floor(len / 1.5))
			for s = 0, n do
				local x, y = ax + ex * s / n, ay + ey * s / n
				if class ~= "grip" or ny < -0.7 then
					table.insert(blockers, { x = x, y = y }) -- slip, rot, spring, root, or an overhang underside
				else
					table.insert(pts, { x = x, y = y, poly = p.id })
				end
			end
		end
	end
	local reach = Tuning.ReachMax
	table.sort(pts, function(a, b)
		return a.y < b.y or (a.y == b.y and a.x < b.x)
	end)
	-- recompute free after the sort
	local freeSorted = {}
	for i, p in pts do
		local ok = true
		for _, b in blockers do
			local dx, dy = p.x - b.x, p.y - b.y
			if dx * dx + dy * dy < reach * reach * 0.25 then
				ok = false
				break
			end
		end
		freeSorted[i] = ok
	end
	local low = {}
	for i, p in pts do
		low[i] = if freeSorted[i] then p.y else math.huge
		if freeSorted[i] then
			for j = 1, i - 1 do
				if freeSorted[j] and low[j] < low[i] then
					local q = pts[j]
					local dx, dy = p.x - q.x, p.y - q.y
					if dy > 0.5 and dx * dx + dy * dy < reach * reach then
						low[i] = low[j]
					end
				end
			end
		end
	end
	local flagged = {}
	for i, p in pts do
		if freeSorted[i] and p.y - low[i] > Course.LadderRise and not flagged[p.poly] then
			flagged[p.poly] = true
			table.insert(warnings, string.format("ladder: free grip climb of %.1f studs up to %s (%.1f, %.1f)", p.y - low[i], tostring(p.poly), p.x, p.y))
		end
	end
	return { errors = errors, warnings = warnings }
end

return Course
