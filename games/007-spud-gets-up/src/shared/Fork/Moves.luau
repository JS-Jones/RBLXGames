--!strict
--[[
	Fork/Moves: a bot that plays in player MOVES instead of raw aim paths (owner: gameplay-engineer; offline tools and
	tests only). A move is what a person decides to do, with a few parameters:
	    { kind, dx, dy (the WORLD point the tines go to), nx, ny (its surface normal), ex, ey (the stroke's end aim,
	      an offset from the pivot), n (stroke blocks), release (blocks after the stroke starts; -1 = hold until the
	      chair rests, then let go; -2 = stay dug in, hanging, for the next move to re-dig from) }
	    kind "haul"  dig at D, pull/push the aim to E while holding, let go at `release` (covers ledge hauls,
	                 step-hooks, ceiling pull-ups, standing vaults and swings: the stroke decides which)
	         "pogo"  the same with HOLD up: the tines push on D (any surface), so the chair bounces
	Each move runs as: aim the tines at D (10 blocks, HOLD up), press (4 blocks, aimed 0.3 into the surface), the
	stroke (n blocks, polar interpolation), the release, then a settle (up to 120 blocks, HOLD up, the fork relaxing back up to
	(0, 3) as a person lets it go slack) until the chair rests or is dug and still. D is a world point, so a person (and the noisy bot) re-aims at the lip itself,
	not at a remembered offset.

	Moves.candidates(data, sim, opts?): { Move }     every move worth trying from this state (dig points every
	    opts.spacing = 1.5 studs on surfaces within reach, stroke ends on a 45-degree x 3-length grid, 3 timings)
	Moves.run(sim, mv, rec?, err?): boolean          plays one move (false: no dig formed for a haul). rec (optional)
	    collects the inputs as an InputLog; err = { ax, ay (dig aim error), ex, ey (stroke end error), dr (release
	    shift in blocks), delay (blocks of waiting before the move) } for the noisy player
	Moves.resting(sim): boolean                     touching, slower than 0.5 studs/s
	Moves.hop(data, startCp, goal: Rest, opts?): Hop  beam search over move sequences (depth opts.depth = 3, beam
	    opts.beam = 6, time budget opts.budget = 60 s, opts.want = successes to collect, 1; opts.goalFn(sim) and
	    opts.distFn(sim) replace the rest goal, e.g. "dug in on the next knob"). Hop = { ok, moves (the
	    first win), wins = { moves }, closest = { x, y, dist }, tried, seconds }
	Moves.noisy(data, startCp, moves, goal, n, seed): { rate, ok, n, results }   the human version: 0.2 s (12 blocks)
	    before each move, dig point and stroke end off by Gaussian 0.3 studs, release +-6 blocks (0.1 s), re-aimed at
	    the same world point from wherever the chair really is
	Moves.noisyCorrect(data, startCp, moves, goal, n, seed, opts?)   the same, but it re-plans from where it really is
	    whenever its plan runs out short of the goal (0.2 s delay, at most 3 times): the fair human number. Back on its
	    start spot after a miss that didn't fall, it repeats the plan it knows; anywhere else it searches (4 s)
	A move with fly = true lets go at `release` and returns in the air (no settling); the next move is a catch
	(catch = true: HOLD is held while the tines sweep onto D, so it digs the moment it touches). The noisy players
	make a catch with no 0.2 s pause: the fly and the catch are one planned gesture
	Moves.startAt(data, rest, x?): (sim, cp)        a sim with the chair standing still on a rest, at the nearest
	    clear spot to x (default the middle)
]]

local Sim = require(script.Parent.Sim)
local Course = require(script.Parent.Course)
local Tuning = require(script.Parent.Tuning)

local Moves = {}

export type Move = { kind: string, dx: number, dy: number, nx: number, ny: number, ex: number, ey: number, n: number, release: number, fly: boolean?, catch: boolean? }

local function block(sim: any, ax: number, ay: number, hold: boolean, rec: any?)
	Sim.setInput(sim, ax, ay, hold)
	if rec then
		table.insert(rec.x, sim.pAimX)
		table.insert(rec.y, sim.pAimY)
		table.insert(rec.h, sim.pHold)
	end
	for _ = 1, Tuning.InputEvery do
		Sim.step(sim)
	end
end

