--!strict
-- 14_fling: how far a fling carries the chair (measurement for the level designers; contract.md and Tuning.luau's
-- header quote the numbers). A fling = dig into the launch ledge, drive the chair off it, let go of HOLD.
--   standing dig:  the chair rests near the edge, digs behind itself and pushes (one stroke from rest)
--   running swing: the chair rests up to 8.5 back, digs AHEAD near the edge, hauls itself toward the dig and on over
--                  it in one arc (a pole vault: the aim sweeps under the chair), then lets go
-- Gap = the open span from the launch ledge's edge (x 0, top y 0) to the landing ledge's near edge (top y = rise).
-- Cleared = the chair comes to rest ON the landing ledge with HOLD up after the release (no hook on landing).
-- perfect  = the best gesture and the best release block.
-- ordinary = the same gesture with the release anywhere in +-0.1 s (+-6 blocks) and the stroke's end aim off by
--            up to 0.5 studs (9 aims x 13 releases = 117 tries): the gap that HALF of those tries clear.
-- FLING_SEARCH = true (offline, scratch bundle of the pure Fork modules) runs the grid search and prints BEST;
-- on a server this file replays BEST and checks each perfect gap still clears and the ordinary one is not above it.
local RS = game:GetService("ReplicatedStorage")
local Fork = RS.Shared.Fork
local Sim = require(Fork.Sim)
local Course = require(Fork.Course)
local Tuning = require(Fork.Tuning)

local SEARCH = (_G :: any).FLING_SEARCH == true
local RISES = { 0, 4, -8 }
local DIG_BLOCKS = 8
local AFTER_BLOCKS = 300 -- 5 s after the release to land and settle

type Gesture = { kind: string, x0: number, dig: { number }, keys: { { number } }, release: number }

local function box(id: string, x0: number, y0: number, x1: number, y1: number)
	return { id = id, class = "grip", surface = "wood", points = { { x0, y0 }, { x1, y0 }, { x1, y1 }, { x0, y1 } } }
end

local courses: { [string]: any } = {}
local function course(gap: number, rise: number): any
	local key = string.format("%.2f,%d", gap, rise)
	local c = courses[key]
	if not c then
		local polys = { box("launch", -80, -4, 0, 0), box("catch", -80, -64, 200, -60) }
		if gap < 900 then
			table.insert(polys, box("land", gap, rise - 4, gap + 60, rise))
		end
		c = Course.load({ name = "fling", chair = { -3, 2.9 }, aim = { -3, -3.1 }, polys = polys })
		courses[key] = c
	end
	return c
end

-- the aim for gesture block b (after the dig settle): polar interpolation through the keys {angle(rad), length, blocks}
local function aimAt(g: Gesture, b: number): (number, number)
	local pa = math.atan2(g.dig[2], g.dig[1])
	local pl = math.sqrt(g.dig[1] ^ 2 + g.dig[2] ^ 2)
	local acc = 0
	for _, k in g.keys do
		if b <= acc + k[3] then
			local f = (b - acc) / k[3]
			local a, l = pa + (k[1] - pa) * f, pl + (k[2] - pl) * f
			return l * math.cos(a), l * math.sin(a)
		end
		acc += k[3]
		pa, pl = k[1], k[2]
	end
	return pl * math.cos(pa), pl * math.sin(pa)
end

local function strokeBlocks(g: Gesture): number
	local n = 0
	for _, k in g.keys do
		n += k[3]
	end
	return n
end

-- runs a gesture; returns the sim and the chair's x where its centre falls back through rise + RestHeight (open air)
local function run(g: Gesture, gap: number, rise: number): (any, number)
	local c = table.clone(course(gap, rise))
	c.chair, c.aim = { x = g.x0, y = Tuning.RestHeight }, { x = g.dig[1], y = g.dig[2] }
	local s = Sim.new(c)
	local per = Tuning.InputEvery
	for _ = 1, DIG_BLOCKS do
		Sim.setInput(s, g.dig[1], g.dig[2], true)
		for _ = 1, per do
			Sim.step(s)
		end
	end
	if s.dug ~= 1 then
		return s, -math.huge
	end
	local ax, ay = g.dig[1], g.dig[2]
	for b = 1, g.release do
		ax, ay = aimAt(g, b)
		Sim.setInput(s, ax, ay, true)
		for _ = 1, per do
			Sim.step(s)
		end
	end
	local cross, lastY = -math.huge, s.cy
	local level = rise + Tuning.RestHeight
	for _ = 1, AFTER_BLOCKS do
		Sim.setInput(s, ax, ay, false)
		for _ = 1, per do
			Sim.step(s)
		end
		if cross == -math.huge and lastY >= level and s.cy < level and s.cvy < 0 then
			cross = s.cx
		end
		lastY = s.cy
	end
	return s, cross
