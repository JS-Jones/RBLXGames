--!strict
--[[
	Fork/Checks: the course proofs as pure functions (design/contract.md 7, advisor M1 review 7). Owner:
	gameplay-engineer. No services; the tests and tools/offline.py call them. Inputs are what a player's client sends
	(aim + HOLD per 60 Hz block), so every route here is one a player could perform.

	Checks.reach(data): { Candidate }
	    R3 reach envelope (static, an over-estimate): from each rest, the chair's pivot can be anywhere under
	    - over the rest: its top + RestHeight + the 7.4 pogo (a hook reaches 19.3 above the top)
	    - past either edge, out to the measured fling carry for the rest's runway (tests/14: running if the rest is
	      9+ wide, else standing), at the carry's rise + RestHeight (the 11.9 hook on arrival is the 9 reach on top)
	    A grip point within ReachMax + TipRadius of that region that leads onto a higher rest which isn't in the
	    rest's `next`, `shortcuts` or lower is a candidate: { from, to, poly, x, y, dist, how = plain|pogo|fling }.
	    Candidates are for the bots to confirm or clear (corners and the fork's shaft can block them).
	Checks.replay(data, o, log): (boolean, sim)        a recorded route still clears obstacle o
	Checks.search(data, o, opts?): Result              Bot.search over a ladder of settings until one clears o
	Checks.noisy(data, o, log, n, seed, opts?): Noisy  the human-like bot (below), n tries
	Checks.Gate = { ordinary = 0.7, signature = 0.3, scripted = 0.5 }   (decisions 13)
	Checks.skips(data, fromId, opts?): { Skip }       the skip hunt from one rest: beam searches from 3 spots in 2
	    settings (scored by height, pruned at every allowed rest) + scripted perfect pogos and standing and running
	    flings both ways, each followed by a short hook search at the top of its flight
	Checks.skipsFromRoute(data, o, log, every?, opts?): { Skip }   the same beam hunt from every 30th block's state of a
	    recorded route (dug, swinging and flying states included); allowed = the obstacle's start rest's allowed set
	    plus its goal.   Skip = { from, to, how, x, y }

	THE HUMAN-LIKE BOT (Checks.noisy) plays a recorded route the way a person would:
	- aim error: the end of every 0.2 s of movement is off by a Gaussian 0.3 studs per axis (blended in), plus 0.05
	  studs of per-block tremble
	- no frame-perfect timing: every HOLD press and release lands uniformly within +-0.1 s of the planned block
	- 0.2 s reaction delay: every 0.2 s it compares where it is with where the plan said; when it is off by more than
	  0.75 studs (or dug when the plan isn't) it keeps doing what it was doing for 12 more blocks, then re-plans from
	  there with the beam search (at most opts.replans = 6 times)
	- success: the goal reached and held 0.5 s within 4x the plan's time + 10 s; it fails on a fall below the start
	  (the landing rest is recorded) or on the time limit
	Noisy = { rate, ok, n, falls = { [restId]: count }, timeouts, replans (mean) }
]]

local Sim = require(script.Parent.Sim)
local Course = require(script.Parent.Course)
local Bot = require(script.Parent.Bot)
local Tuning = require(script.Parent.Tuning)

local Checks = {}

Checks.Gate = { ordinary = 0.7, signature = 0.3, scripted = 0.5 }
Checks.PogoMax = 7.4 -- the best pogo (glass); wood 6.3, metal 7.2 (Tuning header)
-- fling carry (gap, rise) from tests/14 (perfect, Tuning.Id 2), longest reach first per rise
Checks.FlingStanding = { { 0, 7.3 }, { 10.75, 4 }, { 12.25, 3 }, { 16.5, 0 }, { 21.25, -4 }, { 25, -8 } }
Checks.FlingRunning = { { 0, 7.3 }, { 20.75, 4 }, { 21.5, 3 }, { 26, 0 }, { 30.75, -4 }, { 34.25, -8 } }

local function allowed(data: any, from: any): { [string]: boolean }
	local ok: { [string]: boolean } = {}
	for _, id in from.next or {} do
		ok[id] = true
	end
	for _, s in data.shortcuts or {} do
		if s.from == from.id then
			ok[s.to] = true
		end
	end
	for _, r in data.rests do
		if r.y <= from.y + 0.5 then
			ok[r.id] = true
		end
	end
	return ok
end
Checks.allowed = allowed

local function gripPoints(data: any): { any }
	local pts = {}
	for _, p in data.polys do
		local kind = Tuning.Materials[p.mat] and Tuning.Materials[p.mat].kind
		if p.class == "grip" or p.class == "rot" or p.class == "spring" or p.class == "root" or (p.class == nil and kind == "grip") then
			local v = p.verts
			local m = #v // 2
			for k = 1, m do
				local k2 = k % m + 1
				local ax, ay, bx, by = v[2 * k - 1], v[2 * k], v[2 * k2 - 1], v[2 * k2]
				local len = math.sqrt((bx - ax) ^ 2 + (by - ay) ^ 2)
				local n = math.max(1, math.ceil(len / 0.5))
				for s = 0, n do
					table.insert(pts, { x = ax + (bx - ax) * s / n, y = ay + (by - ay) * s / n, poly = p.id })
				end
			end
		end
	end
	return pts
end

-- the highest pivot above the rest top at horizontal distance d past an edge (piecewise linear in the fling table)
local function envelope(tbl: { { number } }, d: number): number?
	if d > tbl[#tbl][1] then
		return nil
	end
	for i = 1, #tbl - 1 do
		local a, b = tbl[i], tbl[i + 1]
		if d <= b[1] then
			local f = (d - a[1]) / (b[1] - a[1])
			return a[2] + (b[2] - a[2]) * f
		end
	end
	return tbl[#tbl][2]
end

function Checks.reach(data: any): { any }
	local out = {}
	local reach = Tuning.ReachMax + Tuning.TipRadius
	local pts = gripPoints(data)
	for _, from in data.rests do
		local ok = allowed(data, from)
		local tbl = if from.x1 - from.x0 >= 9 then Checks.FlingRunning else Checks.FlingStanding
		local base = from.y + Tuning.RestHeight
		-- pivot samples of the envelope: { x, top, how }
		local samples = {}
		local x = from.x0
		while x <= from.x1 + 1e-6 do
			table.insert(samples, { x, base, "plain" })
			table.insert(samples, { x, base + Checks.PogoMax, "pogo" })
			x += 0.5
		end
		for _, side in { -1, 1 } do
			local edge = if side == 1 then from.x1 else from.x0
			local d = 0.5
			while true do
				local rise = envelope(tbl, d)
				if not rise then
					break
				end
				table.insert(samples, { edge + side * d, base + rise, "fling" })
				d += 0.5
			end
		end
		for _, to in data.rests do
			if not ok[to.id] then
				local best: any = nil
				for _, q in pts do
					-- a hold leads onto a rest when it sits on its edge, lip or face: within 1.5 across, 9 below its top
					if q.x >= to.x0 - 1.5 and q.x <= to.x1 + 1.5 and q.y <= to.y + 0.5 and q.y >= to.y - 9 then
						for _, sm in samples do
							-- the pivot may be anywhere at or below the envelope sample (down to the plain height)
							local py = math.clamp(q.y, math.min(base, sm[2]), sm[2])
							local d = math.sqrt((q.x - sm[1]) ^ 2 + (q.y - py) ^ 2)
							if d <= reach and (not best or d < best.dist) then
								best = { from = from.id, to = to.id, poly = q.poly, x = q.x, y = q.y, dist = d, how = sm[3] }
							end
						end
					end
				end
				if best then
					table.insert(out, best)
				end
			end
		end
	end
	return out
end

function Checks.replay(data: any, o: any, log: any): (boolean, any)
	return Bot.replay(data, o, log)
end

Checks.SearchLadder = {
	{ beam = 14, segBlocks = 12, lookBlocks = 20, maxSegs = 120 },
	{ beam = 24, segBlocks = 8, lookBlocks = 20, maxSegs = 160 },
	{ beam = 24, segBlocks = 16, lookBlocks = 0, maxSegs = 120 },
}

function Checks.search(data: any, o: any, opts: { [string]: any }?): any
	local best = nil
	for i, cfg in Checks.SearchLadder do
		local c = table.clone(cfg)
		for k, v in opts or {} do
			c[k] = v
		end
		local r = Bot.search(data, o, c)
		r.setting = i
		if r.ok then
			return r
		end
		if not best or r.score > best.score then
			best = r
		end
	end
	return best
end

-- deterministic random numbers (Park-Miller) and a Gaussian
local function rng(seed: number)
	local s = math.floor(seed) % 2147483647
	if s <= 0 then
		s += 2147483646
	end
	local function u(): number
		s = (s * 48271) % 2147483647
		return s / 2147483647
	end
	local function g(): number
		local a, b = math.max(u(), 1e-9), u()
		return math.sqrt(-2 * math.log(a)) * math.cos(2 * math.pi * b)
	end
	return u, g
end

-- a noisy copy of a log: aim drift per 12 blocks, tremble, every HOLD transition moved by -6..+6 blocks
local function noisyLog(log: any, u: () -> number, g: () -> number): any
	local q = Tuning.AimQuant
	local n = #log.x
	local out = { start = log.start, x = table.create(n), y = table.create(n), h = table.create(n) }
	local ox, oy = {}, {}
	for k = 0, n // 12 + 1 do
		ox[k], oy[k] = g() * 0.3 * q, g() * 0.3 * q
	end
	local lim = math.floor(Tuning.ReachMax * q)
	for i = 1, n do
		local k = (i - 1) // 12
		local f = ((i - 1) % 12) / 12
		local dx = ox[k] + (ox[k + 1] - ox[k]) * f + g() * 0.05 * q
		local dy = oy[k] + (oy[k + 1] - oy[k]) * f + g() * 0.05 * q
		out.x[i] = math.clamp(math.floor(log.x[i] + dx + 0.5), -lim, lim)
		out.y[i] = math.clamp(math.floor(log.y[i] + dy + 0.5), -lim, lim)
	end
	local trans = {}
	for i = 2, n do
		if log.h[i] ~= log.h[i - 1] then
			table.insert(trans, { at = i, v = log.h[i] })
		end
	end
	local last = 1
	for _, t in trans do
		t.at = math.clamp(t.at + math.floor(u() * 13) - 6, last + 1, math.max(last + 1, n))
		last = t.at
	end
	local cur = if n > 0 then log.h[1] else 0
	local ti = 1
	for i = 1, n do
		while trans[ti] and trans[ti].at <= i do
			cur = trans[ti].v
			ti += 1
		end
		out.h[i] = cur
	end
	return out
end
Checks.noisyLog = noisyLog

local function newSim(data: any, o: any): any
	local start = table.clone(data)
	start.chair, start.aim = o.chair, o.aim
	return Sim.new(start, { mode = o.mode, eaten = o.eaten })
end
Checks.newSim = newSim

local function stepBlock(sim: any, x: number, y: number, h: number)
	sim.pAimX, sim.pAimY, sim.pHold = x, y, h
	for _ = 1, Tuning.InputEvery do
		Sim.step(sim)
	end
end

local function trace(data: any, o: any, log: any, cp: { number }?): { { number } }
	local sim = newSim(data, o)
	if cp then
		Sim.restore(sim, cp)
	end
	local tr = {}
	for i = 1, #log.x do
		stepBlock(sim, log.x[i], log.y[i], log.h[i])
		tr[i] = { sim.cx, sim.cy, sim.dug }
	end
	return tr
end

local function holdsGoal(o: any, sim: any, x: number, y: number, h: number): boolean
	if not Course.inGoal(o, sim) then
		return false
	end
	local cp = Sim.checkpoint(sim)
	for _ = 1, 30 do
		stepBlock(sim, x, y, h)
	end
	local ok = Course.inGoal(o, sim)
	Sim.restore(sim, cp)
	return ok
end

function Checks.noisyOnce(data: any, o: any, log: any, seed: number, opts: { [string]: any }?): any
	local op = opts or {}
	local u, g = rng(seed)
	local maxReplans = op.replans or 6
	local sim = newSim(data, o)
	local startY = o.chair.y
	local limit = 4 * #log.x + 600
	local plan, ref = noisyLog(log, u, g), trace(data, o, log)
	local i, total, replans = 0, 0, 0
	local lx, ly, lh = log.x[1] or 0, log.y[1] or 0, 0
	while total < limit do
		i += 1
		total += 1
		if i <= #plan.x then
			lx, ly, lh = plan.x[i], plan.y[i], plan.h[i]
		end
		stepBlock(sim, lx, ly, lh)
		if Course.inGoal(o, sim) and holdsGoal(o, sim, lx, ly, lh) then
			return { ok = true, blocks = total, replans = replans }
		end
		if sim.cy < startY - 3 and sim.chairTouch == 1 and math.abs(sim.cvy) < 1 then
			local r = Course.restAt(data, sim.cx, sim.cy)
			return { ok = false, fell = if r then r.id else string.format("y%.0f", sim.cy), blocks = total, replans = replans }
		end
		if i % 12 == 0 or i == #plan.x then
			local rf = ref[math.min(i, #ref)]
			local off = i >= #plan.x
			if rf and not off then
				local d = math.sqrt((sim.cx - rf[1]) ^ 2 + (sim.cy - rf[2]) ^ 2)
				off = d > 0.75 or (sim.dug == 1 and rf[3] == 0)
			end
			if off then
				if replans >= maxReplans then
					if i >= #plan.x then
						return { ok = false, timeout = true, blocks = total, replans = replans }
					end
				else
					-- the reaction time: keep doing the same for 12 blocks, then re-plan from there
					for _ = 1, 12 do
						stepBlock(sim, lx, ly, lh)
						total += 1
					end
					replans += 1
					local cp = Sim.checkpoint(sim)
					local r = Bot.search(data, o, { startCp = cp, beam = op.beam or 10, segBlocks = 12, lookBlocks = 20, maxSegs = op.replanSegs or 40, yield = op.yield })
					plan = noisyLog(r.log, u, g)
					ref = trace(data, o, r.log, cp)
					Sim.restore(sim, cp)
					i = 0
				end
			end
		end
	end
	return { ok = false, timeout = true, blocks = total, replans = replans }
end

function Checks.noisy(data: any, o: any, log: any, n: number, seed: number, opts: { [string]: any }?): any
	local res = { n = n, ok = 0, falls = {}, timeouts = 0, replans = 0 }
	for k = 1, n do
		local r = Checks.noisyOnce(data, o, log, seed * 7919 + k, opts)
		res.replans += r.replans / n
		if r.ok then
			res.ok += 1
		elseif r.fell then
			res.falls[r.fell] = (res.falls[r.fell] or 0) + 1
		else
			res.timeouts += 1
		end
		if opts and opts.yield then
			opts.yield()
		end
	end
	res.rate = res.ok / n
	return res
end

-- scripted launches from a rest: { kind, x0, dig, keys = { { angle, len, blocks } }, release, hold }
local function launches(r: any): { any }
	local out = {}
	local rad = math.pi / 180
	local w = r.x1 - r.x0
	local xs = { r.x0 + math.min(1.5, w / 2), (r.x0 + r.x1) / 2, r.x1 - math.min(1.5, w / 2) }
	for _, x0 in xs do
		for _, a0 in { -1.5, 0, 1.5 } do
			for _, ang in { -125, -110, -100, -90, -80, -70, -55 } do
				for _, n in { 3, 5, 8 } do
					table.insert(out, { kind = "pogo", x0 = x0, dig = { a0, -3.1 }, keys = { { ang * rad, 9, n } }, release = n + 2, hold = 0 })
				end
			end
		end
		for _, side in { -1, 1 } do
			for _, ang in { -155, -145, -135, -125 } do
				for _, n in { 5, 12 } do
					local a = if side == 1 then ang else -180 - ang
					table.insert(out, { kind = "fling", x0 = x0, dig = { -0.5 * side, -3.1 }, keys = { { a * rad, 9, n } }, release = n + 8, hold = 1 })
				end
			end
		end
	end
	if w >= 9 then
		for _, side in { -1, 1 } do
			local x0 = if side == 1 then r.x0 + 1 else r.x1 - 1
			for _, d0 in { 7, 8.5 } do
				for _, ang in { -130, -115 } do
					local a = if side == 1 then ang else -180 - ang
					table.insert(out, { kind = "running", x0 = x0, dig = { d0 * side, -3.1 }, keys = { { -90 * rad, 4.5, 10 }, { a * rad, 9, 10 } }, release = 22, hold = 1 })
				end
			end
		end
	end
	return out
end
Checks.launches = launches

local function aimAt(l: any, b: number): (number, number)
	local pa = math.atan2(l.dig[2], l.dig[1])
	local pl = math.sqrt(l.dig[1] ^ 2 + l.dig[2] ^ 2)
	local acc = 0
	for _, k in l.keys do
		if b <= acc + k[3] then
			local f = (b - acc) / k[3]
			local a, len = pa + (k[1] - pa) * f, pl + (k[2] - pl) * f
			return len * math.cos(a), len * math.sin(a)
		end
		acc += k[3]
		pa, pl = k[1], k[2]
	end
	return pl * math.cos(pa), pl * math.sin(pa)
end

-- the hunt's bookkeeping: note() records forbidden rests reached, score() climbs and prunes allowed rests
local function hunter(data: any, fromId: string, ok: { [string]: boolean }, fromY: number)
	local H = { found = {}, seen = {}, how = "search" }
	function H.note(sim: any)
		if sim.chairTouch ~= 1 then
			return
		end
		local r = Course.restAt(data, sim.cx, sim.cy)
		if r and not ok[r.id] and not H.seen[r.id] then
			H.seen[r.id] = true
			table.insert(H.found, { from = fromId, to = r.id, how = H.how, x = sim.cx, y = sim.cy })
		end
	end
	function H.score(sim: any): number
		local r = sim.chairTouch == 1 and Course.restAt(data, sim.cx, sim.cy)
		if r and ok[r.id] and r.y > fromY + 0.5 then
			return -1e9 -- an allowed rest: the route goes on from there, that's not a skip
		end
		return sim.cy
	end
	return H
end

local function never(_sim: any): boolean
	return false
end

local function hunt(data: any, H: any, chair: any, aim: any, cp: { number }?, cfg: { [string]: any }, opts: { [string]: any })
	local o = { id = "skip", chair = chair, aim = aim, goal = { 0, 0, 0, 0 }, path = { { x = 0, y = 0 }, { x = 0, y = 1 } } }
	Bot.search(data, o, { startCp = cp, beam = cfg.beam, segBlocks = cfg.segBlocks, maxSegs = cfg.maxSegs or opts.maxSegs or 40, holdModes = cfg.holdModes, score = H.score, visit = H.note, goal = never, yield = opts.yield })
end

function Checks.skips(data: any, fromId: string, opts: { [string]: any }?): { any }
	local op = opts or {}
	local from = Course.rest(data, fromId)
	assert(from, "no rest " .. fromId)
	local H = hunter(data, fromId, allowed(data, from), from.y)
	local w = from.x1 - from.x0
	local y0 = from.y + Tuning.RestHeight
	for _, x0 in { from.x0 + math.min(1.5, w / 2), (from.x0 + from.x1) / 2, from.x1 - math.min(1.5, w / 2) } do
		for _, cfg in { { beam = 14, segBlocks = 12 }, { beam = 20, segBlocks = 8 } } do
			H.how = string.format("search x%.1f b%d", x0, cfg.beam)
			hunt(data, H, { x = x0, y = y0 }, { x = 3, y = 1.5 }, nil, cfg, op)
		end
	end
	if op.launches ~= false then
		for _, l in launches(from) do
			local start = table.clone(data)
			start.chair, start.aim = { x = l.x0, y = y0 }, { x = l.dig[1], y = l.dig[2] }
			local sim = Sim.new(start)
			H.how = l.kind
			for _ = 1, 8 do
				Sim.setInput(sim, l.dig[1], l.dig[2], l.hold == 1)
				for _ = 1, Tuning.InputEvery do
					Sim.step(sim)
				end
			end
			local ax, ay = l.dig[1], l.dig[2]
			for b = 1, l.release do
				ax, ay = aimAt(l, b)
				Sim.setInput(sim, ax, ay, l.hold == 1 and b < l.release)
				for _ = 1, Tuning.InputEvery do
					Sim.step(sim)
				end
				H.note(sim)
			end
			local apexCp, apexY = nil, -math.huge
			for _ = 1, 240 do
				Sim.setInput(sim, ax, ay, false)
				for _ = 1, Tuning.InputEvery do
					Sim.step(sim)
				end
				H.note(sim)
				if sim.cvy >= 0 and sim.cy > apexY then
					apexY, apexCp = sim.cy, Sim.checkpoint(sim)
				end
			end
			if apexCp and apexY > y0 + 2 and op.hook ~= false then
				H.how = l.kind .. "+hook"
				hunt(start, H, start.chair, start.aim, apexCp, { beam = 6, segBlocks = 8, maxSegs = 5, holdModes = { 1, 2 } }, op)
			end
			if op.yield then
				op.yield()
			end
		end
	end
	return H.found
end

function Checks.skipsFromRoute(data: any, o: any, log: any, every: number?, opts: { [string]: any }?): { any }
	local op = opts or {}
	local from = o.start and Course.rest(data, o.start)
	assert(from, "obstacle " .. tostring(o.id) .. " has no start rest")
	local ok = allowed(data, from)
	if o.goalRest then
		ok[o.goalRest] = true
	end
	local H = hunter(data, from.id, ok, from.y)
	local sim = newSim(data, o)
	local n = every or 30
	for i = 1, #log.x do
		stepBlock(sim, log.x[i], log.y[i], log.h[i])
		if i % n == 0 then
			local cp = Sim.checkpoint(sim)
			H.how = string.format("route %s block %d%s", tostring(o.id), i, if sim.dug == 1 then " dug" else "")
			hunt(data, H, o.chair, o.aim, cp, { beam = 10, segBlocks = 12, maxSegs = op.maxSegs or 25 }, op)
			Sim.restore(sim, cp)
		end
	end
	return H.found
end

return Checks
