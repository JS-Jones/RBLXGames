--!strict
-- QA round 1: difficulty measurement (checklist item 8). Realistic test-driven bots; see reviews/round-1-qa.md.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local Game = require(SSS.Server.Game) :: any
local Kit = require(RS.Lib.Kit.Server) :: any
local Config = require(RS.Shared.Config) :: any
local T = Game.Test
local S = T.systems()

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local Sim = {}
Sim.MISS = 0.15 -- share of tells a human doesn't notice (looking at the crank, camera)
Sim.WRONG = 0.10 -- panic dodges the wrong way
Sim.FLEE = 18 -- a human starts running when he hunts them and is this close
Sim.GREED = 11 -- a cranker keeps cranking until he's this close

local rng = Random.new(1)

local function newBot(role: string)
	return { role = role, react = rng:NextNumber(0.35, 0.7), seen = -1, notice = true, wrong = false, goal = nil, goalUntil = 0 }
end

local function now(): number
	return Kit.Clock.now()
end

local function move(a: any, dir: Vector3, dt: number)
	if dir.Magnitude < 1e-3 then
		return
	end
	local before = a.virtual
	S.Bots.moveVirtual(a, dir.Unit * Config.WalkSpeed * dt)
	local moved = flat(a.virtual - before).Magnitude
	if moved < Config.WalkSpeed * dt * 0.3 then
		local d = dir.Unit
		local side = Vector3.new(-d.Z, 0, d.X) * (if rng:NextNumber() < 0.5 then 1 else -1)
		S.Bots.moveVirtual(a, side * Config.WalkSpeed * dt)
	end
end

local function goTo(a: any, goal: Vector3, dt: number)
	local d = flat(goal - a.virtual)
	if d.Magnitude < 0.3 then
		return
	end
	if d.Magnitude < Config.WalkSpeed * dt then
		S.Bots.moveVirtual(a, d)
		return
	end
	move(a, d, dt)
end

local function fleeGoal(a: any, b: any): Vector3
	if b.goal and now() < b.goalUntil then
		return b.goal
	end
	local p = a.virtual
	local nz = S.Nozzle.cf().Position
	local best, bs = p, -math.huge
	for i = 1, S.Nav.count() do
		local q = S.Nav.node(i)
		local s = flat(q - nz).Magnitude - 0.6 * flat(q - p).Magnitude + rng:NextNumber(0, 6)
		if s > bs then
			best, bs = q, s
		end
	end
	b.goal = best
	b.goalUntil = now() + 2
	return best
end

local function hold(a: any, on: boolean)
	if on and not a.holding then
		a.holdSince = now()
	end
	a.holding = on
end

local function armedGlove(): number?
	for _, id in S.Gloves.list() do
		if S.Gloves.state(id) == "armed" then
			return id
		end
	end
	return nil
end

local function step(a: any, b: any, dt: number)
	local A = S.Actors
	if not A.isFree(a) or S.Ragdoll.isDown(a) or not a.virtual then
		a.holding = false
		return
	end
	local p = a.virtual
	local cf = S.Nozzle.cf()
	local nz = cf.Position
	local rel = flat(p - nz)
	local near = rel.Magnitude
	local st = S.Nozzle.state()
	-- 1. react to a tell (or keep running out of an active suction)
	if st == "WINDUP" or (st == "ATTACK" and S.Nozzle.windupInfo() == "Suction") then
		local name, at = S.Nozzle.windupInfo()
		if b.seen ~= at then
			b.seen = at
			b.notice = rng:NextNumber() >= Sim.MISS
			b.wrong = rng:NextNumber() < Sim.WRONG
		end
		if b.notice and now() - at >= b.react and near < 28 then
			hold(a, false)
			local away = if near > 0.1 then rel.Unit else flat(-cf.LookVector).Unit
			local side = flat(cf.RightVector) * (if flat(cf.RightVector):Dot(rel) >= 0 then 1 else -1)
			local dir = if name == "Suction" then (away * 2 + side) else (side + away)
			if b.wrong then
				dir = -away + side * 0.2
			end
			move(a, dir, dt)
			return
		end
		if a.holding then
			return -- still cranking / unlatching, frozen in place
		end
	end
	local hunted = S.Nozzle.target() == a and (st == "HUNT" or st == "WINDUP")
	local role = b.role
	local armed = armedGlove()
	if armed and (role == "crank" or role == "lure") then
		role = "lure"
	end
	if role == "crank" or role == "helper" then
		local cp = S.Gloves.crankPos(1)
		if cp and S.Gloves.state(1) == "idle" and not (hunted and near < Sim.GREED) then
			if flat(cp - p).Magnitude > 2.5 then
				hold(a, false)
				goTo(a, cp, dt)
			else
				hold(a, true)
			end
			return
		end
		hold(a, false)
		if hunted and near < Sim.FLEE then
			goTo(a, fleeGoal(a, b), dt)
		end
		return
	end
	if role == "lure" and armed then
		hold(a, false)
		local z = S.Gloves.zoneCenter(armed) :: Vector3
		local beyond = z + flat(z - nz).Unit * 9
		if near < 7 then
			goTo(a, fleeGoal(a, b), dt)
		else
			goTo(a, beyond, dt)
		end
		return
	end
	if role == "rescue" and S.Bin.count() > 0 then
		local latch = S.Bin.latchPos()
		if st == "GASSED" or st == "BELL" or flat(latch - p).Magnitude < 9 then
			if S.Bin.nearLatch(a) then
				hold(a, true)
			else
				hold(a, false)
				goTo(a, latch, dt)
			end
			return
		end
	end
	hold(a, false)
	if hunted and near < Sim.FLEE then
		goTo(a, fleeGoal(a, b), dt)
		return
	end
	-- popcorn when he's not close
	local live = S.Popcorn.live()
	local spots = workspace.World.Den.PopcornSpots
	local best, bd = nil, math.huge
	for _, n in live do
		local sp = spots:FindFirstChild(n)
		if sp and (sp:GetAttribute("Gate") or "") == "" then
			local d = flat(sp.Position - p).Magnitude
			if d < bd then
				best, bd = sp.Position, d
			end
		end
	end
	if best and near > 14 then
		goTo(a, best, dt)
	end