end

local function landed(s: any, gap: number, rise: number): boolean
	return s.cx > gap + 0.5 and s.cy > rise + 2 and s.cy < rise + 4 and math.abs(s.cvx) + math.abs(s.cvy) < 1
end

local function clears(g: Gesture, gap: number, rise: number): boolean
	local s = run(g, gap, rise)
	return landed(s, gap, rise)
end

-- the widest gap (0.25 steps) this exact gesture clears: scanned down from hi (not bisected: with a rise, small gaps
-- put the landing ledge's face in the way, so "clears" is not monotonic in the gap)
local function maxGap(g: Gesture, rise: number, hi: number): number
	local gap = math.floor(hi * 4) / 4
	while gap >= 0.5 do
		if clears(g, gap, rise) then
			return gap
		end
		gap -= 0.25
	end
	return 0
end

local function variants(g: Gesture): { Gesture }
	local out = {}
	local last = g.keys[#g.keys]
	local ex, ey = last[2] * math.cos(last[1]), last[2] * math.sin(last[1])
	for dx = -1, 1 do
		for dy = -1, 1 do
			local nx, ny = ex + dx * 0.5, ey + dy * 0.5
			for dr = -6, 6 do
				local keys = table.clone(g.keys)
				keys[#keys] = { math.atan2(ny, nx), math.min(Tuning.ReachMax, math.sqrt(nx * nx + ny * ny)), last[3] }
				table.insert(out, { kind = g.kind, x0 = g.x0, dig = g.dig, keys = keys, release = math.max(1, g.release + dr) })
			end
		end
	end
	return out
end

local function fmt(g: Gesture): string
	local ks = {}
	for _, k in g.keys do
		table.insert(ks, string.format("{ %.4f, %.3f, %d }", k[1], k[2], k[3]))
	end
	return string.format('{ kind = "%s", x0 = %.2f, dig = { %.2f, %.2f }, keys = { %s }, release = %d }', g.kind, g.x0, g.dig[1], g.dig[2], table.concat(ks, ", "), g.release)
end

-- the gesture families searched offline
local function candidates(kind: string): { Gesture }
	local out = {}
	local rad = math.pi / 180
	if kind == "standing" then
		for _, x0 in { -1.5, -2.5, -4 } do
			for _, dx in { 0.5, 1.5, 2.5, 3.5, 5, 6.5 } do
				for _, ang in { -175, -165, -155, -145, -135, -125, -115, -105 } do
					for _, len in { 6, 7.5, 9 } do
						for _, n in { 3, 5, 8, 12 } do
							for r = n - 2, n + 8, 2 do
								table.insert(out, { kind = kind, x0 = x0, dig = { -dx, -3.1 }, keys = { { ang * rad, len, n } }, release = math.max(1, r) })
							end
						end
					end
				end
			end
		end
	else
		for _, anchor in { -0.5, -1.5, -3 } do
			for _, d0 in { 5, 7, 8.5 } do
				for _, midL in { 3, 4.5 } do
					for _, ang in { -160, -145, -130, -115 } do
						for _, len in { 7, 9 } do
							for _, n in { 6, 10, 14, 20 } do
								for r = n - 4, n + 6, 2 do
									local x0 = anchor - d0
									local dig = { d0, -3.1 }
									local keys = { { -90 * rad, midL, n // 2 }, { ang * rad, len, n - n // 2 } }
									table.insert(out, { kind = kind, x0 = x0, dig = dig, keys = keys, release = math.max(1, r) })
								end
							end
						end
					end
				end
			end
		end
	end
	return out
end

-- recorded by the offline search (FLING_SEARCH); per kind and rise: the perfect gesture, its gap and the ordinary gap
-- (2026-12-30, Tuning.Id 2; ordinary 0 = under half of the sloppy copies land at any gap: a perfect-only move)
local BEST: { [string]: { gesture: Gesture, perfect: number, ordinary: number } } = {
	["standing0"] = { perfect = 16.50, ordinary = 15.00, gesture = { kind = "standing", x0 = -1.50, dig = { -0.50, -3.10 }, keys = { { -2.5307, 9.000, 12 } }, release = 20 } },
	["standing4"] = { perfect = 10.75, ordinary = 0.00, gesture = { kind = "standing", x0 = -1.50, dig = { -0.50, -3.10 }, keys = { { -2.3562, 9.000, 5 } }, release = 7 } },
	["standing-8"] = { perfect = 25.00, ordinary = 23.00, gesture = { kind = "standing", x0 = -1.50, dig = { -0.50, -3.10 }, keys = { { -2.7053, 9.000, 12 } }, release = 20 } },
	["running0"] = { perfect = 26.00, ordinary = 25.50, gesture = { kind = "running", x0 = -7.50, dig = { 7.00, -3.10 }, keys = { { -1.5708, 4.500, 10 }, { -2.2689, 9.000, 10 } }, release = 22 } },
	["running4"] = { perfect = 20.75, ordinary = 20.00, gesture = { kind = "running", x0 = -9.00, dig = { 8.50, -3.10 }, keys = { { -1.5708, 3.000, 10 }, { -2.0071, 9.000, 10 } }, release = 22 } },
	["running-8"] = { perfect = 34.25, ordinary = 34.00, gesture = { kind = "running", x0 = -7.50, dig = { 7.00, -3.10 }, keys = { { -1.5708, 4.500, 10 }, { -2.2689, 9.000, 10 } }, release = 20 } },
}

if SEARCH then
	test("offline search: the widest fling per start and rise", function()
		for _, kind in { "standing", "running" } do
			local cands = candidates(kind)
			for _, rise in RISES do
				local t0 = os.clock()
				local scored = {}
				for _, g in cands do
					local _, cross = run(g, 999, rise)
					if cross > -math.huge then
						table.insert(scored, { g = g, cross = cross })
					end
				end
				table.sort(scored, function(a, b)
					return a.cross > b.cross
				end)
				local tops = {}
				for i = 1, math.min(12, #scored) do
					table.insert(tops, { g = scored[i].g, gap = maxGap(scored[i].g, rise, math.max(1, scored[i].cross + 3)), cross = scored[i].cross })
				end
				table.sort(tops, function(a, b)
					return a.gap > b.gap
				end)
				if not (tops[1] and tops[1].gap > 0) then
					print(string.format("[fling] %s rise %+d: no gesture lands (out of a fling's range)", kind, rise))
					continue
				end
				local best, bestGap, bestCross = tops[1].g, tops[1].gap, tops[1].cross
				-- ordinary: for the 8 widest gestures, the widest gap at least half of its 117 sloppy variants clear
				local ord, ordG = 0, best
				for i = 1, math.min(8, #tops) do
					local vs = variants(tops[i].g)
					local gap = math.floor(tops[i].gap * 2) / 2
					while gap > ord do
						local n = 0
						for _, v in vs do
							if clears(v, gap, rise) then
								n += 1
							end
						end
						if n * 2 >= #vs then
							ord, ordG = gap, tops[i].g
							break
						end
						gap -= 0.5
					end
				end
				print(string.format("[fling] %s rise %+d: perfect %.2f, ordinary %.2f (open-air carry %.2f; top %.2f; of %d gestures, %.0f s)", kind, rise, bestGap, ord, bestCross, scored[1].cross, #cands, os.clock() - t0))
				print(string.format('  ["%s%d"] = { perfect = %.2f, ordinary = %.2f, gesture = %s, steady = %s },', kind, rise, bestGap, ord, fmt(best), fmt(ordG)))
			end
		end
	end)
else
	for key, b in BEST do
		test("fling " .. key .. " still clears its measured gap", function()
			local rise = tonumber(string.match(key, "-?%d+$")) :: number
			local ok = clears(b.gesture, b.perfect, rise)
			print(string.format("[fling] %s: perfect %.2f %s, ordinary %.2f", key, b.perfect, if ok then "clears" else "FAILS", b.ordinary))
			expect(ok, key .. ": the perfect fling no longer clears " .. b.perfect .. " (physics changed? re-run the search)")
			expect(not clears(b.gesture, b.perfect + 1, rise), key .. ": it now clears a stud more (re-run the search)")
		end)
	end
end