function Moves.resting(sim: any): boolean
	return sim.chairTouch == 1 and sim.cvx * sim.cvx + sim.cvy * sim.cvy < 0.25
end

local function clampReach(x: number, y: number): (number, number)
	local l = math.sqrt(x * x + y * y)
	if l < Tuning.ReachMin then
		local f = Tuning.ReachMin / math.max(l, 1e-6)
		return x * f, y * f
	elseif l > Tuning.ReachMax then
		local f = Tuning.ReachMax / l
		return x * f, y * f
	end
	return x, y
end

function Moves.run(sim: any, mv: Move, rec: any?, err: { [string]: number }?): boolean
	local e = err or {}
	local hold = mv.kind == "haul"
	local ax0, ay0 = sim.aimX / Tuning.AimQuant, sim.aimY / Tuning.AimQuant
	for _ = 1, e.delay or 0 do
		block(sim, ax0, ay0, false, rec)
	end
	-- aim the tines at the world point (re-aimed from where the chair is now, every block)
	local tx, ty = mv.dx + (e.ax or 0), mv.dy + (e.ay or 0)
	-- a catch (in the air, after a fly) holds HOLD while it sweeps onto the surface: it digs the moment it touches
	local catch = mv.catch == true
	for b = 1, 10 do
		local f = b / 10
		local gx, gy = clampReach(tx - sim.cx, ty - sim.cy)
		block(sim, ax0 + (gx - ax0) * f, ay0 + (gy - ay0) * f, catch and b >= 2, rec)
		if catch and sim.dug == 1 then
			break
		end
	end
	if not (catch and sim.dug == 1) then
		for _ = 1, if catch then 8 else 4 do
			local gx, gy = clampReach(tx - mv.nx * 0.3 - sim.cx, ty - mv.ny * 0.3 - sim.cy)
			block(sim, gx, gy, hold, rec)
			if catch and sim.dug == 1 then
				break
			end
		end
	end
	if hold and sim.dug ~= 1 then
		return false
	end
	-- the stroke, from the current aim to E (polar, so it sweeps round the pivot like a wrist)
	local sx, sy = sim.aimX / Tuning.AimQuant, sim.aimY / Tuning.AimQuant
	local ex, ey = clampReach(mv.ex + (e.ex or 0), mv.ey + (e.ey or 0))
	local a0, l0 = math.atan2(sy, sx), math.sqrt(sx * sx + sy * sy)
	local a1, l1 = math.atan2(ey, ex), math.sqrt(ex * ex + ey * ey)
	local da = a1 - a0
	if da > math.pi then
		da -= 2 * math.pi
	elseif da < -math.pi then
		da += 2 * math.pi
	end
	local release = mv.release
	if release >= 0 then
		release = math.max(1, release + (e.dr or 0))
	end
	local last = math.max(mv.n, if release > 0 then release else 0)
	local lx, ly = ex, ey
	for b = 1, last do
		local f = math.min(1, b / mv.n)
		local a, l = a0 + da * f, l0 + (l1 - l0) * f
		lx, ly = l * math.cos(a), l * math.sin(a)
		block(sim, lx, ly, hold and (release < 0 or b < release), rec)
	end
	if mv.fly and release >= 0 then
		-- release and fly: no settling, the next move is a catch in the air
		return true
	end
	if hold and release == -2 then
		-- stay dug in (hanging): the next move lets go and digs somewhere new
		for _ = 1, 12 do
			block(sim, lx, ly, true, rec)
		end
		return sim.dug == 1
	end
	if hold and release == -1 then
		-- keep holding until the chair is still, then let go
		for _ = 1, 90 do
			block(sim, lx, ly, true, rec)
			if sim.cvx * sim.cvx + sim.cvy * sim.cvy < 0.25 then
				break
			end
		end
	end
	-- relax: the fork drifts back up to rest (0, 3) over 0.25 s, so it stops pushing the chair, then wait for it to settle
	for b = 1, 120 do
		local f = math.min(1, b / 15)
		block(sim, lx + (0 - lx) * f, ly + (3 - ly) * f, false, rec)
		if b > 15 and Moves.resting(sim) then
			for _ = 1, 6 do
				block(sim, 0, 3, false, rec)
			end
			break
		end
	end
	return true
end