end

-- names -> roles; returns metrics
function Sim.round(roles: { string }, seed: number, dt: number?): { [string]: any }
	local d = dt or 0.1
	T.boot(seed)
	rng = Random.new(seed * 7 + 1)
	local hs, bots = {}, {}
	for i, r in roles do
		local h = T.add("P" .. i)
		hs[i] = h
		bots[i] = newBot(r)
	end
	T.toRound()
	local t, kdAt, hits = 0, nil :: number?, 0
	local windups, lastSt = 0, ""
	local firstCap: { [number]: number } = {}
	local ragWas: { [number]: boolean } = {}
	local capTimes = {}
	local lastCaps: { [number]: number } = {}
	local clock0 = os.clock()
	while Kit.Rounds.isPlaying() and t < 200 do
		for i, h in hs do
			local a = T.actor(h)
			if a then
				local ok, err = pcall(step, a, bots[i], d)
				if not ok then
					warn("sim bot " .. tostring(err))
				end
			end
		end
		local el = Kit.Rounds.elapsed()
		Kit.Test.step(d)
		t += d
		local stNow = S.Nozzle.state()
		if stNow == "WINDUP" and lastSt ~= "WINDUP" then
			windups += 1
		end
		lastSt = stNow
		if not kdAt and S.Gloves.knockdowns() > 0 then
			kdAt = el + d
		end
		for i, h in hs do
			local a = T.actor(h)
			if a then
				local down = S.Ragdoll.isDown(a)
				if down and not ragWas[i] then
					hits += 1
				end
				ragWas[i] = down
				if a.captures > (lastCaps[i] or 0) then
					lastCaps[i] = a.captures
					table.insert(capTimes, t)
					firstCap[i] = firstCap[i] or t
				end
			end
		end
	end
	local lr = T.lastRound()
	local caps, caught, slips, outs, rescues = 0, 0, 0, 0, 0
	for _, pl in (lr.players or {}) do
		caps += pl.captures
		slips += pl.slips
		rescues += pl.rescues or 0
		if pl.captures > 0 then
			caught += 1
		end
		if pl.out then
			outs += 1
		end
	end
	return {
		reason = lr.reason or "?",
		seconds = lr.seconds or t,
		kdAt = kdAt,
		caps = caps,
		caught = caught,
		n = #roles,
		slips = slips,
		hits = hits,
		windups = windups,
		rescues = rescues,
		outs = outs,
		errors = lr.errors or 0,
		stuck = lr.stuck or 0,
		cpu = os.clock() - clock0,
	}
end

local saved: { { any } } = {}
local function set(tbl: any, key: any, val: any)
	table.insert(saved, { tbl, key, tbl[key] })
	tbl[key] = val
end
local patches: { { any } } = {}
local function patch(tbl: any, key: string, fn: any)
	table.insert(patches, { tbl, key, tbl[key] })
	tbl[key] = fn
end

