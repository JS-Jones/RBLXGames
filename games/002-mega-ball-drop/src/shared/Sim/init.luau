--!strict
--!native
--!optimize 2
--[[
	Sim: the pure, deterministic 2D drop sim (contract §1.1, §4.2, §6; adapted from 001's Sim + Sim/Collide).
	Owner: gameplay-engineer. No services, no clocks. Its only randomness is a Random seeded by DropParams.seed.

	Sim.drop(layout, cfg, p: DropParams): BallPath
		One ball from its deck spawn to a bin. Fixed step cfg.Sim.Step with EXACT ballistic integration
		(p += v dt + a dt^2 / 2). Records an event at every contact (post-response state), so a client rebuilds the
		position analytically between events (Motion.sample). Sustained contact (rolling) records contact Key frames
		(kind 11, id 0) at cfg.Sim.KeyHz; the first free step after contact records an anchor Key (kind 11, id 1).
		Steering (tutorial) changes ax only at SteerHz ticks, each recorded as an anchor Key, so paths stay exact.
	Sim.compiled(layout, cfg): Collide.Broadphase   cached per layout table
	Sim.Kinds   { Spawn 1, Peg 2, Wall 3, Kicker 4, RingPass 5, CupRim 6, Jackpot 7, Land 8, Nudge 9, Settle 10, Key 11, Kicked 12 }

	DropParams = { deck, x, t0, seed, goldEligible,
		ring: { laneX, width } | workspace-style attrs { RingLane, RingNextLane, RingMoveAt, RingWidth } | nil,
		cup: { x0, dir, speed, t0 } | attrs { CupT0, CupX0, CupDir, CupSpeed, CupNextAt?, CupNextSpeed? } | nil,
		upgrades?, steer: Steer?, jackpotChance: number? (default Config.Cup.OpenChance[deck]) }
	Steer = { ringX: number?, targetX: number?, targetCup: boolean?, accel: number }
	BallPath = { events, bin, landT, hits, gold, jackpot, nearMiss, nudges, settled, out, ringT? }
	Rules: only gold balls collide with the cup; a gold ball whose centre is inside the opening below
	cfg.Cup.JackpotY rolls the cup's open chance: success = JACKPOT, failure = a Kicked event (kind 12: up KickUp,
	+-KickSide sideways, the cup no longer collides) and the ball lands normally (gold x3, kicked = true); a rim touch without a jackpot is a near miss. Stuck (speed < StuckSpeed) for
	NudgeAt s -> a Nudge; alive at SettleAt s (or at the MaxEvents cap) -> Settle into the nearest bin.
]]

local Collide = require(script.Collide)
local Motion = require(script.Parent.Motion)

local Sim = {}

Sim.Kinds = { Spawn = 1, Peg = 2, Wall = 3, Kicker = 4, RingPass = 5, CupRim = 6, Jackpot = 7, Land = 8, Nudge = 9, Settle = 10, Key = 11, Kicked = 12 }
local K = Sim.Kinds

export type PathEvent = Motion.PathEvent
export type Steer = { ringX: number?, targetX: number?, targetCup: boolean?, accel: number }
export type DropParams = {
	deck: number,
	x: number,
	t0: number,
	seed: number,
	goldEligible: boolean,
	ring: { [string]: any }?,
	cup: { [string]: any }?,
	upgrades: { [string]: number }?,
	steer: Steer?,
	jackpotChance: number?,
}
export type BallPath = {
	events: { PathEvent },
	bin: number,
	landT: number,
	hits: number,
	gold: boolean,
	jackpot: boolean,
	nearMiss: boolean,
	nudges: number,
	settled: boolean,
	kicked: boolean,
	out: boolean,
	ringT: number?,
}

local cache: { [any]: Collide.Broadphase } = setmetatable({}, { __mode = "k" }) :: any

function Sim.compiled(layout: any, cfg: any): Collide.Broadphase
	local bp = cache[layout]
	if not bp then
		bp = Collide.compile(layout, cfg.Sim.Restitution)
		cache[layout] = bp
	end
	return bp
end

local function ringFn(ring: { [string]: any }?): ((number) -> (number?, number))?
	if not ring then
		return nil
	end
	if type(ring.laneX) == "number" then
		local lx, w = ring.laneX, ring.width or 9
		return function(_t: number): (number?, number)
			return lx, w
		end
	end
	return function(t: number): (number?, number)
		return Motion.ringAt(ring, t)
	end
end

local function cupFn(cup: { [string]: any }?): ((number) -> number)?
	if not cup then
		return nil
	end
	if type(cup.x0) == "number" then
		local t0, x0, dir, speed = cup.t0 or 0, cup.x0, cup.dir or 1, cup.speed or 2.4
		return function(t: number): number
			return Motion.cupX(t0, x0, dir, speed, t)
		end
	end
	return function(t: number): number
		return Motion.cupAt(cup, t)
	end
end

