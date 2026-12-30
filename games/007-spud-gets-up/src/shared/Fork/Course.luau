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
	      -- M1: "start": restId and "goal": restId instead (chair = the rest's middle, aim [3, 1.5], goal = the
	      -- rest's box, path = start -> goal unless given)
	  ],
	  M1 ADDITIONS (design/contract.md 6; all optional)
	  polys[].route: bool                   -- a route hold;  polys[].tag: string  -- the obstacle id it belongs to
	  "rests": [ { "id", "x0", "x1", "y" (top surface), "catcher"?: bool, "obstacle"?: id,
	               "next"?: { restId } } ],                 -- flat stand surfaces; next = where the route goes from here
	  "shortcuts": [ { "from": restId, "to": restId, "how": "pogo" | "fling" | ... } ]   -- the gdd R4 list
	  "falls": [ { "obstacle", "from": [x, y, ax, ay], "lands": restId, "max": studs } ]
	  "notes": [ { "id", "x", "y", "kind": "pinned" | "rebirth" | "prologue", "gen"? } ]
	  "crumbs": [ { "id", "x", "y" } ]
	  "cakes": [x, y] or { "x", "y", "kind", "gens": "first" | "later" | "all" }
	}
	src/shared/Course/house.json: { "zones": [ { "n", "file", "y0", "y1", "title" } ], "startLine": { x0, x1, y },
	  "summit": { x0, x1, y }, "shaft": [x0, x1] }. THE ONLY SOURCE OF THE ZONE LINES.

	Course.load(json): Data               -- Data = { name, polys = { Collide.Poly }, chair, aim, cakes, obstacles,
	                                         world (compiled on first Sim.new) }
	Course.get(name): Data                -- require(Shared.Course[name]) then load (cached)
	Course.validate(data): { errors: { string }, warnings: { string } }
	    errors: not convex, degenerate, thinner than MinThickness, unknown surface or class, duplicate id, a rest on a
	            moving polygon (root, spring) or inside a root's sweep
	    warnings: cracks narrower than the tine (a tine could wedge), and the advisor's "ladder check": grip surface
	              points under ReachMax apart that climb more than LadderRise studs with no slip, overhang or dynamic
	              feature within reach
	Course.start(data, obstacleId): (Data, obstacle)  -- a copy of the course whose chair/aim start at that obstacle
	Course.inGoal(obstacle, sim): boolean
	Course.merge(list: { Data | string }, name?): Data  -- one course from several files (the house): rest and poly ids
	                                      of named files become "<file>.<id>"; "zone1.B3" refers across files
	Course.forGen(data, gen): Data        -- a copy with only that generation's cakes (gens first | later | all)
	Course.house(): any                   -- the decoded house.json (cached)
	Course.zoneLines(): { number }        -- y0 of every zone, then the last y1 (from house.json only)
	Course.zoneAt(y): number              -- the zone index n for a height (0 = prologue)
	Course.rest(data, id): Rest?          Course.restBox(rest): { x0, y0, x1, y1 } (where a resting chair's centre is)
	Course.restAt(data, x, y): Rest?      -- the rest whose box holds a chair centre at (x, y)
	Course.catcherBelow(data, x, y): Rest?   -- the highest catcher under a chair centre at (x, y), never above it
	Course.restBelow(data, x, y): Rest?      -- the highest rest of any kind under it
	Course.hash(data): number             -- FNV-1a 32 of the polygons, coordinates as round(v * 1000) integers
	                                         ("id|class|surface|" then "%d," per coordinate; assets/course/build.py matches)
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
		table.insert(polys, { verts = verts, mat = p.surface, class = p.class, id = p.id, route = p.route == true, tag = p.tag })
	end
	local cakes = {}
	for _, c in json.cakes or {} do
		if c[1] then
			table.insert(cakes, xy(c))
		else
			table.insert(cakes, { x = c.x, y = c.y, kind = c.kind, gens = c.gens or "all" })
		end
	end
	local rests, restById = {}, {}
	for _, r in json.rests or {} do
		local rest = { id = r.id, x0 = r.x0, x1 = r.x1, y = r.y, catcher = r.catcher == true, obstacle = r.obstacle, next = r.next or {} }
		table.insert(rests, rest)
		restById[r.id] = rest
	end
	local obstacles = {}
	for _, o in json.obstacles or {} do
		local path = {}
		for _, w in o.path or {} do
			table.insert(path, xy(w))
		end
		local chair, goal = o.chair and xy(o.chair), o.goal
		local sr = type(o.start) == "string" and restById[o.start] or nil
		local gr = type(o.goal) == "string" and o.goal ~= "cake" and restById[o.goal] or nil
		if sr and not chair then
			chair = { x = (sr.x0 + sr.x1) / 2, y = sr.y + Tuning.RestHeight }
		end
		if gr then
			local b = Course.restBox(gr)
			goal = { b.x0, b.y0, b.x1, b.y1 }
			if #path == 0 and chair then
				path = { { x = chair.x, y = chair.y }, { x = (gr.x0 + gr.x1) / 2, y = gr.y + Tuning.RestHeight } }
			end
		end
		table.insert(obstacles, {
			id = o.id,
			mode = o.mode or "free",
			chair = chair,
			aim = if o.aim then xy(o.aim) else { x = 3, y = 1.5 },
			goal = goal,
			path = path,
			start = o.start,
			goalRest = gr and gr.id,
		})
	end
	return {
		name = json.name,
		title = json.title,
		polys = polys,
		chair = if json.chair then xy(json.chair) else { x = 0, y = Tuning.RestHeight },
		aim = if json.aim then xy(json.aim) else { x = 3, y = 1.5 },
		cakes = cakes,
		obstacles = obstacles,
		rests = rests,
		restById = restById,
		shortcuts = json.shortcuts or {},
		falls = json.falls or {},
		notes = json.notes or {},
		crumbs = json.crumbs or {},
	}
end

function Course.restBox(r: any): { x0: number, y0: number, x1: number, y1: number }
	-- a chair at rest has its centre RestHeight above the top (+-0.6 for tilt and contact slop)
	return { x0 = r.x0, y0 = r.y + Tuning.RestHeight - 0.6, x1 = r.x1, y1 = r.y + Tuning.RestHeight + 0.6 }
end

function Course.rest(data: Data, id: string): any
	return data.restById and data.restById[id]
end

function Course.restAt(data: Data, x: number, y: number): any
	for _, r in data.rests or {} do
		local b = Course.restBox(r)
		if x >= b.x0 and x <= b.x1 and y >= b.y0 and y <= b.y1 then
			return r
		end
	end
	return nil
end

local function below(data: Data, x: number, y: number, catcherOnly: boolean): any
	local best = nil
	for _, r in data.rests or {} do
		if (r.catcher or not catcherOnly) and x >= r.x0 - 0.5 and x <= r.x1 + 0.5 and r.y + Tuning.RestHeight <= y + 0.6 then
			if not best or r.y > best.y then
				best = r
			end
		end
	end
	return best
end

function Course.catcherBelow(data: Data, x: number, y: number): any
	return below(data, x, y, true)
end

function Course.restBelow(data: Data, x: number, y: number): any
	return below(data, x, y, false)
end

function Course.merge(list: { any }, name: string?): Data
	-- files given by name get their rest ids prefixed "<file>.<id>" (bare references inside a file mean its own rests;
	-- "zone1.B3" style references cross files); polygon ids get the same prefix so they stay unique
	local out = { name = name or "merged", polys = {}, cakes = {}, obstacles = {}, rests = {}, restById = {}, shortcuts = {}, falls = {}, notes = {}, crumbs = {} }
	for i, item in list do
		local file = if type(item) == "string" then item else nil
		local d = if file then Course.get(file) else item
		local function ref(id: any): any
			if file and type(id) == "string" and not string.find(id, ".", 1, true) then
				return file .. "." .. id
			end
			return id
		end
		if i == 1 then
			out.chair, out.aim, out.title = d.chair, d.aim, d.title
		end
		for _, p in d.polys do
			local q = table.clone(p)
			q.id = if file then file .. "." .. tostring(p.id) else p.id
			table.insert(out.polys, q)
		end
		for _, r in d.rests or {} do
			local q = table.clone(r)
			q.id = ref(r.id)
			q.next = {}
			for _, n in r.next or {} do
				table.insert(q.next, ref(n))
			end
			table.insert(out.rests, q)
		end
		for _, sc in d.shortcuts or {} do
			table.insert(out.shortcuts, { from = ref(sc.from), to = ref(sc.to), how = sc.how })
		end
		for _, f in d.falls or {} do
			local q = table.clone(f)
			q.lands = ref(f.lands)
			table.insert(out.falls, q)
		end
		for _, o in d.obstacles or {} do
			local q = table.clone(o)
			q.start = ref(o.start)
			q.goalRest = ref(o.goalRest)
			q.file = file
			table.insert(out.obstacles, q)
		end
		for _, key in { "cakes", "notes", "crumbs" } do
			for _, v in d[key] or {} do
				table.insert(out[key], v)
			end
		end
	end
	for _, r in out.rests do
		out.restById[r.id] = r
	end
	return out
end

function Course.forGen(data: Data, gen: number): Data
	-- the cakes of one generation: "first" only in generation 0, "later" only after, "all" always
	local copy = table.clone(data)
	copy.cakes = {}
	for _, c in data.cakes do
		local g = c.gens or "all"
		if g == "all" or (g == "first" and gen == 0) or (g == "later" and gen > 0) then
			table.insert(copy.cakes, c)
		end
	end
	return copy
end

local houseCache: any = nil
function Course.house(): any
	if not houseCache then
		local folder = (script.Parent.Parent :: any):FindFirstChild("Course")
		local mod = folder and folder:FindFirstChild("house")
		assert(mod, "Shared.Course.house missing")
		houseCache = require(mod) :: any
	end
	return houseCache
end

function Course.zoneLines(): { number }
	local lines = {}
	local zones = Course.house().zones
	for _, z in zones do
		if z.n >= 1 then
			table.insert(lines, z.y0)
		end
	end
	table.insert(lines, zones[#zones].y1)
	return lines
end

function Course.zoneAt(y: number): number
	local n = 0
	for _, z in Course.house().zones do
		if z.n >= 1 and y >= z.y0 then
			n = z.n
		end
	end
	return n
end

function Course.hash(data: Data): number
	local h = 2166136261
	for _, p in data.polys do
		local str = string.format("%s|%s|%s|", tostring(p.id), tostring(p.class), tostring(p.mat))
		for k = 1, #p.verts do
			str ..= string.format("%d,", math.floor(p.verts[k] * 1000 + 0.5))
		end
		for i = 1, #str do
			h = bit32.bxor(h, string.byte(str, i))
			-- h * 16777619 mod 2^32, split so it stays exact in doubles
			h = (bit32.band(h, 0xFFFF) * 16777619 + ((bit32.rshift(h, 16) * 16777619) % 65536) * 65536) % 4294967296
		end
	end
	return h
end

function Course.get(name: string): Data
	local c = cache[name]
	if c then
		return c
	end
	if name == "preview" then -- PREVIEW: the draft kitchen + zones 1-2 as one course (generation 0's cakes)
		c = Course.forGen(Course.merge({ "prologue", "zone1", "zone2" }, "preview"), 0)
		-- jump spots where the draft layout doesn't hold Spud yet (tests/30_preview finds them)
		local unstable = { c2 = true, c4 = true, ["1-6"] = true, ["2-2"] = true }
		local keep = {}
		for _, o in c.obstacles do
			if not unstable[o.id] then
				table.insert(keep, o)
			end
		end
		c.obstacles = keep
		cache[name] = c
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
	-- rests never sit on something that moves, or inside a root's sweep (advisor, M1 review)
	for _, r in data.rests or {} do
		local mx = (r.x0 + r.x1) / 2
		for _, p in polys do
			local v = p.verts
			local minX, maxX, minY, maxY = math.huge, -math.huge, math.huge, -math.huge
			for k = 1, #v // 2 do
				minX, maxX = math.min(minX, v[2 * k - 1]), math.max(maxX, v[2 * k - 1])
				minY, maxY = math.min(minY, v[2 * k]), math.max(maxY, v[2 * k])
			end
			local moving = p.class == "root" or p.class == "spring"
			if moving and mx >= minX and mx <= maxX and math.abs(maxY - r.y) < 0.3 then
				table.insert(errors, string.format("rest %s sits on the moving polygon %s", tostring(r.id), tostring(p.id)))
			end
			if p.class == "root" then
				-- the sweep: everything within the root's length of its top (its pivot hangs from the top)
				local len = math.max(maxY - minY, maxX - minX)
				local px, py = (minX + maxX) / 2, maxY
				local b = Course.restBox(r)
				local cx, cy = math.clamp(px, b.x0, b.x1), math.clamp(py, b.y0 - Tuning.RestHeight, b.y1)
				if (cx - px) ^ 2 + (cy - py) ^ 2 < (len + 2.5) ^ 2 then
					table.insert(errors, string.format("rest %s is inside the sweep of root %s", tostring(r.id), tostring(p.id)))
				end
			end
		end
	end
	return { errors = errors, warnings = warnings }
end

return Course
