--!strict
--!native
--!optimize 2
--[[
	Sim/Bot: the bot-play harness (design/contract.md 12.2; the Producer's M1 "feels good" proxy).
	Owner: gameplay-engineer (WP-Table). No ball save and no kickback: pure ball lives.

	Bot.play(opts: BotOptions): BotReport

	Policies:
	- "None": never flips.
	- "Random": presses at random (Poisson, 2 per second), holds 0.15 s.
	- "Competent": at 60 Hz, while the ball is low and falling (or on a flipper) and no press is planned, a Sim.clone
	  look-ahead (<= 0.25 s, flippers down) predicts the first contact with a flipper. The bot plans the press at
	  (contact - swing lead), but never sooner than now + reaction (a human can't react faster than that), plus
	  Gaussian jitter (default SD 0.05 s, human-like). It releases 0.25 s after the press and never nudges.
	Launch: "Random" (charge 0.5..1; a weak launch that falls back is relaunched) or "Skill" (a random skill lane from
	Plunger.SkillLanes, released at the window centre).
]]

local Config = require(script.Parent.Parent.Config)
local Sim = require(script.Parent)

export type BotOptions = {
	balls: number,
	seed: number?,
	policy: ("None" | "Competent" | "Random")?,
	reaction: number?,
	jitter: number?,
	radius: number?,
	maxBallTime: number?,
	launch: ("Random" | "Skill")?,
	yield: boolean?,
	lead: number?, -- the swing lead in s (default 0.02)
	layout: any?, -- a Layout.LayoutData variant (tuning experiments); default Layout.Default
}
export type BotReport = {
	balls: number,
	meanLife: number,
	medianLife: number,
	minLife: number,
	maxLife: number,
	reachTopRate: number,
	meanMaxY: number,
	flips: number,
	flipHits: number,
	perfects: number,
	perfectRate: number,
	bumpers: number,
	posts: number, -- PostHit events (GDD 26.10)
	slings: number,
	lanes: number,
	ramps: number, -- RampEnter events (a combo chain counts every ramp)
	rampBalls: number, -- balls that made the ramp at least once (GDD 26.6: "ramp 8-25% of Competent balls")
	stuckKicks: number,
	rescues: number,
	drainsCenter: number,
	drainsOutlane: number,
	skillShots: number,
	cpuMsPerSimSecond: number,
	stuckAt: { Vector2 }, -- where stuck kicks fired (diagnostics)
	hitLag: { number }, -- histogram of (flip hit - press) in 5 ms buckets: [1] = 0-5 ms ... [21] = >= 100 ms (diagnostics)
	perfectByLag: { number }, -- the perfect hits in the same buckets
}

local Bot = {}

local STEP = Config.Physics.Step

local function gauss(rng: Random): number
	local u1 = math.max(rng:NextNumber(), 1e-12)
	local u2 = rng:NextNumber()
	return math.sqrt(-2 * math.log(u1)) * math.cos(2 * math.pi * u2)
end

-- the first predicted flipper contact time (flippers down), or nil within the horizon
local function predictContact(sim: Sim.Sim, horizon: number): number?
	if sim.touchingFlipper then
		return sim.t
	end
	local c = Sim.clone(sim)
	c.outbox = {}
	c.flipHeld = false
	c.nudging = false
	local steps = math.floor(horizon / STEP)
	for _ = 1, steps do
		Sim.step(c)
		if c.state ~= "Play" then
			return nil
		end
		if c.touchL or c.touchR then
			return c.t
		end
	end
	return nil
end

function Bot.play(opts: BotOptions): BotReport
	local balls = math.max(1, opts.balls)
	local policy = opts.policy or "Competent"
	local reaction = opts.reaction or 0.07
	local jitter = opts.jitter or 0.05 -- human-like: a phone tap lands within about +-50 ms (1 SD) of the intent
	local radius = opts.radius or Config.Ball.Radius
	local maxBallTime = opts.maxBallTime or 300
	local launchMode = opts.launch or "Random"
	local lead = opts.lead or 0.02
	local rng = Random.new(opts.seed or 1)
	local lastYield = os.clock()
	local cpu = 0
	local simSeconds = 0

	local lives: { number } = {}
	local totals = {
		flips = 0,
		flipHits = 0,
		perfects = 0,
		bumpers = 0,
		posts = 0,
		slings = 0,
		lanes = 0,
		ramps = 0,
		stuckKicks = 0,
		rescues = 0,
	}
	local stuckAt: { Vector2 } = {}
	local hitLag: { number } = table.create(21, 0)
	local perfectByLag: { number } = table.create(21, 0)
	local reached, sumMaxY, drainsCenter, drainsOutlane, skillShots = 0, 0, 0, 0, 0
	local rampBalls = 0
	local P = Config.Plunger

	for ball = 1, balls do
		local t0 = os.clock()
		local sim = Sim.new({ seed = (opts.seed or 1) * 100003 + ball, layout = opts.layout })
		sim.radius, sim.targetRadius = radius, radius
		Sim.setRules(sim, { kickbackL = false, kickbackR = false, kickbackUnlimited = false })
		local skillLane = 0
		local launchT = 0
		local function doLaunch()
			Sim.placeInPlunger(sim, 0)
			launchT = sim.t -- a weak launch that falls back doesn't count toward the ball's life
			if launchMode == "Skill" and #P.SkillLanes > 0 then
				skillLane = P.SkillLanes[rng:NextInteger(1, #P.SkillLanes)]
				local win = P.SkillWindow[skillLane]
				Sim.setRules(sim, {
					skillLane = skillLane,
					skillWindow = { win[1], win[2] },
					skillSpeed = P.SkillSpeed[skillLane],
				})
				Sim.launch(sim, (win[1] + win[2]) / 2, false)
			else
				Sim.setRules(sim, { skillLane = 0 })
				Sim.launch(sim, rng:NextNumber(0.5, 1), false)
			end
		end
		doLaunch()
		local skillPending = launchMode == "Skill"
		local flippedOnce = false
		local reachedTop = false
		local life = maxBallTime
		local plannedPress = math.huge
		local plannedRelease = math.huge
		local stepIndex = 0
		local maxY = 0
		local lastPressT = -math.huge
		local steps = math.floor(maxBallTime / STEP)
		for _ = 1, steps do
			stepIndex += 1
			-- policy
			if policy == "Random" then
				if not sim.flipHeld and rng:NextNumber() < 2 * STEP then
					Sim.setFlip(sim, true)
					plannedRelease = sim.t + 0.15
				elseif sim.flipHeld and sim.t >= plannedRelease then
					Sim.setFlip(sim, false)
				end
			elseif policy == "Competent" then
				if sim.flipHeld then
					if sim.t >= plannedRelease then
						Sim.setFlip(sim, false)
						plannedRelease = math.huge
					end
				elseif plannedPress < math.huge then
					if sim.t >= plannedPress then
						Sim.setFlip(sim, true)
						plannedPress = math.huge
						plannedRelease = sim.t + 0.25
					end
				elseif stepIndex % 4 == 0 and sim.state == "Play" and sim.y < 140 and (sim.vy < 0 or sim.touchingFlipper) then
					local tc = predictContact(sim, 0.25)
					if tc then
						local press = math.max(tc - lead, sim.t + reaction) + gauss(rng) * jitter
						plannedPress = math.max(press, sim.t)
					end
				end
			end
			Sim.step(sim)
			if sim.y > maxY and sim.state == "Play" then
				maxY = sim.y
			end
			if flippedOnce and sim.y >= 280 then
				reachedTop = true
			end
			local over = false
			for _, ev in Sim.takeEvents(sim) do
				local k = ev.kind
				if k == "Flip" then
					lastPressT = ev.t
				elseif k == "FlipHit" then
					local b = math.clamp(math.floor((ev.t - lastPressT) / 0.005) + 1, 1, 21)
					hitLag[b] += 1
					if ev.perfect then
						perfectByLag[b] += 1
					end
					flippedOnce = true
					skillPending = false
				elseif k == "BumperHit" or k == "PostHit" or k == "SlingHit" then
					skillPending = false
				elseif k == "LaneRoll" then
					if skillPending and ev.lane == skillLane and sim.t - launchT <= P.SkillShotTime then
						skillShots += 1
					end
					skillPending = false
				elseif k == "StuckKick" then
					table.insert(stuckAt, Vector2.new(ev.x, ev.y))
				elseif k == "GateReturn" then
					doLaunch()
				elseif k == "Drain" then
					life = sim.t - launchT
					if math.abs(ev.x) >= 76 then
						drainsOutlane += 1
					else
						drainsCenter += 1
					end
					over = true
				end
			end
			if over then
				break
			end
			if sim.state == "Plunger" then
				doLaunch() -- a rescue put the ball back
			end
		end
		table.insert(lives, life)
		simSeconds += sim.t
		if reachedTop then
			reached += 1
		end
		sumMaxY += maxY
		if sim.stats.ramps > 0 then
			rampBalls += 1
		end
		for k in totals do
			(totals :: any)[k] += (sim.stats :: any)[k]
		end
		cpu += os.clock() - t0
		if opts.yield and os.clock() - lastYield >= 0.2 then
			task.wait()
			lastYield = os.clock()
		end
	end

	table.sort(lives)
	local sum = 0
	for _, l in lives do
		sum += l
	end
	local n = #lives
	local median = if n % 2 == 1 then lives[(n + 1) // 2] else (lives[n // 2] + lives[n // 2 + 1]) / 2
	return {
		balls = n,
		meanLife = sum / n,
		medianLife = median,
		minLife = lives[1],
		maxLife = lives[n],
		reachTopRate = reached / n,
		meanMaxY = sumMaxY / n,
		flips = totals.flips,
		flipHits = totals.flipHits,
		perfects = totals.perfects,
		perfectRate = if totals.flipHits > 0 then totals.perfects / totals.flipHits else 0,
		bumpers = totals.bumpers,
		posts = totals.posts,
		slings = totals.slings,
		lanes = totals.lanes,
		ramps = totals.ramps,
		rampBalls = rampBalls,
		stuckKicks = totals.stuckKicks,
		rescues = totals.rescues,
		drainsCenter = drainsCenter,
		drainsOutlane = drainsOutlane,
		skillShots = skillShots,
		cpuMsPerSimSecond = if simSeconds > 0 then cpu * 1000 / simSeconds else 0,
		stuckAt = stuckAt,
		hitLag = hitLag,
		perfectByLag = perfectByLag,
	}
end

return Bot
