--!strict
-- Gameplay-engineer tests, B2 cards (contract §7.4, design/cards.md rev 4): every B2 card and upgrade changes
-- server behaviour (or the attribute its client reads), the 3-ability rule, and the pure Flight.live mods.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")

local Config = require(RS.Shared.Config) :: any
local Flight = require(RS.Shared.Flight) :: any
local Cards = require(RS.Shared.Cards) :: any
local Game = require(SSS.Server.Game) :: any
local Kit = require(RS.Lib.Kit.Server) :: any
local P = require(SSS.Server.Game.Pigeons) :: any
local Turret = require(SSS.Server.Game.Turret) :: any
local Ctx = require(SSS.Server.Game.Ctx) :: any
local T = Game.Test

local CP, CT = Config.Cards.Pigeon, Config.Cards.Turret
local gunner: any = nil

local function now(): number
	return Kit.Clock.now()
end
local function tick(n: number?)
	for _ = 1, n or 1 do
		if gunner then
			local t = now()
			T.aim(gunner, Vector3.new(math.sin(t), -0.1, math.cos(t)).Unit)
		end
		T.run(0.1, 0.1)
	end
end
local function runFor(s: number)
	tick(math.floor(s / 0.1 + 0.5))
end
local function runUntil(p: string, max: number?): boolean
	local t = 0
	while T.match().phase ~= p and t < (max or 60) do
		tick()
		t += 0.1
	end
	return T.match().phase == p
end

-- turret + 3 pigeons in the Crossing (past the nest-safe second); c and d parked far apart
local function setup(seed: number, give: { [string]: any }?): (any, any, any, any)
	T.boot(seed)
	local a = T.add("Gunner")
	local b, c, d = T.add("B"), T.add("C"), T.add("D")
	gunner = a
	expect(T.startMatch(a), "start")
	expect(runUntil("Reveal"), "reveal") -- after the Draft's auto-picks, before the Countdown refill
	for id in give or {} do
		for _, h in { a, b, c } do
			local st = T.state(h).stacks
			if (st[id] or 0) > 0 then
				T.give(h, id, -1) -- an auto-pick of the same card: start clean below
			end
		end
	end
	for id, who in give or {} do
		T.give(if who == "a" then a elseif who == "c" then c else b, id, 1)
	end
	expect(runUntil("Crossing"), "crossing")
	runFor(1.3)
	T.place(c, Vector3.new(-120, 100, -150))
	T.place(d, Vector3.new(120, 100, -150))
	return a, b, c, d
end

local function hitAt(h: any, pos: Vector3): string?
	T.place(h, pos, Vector3.zero)
	P.rec(h).invulnUntil = 0
	return T.hit(h)
end

local function ends(h: any, from: number): ({ any }, { any })
	local sp, en = {}, {}
	local all = Kit.Test.outbox(h, "Snowballs")
	for i = from + 1, #all do
		for _, s in all[i][1].spawns do
			table.insert(sp, s)
		end
		for _, e in all[i][1].ends do
			table.insert(en, e)
		end
	end
	return sp, en
end