-- v: { crank = {solo, multi}, huntScale = {solo, 2-3}, hunt = {b1,b2,b3}, jab = {ragdoll, knock}, hay = {ragdoll, knock},
--      punchTime, followTell, zoneOnSwing, pull = Normal pull, binSolo, gassed = {..}, suction = {..} }
function Sim.apply(v: { [string]: any })
	local C = Config
	if v.crank then
		set(C.Scaling[1], "crank", v.crank[1])
		for i = 2, 4 do
			set(C.Scaling[i], "crank", v.crank[2])
		end
	end
	if v.huntScale then
		set(C.Scaling[1], "hunt", v.huntScale[1])
		set(C.Scaling[2], "hunt", v.huntScale[2])
	end
	if v.hunt then
		set(C.Nozzle, "Hunt", v.hunt)
	end
	if v.jab then
		set(C.Attacks.Jab, "ragdoll", v.jab[1])
		set(C.Attacks.Jab, "knock", v.jab[2])
	end
	if v.hay then
		set(C.Attacks.Haymaker, "ragdoll", v.hay[1])
		set(C.Attacks.Haymaker, "knock", v.hay[2])
	end
	if v.punchTime then
		set(C.Nozzle, "PunchTime", v.punchTime)
	end
	if v.pull then
		set(C.PullSpeed, "Normal", v.pull)
	end
	if v.binSolo then
		set(C.Scaling[1], "binTime", v.binSolo)
	end
	if v.gassed then
		set(C.Nozzle, "Gassed", v.gassed)
	end
	if v.suction then
		set(C.SuctionRange, "Normal", v.suction[1])
		set(C.SuctionRange, "Small", v.suction[2])
	end
	if v.followTell then
		local orig = S.Nozzle.beginAttack
		patch(S.Nozzle, "beginAttack", function(name: string, target: any?)
			local st = S.Nozzle.debugState()
			if name == "Suction" and st.state == "HUNT" and st.gauge < st.gaugeMax and target and S.Ragdoll.isDown(target) then
				local t0 = C.Attacks.Suction.tell
				C.Attacks.Suction.tell = v.followTell
				orig(name, target)
				C.Attacks.Suction.tell = t0
			else
				orig(name, target)
			end
		end)
	end
	if v.zoneOnSwing then
		local origStep = S.Gloves.step
		patch(S.Gloves, "step", function(dt: number)
			local real = S.Nozzle.state
			S.Nozzle.state = function()
				local s = real()
				if s ~= "ATTACK" then
					return "BELL"
				end
				return s
			end
			local ok, err = pcall(origStep, dt)
			S.Nozzle.state = real
			if not ok then
				error(err)
			end
		end)
	end
end

function Sim.restore()
	for i = #patches, 1, -1 do
		local p = patches[i]
		p[1][p[2]] = p[3]
	end
	table.clear(patches)
	for i = #saved, 1, -1 do
		local s = saved[i]
		s[1][s[2]] = s[3]
	end
	table.clear(saved)
end

