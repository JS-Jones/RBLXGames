--!strict
-- QA (round 1): softlocks, every end reason, join / leave at bad moments, and exploits (remote spam, fire rate,
-- fake hits, draft picks outside the offer, abilities without the card). Headless; fakes only.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")

local Config = require(RS.Shared.Config) :: any
local Game = require(SSS.Server.Game) :: any
local Kit = require(RS.Lib.Kit.Server) :: any
local P = require(SSS.Server.Game.Pigeons) :: any
local KitConfig = require(SSS.Server.Game.KitConfig) :: any
local T = Game.Test

local turretH: any = nil
local function now(): number
	return Kit.Clock.now()
end
local function tick(n: number?)
	for _ = 1, n or 1 do
		if turretH and turretH.present then
			local t = now()
			T.aim(turretH, Vector3.new(math.sin(t), -0.1, math.cos(t)).Unit)
		end
		T.run(0.25, 0.25)
	end
end
local function runFor(s: number)
	tick(math.floor(s / 0.25 + 0.5))
end
local function runUntil(p: string, max: number?): boolean
	local t = 0
	while T.match().phase ~= p and t < (max or 60) do
		tick()
		t += 0.25
	end
	return T.match().phase == p
end
local function kitUntil(p: string, max: number?): boolean
	local t = 0
	while T.phase() ~= p and t < (max or 60) do
		tick()
		t += 0.25
	end
	return T.phase() == p
end
local function goal(h: any)
	T.place(h, T.anchors().goalCenter + Vector3.new(0, 5, 0))
end

test("softlock: the turret leaves mid-Draft -> turretLeft, Results, and the other two start the next match", function()
	T.boot(301)
	local a, b, c = T.add("A"), T.add("B"), T.add("C")
	turretH = a
	expect(T.startMatch(a), "start")
	expect(T.match().phase == "Draft", "in draft")
	T.remove(a)
	turretH = nil
	tick(2)
	expect(T.phase() == "Results", "results: " .. T.phase())
	local rb = T.results(b)
	expect(rb.reason == "turretLeft" and rb.you.won == true and T.results(c).you.won == true, "pigeons win")
	expect(kitUntil("Playing", 60), "a new match starts with 2 players")
	local tp = T.turret().player
	expect(tp == b.id or tp == c.id, "one of them seated")
	expect(T.stats().errors == 0, "errors " .. T.stats().errors)
end)

test("softlock: every pigeon leaves mid-Crossing -> flockLeft; the lone turret waits in the lobby", function()
	T.boot(302)
	local a, b, c = T.add("A"), T.add("B"), T.add("C")
	turretH = a
	expect(T.startMatch(a), "start")
	expect(runUntil("Crossing"), "crossing")
	T.remove(b)
	tick()
	expect(T.match().ended == nil, "one pigeon left: match goes on")
	T.remove(c)
	tick(2)
	expect(T.results(a) and T.results(a).reason == "flockLeft" and T.results(a).you.won == false, "flockLeft, no win")
	runFor(Config.Rounds.results + 30)
	expect(T.phase() == "Lobby" and workspace:GetAttribute("KitWaiting") == true, "lobby waiting: " .. T.phase())
	expect(a.attrs.PigeonState == "free" and workspace:GetAttribute("MatchPhase") == "", "turret freed")
	turretH = nil
end)

test("softlock: a pigeon leaves mid-Draft without picking; the Draft closes on time and the match goes on", function()
	T.boot(303)
	local a, b, c = T.add("A"), T.add("B"), T.add("C")
	turretH = a
	expect(T.startMatch(a), "start")
	T.pick(a, T.offer(a)[1])
	T.pick(b, T.offer(b)[1])
	T.remove(c)
	local t = 0
	while T.match().phase == "Draft" and t < 12 do
		tick()
		t += 0.25
	end
	expect(T.match().phase == "Reveal" and t <= Config.Match.Draft + 0.5, "draft closed after " .. t)
	expect(runUntil("Crossing"), "crossing")
	goal(b)
	expect(runUntil("Draft", 12) and T.match().round == 2, "round 2")
	expect(T.stats().errors == 0, "errors")
	turretH = nil
end)

