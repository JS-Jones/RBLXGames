--!strict
--!native
--!optimize 2
--[[
	Sim rev 4: the pure, deterministic 2D drop sim (contract §1.1-§1.5; adapted from 001's Sim + Sim/Collide).
	Owner: gameplay-engineer. No services, no clocks. Its only randomness is a Random seeded by DropParams.seed.

	Sim.drop(layout, cfg, p: DropParams): BallPath
		One ball from its floor's spawn to a bin. Fixed step cfg.Sim.Step with EXACT integration. An event at every
		contact (post-response state), so a client rebuilds the position analytically between events (Motion.sample).
		Sustained contact records contact Keys (kind 11, id 0) at KeyHz; the first free steps after contact record an
		anchor Key (kind 11, id 1). In free flight vy is capped at -MaxFall: a Cruise event (kind 12) starts a straight,
		gravity-free segment that lasts until the next contact. Steering changes ax only at SteerHz ticks, each an
		anchor (Key 1, or Cruise while cruising), so paths stay exact.
		Rings: the first downward crossing of each ring k <= floor records a RingPass MARKER (kind 5; id = k threaded,
		100 + k missed). Markers never start a segment, so they can be re-scored without touching the path.
	Sim.rescore(path, t0, machine, reach): BallPath   a copy with every RingPass re-tested against `machine`
	Sim.compiled(layout, cfg): Collide.Broadphase      cached per layout table
	Sim.Kinds   { Spawn 1, Peg 2, Wall 3, Kicker 4, RingPass 5, CupRim 6, Jackpot 7, Land 8, Nudge 9, Settle 10, Key 11, Cruise 12 }

	DropParams = { floor, x, t0, seed, reach?, machine? (workspace-style attrs; nil = defaults), jackpot? (this ball
		is the jackpot ball: the cup collides with it and its opening catches it), steer? }
	Steer = { ring: number?, targetX: number?, targetCup: boolean?, below: number?, accel: number }
		ring: aim at ring k (predicted at the crossing) until it is crossed; then targetCup / targetX, but only once
		the ball is below `below` (if given).
	BallPath = { events, bin, landT, landX, hits, rings, ringMask, gold, jackpot, nearMiss, nudges, settled, out,
		rimT (s after t0 when the centre first dropped below the cup rim + radius), cruise (s spent cruising) }
	Stuck (speed < StuckSpeed) for NudgeAt s -> a Nudge; alive at SettleAt s (or at the MaxEvents cap) -> Settle.
]]

local Collide = require(script.Collide)
local Motion = require(script.Parent.Motion)

local Sim = {}

Sim.Kinds = { Spawn = 1, Peg = 2, Wall = 3, Kicker = 4, RingPass = 5, CupRim = 6, Jackpot = 7, Land = 8, Nudge = 9, Settle = 10, Key = 11, Cruise = 12 }
local K = Sim.Kinds
Sim.MissBase = 100

export type PathEvent = Motion.PathEvent
export type Steer = { ring: number?, targetX: number?, targetCup: boolean?, below: number?, accel: number }
export type DropParams = {
	floor: number,
	x: number,
	t0: number,
	seed: number,
	reach: number?,
	machine: { [string]: any }?,
	jackpot: boolean?,
	steer: Steer?,
}
export type BallPath = {
	events: { PathEvent },
	bin: number,
	landT: number,
	landX: number,
	hits: number,
	rings: number,
	ringMask: number,
	gold: boolean,
	jackpot: boolean,
	nearMiss: boolean,
	nudges: number,
	settled: boolean,
	out: boolean,
	rimT: number,
	cruise: number,
}

local EMPTY_ATTRS: { [string]: any } = {}
local cache: { [any]: Collide.Broadphase } = setmetatable({}, { __mode = "k" }) :: any

function Sim.compiled(layout: any, cfg: any): Collide.Broadphase
	local bp = cache[layout]
	if not bp then
		bp = Collide.compile(layout, cfg.Sim.Restitution)
		cache[layout] = bp
	end
	return bp
end

function Sim.drop(layout: any, cfg: any, p: DropParams): BallPath
	local S = cfg.Sim
	local bp = Sim.compiled(layout, cfg)
	local rng = Random.new(p.seed)
	local R = cfg.Ball.Radius
	local G = S.Gravity
	local DT = S.Step
	local HALF_G_DT2 = 0.5 * G * DT * DT
	local floor = math.clamp(p.floor, 1, #cfg.Floors)
	local landY = cfg.Bins.LandY
	local C = cfg.Cup
	local maxSpeed = S.MaxSpeed
	local maxFall = S.MaxFall
	local bounceMin = S.BounceMin
	local keyGap = 1 / S.KeyHz
	local maxEvents = S.MaxEvents
	local jitter = S.PegJitter
	local cupE = S.Restitution.Cup
	local pegKeep = S.PegKeep
	local split = S.Split
	local candidates = Collide.candidates
	local recDistance = Collide.recDistance
	local m = p.machine or EMPTY_ATTRS
	local reach = p.reach or 0
	local t0 = p.t0
	local steer = p.steer
	local isJackpot = p.jackpot == true
	local rimY = C.WallTop + R

	local ringY: { number } = table.create(floor)
	local ringDone: { boolean } = table.create(floor, false)
	for k = 1, floor do
		ringY[k] = layout.Rings[k].y
	end

	local x = math.clamp(p.x, cfg.Rail.XMin, cfg.Rail.XMax)
	local y = cfg.Floors[floor].SpawnY
	local vx = (rng:NextNumber() * 2 - 1) * S.SpawnJitter
	local vy = 0
	local ax = 0
	local t = 0

	local events: { PathEvent } = {}
	local path: BallPath = {
		events = events,
		bin = 6,
		landT = 0,
		landX = 0,
		hits = 0,
		rings = 0,
		ringMask = 0,
		gold = false,
		jackpot = false,
		nearMiss = false,
		nudges = 0,
		settled = false,
		out = false,
		rimT = 0,
		cruise = 0,
	}
	local analytic = true
	local cruising = false
	local lastEvT = 0
	local lastHit: { [number]: number } = {}
	local ghost: { [number]: number } = {} -- shaft pegs ignore the ball briefly after a split (no chatter on the peg top)
	local stuckT = 0
	local nextSteer = 0
	local minY = y
	local freeSteps = 0
	local progressT = 0

	local function emit(kind: number, id: number)
		table.insert(events, { t = t, x = x, y = y, vx = vx, vy = vy, ax = ax, kind = kind, id = id })
		lastEvT = t
		analytic = not (kind == K.Key and id == 0)
		cruising = kind == K.Cruise
	end

	local function marker(id: number)
		table.insert(events, { t = t, x = x, y = y, vx = vx, vy = vy, ax = ax, kind = K.RingPass, id = id })
	end

	local function finish(kind: number)
		path.bin = layout.binAt(x)
		path.landX = x
		emit(kind, path.bin)
		path.landT = t
	end

	-- time for a ball at height y0 (vy) to fall to height y1 (a ballistic estimate capped by MaxFall)
	local function fallTime(y0: number, vy0: number, y1: number): number
		local dy = math.max(0, y0 - y1)
		local tf = (vy0 + math.sqrt(vy0 * vy0 + 2 * G * dy)) / G
		return math.max(0.05, math.max(tf, dy / maxFall * 0.8))
	end

	emit(K.Spawn, floor)

	while true do
		-- steering: ax changes only on SteerHz ticks
		if steer and t >= nextSteer then
			nextSteer = t + 1 / S.SteerHz
			local target: number? = nil
			local ty = 0
			local rk = steer.ring
			if rk and rk <= floor and not ringDone[rk] and y > ringY[rk] then
				ty = ringY[rk]
				target = Motion.ringX(rk, Motion.tau(m, t0 + t + fallTime(y, vy, ty)))
			elseif steer.below == nil or y < steer.below then
				if steer.targetCup then
					ty = C.Y
					target = Motion.cupX(m, t0 + t + fallTime(y, vy, ty))
				elseif steer.targetX then
					ty = landY
					target = steer.targetX
				end
			end
			local newAx = 0
			if target then
				local tf = math.max(0.25, fallTime(y, vy, ty))
				local want = (target - x) / tf
				newAx = math.clamp((want - vx) * 5, -steer.accel, steer.accel)
				newAx = math.floor(newAx * 2 + 0.5) / 2
			end
			if math.abs(newAx - ax) > 0.25 then
				ax = newAx
				if cruising then
					emit(K.Cruise, 1)
				elseif analytic then
					emit(K.Key, 1)
				end
			end
		end

		-- exact step (gravity-free while cruising)
		local prevY = y
		x += vx * DT + 0.5 * ax * DT * DT
		vx += ax * DT
		if cruising then
			y += vy * DT
			path.cruise += DT
		else
			y += vy * DT - HALF_G_DT2
			vy -= G * DT
		end
		t += DT

		-- rings: the first downward crossing of each ring's y
		for k = 1, floor do
			if not ringDone[k] then
				local ry = ringY[k]
				if prevY >= ry and y < ry then
					ringDone[k] = true
					if Motion.ringHit(m, k, t0 + t, x, reach) then
						path.rings += 1
						path.ringMask = bit32.bor(path.ringMask, bit32.lshift(1, k - 1))
						marker(k)
					else
						marker(Sim.MissBase + k)
					end
				end
			end
		end
		if path.rimT == 0 and prevY >= rimY and y < rimY then
			path.rimT = t
		end

		if y < landY then
			finish(K.Land)
			break
		end

		-- collisions
		local contact = false
		local bestVn = 0
		local bestRec: Collide.Rec? = nil
		local bestNy = 0
		local cupHit = false
		local cands = candidates(bp, x, y)
		for _ = 1, 2 do
			for i = 1, #cands do
				local rec = cands[i]
				local d, nx, ny = recDistance(rec, x, y)
				local pen = R - d
				local g = ghost[rec.id]
				if g then
					-- ignored until the window ends AND the ball has separated (no push-out jump)
					if t < g or pen > 0 then
						pen = 0
					else
						ghost[rec.id] = nil
					end
				end
				if pen > 0 then
					x += nx * pen
					y += ny * pen
					contact = true
					if rec.t == 2 and ny > S.TipNormal and math.abs(vx) < S.TipSpeed then
						local side = if x >= rec.ax then 1 else -1
						if math.abs(x - rec.ax) < split.TipCentre then
							side = if rng:NextNumber() < 0.5 then -1 else 1
						end
						vx = side * S.TipSpeed * (1 + rng:NextNumber())
					end
					local vn = vx * nx + vy * ny
					if vn < 0 then
						local e = rec.e
						if -vn < bounceMin then
							e = 0
						end
						vx -= (1 + e) * vn * nx
						vy -= (1 + e) * vn * ny
						if rec.t == 2 and e > 0 then
							local vn2 = vx * nx + vy * ny
							local tx, ty = vx - vn2 * nx, vy - vn2 * ny
							vx, vy = vn2 * nx + tx * pegKeep, vn2 * ny + ty * pegKeep
						end
						if -vn > bestVn then
							bestVn = -vn
							bestRec = rec
							bestNy = ny
						end
					end
				end
			end
			if isJackpot then
				local cx = Motion.cupX(m, t0 + t)
				for side = -1, 1, 2 do
					local wx = cx + side * (C.Opening / 2 + C.WallRadius)
					local d, nx, ny = Collide.capsule(wx, C.WallBottom, wx, C.WallTop, C.WallRadius, x, y)
					local pen = R - d
					if pen > 0 then
						x += nx * pen
						y += ny * pen
						contact = true
						local vn = vx * nx + vy * ny
						if -vn >= bounceMin then
							cupHit = true
						end
						if vn < 0 then
							local e = if -vn < bounceMin then 0 else cupE
							vx -= (1 + e) * vn * nx
							vy -= (1 + e) * vn * ny
						end
					end
				end
			end
		end

		-- the jackpot ball's centre inside the cup opening, below JackpotY
		if isJackpot then
			local cx = Motion.cupX(m, t0 + t)
			if math.abs(x - cx) < C.Opening / 2 and y < C.JackpotY and y > C.WallBottom - R then
				path.jackpot = true
				emit(K.Jackpot, layout.binAt(x))
				path.bin = layout.binAt(x)
				path.landX = x
				path.landT = t
				break
			end
		end

		if contact then
			cruising = false
		end
		if bestRec or cupHit then
			local sp = math.sqrt(vx * vx + vy * vy)
			if sp > maxSpeed then
				vx *= maxSpeed / sp
				vy *= maxSpeed / sp
			end
		end
		if cupHit then
			emit(K.CupRim, 0)
		elseif bestRec and bestVn >= bounceMin then
			local rec = bestRec :: Collide.Rec
			local kind = K.Wall
			if rec.kind == 1 or rec.kind == 2 then
				if rec.kind == 1 then
					if bestNy > split.MinNy then
						local side = if rng:NextNumber() < 0.5 then -1 else 1
						if y > split.ShaftAbove then
							vx = side * (split.ShaftVxMin + rng:NextNumber() * (split.ShaftVxMax - split.ShaftVxMin))
							-- shaft pegs: a glancing kick that keeps part of the fall speed (falls stay <= 10 s)
							vy = -split.ShaftKeep * bestVn
							ghost[rec.id] = t + split.ShaftGhost
						else
							vx = side * (split.VxMin + rng:NextNumber() * (split.VxMax - split.VxMin))
							vy = math.max(vy, 0)
						end
					elseif jitter > 0 then
						local a = (rng:NextNumber() * 2 - 1) * jitter
						local c, s = math.cos(a), math.sin(a)
						vx, vy = vx * c - vy * s, vx * s + vy * c
					end
				end
				local last = lastHit[rec.id]
				if last == nil or t - last >= S.HitCooldown then
					lastHit[rec.id] = t
					path.hits += 1
					kind = if rec.kind == 1 then K.Peg else K.Kicker
				end
			end
			emit(kind, rec.id)
		elseif contact then
			if analytic or t - lastEvT >= (if #events > S.KeySlowAfter then keyGap * 2 else keyGap) then
				emit(K.Key, 0)
			end
		elseif not analytic then
			freeSteps += 1
			if freeSteps >= 3 then
				emit(K.Key, 1)
			end
		end
		if contact then
			freeSteps = 0
		elseif not cruising and vy < -maxFall then
			-- terminal speed: a straight, gravity-free segment from here
			vy = -maxFall
			emit(K.Cruise, 0)
		end

		-- out of the board (never expected): settle where it is
		if x ~= x or y ~= y or x < layout.Board.XMin - 1 or x > layout.Board.XMax + 1 or y > layout.Board.YMax + 15 then
			x = if x ~= x then 0 else math.clamp(x, -50, 50)
			y = if y ~= y then landY else math.clamp(y, landY, layout.Board.YMax)
			path.out = true
			path.settled = true
			finish(K.Settle)
			break
		end

		-- stuck handling
		if y < minY - 1 then
			minY = y
			progressT = t
		end
		local speed = math.sqrt(vx * vx + vy * vy)
		if t - progressT >= S.NoProgress then
			progressT = t
			stuckT = S.NudgeAt
		end
		if speed < S.StuckSpeed or stuckT >= S.NudgeAt then
			stuckT += DT
			if stuckT >= S.NudgeAt then
				stuckT = 0
				local side = if rng:NextNumber() < 0.5 then -1 else 1
				vx = side * S.NudgeSpeed * 0.7
				vy = S.NudgeSpeed * 0.5
				path.nudges += 1
				emit(K.Nudge, 0)
			end
		else
			stuckT = 0
		end
		if t >= S.SettleAt or #events >= maxEvents - 1 then
			path.settled = true
			finish(K.Settle)
			break
		end
	end
	path.gold = path.rings > 0
	if path.gold and not path.jackpot and p.machine then
		local cx = Motion.cupX(m, t0 + path.landT)
		path.nearMiss = math.abs(path.landX - cx) <= C.NearMiss
	end
	return path
end

-- Re-test every RingPass marker against new machine attributes (Ring Slow). The path itself is unchanged.
function Sim.rescore(path: BallPath, t0: number, machine: { [string]: any }, reach: number?): BallPath
	local out = table.clone(path)
	local evs = table.create(#path.events)
	out.rings = 0
	out.ringMask = 0
	for i, e in path.events do
		if e.kind == K.RingPass then
			local k = if e.id > Sim.MissBase then e.id - Sim.MissBase else e.id
			local hit = Motion.ringHit(machine, k, t0 + e.t, e.x, reach)
			local ne = table.clone(e)
			ne.id = if hit then k else Sim.MissBase + k
			if hit then
				out.rings += 1
				out.ringMask = bit32.bor(out.ringMask, bit32.lshift(1, k - 1))
			end
			evs[i] = ne
		else
			evs[i] = e
		end
	end
	out.events = evs
	out.gold = out.rings > 0
	return out
end

return Sim
