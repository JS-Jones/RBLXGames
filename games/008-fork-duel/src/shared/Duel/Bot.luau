--!strict
--[[
	Duel.Bot: a fork-duel opponent that plays through the SAME input a player has (aim x, z and hold) with the
	same limits, plus a human-like reaction delay and aim error. Pure (no services). Owner: gameplay-engineer.

	Bot.params(skill) -> Params           Config.Bot.Sharp with Focus (chance per cake of sharp play, else Lazy)
	Bot.beginner() -> Params              Config.Beginner: a simulated new player (tests)
	Bot.new(params, seed) -> Bot
	Bot.think(bot, sim, side) -> (x, z, hold)   call once per Sim.step, before it; feed the result to Sim.setInput
	Bot.reset(bot)                        forget memory (new match)
	Bot.playMatch(pA, pB, seed, cfg?, limit?) -> Result   a whole headless match, side 1 = pA (tests, SimulateMatch)
	  Result = { winner (0 = hit the time limit), time (s, countdown to MatchOver), score, cakes, events = counts }

	How it plays: it sees the world Reaction seconds late (a ring of past observations), aims with an error
	re-rolled every decision, hesitates StabDelay over the cake, then stabs. Hooked, it pulls to its plate; in a
	losing tug it lets go at ReleaseAt grip to save grip (0 = holds until it pops); a solo drag may become a flick
	released where it thinks the cake will stop on its plate (FlickError of misjudgement = sometimes a SPLAT);
	while the rival is hooked it may wind up and swing a knock.
]]

local Config = require(script.Parent.Parent.Config)
local Sim = require(script.Parent.Sim)

local Bot = {}

export type Params = {
	Reaction: number,
	AimError: number,
	StabDelay: number,
	Decide: number,
	ReleaseAt: number,
	KnockChance: number,
	FlickChance: number,
	FlickError: number,
	FlickAim: number,
	Focus: number?, -- chance per cake of playing it with these params; otherwise Lazy
	Lazy: Params?,
}

type Obs = { t: number, cx: number, cz: number, cvx: number, cvz: number, ox: number, oz: number, oh: boolean, og: number }

export type BotState = {
	p: Params,
	rng: Random,
	hist: { Obs },
	nextDecide: number,
	ex: number,
	ez: number,
	over: number,
	mode: string,
	modeT: number,
	knockDir: number,
	flick: boolean,
	flickStop: number,
	hold: boolean,
	missT: number,
	base: Params,
	cakeN: number,
}

function Bot.params(skill: number): Params
	local s = math.clamp(skill, 0, 1)
	local B = Config.Bot :: any
	local p = table.clone(B.Sharp)
	p.Focus = B.Focus.Lo + (B.Focus.Hi - B.Focus.Lo) * s ^ (B.Focus.Curve or 1)
	p.Lazy = table.clone(B.Lazy)
	return p :: Params
end

function Bot.beginner(): Params
	return (table.clone(Config.Beginner) :: any) :: Params
end

function Bot.new(params: Params, seed: number?): BotState
	return {
		p = params,
		rng = Random.new(seed or 7),
		hist = {},
		nextDecide = 0,
		ex = 0,
		ez = 0,
		over = 0,
		mode = "chase",
		modeT = 0,
		knockDir = 1,
		flick = false,
		flickStop = 0,
		hold = false,
		missT = 0,
		base = params,
		cakeN = -1,
	}
end

function Bot.reset(b: BotState)
	b.hist = {}
	b.p = b.base
	b.cakeN = -1
	b.mode = "chase"
	b.hold = false
	b.flick = false
	b.over = 0
end

local function gauss(rng: Random): number
	local u1 = math.max(rng:NextNumber(), 1e-6)
	return math.sqrt(-2 * math.log(u1)) * math.cos(2 * math.pi * rng:NextNumber())
end

-- the observation from Reaction seconds ago (or the oldest we have)
local function seen(b: BotState, now: number): Obs
	local want = now - b.p.Reaction
	local pick = b.hist[1]
	for _, o in b.hist do
		if o.t <= want then
			pick = o
		else
			break
		end
	end
	return pick
end