function Sim.drop(layout: any, cfg: any, p: DropParams): BallPath
	local S = cfg.Sim
	local bp = Sim.compiled(layout, cfg)
	local rng = Random.new(p.seed)
	local R = cfg.Ball.Radius
	local G = S.Gravity
	local DT = S.Step
	local HALF_G_DT2 = 0.5 * G * DT * DT
	local deckCfg = cfg.Decks[p.deck] or cfg.Decks[1]
	local landY = cfg.Bins.LandY
	local ringY = cfg.Ring.Y
	local C = cfg.Cup
	local maxSpeed = S.MaxSpeed
	local bounceMin = S.BounceMin
	local keyGap = 1 / S.KeyHz
	local maxEvents = S.MaxEvents
	local jitter = S.PegJitter
	local cupE = S.Restitution.Cup
	local pegKeep = S.PegKeep
	local split = S.Split
	local candidates = Collide.candidates
	local recDistance = Collide.recDistance

	local x = math.clamp(p.x, cfg.Rail.XMin, cfg.Rail.XMax)
	local y = deckCfg.SpawnY
	local vx = (rng:NextNumber() * 2 - 1) * S.SpawnJitter
	local vy = 0
	local ax = 0
	local t = 0
	local t0 = p.t0
	local ring = ringFn(p.ring)
	local cup = cupFn(p.cup)
	local steer = p.steer

	local events: { PathEvent } = {}
	local path: BallPath = {
		events = events,
		bin = 6,
		landT = 0,
		hits = 0,
		gold = false,
		jackpot = false,
		nearMiss = false,
		nudges = 0,
		settled = false,
		kicked = false,
		out = false,
		ringT = nil,
	}
	local analytic = true
	local lastEvT = 0
	local lastHit: { [number]: number } = {}
	local stuckT = 0
	local nextSteer = 0
	local goldEligible = p.goldEligible
	local ringPassed = false
	local minY = y
	local cupLive = true
	local jackpotChance = p.jackpotChance or (C.OpenChance[p.deck] or 1)
	local freeSteps = 0
	local progressT = 0

	local function emit(kind: number, id: number)
		table.insert(events, { t = t, x = x, y = y, vx = vx, vy = vy, ax = ax, kind = kind, id = id })
		lastEvT = t
		analytic = not (kind == K.Key and id == 0)
	end

	local function finish(kind: number)
		path.bin = layout.binAt(x)
		emit(kind, path.bin)
		path.landT = t
	end

	emit(K.Spawn, p.deck)

	while true do
		-- steering (tutorial only): ax changes only on SteerHz ticks
		if steer and t >= nextSteer then
			nextSteer = t + 1 / S.SteerHz
			local target: number? = nil
			if steer.ringX and not ringPassed and y > ringY then
				target = steer.ringX
			elseif steer.targetCup and cup then
				local dy = math.max(0, y - C.Y)
				local tf = (vy + math.sqrt(vy * vy + 2 * G * dy)) / G
				target = cup(t0 + t + tf)
			elseif steer.targetX then
				target = steer.targetX
			end
			local newAx = 0
			if target then
				local dy = math.max(0, y - (if steer.ringX and not ringPassed then ringY else C.Y))
				local tf = math.max(0.25, (vy + math.sqrt(vy * vy + 2 * G * dy)) / G)
				local want = (target - x) / tf
				newAx = math.clamp((want - vx) * 5, -steer.accel, steer.accel)
				newAx = math.floor(newAx * 2 + 0.5) / 2
			end
			if math.abs(newAx - ax) > 0.25 then
				ax = newAx
				if analytic then
					emit(K.Key, 1)
				end
			end
		end

		-- exact ballistic step
		local prevY = y
		x += vx * DT + 0.5 * ax * DT * DT
		y += vy * DT - HALF_G_DT2
		vx += ax * DT
		vy -= G * DT
		t += DT

		-- Gold Ring (crossing y = Ring.Y going down)
		if not ringPassed and prevY >= ringY and y < ringY then
			ringPassed = true
			if ring then
				local lx, w = ring(t0 + t)
				if lx and math.abs(x - lx) <= w / 2 then
					path.ringT = t
					if goldEligible then
						path.gold = true
						emit(K.RingPass, 1)
					else
						emit(K.RingPass, 0)
					end
				end
			end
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
				if pen > 0 then
					x += nx * pen
					y += ny * pen
					contact = true
					-- never balance on a peg top: tip a nearly-still ball off to one side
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
							-- peg friction: keep only part of the tangential speed on a real bounce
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
			if path.gold and cup and cupLive then
				local cx = cup(t0 + t)
				for side = -1, 1, 2 do
					local wx = cx + side * (C.Opening / 2 + C.WallRadius)
					local d, nx, ny = Collide.capsule(wx, C.WallBottom, wx, C.WallTop, C.WallRadius, x, y)
					local pen = R - d
					if pen > 0 then
						x += nx * pen
						y += ny * pen
						contact = true
						path.nearMiss = true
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

		-- jackpot: a gold ball's centre inside the cup opening, below JackpotY
		if path.gold and cup and cupLive then
			local cx = cup(t0 + t)
			if math.abs(x - cx) < C.Opening / 2 and y < C.JackpotY and y > C.WallBottom - R then
				if rng:NextNumber() < jackpotChance then
					path.jackpot = true
					path.nearMiss = false
					emit(K.Jackpot, layout.binAt(x))
					finish(K.Land)
					break
				end
				-- the open roll failed: the cup kicks the ball out (it still lands gold, x3) - "SO CLOSE!"
				cupLive = false
				path.kicked = true
				path.nearMiss = true
				vx = (rng:NextNumber() * 2 - 1) * C.KickSide
				vy = C.KickUp
				emit(K.Kicked, 0)
			end
		end

		-- events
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
						-- the Plinko split: a bounce off a peg's top half leaves left or right 50/50
						local side = if rng:NextNumber() < 0.5 then -1 else 1
						vx = side * (split.VxMin + rng:NextNumber() * (split.VxMax - split.VxMin))
						vy = math.max(vy, 0)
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
			-- free again: anchor the parabola only after a few contact-free steps (no key spam on grazing contact)
			freeSteps += 1
			if freeSteps >= 3 then
				emit(K.Key, 1)
			end
		end
		if contact then
			freeSteps = 0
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

		-- stuck handling: slow for NudgeAt s, or no new low point for NoProgress s (rocking in a pocket)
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
	return path
end

return Sim