-- surface points within reach of the pivot: { x, y, nx, ny, grip }
local function points(data: any, sim: any, spacing: number): { any }
	local out = {}
	local r = Tuning.ReachMax - 0.2
	for _, p in data.polys do
		local v = p.verts
		local m = #v // 2
		local kind = Tuning.Materials[p.mat] and Tuning.Materials[p.mat].kind
		local grip = (p.class == "grip" or p.class == "rot" or p.class == "spring" or p.class == "root") or (p.class == nil and kind ~= "slip")
		for k = 1, m do
			local k2 = k % m + 1
			local ax, ay, bx, by = v[2 * k - 1], v[2 * k], v[2 * k2 - 1], v[2 * k2]
			local ex, ey = bx - ax, by - ay
			local len = math.sqrt(ex * ex + ey * ey)
			local nx, ny = ey / len, -ex / len
			local n = math.max(1, math.floor(len / spacing))
			for s = 0, n do
				local x, y = ax + ex * (s + 0.5) / (n + 1), ay + ey * (s + 0.5) / (n + 1)
				local dx, dy = x - sim.cx, y - sim.cy
				local d = math.sqrt(dx * dx + dy * dy)
				-- facing the chair, in reach
				if d <= r and d >= Tuning.ReachMin and dx * nx + dy * ny < 0 then
					table.insert(out, { x = x, y = y, nx = nx, ny = ny, grip = grip })
				end
			end
		end
	end
	return out
end
Moves.points = points

function Moves.candidates(data: any, sim: any, opts: { [string]: any }?): { Move }
	local op = opts or {}
	local out = {}
	local angs = {}
	for a = -180, 179, op.angleStep or 45 do
		table.insert(angs, math.rad(a))
	end
	local flying = sim.dug == 0 and sim.chairTouch == 0
	local fly = op.fly ~= false
	for _, p in points(data, sim, op.spacing or 1.5) do
		if flying then
			-- in the air (after a fly): catch a grip point and haul, hang or vault from it
			if p.grip then
				for _, a in angs do
					for _, l in { 2.5, 5.5, 9 } do
						for _, tm in { { 10, 10 }, { 12, -1 }, { 12, -2 } } do
							table.insert(out, { kind = "haul", dx = p.x, dy = p.y, nx = p.nx, ny = p.ny, ex = l * math.cos(a), ey = l * math.sin(a), n = tm[1], release = tm[2], catch = true })
						end
					end
				end
			end
			continue
		end
		for _, kind in { "haul", "pogo" } do
			if kind == "pogo" and p.ny < 0.5 then
				continue -- pogo off floors and tops only
			end
			if kind == "haul" and not p.grip then
				continue
			end
			for _, a in angs do
				for _, l in { 2.5, 5.5, 9 } do
					for _, tm in { { 10, 10 }, { 20, 20 }, { 12, -1 }, { 12, -2 } } do
						if kind == "pogo" and tm[2] < 0 then
							continue
						end
						table.insert(out, { kind = kind, dx = p.x, dy = p.y, nx = p.nx, ny = p.ny, ex = l * math.cos(a), ey = l * math.sin(a), n = tm[1], release = tm[2] })
						if fly and tm[2] > 0 then
							table.insert(out, { kind = kind, dx = p.x, dy = p.y, nx = p.nx, ny = p.ny, ex = l * math.cos(a), ey = l * math.sin(a), n = tm[1], release = tm[2], fly = true })
						end
					end
				end
			end
		end
	end
	return out
end

function Moves.startAt(data: any, rest: any, x: number?): (any, { number })
	-- the nearest spot to x (default the middle) where the chair really stands still on this rest
	local want = x or (rest.x0 + rest.x1) / 2
	local start = table.clone(data)
	local firstSim, firstCp = nil, nil
	for k = 0, 24 do
		local off = (if k % 2 == 1 then 1 else -1) * math.ceil(k / 2) * 0.5
		local cx = want + off
		if cx < rest.x0 - 0.5 or cx > rest.x1 + 0.5 then
			continue
		end
		start.chair, start.aim = { x = cx, y = rest.y + Tuning.RestHeight }, { x = 0, y = 3 }
		local sim = Sim.new(start, { eaten = { 1, 2, 3, 4, 5, 6 } })
		for _ = 1, 30 do
			block(sim, 0, 3, false)
		end
		if not firstSim then
			firstSim, firstCp = sim, Sim.checkpoint(sim)
		end
		if math.abs(sim.cx - cx) < 0.2 and math.abs(sim.cy - (rest.y + Tuning.RestHeight)) < 0.3 and Moves.resting(sim) then
			return sim, Sim.checkpoint(sim)
		end
	end
	return firstSim, firstCp :: { number }
