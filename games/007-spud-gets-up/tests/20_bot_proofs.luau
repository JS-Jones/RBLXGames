--!strict
-- 20_bot_proofs: the B0 course proofs (design/contract.md 7, advisor M1 review 7, decisions 13).
-- OFFLINE (tools/offline.py --set ZONE=<course> [--set ONLY=<obstacle>] [--set NOISY=20] [--set SKIPS=true]):
--   validate + the R3 reach envelope, then per obstacle: a route by search (or the scripted ROUTE given in the
--   course's obstacle as "scripted"), the human-like noisy bot's success rate against the gate, and the skip hunt
--   (from every rest, and from every 30th block of each found route). Prints one PROOF line per obstacle.
-- SERVER (no _G.ZONE): static checks of every zone file that exists (errors fail; reach candidates are printed).
local RS = game:GetService("ReplicatedStorage")
local Fork = RS.Shared.Fork
local Course = require(Fork.Course)
local Checks = require(Fork.Checks)
local Tuning = require(Fork.Tuning)

local G = _G :: any
local ZONE = G.ZONE

local function static(c: any, name: string)
	local v = Course.validate(c)
	for _, e in v.errors do
		print("[proof] " .. name .. " ERROR " .. e)
	end
	for _, w in v.warnings do
		print("[proof] " .. name .. " warning " .. w)
	end
	for _, k in Checks.reach(c) do
		print(string.format("[proof] %s R3 candidate: %s -> %s via %s at (%.1f, %.1f), %.2f from the %s envelope", name, k.from, k.to, tostring(k.poly), k.x, k.y, k.dist, k.how))
	end
	return v
end

local function house(): any
	return Course.forGen(Course.merge({ "prologue", "zone1", "zone2" }, "house"), 0)
end

if ZONE then
	local c = if ZONE == "house" then house() else Course.get(ZONE)
	-- pending data fixes reported to the designer (2026-12-30); each is dropped once the course file has it
	local PENDING = {
		["1-6"] = { aim = { x = -3, y = 1.5 } }, -- the start aim put the tip 1 stud inside the cork board
		["2-2"] = { chair = { x = 60.25, y = 175.9 } }, -- at x 59 the back wheel was 0.5 inside T1
		["1-1"] = { chair = { x = 33, y = 10.4 } }, -- at (36, 8.9) the chair base was 1 stud inside the bread board
	}
	for _, o in c.obstacles do
		local f = PENDING[o.id]
		if f then
			for k, v in f do
				o[k] = v
			end
			if f.chair and o.path and o.path[1] then
				o.path[1] = { x = f.chair.x, y = f.chair.y }
			end
		end
	end
	-- a goal box that lies on a rest means "standing on that rest": widen it to the rest's whole box
	for _, o in c.obstacles do
		local g = o.goal
		if type(g) == "table" and not o.goalRest then
			local gx, gy = (g[1] + g[3]) / 2, (g[2] + g[4]) / 2
			local r = Course.restAt(c, gx, gy)
			if r then
				local b = Course.restBox(r)
				o.goal, o.goalRest = { b.x0, b.y0, b.x1, b.y1 }, r.id
			end
		end
	end
	-- until the data says so: prologue obstacle c<n> starts with the cakes before it eaten (REQUEST for the designer)
	for _, o in c.obstacles do
		local k = tonumber(string.match(o.id, "^c(%d)$"))
		if k and not o.eaten then
			o.eaten = {}
			for i = 1, k - 1 do
				table.insert(o.eaten, i)
			end
		end
	end
	test("static " .. ZONE, function()
		local v = static(c, ZONE)
		expect(#v.errors == 0, #v.errors .. " validation errors")
	end)
	-- HOPS: one bot section per route step (a rest to each rest in its `next`), named "hop:<from>><to>"
	if G.HOPS then
		for _, r in c.rests do
			for _, nid in r.next or {} do
				local to = Course.rest(c, nid)
				if to then
					local b = Course.restBox(to)
					local x0 = math.clamp(if (to.x0 + to.x1) / 2 < (r.x0 + r.x1) / 2 then r.x0 + 1.75 else r.x1 - 1.75, r.x0 + 1.5, r.x1 - 1.5)
					if r.x1 - r.x0 < 3.5 then
						x0 = (r.x0 + r.x1) / 2
					end
					local cy = r.y + Tuning.RestHeight
					table.insert(c.obstacles, {
						id = "hop:" .. r.id .. ">" .. to.id,
						mode = "free",
						chair = { x = x0, y = cy },
						aim = { x = 3, y = 1.5 },
						goal = { b.x0, b.y0, b.x1, b.y1 },
						goalRest = to.id,
						start = r.id,
						path = { { x = x0, y = cy }, { x = (to.x0 + to.x1) / 2, y = to.y + Tuning.RestHeight } },
						eaten = { 1, 2, 3, 4, 5 },
					})
				end
			end
		end
	end
	local signature = {}
	for id in string.gmatch(tostring(G.SIGNATURE or ""), "[^,]+") do
		signature[id] = true
	end
	local skipsDone = false
	for _, o in c.obstacles do
		if G.ONLY == nil or G.ONLY == o.id then
			test("proof " .. o.id, function()
				local t0 = os.clock()
				local r = Checks.search(c, o)
				local how = if r.ok then "search" else "none"
				print(string.format("[proof] %s route %s (setting %d): %.2f s of sim, score %.1f, %.0f s wall", o.id, how, r.setting or 0, r.seconds, r.score, os.clock() - t0))
				print(string.format("[route] %s = { x = { %s }, y = { %s }, h = { %s } }", o.id, table.concat(r.log.x, ","), table.concat(r.log.y, ","), table.concat(r.log.h, ",")))
				local rate, falls = 0, ""
				if r.ok then
					local n = tonumber(G.NOISY) or 20
					local nz = Checks.noisy(c, o, r.log, n, 1)
					rate = nz.rate
					for id, k in nz.falls do
						falls ..= string.format(" %s x%d", id, k)
					end
					print(string.format("[proof] %s noisy %d/%d (falls:%s; timeouts %d; replans %.1f)", o.id, nz.ok, n, falls, nz.timeouts, nz.replans))
				end
				local skips = {}
				if G.SKIPS and r.ok then
					for _, s in Checks.skipsFromRoute(c, o, r.log, 30) do
						table.insert(skips, string.format("%s->%s (%s)", s.from, s.to, s.how))
					end
				end
				local gate = if signature[o.id] then Checks.Gate.signature else Checks.Gate.ordinary
				print(string.format("PROOF | %s | %s | %.0f %% (gate %.0f %%) | %s", o.id, how, rate * 100, gate * 100, if #skips > 0 then table.concat(skips, "; ") else "none from route states"))
				expect(r.ok, o.id .. ": no route found")
				expect(rate >= gate, string.format("%s: noisy %.0f %% under the gate", o.id, rate * 100))
			end)
		end
	end
	if G.SKIPFROM then
		test("skip hunt from " .. tostring(G.SKIPFROM), function()
			local total = 0
			for id in string.gmatch(tostring(G.SKIPFROM), "[^,]+") do
				local t0 = os.clock()
				local found = Checks.skips(c, id)
				for _, s in found do
					total += 1
					print(string.format("SKIP | %s -> %s | %s | at (%.1f, %.1f)", s.from, s.to, s.how, s.x, s.y))
				end
				print(string.format("[proof] skip hunt from %s: %d found (%.0f s)", id, #found, os.clock() - t0))
			end
			expect(total == 0, total .. " unlisted skips")
		end)
	end
	if G.SKIPS and G.ONLY == nil then
		test("skip hunt from every rest of " .. ZONE, function()
			local total = 0
			for _, rest in c.rests do
				local t0 = os.clock()
				local found = Checks.skips(c, rest.id)
				for _, s in found do
					total += 1
					print(string.format("SKIP | %s -> %s | %s | at (%.1f, %.1f)", s.from, s.to, s.how, s.x, s.y))
				end
				print(string.format("[proof] skip hunt from %s: %d found (%.0f s)", rest.id, #found, os.clock() - t0))
			end
			skipsDone = true
			expect(total == 0, total .. " unlisted skips")
		end)
	end
	local _ = skipsDone
	local _t = Tuning
else
	test("static checks of every zone file", function()
		local folder = RS.Shared.Course
		local bad = 0
		for _, name in { "prologue", "zone1", "zone2", "zone3", "zone4", "zone5", "zone6" } do
			if folder:FindFirstChild(name) then
				bad += #static(Course.get(name), name).errors
			end
		end
		bad += #static(house(), "house").errors
		expect(bad == 0, bad .. " validation errors")
	end)
end