function Sim.batch(label: string, roles: { string }, seeds: { number }, dt: number?): { [string]: any }
	local agg = { rounds = 0, wins = 0, allOut = 0, caps = 0, caught = 0, players = 0, kd = {}, slips = 0, hits = 0, windups = 0, rescues = 0, errors = 0, cpu = 0, secs = 0 }
	local lines = {}
	for _, s in seeds do
		local r = Sim.round(roles, s, dt)
		agg.rounds += 1
		agg.wins += if r.reason == "teamWin" then 1 else 0
		agg.allOut += if r.reason == "allOut" then 1 else 0
		agg.caps += r.caps
		agg.caught += r.caught
		agg.players += r.n
		agg.slips += r.slips
		agg.hits += r.hits
		agg.windups += r.windups
		agg.rescues += r.rescues
		agg.errors += r.errors
		agg.cpu += r.cpu
		agg.secs += r.seconds
		if r.kdAt then
			table.insert(agg.kd, r.kdAt)
		end
		table.insert(lines, string.format("  seed %d: %s t=%.0f kd=%s caps=%d caught=%d/%d hits=%d slips=%d outs=%d cpu=%.1fs", s, r.reason, r.seconds, if r.kdAt then string.format("%.0f", r.kdAt) else "-", r.caps, r.caught, r.n, r.hits, r.slips, r.outs, r.cpu))
	end
	table.sort(agg.kd)
	agg.kdShare = #agg.kd / agg.rounds
	local med = if #agg.kd > 0 then agg.kd[math.ceil(#agg.kd / 2)] else -1
	agg.median = med
	agg.summary = string.format("%s: rounds=%d teamWin=%d%% allOut=%d%% caps/player/round=%.2f caughtOnce=%d%% medianKD=%.0fs kdRounds=%d%% hits/round=%.1f windups/round=%.1f slips/player=%.1f rescues/round=%.1f meanLen=%.0fs",
		label, agg.rounds, math.floor(100 * agg.wins / agg.rounds + 0.5), math.floor(100 * agg.allOut / agg.rounds + 0.5), agg.caps / agg.players, math.floor(100 * agg.caught / agg.players + 0.5), med, math.floor(100 * #agg.kd / agg.rounds + 0.5), agg.hits / agg.rounds, agg.windups / agg.rounds, agg.slips / agg.players, agg.rescues / agg.rounds, agg.secs / agg.rounds)
	print(agg.summary .. (if Sim.VERBOSE then "\n" .. table.concat(lines, "\n") else ""))
	return agg
end

-- GDD §2 bands that M1 can measure (team-win bands need 3 gloves: M2)
local function bands(label: string, four: any, solo: any?): { string }
	local bad = {}
	if four.median < 40 or four.median > 80 then
		table.insert(bad, string.format("%s first knockdown median %.0f s (band 40-80)", label, four.median))
	end
	if four.kdShare < 0.85 then
		table.insert(bad, string.format("%s rounds with a knockdown %d%% (band >= 85%%)", label, math.floor(four.kdShare * 100 + 0.5)))
	end
	local caught = four.caught / four.players
	if caught < 0.75 then
		table.insert(bad, string.format("%s caught at least once %d%% (band >= 75%%)", label, math.floor(caught * 100 + 0.5)))
	end
	local slips = four.slips / four.players
	if slips < 2 or slips > 6 then
		table.insert(bad, string.format("%s slips per player %.1f (band 2-6)", label, slips))
	end
	if four.rescues / four.rounds < 2 then
		table.insert(bad, string.format("%s rescues per 4-player round %.1f (band >= 2)", label, four.rescues / four.rounds))
	end
	if solo and solo.median >= 0 and solo.median < 30 then
		table.insert(bad, string.format("%s solo first knockdown median %.0f s (a 3-minute round won in < 30 s)", label, solo.median))
	end
	return bad
end

local SEEDS = {}
for i = 1, 20 do
	table.insert(SEEDS, i)
end
local FOUR = { "crank", "helper", "rescue", "popcorn" }

test("difficulty, CURRENT Config (realistic bots: 0.35-0.7 s reaction, 15% missed tells, 10% wrong-way dodges)", function()
	local solo = Sim.batch("CURRENT solo", { "crank" }, SEEDS)
	local four = Sim.batch("CURRENT 4p", FOUR, SEEDS)
	expect(solo.errors == 0 and four.errors == 0, "round errors")
	local bad = bands("CURRENT", four, solo)
	expect(#bad == 0, "outside the GDD bands:\n" .. table.concat(bad, "\n"))
end)

test("difficulty, CURRENT Config, glove ignored (the chase alone over a full round)", function()
	Sim.batch("CHASE-ONLY solo", { "popcorn" }, SEEDS)
	Sim.batch("CHASE-ONLY 4p", { "popcorn", "popcorn", "rescue", "popcorn" }, SEEDS)
end)

test("difficulty, engineer bot policies for comparison (T.simulateRound)", function()
	for _, pol in { "mixed", "novice" } do
		local lines = {}
		for seed = 1, 8 do
			local r = T.simulateRound({ "A", "B", "C", "D" }, 300 + seed, { policy = pol })
			table.insert(lines, string.format("%s t=%.0f caps=%d", tostring(r.reason), r.seconds or -1, r.captures or -1))
		end
		print(pol .. " 4p: " .. table.concat(lines, " | "))
	end
end)

test("difficulty, QA PROPOSAL A (prototyped with test-side patches; report only)", function()
	Sim.apply({ zoneOnSwing = true, crank = { 8, 10 }, jab = { 1.5, 12 }, hay = { 1.8, 24 }, punchTime = 0.2, followTell = 0.3 })
	local ok, err = pcall(function()
		local solo = Sim.batch("PROPOSAL-A solo", { "crank" }, SEEDS)
		local four = Sim.batch("PROPOSAL-A 4p", FOUR, SEEDS)
		local bad = bands("PROPOSAL-A", four, solo)
		print("PROPOSAL-A still outside: " .. (if #bad == 0 then "none" else table.concat(bad, "; ")))
	end)
	Sim.restore()
	expect(ok, tostring(err))
end)