test("late join (real kit order: join -> Rounds.enter -> onJoin): spectates, then flies from the next Draft", function()
	T.boot(304)
	local a, b = T.add("A"), T.add("B")
	turretH = a
	expect(T.startMatch(a), "start")
	expect(runUntil("Crossing"), "crossing")
	local late = T.add("Late") -- the kit auto-enters a queued late joiner inside its join(), before onJoin
	print("QA late joiner state right after join:", late.attrs.PigeonState, "role", late.attrs.Role)
	local first = late.attrs.PigeonState
	goal(b)
	expect(runUntil("Draft", 12) and T.match().round == 2, "round 2")
	expect(late.attrs.PigeonState == "nest", "late joiner in the nest for round 2: " .. tostring(late.attrs.PigeonState))
	expect(#T.offer(late) >= 3, "and gets a draft offer")
	expect(first == "spectate", "a mid-match joiner must spectate until the next Draft, got " .. tostring(first))
	turretH = nil
end)

test("late join after round 4 / after lateJoinUntil: watches (never a free, unhittable bird over the live field)", function()
	T.boot(305)
	local a, b = T.add("A"), T.add("B")
	turretH = a
	expect(T.startMatch(a), "start")
	local t0 = now()
	while (T.match().round < 5 or now() - t0 < Config.Rounds.lateJoinUntil + 5) and T.match().ended == nil and now() - t0 < 400 do
		if T.match().phase == "Crossing" and b.attrs.PigeonState == "fly" then
			goal(b)
		end
		tick()
	end
	expect(T.match().ended == nil and T.match().round >= 5, "still running at round " .. T.match().round)
	local late = T.add("Late2")
	print("QA joiner at round", T.match().round, "after", math.floor(now() - t0), "s:", late.attrs.PigeonState)
	expect(late.attrs.PigeonState == "spectate", "late joiner state " .. tostring(late.attrs.PigeonState))
	turretH = nil
end)

test("falls and resets poof with no turret credit; the match then ends as a wipe", function()
	T.boot(306)
	local a, b, c = T.add("A"), T.add("B"), T.add("C")
	turretH = a
	expect(T.startMatch(a), "start")
	expect(runUntil("Crossing"), "crossing")
	runFor(1.25)
	T.place(b, Vector3.new(0, -20, 0))
	tick()
	expect(b.attrs.PigeonState == "out", "fell -> out")
	local evs = T.events(a, "poof")
	expect(#evs == 1 and evs[1][2].cause == "fall", "cause fall")
	T.poof(c, "reset")
	expect(Kit.Score.get(a) == 0, "no turret credit: " .. Kit.Score.get(a))
	tick(2)
	expect(T.match().phase == "Recap", "nobody flying -> Recap")
	runFor(Config.Match.Recap + 0.5)
	expect(T.results(a) and T.results(a).reason == "wipe", "wipe")
	turretH = nil
end)

test("error: 3 tick errors in one match end it as 'error' (back to lobby, no finish pay)", function()
	T.boot(307)
	local a, b = T.add("A"), T.add("B")
	turretH = a
	expect(T.startMatch(a), "start")
	local real = P.step
	P.step = function()
		error("qa injected")
	end
	tick(4)
	P.step = real
	local r = T.results(b)
	expect(r and r.reason == "error", "error end: " .. tostring(r and r.reason))
	expect(r.you.score == 0, "no finish pay: " .. r.you.score)
	expect(kitUntil("Lobby", 15), "back to lobby")
	turretH = nil
end)

test("short: a player drops during the kit Countdown -> no match with 1 player, no softlock", function()
	T.boot(308)
	local a, b = T.add("A"), T.add("B")
	expect(kitUntil("Countdown", 40), "countdown")
	T.remove(b)
	runFor(8)
	print("QA after a Countdown drop:", T.phase(), "match", T.match().phase, "reason", tostring(Kit.Test.lastReason()))
	expect(T.match().phase == "" or T.match().ended ~= nil, "no live match with 1 player")
	runFor(20)
	expect(T.phase() == "Lobby", "lobby: " .. T.phase())
	expect(a.attrs.PigeonState == "free", "free: " .. tostring(a.attrs.PigeonState))
end)

test("exploit: TurretFire spam = 1 volley per cooldown; pigeons can't aim / fire / Barrage; turret can't dash", function()
	T.boot(309)
	local a, b = T.add("A"), T.add("B")
	turretH = a
	expect(T.startMatch(a), "start")
	expect(runUntil("Crossing"), "crossing")
	local s0 = T.turret().stats.shots
	local okN = 0
	for _ = 1, 30 do
		if T.fire(a, Vector3.new(0, 0.2, 1).Unit) then
			okN += 1
		end
	end
	expect(okN == 1 and T.turret().stats.shots == s0 + 1, "spam accepted " .. okN)
	local ok, why = T.aim(b, Vector3.new(0, 0, 1)), nil
	expect(not ok, "pigeon aim")
	ok, why = T.fire(b, Vector3.new(0, 0, 1))
	expect(not ok, "pigeon fire " .. tostring(why))
	ok, why = T.ability(b, "Barrage")
	expect(not ok, "pigeon barrage " .. tostring(why))
	ok, why = T.dash(a, Vector3.new(1, 0, 0))
	expect(not ok, "turret dash " .. tostring(why))
	ok, why = T.ability(a, "PoopBomb")
	expect(not ok, "turret poop " .. tostring(why))
	turretH = nil
end)

test("exploit: draft picks outside the offer, twice, out of phase, cross-side and odd ids are refused", function()
	T.boot(310)
	local a, b, c = T.add("A"), T.add("B"), T.add("C")
	turretH = a
	expect(T.startMatch(a), "start")
	local offerB, offerC = T.offer(b), T.offer(c)
	local notOffered = nil
	for _, id in { "SpeedFeathers", "FeatherShield", "PoopBomb", "DashPlus", "SmallerBird", "Invisibility", "SecondChance" } do
		if not table.find(offerB, id) then
			notOffered = id
			break
		end
	end
	expect(not T.pick(b, notOffered), "a real card not in my offer")
	local onlyC = nil
	for _, id in offerC do
		if not table.find(offerB, id) then
			onlyC = id
		end
	end
	if onlyC then
		expect(not T.pick(b, onlyC), "someone else's card")
	end
	expect(not T.pick(a, offerB[1]), "turret picks a pigeon card")
	expect(not T.pick(b, "Barrage"), "pigeon picks a turret upgrade")
	local ok = Kit.Test.remote(b, "DraftPick", 5)
	local ok2 = Kit.Test.remote(b, "DraftPick", "SpeedFeathers", "extra")
	expect(not ok and not ok2, "bad arg types rejected")
	runFor(2) -- refill the DraftPick rate bucket (2/s, burst 3) the refused calls above used up
	local got = 0
	for _ = 1, 6 do
		if T.pick(b, offerB[1]) then
			got += 1
		end
	end
	expect(got == 1, "one pick only, got " .. got)
	expect(T.state(b).stacks[offerB[1]] == 1, "stacked once")
	expect(runUntil("Reveal"), "reveal")
	expect(not T.pick(c, offerC[1]), "pick after the Draft refused")
	turretH = nil
end)

test("exploit: abilities without the card, unknown ids, dash in the nest / Countdown, NaN vectors", function()
	T.boot(311)
	local a, b = T.add("A"), T.add("B")
	turretH = a
	expect(T.startMatch(a), "start")
	local ok, why = T.dash(b, Vector3.new(1, 0, 0))
	expect(not ok, "dash in the nest " .. tostring(why))
	expect(runUntil("Countdown"), "countdown")
	P.setState(b, "fly")
	ok, why = T.dash(b, Vector3.new(1, 0, 0))
	expect(not ok and why == "phase", "dash in the countdown " .. tostring(why))
	P.setState(b, "nest")
	expect(runUntil("Crossing"), "crossing")
	runFor(1.25)
	T.place(b, Vector3.new(30, 50, 60))
	ok, why = T.ability(b, "Invisibility")
	if (T.state(b).stacks.Invisibility or 0) == 0 then
		expect(not ok, "invisibility without the card")
	end
	expect(not Kit.Test.remote(b, "PigeonAbility", "SecondChance"), "unknown ability id")
	if (T.turret().derived.stormSecs or 0) == 0 then
		expect(not T.ability(a, "Barrage"), "barrage without the card")
	end
	local nan = Vector3.new(0 / 0, 0, 0)
	expect(not T.fire(a, nan) and not T.aim(a, nan), "NaN aim/fire")
	local okDash = Kit.Test.remote(b, "Dash", nan)
	expect(not okDash, "NaN dash rejected by Net")
	-- no inbound remote carries a position, hit, crossing or Crumb value
	for name, spec in KitConfig.remotes() do
		if spec.dir ~= "out" then
			for _, arg in spec.args do
				local t = if type(arg) == "table" then arg.t else arg
				expect(t == "vec3" or t == "bool" or t == "enum" or t == "id", name .. " takes a " .. tostring(t))
			end
		end
	end
	turretH = nil
end)

test("exploit: a speed / teleport hacker is flagged by Guard (log-only in M1: the server still pays the crossing)", function()
	T.boot(312)
	local a, b = T.add("A"), T.add("B")
	turretH = a
	expect(T.startMatch(a), "start")
	expect(runUntil("Crossing"), "crossing")
	local g0 = T.stats().guard
	T.guard(b, Vector3.new(0, 0, -500), 0.1)
	T.guard(b, Vector3.new(0, 0, -20), 0.1)
	print("QA guard flags after a 500-stud blink:", T.stats().guard - g0, "Enforce =", tostring(Config.Guard.Enforce))
	expect(T.stats().guard > g0, "teleport flagged")
	turretH = nil
end)