-- pure ---------------------------------------------------------------------------------------------------------
test("cards data: 17 + 18 B2 cards in the pool, Later never offered, derive caps", function()
	local n2 = { pigeon = 0, turret = 0 }
	for _, d in Cards.Defs do
		if d.m == 2 then
			n2[d.side] += 1
		end
	end
	expect(n2.pigeon == 17 and n2.turret == 18, "B2 counts " .. n2.pigeon .. "/" .. n2.turret)
	expect(#Cards.pool("pigeon") == 24 and #Cards.pool("turret") == 25, "pool sizes " .. #Cards.pool("pigeon") .. "/" .. #Cards.pool("turret"))
	local rng = Random.new(9)
	for _ = 1, 300 do
		for _, id in Cards.offer(rng, "turret", {}, 9, 3, 3) do
			expect(Cards.Defs[id].m <= 2, "Later card offered: " .. id)
		end
	end
	local full: { [string]: number } = {}
	for id, d in Cards.Defs do
		full[id] = d.max
	end
	local p, t = Cards.derive("pigeon", full, 3), Cards.derive("turret", full, 3)
	expect(p.luck == 0.3 and p.headStart == 4 and p.sink == 10 and p.adrenaline == 2 and p.hover == 1, "pigeon caps a")
	expect(p.showOffCrumbs == 7 and p.boing == 45 and p.nestEgg == 2 and p.quiet == 0.65 and p.bodyguard == 20, "pigeon caps b")
	expect(p.flockUp == 40 and p.blinkUses == 3 and p.mirror == 2 and p.mindSwapSecs == 6 and p.discoSecs == 8 and p.flockShieldUses == 2, "pigeon caps c")
	expect(t.zoomFov == 24 and t.slowSecs == 3 and t.salvo == 4 and t.tracers == 1 and t.bounty == 20 and t.pierce == 3, "turret caps a")
	expect(t.ricochet == 2 and t.paintSecs == 8 and t.warnRadius == 4 and t.wind == 25 and t.homing == 55 and t.netSecs == 2.5, "turret caps b")
	expect(t.flak == 12 and t.hotStreak == 1 and t.empRange == 100 and t.jammer == 60 and t.megaUses == 2 and t.lockSecs == 8, "turret caps c")
	local one = Cards.derive("pigeon", { GlideMaster = 1, HeadStart = 1, Boing = 1 }, 3)
	expect(one.sink == 11 and one.headStart == 2 and one.boing == 25, "1 stack values")
end)

test("ability slots: with 3 distinct abilities no 4th ability card is offered", function()
	local st = { PoopBomb = 1, Invisibility = 1, Blink = 1 }
	local rng = Random.new(3)
	for _ = 1, 300 do
		for _, id in Cards.offer(rng, "pigeon", st, 9, 3, 3) do
			local d = Cards.Defs[id]
			expect(d.kind ~= "ability" or st[id] ~= nil, "4th ability offered: " .. id)
		end
	end
	expect(Cards.eligible("PoopBomb", st) and not Cards.eligible("ShowOff", st), "eligible")
	expect(#Cards.abilities({ Barrage = 1, MegaShell = 1 }) == 2, "turret abilities")
end)

test("Flight.live: Head Start, Flock Up, Jammer, Shield Breaker, Glide Master, Hover, Net", function()
	local attrs: { [string]: any } = { PigeonState = "fly", SpeedMult = 1, HeadStart = 2 }
	local w: { [string]: any } = { GateAt = 100 }
	local function m(t: number, pos: Vector3?): any
		return Flight.live(function(k)
			return attrs[k]
		end, function(k)
			return w[k]
		end, t, pos)
	end
	local base = Config.Flight.MaxH
	expect(math.abs(m(101).maxH - base * CP.HeadStartMult) < 1e-6 and math.abs(m(102.5).maxH - base) < 1e-6, "head start window")
	attrs.FlockBoost = CP.FlockUpMult
	expect(math.abs(m(200).maxH - base * 1.1) < 1e-6, "flock up")
	attrs.FlockBoost = 1
	w.JammerRadius = 40
	expect(math.abs(m(200, Vector3.new(30, 80, 10)).maxH - base * CT.JammerMult) < 1e-6, "jammer (flat distance)")
	expect(math.abs(m(200, Vector3.new(30, 80, 60)).maxH - base) < 1e-6, "outside the jammer")
	attrs.SlowUntil = 205
	expect(math.abs(m(200).maxH - base * CT.SlowMult) < 1e-6 and math.abs(m(206).maxH - base) < 1e-6, "shield breaker slow")
	attrs.Sink = 11
	attrs.Hover = true
	attrs.NetUntil = 210
	local mm = m(209)
	expect(mm.sink == 11 and mm.hover == true and mm.netted == true and m(211).netted == false, "sink / hover / net")
	-- Hover: no stick holds still; Net: sinks at NetDrop even when flapping
	local b = Flight.body(Vector3.new(0, 50, 0))
	b.vel = Vector3.new(0, -10, -30)
	local hov = Flight.mods({ hover = true })
	for _ = 1, 60 do
		b = Flight.step(b, { move = Vector3.zero, flap = false, flapPressed = false }, hov, 1 / 30, nil, nil, 0)
	end
	expect(b.vel.Magnitude < 1, "hover holds still: " .. tostring(b.vel))
	local nb = Flight.body(Vector3.new(0, 50, 0))
	for _ = 1, 30 do
		nb = Flight.step(nb, { move = Vector3.zero, flap = true, flapPressed = false }, Flight.mods({ netted = true }), 1 / 30, nil, nil, 0)
	end
	expect(math.abs(nb.vel.Y + CT.NetDrop) < 0.5, "netted sinks " .. nb.vel.Y)
	local gb = Flight.body(Vector3.new(0, 50, 0))
	for _ = 1, 60 do
		gb = Flight.step(gb, { move = Vector3.zero, flap = false, flapPressed = false }, Flight.mods({ sink = 11 }), 1 / 30, nil, nil, 0)
	end
	expect(math.abs(gb.vel.Y + 11) < 0.5, "glide master sink " .. gb.vel.Y)
end)

-- pigeon cards on the server --------------------------------------------------------------------------------------
test("attrs: Bigger Flap, Head Start, Glide Master, Hover, Quiet Wings, Flock Up, Lucky reach the client", function()
	local _, b = setup(301, { BiggerFlap = "b", HeadStart = "b", GlideMaster = "b", Hover = "b", QuietWings = "b", FlockUp = "b", LuckyFeather = "b" })
	expect(math.abs(b.attrs.ClimbMult - 1.15) < 1e-6 and b.attrs.HeadStart == 2 and b.attrs.Sink == 11, "climb / head start / sink")
	expect(b.attrs.Hover == true and b.attrs.QuietWings == 0.5 and b.attrs.FlockUp == 20 and math.abs(b.attrs.Luck - 0.1) < 1e-6, "hover / quiet / flock / luck")
	expect(type(workspace:GetAttribute("GateAt")) == "number", "GateAt for Head Start")
end)

test("Mirror Feathers: the first hit splats the turret, no damage, once per stack per match", function()
	local _, b = setup(302, { MirrorFeathers = "b" })
	P.rec(b).shields = 0
	expect(hitAt(b, Vector3.new(0, 60, 80)) == "mirror", "first hit mirrored")
	expect(P.state(b) == "fly" and (workspace:GetAttribute("TurretSplatUntil") or 0) >= now() + CP.MirrorSplat - 0.01, "splat 2 s, alive")
	expect(b.attrs.Mirror == 0, "used up")
	P.rec(b).secondChances = 0
	expect(hitAt(b, Vector3.new(0, 60, 80)) == "poof", "second hit poofs")
end)

test("Lucky Feather: hits bounce off at the luck rate; no shield used", function()
	local _, b = setup(303, { LuckyFeather = "b" })
	P.rec(b).d.luck = 1 -- force the roll (the rate itself is checked in the data test)
	P.rec(b).shields = 1
	expect(hitAt(b, Vector3.new(0, 60, 80)) == "lucky" and P.rec(b).shields == 1, "lucky bounce")
	expect(#T.events(b, "lucky") >= 1, "LUCKY! event")
end)

test("Shield Breaker slows a popped pigeon; Boing! flings it toward the Goal instead of back", function()
	local a, b, c = setup(304, { ShieldBreaker = "a", Boing = "c" })
	P.rec(b).shields = 1
	expect(hitAt(b, Vector3.new(0, 60, 80)) == "shield", "pop")
	expect((b.attrs.SlowUntil or 0) >= now() + CT.SlowBase - 0.01, "slowed 1.5 s")
	P.rec(c).shields = 1
	local from = Vector3.new(20, 60, 60)
	expect(hitAt(c, from) == "shield", "pop c")
	local to = T.pos(c)
	expect(to.Z < from.Z - 20, "boing toward the Goal: " .. tostring(to))
	local k = T.events(c, "knock")
	expect(#k >= 1 and k[#k][2].dist == CP.BoingBase, "knock dist")
	expect(a ~= nil, "turret")
end)

test("Bodyguard: a nearby holder's shield takes the hit; out of reach it doesn't", function()
	local _, b, c = setup(305, { Bodyguard = "c" })
	P.rec(b).shields = 0
	P.rec(b).secondChances = 0
	P.rec(c).shields = 2
	T.place(c, Vector3.new(5, 60, 80))
	expect(hitAt(b, Vector3.new(0, 60, 80)) == "guard" and P.rec(c).shields == 1 and P.state(b) == "fly", "guarded")
	T.place(c, Vector3.new(60, 60, 80))
	expect(hitAt(b, Vector3.new(0, 60, 80)) == "poof", "out of reach")
end)

test("Nest Egg: first across banks +1 shield for the next round", function()
	local _, b = setup(306, { NestEgg = "b" })
	T.place(b, T.anchors().goalCenter + Vector3.new(0, 5, 0))
	expect(runUntil("Countdown", 70), "next countdown")
	runFor(0.3)
	local base = P.rec(b).shieldsMax -- cards + survivor catch-up for this round
	expect(P.rec(b).shields == base + 1, "shields " .. P.rec(b).shields .. " vs " .. base)
end)

test("Adrenaline: a close call refunds Dash cooldown", function()
	local _, b = setup(307, { Adrenaline = "b" })
	T.place(b, Vector3.new(0, 60, 80), Vector3.zero)
	expect(T.dash(b, Vector3.new(1, 0, 0)), "dash")
	local before = b.attrs.DashNextAt
	P.closeCall(b)
	expect(math.abs((before - b.attrs.DashNextAt) - CP.AdrenalineBase) < 1e-6, "refund " .. tostring(before - b.attrs.DashNextAt))
end)

test("Show Off: un-hit after the dance = Crumbs; a hit spoils it; 1 per round", function()
	local _, b = setup(308, { ShowOff = "b" })
	T.place(b, Vector3.new(0, 60, 80))
	local s0 = T.state(b).score
	expect(T.ability(b, "ShowOff"), "dance")
	expect(not T.ability(b, "ShowOff"), "once per round")
	expect(b.attrs.Abilities == "ShowOff" and b.attrs.AbLeft_ShowOff == 0, "generic ability attrs")
	runFor(CP.ShowOffPose + CP.ShowOffWindow + 0.3)
	expect(T.state(b).score == s0 + CP.ShowOffBase, "paid " .. (T.state(b).score - s0))
	local _, b2 = setup(309, { ShowOff = "b" })
	T.place(b2, Vector3.new(0, 60, 80))
	P.rec(b2).shields = 3
	local s1 = T.state(b2).score
	T.ability(b2, "ShowOff")
	hitAt(b2, Vector3.new(0, 60, 80))
	runFor(CP.ShowOffPose + CP.ShowOffWindow + 0.3)
	expect(T.state(b2).score == s1, "hit spoils the Show Off")
end)

test("Blink: 25 studs along the steer direction, stops at walls, uses per round", function()
	local _, b = setup(310, { Blink = "b" })
	local from = Vector3.new(-60, 80, 100)
	T.place(b, from, Vector3.zero)
	expect(T.ability(b, "Blink", Vector3.new(1, 0, 0)), "blink")
	local to = T.pos(b)
	expect(math.abs((to - from).Magnitude - CP.BlinkDist) < 0.6 or (to - from).Magnitude < CP.BlinkDist, "distance " .. (to - from).Magnitude)
	expect(to.X > from.X, "direction")
	expect(not T.ability(b, "Blink", Vector3.new(1, 0, 0)), "1 per round")
end)

test("Mind Swap wobbles the turret's shots; Disco Pigeon turns shots into harmless confetti", function()
	local a, b = setup(311, { MindSwap = "b", DiscoPigeon = "c" })
	T.place(b, Vector3.new(0, 60, 80))
	expect(T.ability(b, "MindSwap"), "mind swap")
	expect(not T.ability(b, "MindSwap"), "1 per match")
	local k = #Kit.Test.outbox(a, "Snowballs")
	local aim = Vector3.new(0, 0, 1)
	T.fire(a, aim)
	T.run(0.1, 0.1)
	local sp = ends(a, k)
	expect(#sp >= 1 and sp[1].d:Dot(aim) < math.cos(math.rad(0.01)), "shot unchanged by the wobble")
	expect(sp[1].d:Dot(aim) >= math.cos(math.rad(CP.MindSwapDeg * 1.5)), "wobble within 6 deg")
	-- disco
	local c = nil
	for _, h in Kit.Handles.all() do
		if h.name == "C" then
			c = h
		end
	end
	T.place(c, Vector3.new(0, 60, -40))
	expect(T.ability(c, "DiscoPigeon"), "disco")
	P.rec(b).shields = 0
	P.rec(b).secondChances = 0
	T.place(b, Vector3.new(60, 70, 60))
	T.shoot(Vector3.new(60, 70, 20), Vector3.new(0, 0, 1), { confetti = true })
	T.run(0.6, 0.1)
	expect(P.state(b) == "fly", "confetti never poofs")
	expect(Turret.derived() ~= nil, "turret")
end)

test("Flock Shield: every living pigeon +1 shield; Flock Up speeds neighbours", function()
	local _, b, c = setup(312, { FlockShield = "b", FlockUp = "b" })
	T.place(b, Vector3.new(0, 60, 80))
	T.place(c, Vector3.new(8, 60, 80))
	local s0 = P.rec(c).shields
	expect(T.ability(b, "FlockShield"), "flock shield")
	expect(P.rec(c).shields == s0 + 1, "c +1")
	runFor(0.5)
	expect(c.attrs.FlockBoost == CP.FlockUpMult and b.attrs.FlockBoost == 1, "flock boost " .. tostring(c.attrs.FlockBoost))
end)

-- turret upgrades ------------------------------------------------------------------------------------------------
test("Scope, Camo Barrel, Tracer Rounds, Jammer Field, Bounty publish their workspace attrs", function()
	setup(320, { Scope = "a", CamoBarrel = "a", TracerRounds = "a", JammerField = "a", Bounty = "a" })
	expect(workspace:GetAttribute("ZoomFov") == 32 and workspace:GetAttribute("WarnRadius") == 7, "zoom / warn")
	expect(workspace:GetAttribute("Tracers") == true and workspace:GetAttribute("JammerRadius") == 40, "tracers / jammer")
	expect(workspace:GetAttribute("BountyCrumbs") == 10, "bounty")
end)

test("Bounty: the pigeon with the most crossings wears the star; poofing it pays +10", function()
	local a, b = setup(321, { Bounty = "a" })
	T.place(b, T.anchors().goalCenter + Vector3.new(0, 5, 0))
	expect(runUntil("Draft", 45) and runUntil("Crossing", 30), "round 2")
	runFor(1.3)
	expect(workspace:GetAttribute("BountyId") == b.id, "star on b")
	local s0 = T.state(a).score
	P.rec(b).shields = 0
	P.rec(b).secondChances = 0
	expect(hitAt(b, Vector3.new(0, 60, 80)) == "poof", "poof")
	expect(T.state(a).score == s0 + Config.Points.poof + CT.BountyBase, "bounty pay " .. (T.state(a).score - s0))
end)

test("Opening Salvo: reload ready at the gate, the next shots reload 50 % faster", function()
	local a = setup(322, { OpeningSalvo = "a" })
	local t0 = now()
	expect(T.fire(a, Vector3.new(0, 0, 1)), "first shot at once")
	expect(math.abs(T.turret().readyAt - (t0 + Config.Turret.Cooldown * CT.SalvoMult)) < 0.01, "half reload")
end)

test("Hot Streak: two poofs within 4 s cut the running reload", function()
	local a, b, c = setup(323, { HotStreak = "a" })
	expect(T.fire(a, Vector3.new(0, 0, 1)), "fire")
	local r0 = T.turret().readyAt
	for _, h in { b, c } do
		P.rec(h).shields = 0
		P.rec(h).secondChances = 0
		hitAt(h, Vector3.new(0, 60, 80))
	end
	expect(math.abs(r0 - T.turret().readyAt - CT.HotBase) < 0.01, "cut " .. (r0 - T.turret().readyAt))
end)

test("EMP Pulse: pigeons near the tower lose Dash; far ones keep it; 1 per round", function()
	local a, b, c = setup(324, { EmpPulse = "a" })
	T.place(b, T.anchors().pivot + Vector3.new(20, 0, 20))
	T.place(c, Vector3.new(-120, 90, -250))
	expect(T.ability(a, "EmpPulse"), "emp")
	expect(not T.ability(a, "EmpPulse"), "once per round")
	local ok, why = T.dash(b, Vector3.new(1, 0, 0))
	expect(not ok and why == "emp", "b dash refused: " .. tostring(why))
	expect(T.dash(c, Vector3.new(1, 0, 0)), "c far: dash ok")
	expect(a.attrs.Abilities == "EmpPulse" and a.attrs.AbLeft_EmpPulse == 0, "turret ability attrs")
end)

test("Mega Shell: arms the next shot: one r 6 shell at 100 studs/s", function()
	local a = setup(325, { MegaShell = "a" })
	expect(T.ability(a, "MegaShell"), "arm")
	local k = #Kit.Test.outbox(a, "Snowballs")
	expect(T.fire(a, Vector3.new(0, 0, 1)), "fire")
	T.run(0.1, 0.1)
	local sp = ends(a, k)
	expect(#sp == 1 and sp[1].r == CT.MegaRadius and sp[1].speed == CT.MegaSpeed and sp[1].mega == true, "mega spawn")
end)

test("Lockdown: the Goal does not count while shut, counts after", function()
	local a, b = setup(326, { Lockdown = "a" })
	expect(T.ability(a, "Lockdown"), "lock")
	expect(not T.ability(a, "Lockdown"), "1 per match")
	T.place(b, T.anchors().goalCenter + Vector3.new(0, 5, 0))
	runFor(1)
	expect(P.state(b) == "fly", "not across while locked")
	runFor(CT.LockBase)
	expect(P.state(b) == "crossed", "across after the lock")
end)

test("Net Shot: every 3rd volley is a net: the pigeon is netted, not hit; a Dash tears it", function()
	local a, b = setup(327, { NetShot = "a" })
	local k = #Kit.Test.outbox(a, "Snowballs")
	for _ = 1, 3 do
		T.fire(a, Vector3.new(0, 0, -1))
		runFor(Config.Turret.Cooldown + 0.05)
	end
	local sp = ends(a, k)
	local nets = 0
	for _, s in sp do
		if s.net then
			nets += 1
		end
	end
	expect(nets == 1, "1 net in 3 volleys: " .. nets)
	P.rec(b).shields = 1
	T.place(b, Vector3.new(0, 40, 60))
	T.shoot(Vector3.new(0, 40, 20), Vector3.new(0, 0, 1), { net = CT.NetBase, r = CT.NetRadius })
	T.run(0.6, 0.1)
	expect((b.attrs.NetUntil or 0) > now() and P.rec(b).shields == 1, "netted, shield kept")
	expect(T.dash(b, Vector3.new(1, 0, 0)) and b.attrs.NetUntil == 0, "dash tears the net")
end)

test("Piercing: one shell hits two pigeons in a line", function()
	local _, b, c = setup(328)
	for _, h in { b, c } do
		P.rec(h).shields = 1
		P.rec(h).invulnUntil = 0
	end
	T.place(b, Vector3.new(0, 40, 60))
	T.place(c, Vector3.new(0, 40, 90))
	T.shoot(Vector3.new(0, 40, 20), Vector3.new(0, 0, 1), { pierce = 1 })
	T.run(0.8, 0.1)
	expect(P.rec(b).shields == 0 and P.rec(c).shields == 0, "both popped: " .. P.rec(b).shields .. "/" .. P.rec(c).shields)
	local _, b2, c2 = setup(329)
	for _, h in { b2, c2 } do
		P.rec(h).shields = 1
	end
	T.place(b2, Vector3.new(0, 40, 60))
	T.place(c2, Vector3.new(0, 40, 90))
	T.shoot(Vector3.new(0, 40, 20), Vector3.new(0, 0, 1))
	T.run(0.8, 0.1)
	expect(P.rec(b2).shields == 0 and P.rec(c2).shields == 1, "no pierce: only the first")
end)

test("Ricochet bounces off the ground as a continuation; Flak bursts at 1.2 s; Sticky Paint and Wind Cannon", function()
	local a, b = setup(330)
	local k = #Kit.Test.outbox(a, "Snowballs")
	T.shoot(Vector3.new(60, 20, 120), Vector3.new(0, -1, 0.4).Unit, { bounces = 1 })
	T.run(0.6, 0.1)
	local sp, en = ends(a, k)
	local cont = false
	for _, s in sp do
		if s.from ~= nil and s.d.Y > 0 then
			cont = true
		end
	end
	expect(cont, "an upward continuation spawn")
	local wall = false
	for _, e in en do
		wall = wall or e.kind == "wall"
	end
	expect(wall, "the wall end at the bounce")
	-- flak
	k = #Kit.Test.outbox(a, "Snowballs")
	T.shoot(Vector3.new(-100, 100, 200), Vector3.new(0, 0, -1), { flak = 8, speed = 100 })
	T.run(1.5, 0.1)
	_, en = ends(a, k)
	local flak = false
	for _, e in en do
		flak = flak or e.kind == "flak"
	end
	expect(flak, "a flak burst")
	-- sticky paint near an impact (a shell into the ground next to b)
	T.place(b, Vector3.new(30, 4, 100))
	T.shoot(Vector3.new(36, 30, 100), Vector3.new(0, -1, 0), { paint = 4 })
	T.run(0.5, 0.1)
	expect((b.attrs.PaintedUntil or 0) > now(), "painted")
	-- wind cannon: a pass 4 studs away pushes b sideways
	P.rec(b).invulnUntil = now() + 5
	T.place(b, Vector3.new(0, 60, 80), Vector3.zero)
	local before = T.pos(b)
	T.shoot(Vector3.new(4, 60, 20), Vector3.new(0, 0, 1), { wind = 15 })
	T.run(2.5, 0.1)
	local push = T.pos(b) - before
	expect(push.X < -10, "pushed sideways " .. tostring(push))
end)

test("Homing: a shell curves into a pigeon 5 studs off its line", function()
	local _, b = setup(331)
	P.rec(b).shields = 1
	P.rec(b).invulnUntil = 0
	T.place(b, Vector3.new(7, 60, 110), Vector3.zero)
	T.shoot(Vector3.new(0, 60, 20), Vector3.new(0, 0, 1), { homing = 55, r = 0.5 })
	T.run(1, 0.1)
	expect(P.rec(b).shields == 0, "homing hit")
	local _, b2 = setup(332)
	P.rec(b2).shields = 1
	T.place(b2, Vector3.new(7, 60, 110), Vector3.zero)
	T.shoot(Vector3.new(0, 60, 20), Vector3.new(0, 0, 1), { r = 0.5 })
	T.run(1, 0.1)
	expect(P.rec(b2).shields == 1, "a straight shell misses")
	expect(Ctx ~= nil, "ctx")
end)