function Bot.think(b: BotState, s: any, side: number): (number, number, boolean)
	if s.cakes ~= b.cakeN then
		-- a fresh cake: sharp or lazy this time (Focus); a fixed param set (no Focus) is always itself
		b.cakeN = s.cakes
		local base = b.base
		if base.Focus ~= nil and base.Lazy and b.rng:NextNumber() >= base.Focus then
			b.p = base.Lazy
		else
			b.p = base
		end
	end
	local p = b.p
	local cfg = s.cfg
	local T = cfg.Table
	local me = s.forks[side]
	local other = s.forks[3 - side]
	local dir = if side == 1 then -1 else 1 -- toward my plate
	local cake = s.cake
	table.insert(b.hist, {
		t = s.t,
		cx = cake.x,
		cz = cake.z,
		cvx = cake.vx,
		cvz = cake.vz,
		ox = other.x,
		oz = other.z,
		oh = other.hooked,
		og = other.grip,
	})
	while #b.hist > 2 and b.hist[2].t <= s.t - p.Reaction - 0.05 do
		table.remove(b.hist, 1)
	end
	local o = seen(b, s.t)
	local plateZ = dir * (T.PlateZ + 1)
	local _, pivotZ = Sim.pivot(side, cfg)
	local homeZ = pivotZ - dir * (T.ReachMin + 3)

	if s.phase ~= "play" then
		b.mode = "chase"
		b.hold = false
		b.flick = false
		b.over = 0
		return 0, homeZ, false
	end

	local decide = s.t >= b.nextDecide
	if decide then
		b.nextDecide = s.t + p.Decide * (0.7 + 0.6 * b.rng:NextNumber())
		b.ex = gauss(b.rng) * p.AimError * 0.6
		b.ez = gauss(b.rng) * p.AimError * 0.6
	end

	-- HOOKED: pull home, maybe flick, maybe let go of a losing tug
	if me.hooked then
		b.missT = 0
		if other.hooked or o.oh then
			b.flick = false
			if p.ReleaseAt > 0 and me.grip < p.ReleaseAt and me.grip < o.og - 0.05 then
				b.mode = "rest"
				b.hold = false
				return me.x, homeZ, false
			end
			return b.ex * 0.3, plateZ, true
		end
		if decide and not b.flick and b.mode ~= "drag" then
			b.mode = "drag"
			if b.rng:NextNumber() < p.FlickChance then
				b.flick = true
				-- like a person, it picks a RELEASE POINT from the speed it expects: aim (FlickAim into the plate zone)
				-- minus the slide, plus misjudgement. Releasing late at full speed overshoots: SPLAT.
				local aim = dir * (T.PlateZ + (T.HalfLength - T.PlateZ) * p.FlickAim)
				local G = cfg.Grip
				local v = cfg.Cake.DragSpeed * (G.StrengthMin + (1 - G.StrengthMin) * me.grip) * cfg.Cake.FlickBoost
				b.flickStop = aim - dir * Sim.stopDistance(v, cfg) + gauss(b.rng) * p.FlickError
			end
		end
		if b.flick then
			-- release at the chosen point (flickStop holds the release z), moving toward my plate
			if cake.vz * dir > 1 then
				if (cake.z - b.flickStop) * dir >= 0 then
					b.flick = false
					-- hands off while it slides: re-stabbing your own flick would just stop it
					b.mode = "flicked"
					b.modeT = 1.5
					b.hold = false
					return me.x, homeZ, false
				end
			end
		end
		return b.ex * 0.2, plateZ, true
	end

	-- NOT HOOKED
	if b.mode == "drag" then
		b.mode = "chase"
	end
	if b.mode == "flicked" then
		b.modeT -= cfg.Duel.Step
		local moving = cake.vx * cake.vx + cake.vz * cake.vz > 1
		if b.modeT > 0 and moving then
			return o.cx * 0.5, homeZ, false
		end
		b.mode = "chase"
	end
	if b.mode == "rest" then
		if me.grip >= 0.75 or not o.oh then
			b.mode = "chase"
		else
			return o.cx * 0.5, homeZ, false
		end
	end

	-- knock: wind up beside their hooked tip, then swing through it
	if b.mode == "knock" then
		b.modeT -= cfg.Duel.Step
		if not o.oh or b.modeT <= -1.2 then
			b.mode = "chase"
		else
			local sx = o.ox + b.knockDir * 3
			local dx, dz = me.x - sx, me.z - o.oz
			if b.modeT > 0 and dx * dx + dz * dz > 0.8 then
				return sx, o.oz, false
			end
			b.modeT = math.min(b.modeT, 0)
			return o.ox - b.knockDir * 4, o.oz + b.ez * 0.3, false
		end
	end
	if decide and o.oh and me.knockCd <= 0 and me.stun <= 0 and b.rng:NextNumber() < p.KnockChance then
		b.mode = "knock"
		b.modeT = 0.8
		b.knockDir = if b.rng:NextNumber() < 0.5 then -1 else 1
		return o.ox + b.knockDir * 3, o.oz, false
	end

	-- chase: aim at where the (late-seen) cake will be, stab once settled over it
	local lead = 0.12
	local ax, az = o.cx + o.cvx * lead + b.ex, o.cz + o.cvz * lead + b.ez
	if me.down >= 1 and not me.hooked then
		-- the stab landed and missed: lift and try again
		b.hold = false
		b.missT = s.t
	end
	local dx, dz = me.x - ax, me.z - az
	local close = dx * dx + dz * dz < (cfg.Fork.HookRadius * 0.8) ^ 2
	if close and me.stun <= 0 and me.grip >= cfg.Fork.HookMinGrip and me.lock <= 0 then
		b.over += cfg.Duel.Step
		if b.over >= p.StabDelay and s.t - b.missT > 0.12 and me.down <= 0 then
			b.hold = true
		end
	else
		b.over = 0
		if me.down <= 0 then
			b.hold = false
		end
	end
	return ax, az, b.hold
end

export type Result = { winner: number, time: number, score: { number }, cakes: number, events: { [string]: number } }

function Bot.playMatch(pA: Params, pB: Params, seed: number, cfg: any?, limit: number?): Result
	local s = Sim.new(cfg, seed)
	local bots = { Bot.new(pA, seed * 3 + 1), Bot.new(pB, seed * 3 + 2) }
	local counts: { [string]: number } = {}
	Sim.start(s)
	local maxT = limit or 600
	while s.phase ~= "over" and s.t < maxT do
		for side = 1, 2 do
			local x, z, hold = Bot.think(bots[side], s, side)
			Sim.setInput(s, side, x, z, hold)
		end
		Sim.step(s)
		for _, e in Sim.takeEvents(s) do
			local key = e.type
			if e.type == "Unhook" then
				key = "Unhook_" .. e.reason
			end
			counts[key] = (counts[key] or 0) + 1
		end
	end
	return { winner = s.winner, time = s.t, score = { s.score[1], s.score[2] }, cakes = s.cakes, events = counts }
end

return Bot
