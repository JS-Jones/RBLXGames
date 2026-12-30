--!strict
--[[
	Duel.Sim: the whole fork duel as a pure module (no services, no wait). Owner: gameplay-engineer.
	Top-down on the table plane, in the table's own frame (design/contract.md "Table space"). Fixed step 1/60.
	The server runs one per table; tests run thousands; the client uses predictFork for its own fork.

	API
	  Sim.new(cfg?, seed?) -> State          cfg = partial overrides of Config sections (tests tune with it)
	  Sim.start(s)                            "waiting"/"over" -> "countdown" (score reset, fresh cake)
	  Sim.setInput(s, side, x, z, hold)       the side's aim target (table frame) and stab button; sanitised here too
	  Sim.step(s)                             advance one fixed step (cfg.Duel.Step)
	  Sim.takeEvents(s) -> { Event }          events since the last call (and clears them)
	  Sim.snapshot(s) -> Snapshot             a fresh table, safe to send over the network
	  Sim.forfeit(s, side)                    side gives up: the other side wins now ("over", MatchOver)
	  Sim.stop(s)                             back to "waiting" (a side left before the match started)
	  Sim.predictFork(fork, input, dt, cfg?)  moves an UNHOOKED fork toward input (mutates and returns fork);
	                                          input = { x, z, hold }; fork.side says which pivot. Exactly the
	                                          server's movement, so the client's own fork matches the server.
	  Sim.pivot(side, cfg?) -> (x, z)         the side's fork pivot on the table
	  Sim.clampTarget(side, x, z, cfg?) -> (x, z)   where that fork can actually reach
	  Sim.stopDistance(speed, cfg?) -> number how far a loose cake at this speed slides (bots, UI hints)

	Snapshot = { t, phase, clock, score = { n, n }, cake = { x, z, vx, vz, rot, kind },
	             forks = { [1|2] = { side, x, z, vx, vz, down, hooked, grip, stun } } }
	  phase: "waiting" | "countdown" | "play" | "point" | "over"; clock = seconds left in the countdown, the cake
	  (30 s) or the point pause; down 0..1 (1 = tines on the table); grip 0..1; stun = seconds left unable to stab.
	Events = { type = "Hook", side } | { type = "Unhook", side, reason = "release" | "grip" | "knock" }
	  | { type = "Knock", side (the knocker), target } | { type = "Tug" } | { type = "Slide", side, speed }
	  | { type = "Splat", x, z } | { type = "Score", side, score = { n, n } } | { type = "Timeout", side (0 = replay) }
	  | { type = "MatchOver", side } | { type = "Cake", kind } (a fresh cake is out) | { type = "Start" } (FORK!)

	RULES (numbers in Config, each with what it feels like)
	  Aim moves your tip (fast with the fork up, slower held down). Hold stabs: the stab LANDS when down reaches 1,
	  and hooks if the tip is within HookRadius of the cake and you have HookMinGrip. Moving a stab onto the cake
	  doesn't hook: you have to stab again (timing matters).
	  Hooked: your tip is stuck in the cake; the cake is pulled toward your aim (effort = distance / PullRange).
	  Both hooked = tug: the pulls add up; strength falls with grip. Grip drains while hooked, more with effort
	  and much more in a tug, times (1 + Leverage x your fork's extension): the side losing ground drains faster,
	  so a dead-even tug always tips over (plus a seeded wobble). Grip 0 = pop out + PopStun. Pulled past your
	  reach = popped too ("grip"). Releasing (letting go of Hold) saves grip; releasing while the cake moves = a
	  FLICK: the cake slides on at FlickBoost x its speed with friction. A loose cake scores in your plate zone
	  once it's slower than ScoreSpeed; dragged onto your plate it scores at once. Centre off the table = SPLAT.
	  Knock: an unhooked tip moving faster than Knock.Speed that sweeps past a hooked rival tip pops it (stun).
	  30 s per cake: time-out gives the cake to the half it's on; dead centre is replayed. First to 3 wins.
]]

local Config = require(script.Parent.Parent.Config)

local Sim = {}

export type Fork = {
	side: number,
	x: number,
	z: number,
	vx: number,
	vz: number,
	down: number,
	hooked: boolean,
	grip: number,
	stun: number,
	lock: number,
	knockCd: number,
	tx: number,
	tz: number,
	hold: boolean,
	effort: number,
}
export type Cake = { x: number, z: number, vx: number, vz: number, rot: number, kind: string }
export type Event = { [string]: any }
export type State = {
	cfg: any,
	t: number,
	phase: string,
	clock: number,
	score: { number },
	cake: Cake,
	forks: { Fork },
	events: { Event },
	rng: Random,
	wobbleX: number,
	wobbleZ: number,
	wobbleT: number,
	tugging: boolean,
	winner: number,
	cakes: number,
}
export type ForkSnap = {
	side: number,
	x: number,
	z: number,
	vx: number,
	vz: number,
	down: number,
	hooked: boolean,
	grip: number,
	stun: number,
}
export type Snapshot = {
	t: number,
	phase: string,
	clock: number,
	score: { number },
	cake: { x: number, z: number, vx: number, vz: number, rot: number, kind: string },
	forks: { ForkSnap },
}

local SECTIONS = { "Table", "Duel", "Fork", "Grip", "Cake", "Knock" }

local function merge(over: any?): any
	local out = {}
	for _, name in SECTIONS do
		local base = (Config :: any)[name]
		local sec = table.clone(base)
		if over and over[name] then
			for k, v in over[name] do
				sec[k] = v
			end
		end
		out[name] = sec
	end
	return out
end

local function clamp(v: number, lo: number, hi: number): number
	if v < lo then
		return lo
	elseif v > hi then
		return hi
	end
	return v
end

local function finite(v: any): boolean
	return type(v) == "number" and v == v and v > -1e6 and v < 1e6
end

function Sim.pivot(side: number, cfg: any?): (number, number)
	local T = (cfg or Config).Table
	return 0, if side == 1 then -T.PivotZ else T.PivotZ
end

-- Where a side's tip can be: on (or a little over) the table, between ReachMin and Reach from its pivot.
function Sim.clampTarget(side: number, x: number, z: number, cfg: any?): (number, number)
	local T = (cfg or Config).Table
	x = clamp(x, -T.HalfWidth - 0.5, T.HalfWidth + 0.5)
	z = clamp(z, -T.HalfLength - 0.5, T.HalfLength + 0.5)
	local px, pz = Sim.pivot(side, cfg)
	local dx, dz = x - px, z - pz
	-- the fork points away from you: never behind the pivot
	if side == 1 then
		dz = math.max(dz, 0.5)
	else
		dz = math.min(dz, -0.5)
	end
	local d = math.sqrt(dx * dx + dz * dz)
	if d > T.Reach then
		dx, dz = dx * T.Reach / d, dz * T.Reach / d
	elseif d < T.ReachMin then
		dx, dz = dx * T.ReachMin / d, dz * T.ReachMin / d
	end
	return px + dx, pz + dz
end

local function extension(side: number, x: number, z: number, cfg: any): number
	local T = cfg.Table
	local px, pz = Sim.pivot(side, cfg)
	local d = math.sqrt((x - px) ^ 2 + (z - pz) ^ 2)
	return clamp((d - T.ReachMin) / (T.Reach - T.ReachMin), 0, 1)
end

local function inReach(side: number, x: number, z: number, cfg: any): boolean
	local T = cfg.Table
	local px, pz = Sim.pivot(side, cfg)
	local d = math.sqrt((x - px) ^ 2 + (z - pz) ^ 2)
	return d <= T.Reach + 0.05 and d >= T.ReachMin - 0.05 and (if side == 1 then z > pz else z < pz)
end

function Sim.stopDistance(speed: number, cfg: any?): number
	local C = (cfg or Config).Cake
	return speed * speed / (2 * C.Friction)
end

function Sim.predictFork(fork: any, input: any, dt: number, cfg: any?): any
	local c = cfg or Config
	local F = c.Fork
	local hold = input.hold == true and (fork.stun or 0) <= 0
	if hold then
		fork.down = math.min(1, fork.down + F.StabRate * dt)
	else
		fork.down = math.max(0, fork.down - F.LiftRate * dt)
	end
	if fork.hooked then
		return fork
	end
	local tx, tz = Sim.clampTarget(fork.side, input.x, input.z, c)
	local speed = if fork.down > 0.5 then F.SpeedDown else F.Speed
	local dx, dz = tx - fork.x, tz - fork.z
	local d = math.sqrt(dx * dx + dz * dz)
	-- desired velocity: full speed far away, easing in over the last stretch so the tip lands where you aim
	local want = math.min(speed, d * 14)
	local wx, wz = 0, 0
	if d > 1e-4 then
		wx, wz = dx / d * want, dz / d * want
	end
	local ax, az = wx - fork.vx, wz - fork.vz
	local a = math.sqrt(ax * ax + az * az)
	local maxA = F.Accel * dt
	if a > maxA then
		ax, az = ax / a * maxA, az / a * maxA
	end
	fork.vx += ax
	fork.vz += az
	local nx, nz = fork.x + fork.vx * dt, fork.z + fork.vz * dt
	-- never overshoot the target in one step
	if (tx - fork.x) * (tx - nx) + (tz - fork.z) * (tz - nz) < 0 and d < want * dt * 1.5 then
		nx, nz = tx, tz
	end
	local cx, cz = Sim.clampTarget(fork.side, nx, nz, c)
	if math.abs(cx - nx) > 1e-6 or math.abs(cz - nz) > 1e-6 then
		-- hit the reach limit: keep only the motion along it
		fork.vx, fork.vz = (cx - fork.x) / dt, (cz - fork.z) / dt
	end
	fork.x, fork.z = cx, cz
	return fork
end

local function newFork(side: number, cfg: any): Fork
	local px, pz = Sim.pivot(side, cfg)
	local z = pz + (if side == 1 then 1 else -1) * (cfg.Table.ReachMin + 2)
	return {
		side = side,
		x = px,
		z = z,
		vx = 0,
		vz = 0,
		down = 0,
		hooked = false,
		grip = 1,
		stun = 0,
		lock = 0,
		knockCd = 0,
		tx = px,
		tz = z,
		hold = false,
		effort = 0,
	}
end

local function emit(s: State, e: Event)
	e.t = s.t
	table.insert(s.events, e)
end

local function newCake(s: State)
	local kinds = s.cfg.Duel.CakeKinds
	local kind = kinds[s.rng:NextInteger(1, #kinds)]
	s.cake = { x = 0, z = 0, vx = 0, vz = 0, rot = s.rng:NextNumber() * math.pi * 2, kind = kind }
	s.tugging = false
	s.cakes += 1
	for _, f in s.forks do
		f.hooked = false
		f.grip = 1
		f.stun = 0
		f.lock = 0
		f.effort = 0
	end
	emit(s, { type = "Cake", kind = kind })
end

function Sim.new(cfgOver: any?, seed: number?): State
	local cfg = merge(cfgOver)
	local s: State = {
		cfg = cfg,
		t = 0,
		phase = "waiting",
		clock = 0,
		score = { 0, 0 },
		cake = { x = 0, z = 0, vx = 0, vz = 0, rot = 0, kind = cfg.Duel.CakeKinds[1] },
		forks = { newFork(1, cfg), newFork(2, cfg) },
		events = {},
		rng = Random.new(seed or 1),
		wobbleX = 0,
		wobbleZ = 0,
		wobbleT = 0,
		tugging = false,
		winner = 0,
		cakes = 0,
	}
	return s
end

function Sim.start(s: State)
	s.score = { 0, 0 }
	s.winner = 0
	s.cakes = 0
	s.phase = "countdown"
	s.clock = s.cfg.Duel.Countdown
	newCake(s)
end

function Sim.stop(s: State)
	s.phase = "waiting"
	s.clock = 0
	for _, f in s.forks do
		f.hooked = false
	end
end

local function finish(s: State, side: number)
	s.winner = side
	s.phase = "over"
	s.clock = 0
	for _, f in s.forks do
		f.hooked = false
	end
	emit(s, { type = "MatchOver", side = side })
end

function Sim.forfeit(s: State, side: number)
	if s.phase == "over" or s.phase == "waiting" then
		return
	end
	finish(s, if side == 1 then 2 else 1)
end

function Sim.setInput(s: State, side: number, x: any, z: any, hold: any)
	local f = s.forks[side]
	if not f then
		return
	end
	if finite(x) and finite(z) then
		f.tx, f.tz = Sim.clampTarget(side, x, z, s.cfg)
	end
	f.hold = hold == true
end

local function unhook(s: State, f: Fork, reason: string)
	if not f.hooked then
		return
	end
	f.hooked = false
	f.effort = 0
	f.vx, f.vz = s.cake.vx, s.cake.vz
	if reason == "grip" then
		f.stun = s.cfg.Grip.PopStun
		f.down = 0
	elseif reason == "knock" then
		f.stun = s.cfg.Knock.Stun
		f.down = 0
	else
		f.lock = s.cfg.Grip.ReleaseLock
	end
	emit(s, { type = "Unhook", side = f.side, reason = reason })
end

local function pointDone(s: State, side: number)
	-- side 0 = nobody scores (splat / dead-centre replay)
	for _, f in s.forks do
		if f.hooked then
			f.hooked = false
		end
		f.effort = 0
	end
	if side > 0 then
		s.score[side] += 1
		emit(s, { type = "Score", side = side, score = { s.score[1], s.score[2] } })
		if s.score[side] >= s.cfg.Duel.PointsToWin then
			finish(s, side)
			return
		end
	end
	s.phase = "point"
	s.clock = s.cfg.Duel.PointPause
end

-- distance from point (px, pz) to segment (ax, az)-(bx, bz)
local function segDist(ax: number, az: number, bx: number, bz: number, px: number, pz: number): number
	local dx, dz = bx - ax, bz - az
	local len2 = dx * dx + dz * dz
	local u = 0
	if len2 > 1e-9 then
		u = clamp(((px - ax) * dx + (pz - az) * dz) / len2, 0, 1)
	end
	local qx, qz = ax + dx * u - px, az + dz * u - pz
	return math.sqrt(qx * qx + qz * qz)
end

local function stepPlay(s: State, dt: number)
	local cfg = s.cfg
	local cake = s.cake
	local F, G, C, K, T = cfg.Fork, cfg.Grip, cfg.Cake, cfg.Knock, cfg.Table

	-- 1. timers, releases
	for _, f in s.forks do
		f.stun = math.max(0, f.stun - dt)
		f.lock = math.max(0, f.lock - dt)
		f.knockCd = math.max(0, f.knockCd - dt)
		if f.hooked and not f.hold then
			local other = s.forks[3 - f.side]
			local speed = math.sqrt(cake.vx ^ 2 + cake.vz ^ 2)
			unhook(s, f, "release")
			if not other.hooked and speed > 0.5 then
				cake.vx *= C.FlickBoost
				cake.vz *= C.FlickBoost
				emit(s, { type = "Slide", side = f.side, speed = speed * C.FlickBoost })
			end
		end
	end

	-- 2. unhooked forks move and stab
	local prevX, prevZ = { 0, 0 }, { 0, 0 }
	for i, f in s.forks do
		prevX[i], prevZ[i] = f.x, f.z
		local before = f.down
		if not f.hooked then
			Sim.predictFork(f, { x = f.tx, z = f.tz, hold = f.hold }, dt, cfg)
			if before < 1 and f.down >= 1 and f.lock <= 0 and f.grip >= F.HookMinGrip then
				local d = math.sqrt((f.x - cake.x) ^ 2 + (f.z - cake.z) ^ 2)
				if d <= F.HookRadius and inReach(f.side, cake.x, cake.z, cfg) then
					f.hooked = true
					f.x, f.z = cake.x, cake.z
					local other = s.forks[3 - f.side]
					if not other.hooked then
						-- a catch: stabbing a sliding cake stops most of its slide
						cake.vx *= 0.3
						cake.vz *= 0.3
					end
					emit(s, { type = "Hook", side = f.side })
				end
			end
		else
			Sim.predictFork(f, { x = f.tx, z = f.tz, hold = f.hold }, dt, cfg)
		end
	end

	-- 3. knocks: a fast unhooked swing through a hooked rival tip
	for i, f in s.forks do
		local o = s.forks[3 - i]
		if not f.hooked and o.hooked and f.knockCd <= 0 and f.stun <= 0 then
			local sp = math.sqrt(f.vx * f.vx + f.vz * f.vz)
			if sp >= K.Speed and segDist(prevX[i], prevZ[i], f.x, f.z, o.x, o.z) <= K.Radius then
				f.knockCd = K.Cooldown
				unhook(s, o, "knock")
				cake.vx += f.vx / sp * K.Bump
				cake.vz += f.vz / sp * K.Bump
				emit(s, { type = "Knock", side = i, target = o.side })
			end
		end
	end

	-- 4. the cake: pulled by hooked forks, or sliding loose
	local f1, f2 = s.forks[1], s.forks[2]
	local both = f1.hooked and f2.hooked
	if both and not s.tugging then
		emit(s, { type = "Tug" })
	end
	s.tugging = both
	if f1.hooked or f2.hooked then
		local wx, wz = 0, 0
		for _, f in s.forks do
			if f.hooked then
				local dx, dz = f.tx - cake.x, f.tz - cake.z
				local d = math.sqrt(dx * dx + dz * dz)
				local effort = clamp(d / C.PullRange, 0, 1)
				f.effort = effort
				local strength = G.StrengthMin + (1 - G.StrengthMin) * f.grip
				if d > 1e-4 then
					wx += dx / d * C.DragSpeed * effort * strength
					wz += dz / d * C.DragSpeed * effort * strength
				end
				local drain = G.DrainHold + effort * G.DrainPull + (if both then effort * G.DrainTug else 0)
				drain *= 1 + G.Leverage * extension(f.side, cake.x, cake.z, cfg)
				f.grip = math.max(0, f.grip - drain * dt)
			end
		end
		if both then
			s.wobbleT -= dt
			if s.wobbleT <= 0 then
				s.wobbleT = 0.25
				s.wobbleX = (s.rng:NextNumber() * 2 - 1) * C.Wobble
				s.wobbleZ = (s.rng:NextNumber() * 2 - 1) * C.Wobble
			end
			wx += s.wobbleX
			wz += s.wobbleZ
		end
		local ax, az = wx - cake.vx, wz - cake.vz
		local a = math.sqrt(ax * ax + az * az)
		local maxA = C.Accel * dt
		if a > maxA then
			ax, az = ax / a * maxA, az / a * maxA
		end
		cake.vx += ax
		cake.vz += az
	else
		local sp = math.sqrt(cake.vx * cake.vx + cake.vz * cake.vz)
		if sp > 0 then
			local ns = math.max(0, sp - C.Friction * dt)
			cake.vx *= ns / sp
			cake.vz *= ns / sp
		end
	end
	cake.x += cake.vx * dt
	cake.z += cake.vz * dt
	cake.rot = (cake.rot + cake.vx * C.SpinRate * dt) % (math.pi * 2)

	-- 5. hooked tips ride the cake; grip and reach pops; regen
	for _, f in s.forks do
		if f.hooked then
			f.x, f.z = cake.x, cake.z
			f.vx, f.vz = cake.vx, cake.vz
			if f.grip <= 0 or not inReach(f.side, cake.x, cake.z, cfg) then
				unhook(s, f, "grip")
			end
		else
			f.grip = math.min(1, f.grip + G.Regen * dt)
		end
	end

	-- 6. splat, score, time-out
	if math.abs(cake.x) > T.HalfWidth or math.abs(cake.z) > T.HalfLength then
		emit(s, { type = "Splat", x = cake.x, z = cake.z })
		pointDone(s, 0)
		return
	end
	local speed = math.sqrt(cake.vx * cake.vx + cake.vz * cake.vz)
	for side = 1, 2 do
		local inZone = if side == 1 then cake.z <= -T.PlateZ else cake.z >= T.PlateZ
		if inZone then
			local mine, theirs = s.forks[side], s.forks[3 - side]
			if not theirs.hooked and (mine.hooked or speed < C.ScoreSpeed) then
				pointDone(s, side)
				return
			end
		end
	end
	s.clock -= dt
	if s.clock <= 0 then
		local side = 0
		if cake.z < -cfg.Duel.CentreBand then
			side = 1
		elseif cake.z > cfg.Duel.CentreBand then
			side = 2
		end
		emit(s, { type = "Timeout", side = side })
		pointDone(s, side)
	end
end

function Sim.step(s: State)
	local dt = s.cfg.Duel.Step
	s.t += dt
	local phase = s.phase
	if phase == "play" then
		stepPlay(s, dt)
		return
	end
	-- outside play the forks still follow the aim (warm-up), but never stab or hook
	for _, f in s.forks do
		f.hooked = false
		f.stun = math.max(0, f.stun - dt)
		Sim.predictFork(f, { x = f.tx, z = f.tz, hold = false }, dt, s.cfg)
	end
	if phase == "countdown" then
		s.clock -= dt
		if s.clock <= 0 then
			s.phase = "play"
			s.clock = s.cfg.Duel.CakeTime
			emit(s, { type = "Start" })
		end
	elseif phase == "point" then
		s.clock -= dt
		if s.clock <= 0 then
			newCake(s)
			s.phase = "play"
			s.clock = s.cfg.Duel.CakeTime
		end
	end
end

function Sim.takeEvents(s: State): { Event }
	local e = s.events
	s.events = {}
	return e
end

local function r3(v: number): number
	return math.floor(v * 1000 + 0.5) / 1000
end

function Sim.snapshot(s: State): Snapshot
	local c = s.cake
	local forks = {}
	for i, f in s.forks do
		forks[i] = {
			side = f.side,
			x = r3(f.x),
			z = r3(f.z),
			vx = r3(f.vx),
			vz = r3(f.vz),
			down = r3(f.down),
			hooked = f.hooked,
			grip = r3(f.grip),
			stun = r3(f.stun),
		}
	end
	return {
		t = r3(s.t),
		phase = s.phase,
		clock = r3(math.max(0, s.clock)),
		score = { s.score[1], s.score[2] },
		cake = { x = r3(c.x), z = r3(c.z), vx = r3(c.vx), vz = r3(c.vz), rot = r3(c.rot), kind = c.kind },
		forks = forks,
	}
end

return Sim
