--!strict
--!native
--!optimize 2
--[[
	Sim (Rock Tycoon fork of game 002's Sim rev 4; owner: gameplay-engineer; contract §1.2, §2.3). The pure,
	deterministic 2D drop sim. No services, no clocks. Its only randomness is a Random seeded by DropParams.seed.
	Cut from 002: gem rings (RingPass markers), the jackpot cup and its dash, ring/cup steering, near misses, the home
	ring, Sim.rescore. Kept byte-for-byte: integration, collisions, elements, Splitter children, Keys/Cruise,
	Nudge/Settle (tests/10_ge_golden.luau checks identical events against 002 on the same layout).

	Sim.drop(layout, cfg, p: DropParams): BallPath
		One ball from the ledge (cfg.Drop.SpawnY, x clamped to cfg.Drop.XMin..XMax) to a bin. Fixed step cfg.Sim.Step
		with EXACT integration; an event at every contact (post-response state), so clients rebuild the position
		analytically between events (Motion.sample). Contact Keys (kind 11, id 0) at KeyHz; anchor Keys (kind 11,
		id 1); Cruise (kind 12) = a straight gravity-free segment at terminal speed.
	Sim.compiled(layout, cfg): Collide.Broadphase      cached per layout table
	Sim.Kinds   { Spawn 1 (id 1), Peg 2, Wall 3, Kicker 4, (5-7 reserved: 002 rings/cup), Land 8 (id = bin), Nudge 9,
	              Settle 10, Key 11, Cruise 12, Bumper 13, Spinner 14, BouncePad 15, Split 16, Portal 17, CometPeg 18,
	              VortexIn 19, VortexOut 20, GoldPeg 21 }   (element ids = the slot id)
	Elements (Layout slots, Config.Elements; static): Bumper = fixed-speed kick along the normal; Spinner = sideways
		fling; BouncePad = launch; GoldPeg / CometPeg = pegs (Comet: path.comet); Splitter = once per ball, never on a
		child: path.split = the child's start snapshot (vx mirrored; inherits pts, hits, comet, portal, vortex); Portal =
		trigger, teleport below the exit (rev 2: vx 0, path.portal); Vortex = trigger, hold Hold s then release down
		(rev 2: once per ball, path.vortex; a second vortex lets it through). 15 bins: path.jackpot when the landing x
		is within layout.cup.Catch of layout.cupX(t0 + t) (the drifting x100 cup). Scripted kicks <= MaxKicks per ball.
	DropParams = { x, t0, seed, steer?: { targetX, below?, accel }, from?: { t, x, y, vx, vy, pts, hits, comet, id } }
	BallPath = { events, bin, landT, landX, hits, pts, comet, portal, vortex, jackpot, nudges, settled, out, cruise, child,
	             split? }
	cfg.Sim.AirDrag = { Below, Every, Keep, Stop } (005, nil = off; needs layout.LowY): below the lowest peg row vx *= Keep
	every Every s (an anchor Key / Cruise event each), 0 under Stop.
	cfg.Sim.VxCap / ElCap (005, nil = 002's behaviour): |vx| cap after a counted bounce off a peg/kicker / an element.
	Stuck (speed < StuckSpeed) for NudgeAt s -> a Nudge; alive at SettleAt s (or at the MaxEvents cap) -> Settle.
]]

local Collide = require(script.Collide)

local Sim = {}

Sim.Kinds = {
	Spawn = 1, Peg = 2, Wall = 3, Kicker = 4, RingPass = 5, CupRim = 6, Jackpot = 7, Land = 8, Nudge = 9, Settle = 10, Key = 11, Cruise = 12,
	Bumper = 13, Spinner = 14, BouncePad = 15, Split = 16, Portal = 17, CometPeg = 18, VortexIn = 19, VortexOut = 20, GoldPeg = 21,
}
local K = Sim.Kinds
local EL = Collide.El
-- Collide.El code -> the event kind of a counted hit
local EL_KIND = {
	[EL.Peg] = K.Peg, [EL.Bumper] = K.Bumper, [EL.Spinner] = K.Spinner, [EL.BouncePad] = K.BouncePad,
	[EL.GoldPeg] = K.GoldPeg, [EL.Splitter] = K.Split, [EL.CometPeg] = K.CometPeg,
}

export type PathEvent = { t: number, x: number, y: number, vx: number, vy: number, ax: number, kind: number, id: number }
export type Steer = { targetX: number?, below: number?, accel: number }
export type DropParams = {
	x: number,
	t0: number,
	seed: number,
	steer: Steer?,
	from: { [string]: any }?,
}
export type BallPath = {
	events: { PathEvent },
	bin: number,
	landT: number,
	landX: number,
	hits: number,
	nudges: number,
	settled: boolean,
	out: boolean,
	cruise: number,
	pts: number,
	comet: boolean,
	portal: boolean,
	vortex: boolean,
	jackpot: boolean,
	child: boolean,
	split: { [string]: any }?,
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

function Sim.drop(layout: any, cfg: any, p: DropParams): BallPath
	local S = cfg.Sim
	local bp = Sim.compiled(layout, cfg)
	local rng = Random.new(p.seed)
	local R = cfg.Ball.Radius
	local G = S.Gravity
	local DT = S.Step
	local HALF_G_DT2 = 0.5 * G * DT * DT
	local landY = cfg.Bins.LandY
	local maxSpeed = S.MaxSpeed
	local maxFall = S.MaxFall
	local bounceMin = S.BounceMin
	local keyGap = 1 / S.KeyHz
	local maxEvents = S.MaxEvents
	local jitter = S.PegJitter
	local pegKeep = S.PegKeep
	local split = S.Split
	local vxCap: number? = S.VxCap
	local drag = S.AirDrag
	local dragY: number? = if drag and layout.LowY then layout.LowY - drag.Below else nil
	local nextDrag = 0
	local elCap: number? = S.ElCap
	local candidates = Collide.candidates
	local recDistance = Collide.recDistance
	local steer = p.steer

	local from = p.from
	local x = math.clamp(p.x, cfg.Drop.XMin, cfg.Drop.XMax)
	local y = cfg.Drop.SpawnY
	local vx = (rng:NextNumber() * 2 - 1) * S.SpawnJitter
	local vy = 0
	local ax = 0
	local t = 0
	local E = cfg.Elements
	if from then
		x, y, vx, vy, t = from.x, from.y, from.vx, from.vy, from.t
	end

	local events: { PathEvent } = {}
	local path: BallPath = {
		events = events,
		bin = 6,
		landT = 0,
		landX = 0,
		hits = 0,
		nudges = 0,
		settled = false,
		out = false,
		cruise = 0,
		pts = 0,
		comet = false,
		portal = false,
		vortex = false,
		jackpot = false,
		child = from ~= nil,
		split = nil,
	}
	local trigUsed: { [number]: boolean } = {}
	local kicks: { [number]: number } = {}
	local kickT: { [number]: number } = {}
	local analytic = true
	local cruising = false
	local lastEvT = 0
	local lastHit: { [number]: number } = {}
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

	local function finish(kind: number)
		path.bin = layout.binAt(x)
		path.landX = x
		-- M2: the drifting x100 cup (15 bins) catches a ball whose centre lands within Catch of its centre
		local cupX = layout.cupX
		if cupX and kind == K.Land and math.abs(x - cupX((p.t0 or 0) + t)) <= layout.cup.Catch then
			path.jackpot = true
		end
		emit(kind, path.bin)
		path.landT = t
	end

	-- time for a ball at height y0 (vy) to fall to height y1 (a ballistic estimate capped by MaxFall)
	local function fallTime(y0: number, vy0: number, y1: number): number
		local dy = math.max(0, y0 - y1)
		local tf = (vy0 + math.sqrt(vy0 * vy0 + 2 * G * dy)) / G
		return math.max(0.05, math.max(tf, dy / maxFall * 0.8))
	end

	if from then
		-- a Splitter child: the parent's state at the split
		path.pts, path.hits = from.pts or 0, from.hits or 0
		path.comet = from.comet == true
		path.portal = from.portal == true
		path.vortex = from.vortex == true
		lastHit[from.id] = t
		lastEvT = t
		emit(K.Split, from.id)
	else
		emit(K.Spawn, 1)
	end
	progressT = t

	while true do
		-- steering: ax changes only on SteerHz ticks
		if steer and t >= nextSteer then
			nextSteer = t + 1 / S.SteerHz
			local target: number? = nil
			local ty = 0
			if (steer.below == nil or y < steer.below) and steer.targetX then
				ty = landY
				target = steer.targetX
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

		if y < landY then
			finish(K.Land)
			break
		end

		-- collisions
		local contact = false
		local bestVn = 0
		local bestRec: Collide.Rec? = nil
		local bestNx, bestNy = 0, 0
		local trig: Collide.Rec? = nil
		local cands = candidates(bp, x, y)
		for _ = 1, 2 do
			for i = 1, #cands do
				local rec = cands[i]
				local d, nx, ny = recDistance(rec, x, y)
				if rec.trig then
					-- Portal / Vortex: no collision; the ball's centre inside the ring/disc triggers it (once per ball)
					if d <= 0 and not trigUsed[rec.id] then
						trig = rec
					end
					continue
				end
				local pen = R - d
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
						-- rev 8 scripted elements: a fixed response replaces the bounce (deterministic, no clock)
						local el = rec.el
						local scripted = el == EL.Bumper or el == EL.Spinner or el == EL.BouncePad
						if scripted then
							local lt = kickT[rec.id]
							if lt == nil or t - lt > 0.15 then
								kicks[rec.id] = (kicks[rec.id] or 0) + 1
							end
							kickT[rec.id] = t
							if kicks[rec.id] > E.MaxKicks then
								el = EL.Peg
							end
						end
						if el == EL.Bumper then
							vx, vy = nx * E.Bumper.Speed, ny * E.Bumper.Speed
						elseif el == EL.Spinner then
							vx, vy = rec.dir * E.Spinner.Kick, math.max(vy, E.Spinner.Up)
						elseif el == EL.BouncePad then
							vx, vy = rec.dir * E.BouncePad.Vx, E.BouncePad.Vy
						end
						if scripted then
							-- a fixed kick must never drive the ball INTO the element (it pinned balls against the round
							-- Spinner, one bounce event per step, until the event cap settled them): drop the inward part
							local vn3 = vx * nx + vy * ny
							if vn3 < 0 then
								vx -= vn3 * nx
								vy -= vn3 * ny
							end
						end
						if -vn > bestVn then
							bestVn = -vn
							bestRec = rec
							bestNx, bestNy = nx, ny
						end
					end
				end
			end
		end

		if trig and trig.el == EL.Vortex and path.vortex then
			-- rev 2: a vortex holds (and doubles) a ball once; a second one lets it fall through its disc
			trigUsed[trig.id] = true
			trig = nil
		end
		if trig then
			local rec = trig :: Collide.Rec
			trigUsed[rec.id] = true
			path.hits += 1
			path.pts += rec.pts
			if rec.el == EL.Portal then
				-- teleport just below the exit (velocity kept)
				-- rev 2 GOLD PORTAL: worth x1.5, out above the centre lane with no sideways speed
				x, y = rec.ex, rec.ey - (R + 1.2)
				vx = 0
				vy = math.min(vy, -2)
				path.portal = true
				emit(K.Portal, rec.id)
			else
				-- Vortex: hold at the centre, then release straight down below the disc
				local V = E.Vortex
				x, y, vx, vy, ax = rec.ax, rec.ay, 0, 0, 0
				path.vortex = true
				emit(K.VortexIn, rec.id)
				t += V.Hold
				y = rec.ay - (rec.r + R + 0.6)
				vy = -V.Release
				emit(K.VortexOut, rec.id)
			end
			cruising = false
			freeSteps = 0
			progressT = t
			minY = math.min(minY, y)
			continue
		end
		if contact then
			cruising = false
		end
		if bestRec then
			local sp = math.sqrt(vx * vx + vy * vy)
			if sp > maxSpeed then
				vx *= maxSpeed / sp
				vy *= maxSpeed / sp
			end
		end
		if bestRec and bestVn >= bounceMin then
			local rec = bestRec :: Collide.Rec
			local kind = K.Wall
			if rec.kind == 1 or rec.kind == 2 then
				local scripted = rec.el == EL.Bumper or rec.el == EL.Spinner or rec.el == EL.BouncePad
				if rec.kind == 1 and not scripted then
					if bestNy > split.MinNy then
						local side = if rng:NextNumber() < 0.5 then -1 else 1
						if y > split.ShaftAbove then
							-- shaft pegs: a glancing kick that keeps part of the fall speed (falls stay <= 10 s). Owner bug
							-- (balls phased through pegs): no ghost window any more; the ball rolls off the side it sits on
							-- and its velocity never points into the peg (v . n >= 0), so it stays solid.
							if math.abs(x - rec.ax) >= split.TipCentre then
								side = if bestNx >= 0 then 1 else -1
							end
							-- roll off along the peg's surface (the downward tangent on that side), at ShaftKeep of the hit
							-- speed within ShaftVxMin..ShaftVxMax: fast falls, never into the peg
							local h = split.ShaftVxMin + rng:NextNumber() * (split.ShaftVxMax - split.ShaftVxMin)
							local sp = math.clamp(split.ShaftKeep * bestVn, h, split.ShaftVxMax)
							vx = sp * side * bestNy
							vy = -sp * math.max(0, side * bestNx)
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
					path.pts += rec.pts
					kind = if rec.kind == 1 then (EL_KIND[rec.el] or K.Peg) else K.Kicker
					if rec.el == EL.CometPeg then
						path.comet = true
					elseif rec.el == EL.Splitter then
						if path.child or path.split ~= nil or not cfg.Split then
							kind = K.Peg -- a spent splitter (once per ball, never on a child) is a plain peg
						else
							path.split = {
								t = t, x = x, y = y, vx = -vx, vy = vy, id = rec.id, pts = path.pts, hits = path.hits,
								comet = path.comet, portal = path.portal, vortex = path.vortex,
							}
						end
					end
				end
			end
			-- 005: a lateral speed cap after a counted bounce keeps the landing near the drop x, so aiming pays (nil = 002)
			if vxCap and (rec.kind ~= 1 or not (rec.el == EL.Bumper or rec.el == EL.Spinner or rec.el == EL.BouncePad)) then
				vx = math.clamp(vx, -vxCap, vxCap)
			elseif elCap and rec.kind == 1 then
				vx = math.clamp(vx, -elCap, elCap)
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
			x = if x ~= x then 0 else math.clamp(x, layout.Board.XMin + 5, layout.Board.XMax - 5)
			y = if y ~= y then landY else math.clamp(y, landY, layout.Board.YMax)
			path.out = true
			path.settled = true
			finish(K.Settle)
			break
		end

		-- 005 air drag: below the lowest peg row the cliff has no pegs, so a ball's sideways speed fades in steps (an
		-- anchor event each, replay stays exact) and it lands near where it left the pegs (aiming pays)
		if dragY and y < dragY and not contact and vx ~= 0 and t >= nextDrag then
			nextDrag = t + drag.Every
			vx *= drag.Keep
			if math.abs(vx) < drag.Stop then
				vx = 0
			end
			if cruising then
				emit(K.Cruise, 1)
			else
				emit(K.Key, 1)
			end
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
	return path
end

return Sim