end

local function inGoal(sim: any, goal: any): boolean
	local b = Course.restBox(goal)
	return Moves.resting(sim) and sim.cx >= b.x0 and sim.cx <= b.x1 and sim.cy >= b.y0 and sim.cy <= b.y1
end
Moves.inGoal = inGoal

local function distTo(sim: any, goal: any): number
	local gx = math.clamp(sim.cx, goal.x0, goal.x1)
	local gy = goal.y + Tuning.RestHeight
	return math.sqrt((sim.cx - gx) ^ 2 + (sim.cy - gy) ^ 2)
end

local function newSim(data: any): any
	local start = table.clone(data)
	start.chair, start.aim = { x = 0, y = 10 }, { x = 0, y = 3 }
	return Sim.new(start, { eaten = { 1, 2, 3, 4, 5, 6 } })
end

function Moves.hop(data: any, startCp: { number }, goal: any, opts: { [string]: any }?): any
	local op = opts or {}
	local depth, beamW, budget = op.depth or 3, op.beam or 6, op.budget or 60
	local t0 = os.clock()
	local sim = newSim(data)
	local tried = 0
	local closest = { dist = math.huge, x = 0, y = 0 }
	local wins, want = {}, op.want or 1
	local beam = { { cp = startCp, moves = {}, score = -math.huge } }
	for _ = 1, depth do
		local next = {}
		local seen = {}
		for _, node in beam do
			Sim.restore(sim, node.cp)
			local cands = Moves.candidates(data, sim, op)
			for _, mv in cands do
				if os.clock() - t0 > budget then
					break
				end
				Sim.restore(sim, node.cp)
				tried += 1
				if not Moves.run(sim, mv) then
					continue
				end
				local d = if op.distFn then op.distFn(sim) else distTo(sim, goal)
				if d < closest.dist then
					closest = { dist = d, x = sim.cx, y = sim.cy }
				end
				local moves = table.clone(node.moves)
				table.insert(moves, mv)
				if (if op.goalFn then op.goalFn(sim) else inGoal(sim, goal)) then
					table.insert(wins, moves)
					if #wins >= want then
						return { ok = true, moves = wins[1], wins = wins, closest = closest, tried = tried, seconds = os.clock() - t0 }
					end
					continue
				end
				-- keep only states a person could act from: resting, dug in and still, or just let go of a fly (a catch next)
				local flying = mv.fly == true and sim.dug == 0 and sim.chairTouch == 0
				if flying and mv.catch then
					flying = false -- no fly straight after a catch that didn't hold
				end
				if Moves.resting(sim) or (sim.dug == 1 and sim.cvx * sim.cvx + sim.cvy * sim.cvy < 9) or flying then
					local key = if flying
						then string.format("f%d,%d,%d,%d", math.floor(sim.cx), math.floor(sim.cy), math.floor(sim.cvx / 4), math.floor(sim.cvy / 4))
						else string.format("%d,%d,%d", math.floor(sim.cx * 2), math.floor(sim.cy * 2), sim.dug)
					local score = -d + sim.cy * 0.05
					if not seen[key] or seen[key].score < score then
						local n = { cp = Sim.checkpoint(sim), moves = moves, score = score }
						if not seen[key] then
							table.insert(next, n)
						else
							next[table.find(next, seen[key]) :: number] = n
						end
						seen[key] = n
					end
				end
			end
			if op.yield then
				op.yield()
			end
		end
		table.sort(next, function(a, b)
			return a.score > b.score
		end)
		beam = {}
		for i = 1, math.min(beamW, #next) do
			beam[i] = next[i]
		end
		if #beam == 0 or os.clock() - t0 > budget then
			break
		end
	end
	if #wins > 0 then
		return { ok = true, moves = wins[1], wins = wins, closest = closest, tried = tried, seconds = os.clock() - t0 }
	end
	return { ok = false, moves = {}, wins = {}, closest = closest, tried = tried, seconds = os.clock() - t0 }
end

-- the moves as one input log from a checkpoint (what a client would send); true if it still reaches the goal
function Moves.record(data: any, startCp: { number }, moves: { Move }, goal: any): (boolean, any, { number })
	local sim = newSim(data)
	Sim.restore(sim, startCp)
	local rec = { start = 0, x = {}, y = {}, h = {} }
	for _, mv in moves do
		Moves.run(sim, mv, rec)
	end
	return inGoal(sim, goal), rec, Sim.checkpoint(sim)
end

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

function Moves.noisy(data: any, startCp: { number }, moves: { Move }, goal: any, n: number, seed: number): any
	local sim = newSim(data)
	local u, g = rng(seed)
	local res = { n = n, ok = 0, results = {} }
	for _ = 1, n do
		Sim.restore(sim, startCp)
		local ok = true
		for i, mv in moves do
			local err = {
				ax = g() * 0.3,
				ay = g() * 0.3,
				ex = g() * 0.3,
				ey = g() * 0.3,
				dr = math.floor(u() * 13) - 6,
				delay = if i > 1 and not moves[i - 1].fly then 12 else 0,
			}
			if not Moves.run(sim, mv, nil, err) then
				ok = false
				break
			end
		end
		for _ = 1, 60 do
			if not ok or Moves.resting(sim) then
				break
			end
			block(sim, sim.aimX / Tuning.AimQuant, sim.aimY / Tuning.AimQuant, false)
		end
		ok = ok and inGoal(sim, goal)
		if ok then
			res.ok += 1
		end
		local r = Course.restAt(data, sim.cx, sim.cy)
		table.insert(res.results, if ok then "ok" elseif r then r.id else string.format("(%.0f,%.0f)", sim.cx, sim.cy))
	end
	res.rate = res.ok / n
	return res
end

-- the correcting player: the same human error, but when its plan runs out short of the goal it looks at where it
-- really is and plans again from there (after the same 0.2 s), at most opts.replans = 3 times
function Moves.noisyCorrect(data: any, startCp: { number }, moves: { Move }, goal: any, n: number, seed: number, opts: { [string]: any }?): any
	local op = opts or {}
	local sim = newSim(data)
	local u, g = rng(seed)
	local res = { n = n, ok = 0, results = {}, replans = 0 }
	Sim.restore(sim, startCp)
	local startX, startY = sim.cx, sim.cy
	for _ = 1, n do
		Sim.restore(sim, startCp)
		local plan, i, replans, ok, first, prevFly = moves, 1, 0, false, true, false
		while true do
			local mv = plan[i]
			if not mv then
				if replans >= (op.replans or 3) then
					break
				end
				replans += 1
				if Moves.resting(sim) and math.abs(sim.cx - startX) < 2 and math.abs(sim.cy - startY) < 1 then
					-- back where it started (a miss that didn't fall): a person tries the move they know again
					plan, i = moves, 1
				else
					local cp = Sim.checkpoint(sim)
					local h = Moves.hop(data, cp, goal, { budget = op.replanBudget or 4, depth = 2, beam = 4, want = 1 })
					Sim.restore(sim, cp)
					if not h.ok then
						break
					end
					plan, i = h.moves, 1
				end
				mv = plan[1]
			end
			local err = { ax = g() * 0.3, ay = g() * 0.3, ex = g() * 0.3, ey = g() * 0.3, dr = math.floor(u() * 13) - 6, delay = if first or prevFly then 0 else 12 }
			first = false
			i += 1
			Moves.run(sim, mv, nil, err)
			prevFly = mv.fly == true and sim.dug == 0 and sim.chairTouch == 0
			for _ = 1, if prevFly then 0 else 60 do
				if Moves.resting(sim) or sim.dug == 1 then
					break
				end
				block(sim, sim.aimX / Tuning.AimQuant, sim.aimY / Tuning.AimQuant, false)
			end
			if inGoal(sim, goal) then
				ok = true
				break
			end
			if sim.cy < startY - 3 and Moves.resting(sim) then
				break -- fell below where it started: that's a fall, not a hop
			end
		end
		res.replans += replans / n
		if ok then
			res.ok += 1
		end
		local r = Course.restAt(data, sim.cx, sim.cy)
		table.insert(res.results, if ok then "ok" elseif r then r.id else string.format("(%.0f,%.0f)", sim.cx, sim.cy))
	end
	res.rate = res.ok / n
	return res
end

return Moves
