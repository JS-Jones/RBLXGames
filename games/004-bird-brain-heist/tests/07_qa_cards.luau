--!strict
-- QA (round 1): every M1 card and upgrade really changes behaviour on the server (not just an attr), the
-- stacking caps hold, and maxed cards leave the offers. Flock 3 (no small-flock shields) so deltas are clean.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")

local Config = require(RS.Shared.Config) :: any
local Flight = require(RS.Shared.Flight) :: any
local Cards = require(RS.Shared.Cards) :: any
local Game = require(SSS.Server.Game) :: any
local Kit = require(RS.Lib.Kit.Server) :: any
local P = require(SSS.Server.Game.Pigeons) :: any
local Ctx = require(SSS.Server.Game.Ctx) :: any
local T = Game.Test

local turretH: any = nil
local function now(): number
	return Kit.Clock.now()
end
local function tick(n: number?)
	for _ = 1, n or 1 do
		if turretH then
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

-- turret + 3 pigeons, in the Crossing, past the nest-safe second; the extra pigeons parked far away
local function setup(seed: number, stayInDraft: boolean?): (any, any, any, any)
	T.boot(seed)
	local a = T.add("Gunner")
	local b, c, d = T.add("B"), T.add("C"), T.add("D")
	turretH = a
	expect(T.startMatch(a), "start")
	if not stayInDraft then
		expect(runUntil("Crossing"), "crossing")
		runFor(1.25)
		T.place(c, Vector3.new(-120, 100, -150))
		T.place(d, Vector3.new(120, 100, -150))
	end
	return a, b, c, d
end

local function spawnsSince(h: any, from: number): { any }
	local out = {}
	local all = Kit.Test.outbox(h, "Snowballs")
	for i = from + 1, #all do
		for _, s in all[i][1].spawns do
			table.insert(out, s)
		end
	end
	return out
end

-- shoot a shell that passes `off` studs above pigeon h (flying at pos), return whether a shield popped
local function passAbove(h: any, pos: Vector3, off: number): boolean
	P.rec(h).shields = 5
	P.rec(h).invulnUntil = 0
	T.place(h, pos)
	T.shoot(pos + Vector3.new(-40, off, 0), Vector3.new(1, 0, 0))
	T.run(0.5, 0.25)
	return P.rec(h).shields < 5
end

test("Speed Feathers: SpeedMult +0.12 per stack, flight and Dash really faster", function()
	local _, b = setup(201, true)
	local base = Flight.mods({ speedMult = b.attrs.SpeedMult })
	local before = b.attrs.SpeedMult
	T.give(b, "SpeedFeathers", 1)
	expect(math.abs(b.attrs.SpeedMult - before - 0.12) < 1e-6, "SpeedMult " .. b.attrs.SpeedMult)
	local m = Flight.mods({ speedMult = b.attrs.SpeedMult })
	expect(m.maxH > base.maxH + 4, "maxH " .. m.maxH)
	T.place(b, Vector3.new(0, 60, 100))
	local body = T.fly(b, { move = Vector3.new(0, 0, -1), flap = false, flapPressed = false }, 3)
	local h = Vector3.new(body.vel.X, 0, body.vel.Z).Magnitude
	expect(math.abs(h - 42 * b.attrs.SpeedMult) < 0.6, "flies at " .. h)
end)

test("Feather Shield: +1 shield per stack, refilled every Countdown, each absorbs a hit", function()
	local _, b = setup(202, true)
	local before = b.attrs.ShieldsMax
	T.give(b, "FeatherShield", 1)
	expect(b.attrs.ShieldsMax == before + 1, "ShieldsMax")
	expect(runUntil("Crossing"), "crossing")
	runFor(1.25)
	expect(b.attrs.Shields == b.attrs.ShieldsMax, "refilled to " .. b.attrs.ShieldsMax)
	T.place(b, Vector3.new(60, 60, 60))
	local n = b.attrs.Shields
	expect(T.hit(b) == "shield" and b.attrs.Shields == n - 1, "a hit pops one")
	expect(#T.events(b, "knock") == 1, "knock sent")
end)

test("Poop Bomb: a use per stack; range + uses enforced; the landing splats the turret (+3)", function()
	local a, b = setup(203, true)
	T.give(b, "PoopBomb", 1)
	expect(runUntil("Crossing"), "crossing")
	runFor(1.25)
	local uses = b.attrs.PoopLeft
	expect(uses >= 1 and uses == b.attrs.PoopMax, "poop uses " .. tostring(uses))
	T.place(b, Vector3.new(0, 30, 230))
	local ok, why = T.ability(b, "PoopBomb")
	expect(not ok and why == "range", "out of range refused: " .. tostring(why))
	T.place(b, Vector3.new(30, 50, 60))
	local s0 = Kit.Score.get(b)
	ok, why = T.ability(b, "PoopBomb")
	expect(ok, "poop " .. tostring(why))
	expect(b.attrs.PoopLeft == uses - 1, "PoopLeft dropped")
	runFor(1.5)
	expect((workspace:GetAttribute("TurretSplatUntil") or 0) > now(), "turret splatted")
	expect(#T.events(a, "splatYou") >= 1, "turret told")
	expect(Kit.Score.get(b) == s0 + Config.Points.splat, "+3 splat")
	for _ = 1, uses do
		T.ability(b, "PoopBomb")
		runFor(0.5)
	end
	ok, why = T.ability(b, "PoopBomb")
	expect(not ok and why == "none", "out of poop: " .. tostring(why))
end)

test("Dash+: +1 charge up to 3, then -0.5 s cooldown down to 1.5; the server spends them", function()
	local _, b = setup(204)
	T.place(b, Vector3.new(60, 60, 60))
	T.give(b, "DashPlus", 1)
	local want = Cards.derive("pigeon", T.state(b).stacks, 3)
	expect(b.attrs.DashMax == want.dashMax and want.dashMax >= 2, "charges " .. tostring(b.attrs.DashMax))
	for k = 1, b.attrs.DashMax do
		expect(T.dash(b, Vector3.new(1, 0, 0)), "dash " .. k)
	end
	local ok, why = T.dash(b, Vector3.new(1, 0, 0))
	expect(not ok and why == "cooldown", "one more refused " .. tostring(why))
	T.give(b, "DashPlus", 5)
	expect(b.attrs.DashMax == 3 and math.abs(b.attrs.DashCooldown - 1.5) < 1e-6, "5 stacks: 3 charges, 1.5 s: " .. b.attrs.DashMax .. "/" .. b.attrs.DashCooldown)
	runFor(7) -- the refill already running keeps its old 3 s step, then 1.5 s steps
	for k = 1, 3 do
		local okk, w = T.dash(b, Vector3.new(1, 0, 0))
		expect(okk, "dash " .. k .. " " .. tostring(w))
	end
	expect(not T.dash(b, Vector3.new(1, 0, 0)), "empty")
	runFor(1.75)
	expect(T.dash(b, Vector3.new(1, 0, 0)), "a charge back after 1.5 s")
end)

test("Smaller Bird: Scale x0.8; a shell between the two hit radii hits a normal bird but misses the small one", function()
	local _, b, c = setup(205)
	T.give(c, "SmallerBird", 1)
	expect(math.abs(c.attrs.Scale - 0.8) < 1e-6, "scale " .. c.attrs.Scale)
	local Rules = require(RS.Shared.Rules) :: any
	local rBig, rSmall = Rules.hitRadius(1, Config.Shell.Radius), Rules.hitRadius(0.8, Config.Shell.Radius)
	local mid = (rBig + rSmall) / 2
	expect(passAbove(b, Vector3.new(60, 60, 60), mid), "normal bird hit at " .. mid)
	expect(not passAbove(c, Vector3.new(60, 60, -60), mid), "small bird missed at " .. mid)
	expect(passAbove(c, Vector3.new(60, 60, -60), rSmall - 0.1), "small bird still hit just inside its radius")
end)

test("Invisibility: 5 s (+2 per stack), once per round, refilled next round", function()
	local _, b = setup(206, true)
	T.give(b, "Invisibility", 2)
	expect(b.attrs.InvisSecs == 7, "7 s at 2 stacks: " .. tostring(b.attrs.InvisSecs))
	expect(runUntil("Crossing"), "crossing")
	runFor(1.25)
	T.place(b, Vector3.new(60, 60, 60))
	local ok = T.ability(b, "Invisibility")
	expect(ok and math.abs(b.attrs.InvisUntil - now() - 7) < 0.01, "invisible 7 s")
	local ok2, why = T.ability(b, "Invisibility")
	expect(not ok2 and why == "none", "once per round: " .. tostring(why))
	-- design (contract §9 accepted risk): the server still hit-tests an invisible pigeon
	print("QA invisible pigeon hittable on the server:", P.hittable(b, now()))
	T.place(b, T.anchors().goalCenter + Vector3.new(0, 5, 0))
	expect(runUntil("Recap", 40) and runUntil("Crossing", 25), "round 2 crossing")
	expect(b.attrs.InvisLeft == 1, "refilled")
end)

test("Second Chance: per match (not per round), cap 2, after shields", function()
	local _, b = setup(207, true)
	T.give(b, "SecondChance", 5)
	expect(b.attrs.SecondChances == 2, "cap 2: " .. tostring(b.attrs.SecondChances))
	expect(runUntil("Crossing"), "crossing")
	runFor(1.25)
	T.place(b, Vector3.new(60, 60, 60))
	P.rec(b).shields = 1
	expect(T.hit(b) == "shield", "shield first")
	runFor(0.75)
	expect(T.hit(b) == "second" and b.attrs.SecondChances == 1, "a chance used")
	T.place(b, T.anchors().goalCenter + Vector3.new(0, 5, 0))
	expect(runUntil("Recap", 40) and runUntil("Crossing", 25), "round 2")
	expect(b.attrs.SecondChances == 1, "not refilled per round: " .. tostring(b.attrs.SecondChances))
	-- a later pick re-derives: the used one stays used
	T.give(b, "SpeedFeathers", 1)
	expect(b.attrs.SecondChances == 1, "re-derive keeps it used: " .. tostring(b.attrs.SecondChances))
end)

test("Faster Reload: -0.2 s per stack (floor 1.0, max 5); the server cooldown follows", function()
	local a = setup(208)
	T.give(a, "FasterReload", 1)
	expect(math.abs(workspace:GetAttribute("TurretCooldown") - 1.8) < 1e-6, "1.8 s")
	local fwd = Vector3.new(1, 0.3, 0).Unit
	expect(T.fire(a, fwd), "fire")
	runFor(1.5)
	local ok, why = T.fire(a, fwd)
	expect(not ok and why == "cooldown", "1.5 s: still reloading")
	T.run(0.25, 0.25)
	expect(T.fire(a, fwd), "1.75 s (slack 0.05): fires")
	T.give(a, "FasterReload", 10)
	expect(math.abs(workspace:GetAttribute("TurretCooldown") - 1.0) < 1e-6, "floor 1.0")
	expect(T.state(a).stacks.FasterReload == 5, "max 5 stacks")
end)

test("Bigger Shells / Faster Shot: radius and speed of the fired shells change; caps 2.5 / 240", function()
	local a = setup(209)
	T.give(a, "BiggerShells", 1)
	T.give(a, "FasterShot", 1)
	local n0 = #Kit.Test.outbox(a, "Snowballs")
	expect(T.fire(a, Vector3.new(1, 0.3, 0).Unit), "fire")
	tick()
	local sp = spawnsSince(a, n0)
	local want = Cards.derive("turret", { BiggerShells = 1, FasterShot = 1 }, 3)
	expect(want.radius > Config.Shell.Radius and want.speed > Config.Shell.Speed, "1 stack grows both")
	expect(#sp == 1 and math.abs(sp[1].r - want.radius) < 1e-6 and sp[1].speed == want.speed, "shell r/speed " .. tostring(sp[1] and sp[1].r) .. "/" .. tostring(sp[1] and sp[1].speed))
	T.give(a, "BiggerShells", 10)
	T.give(a, "FasterShot", 10)
	local d = T.turret().derived
	expect(d.radius == 2.5 and d.speed == 240, "caps " .. d.radius .. "/" .. d.speed)
end)

test("Bigger Shells really hit wider: a pass between the base and 1-stack hit radius misses at base, hits with the card", function()
	local _, b = setup(210)
	local Rules = require(RS.Shared.Rules) :: any
	local big = Cards.derive("turret", { BiggerShells = 1 }, 3).radius
	local off = (Rules.hitRadius(1, Config.Shell.Radius) + Rules.hitRadius(1, big)) / 2
	T.place(b, Vector3.new(60, 60, 60))
	P.rec(b).shields = 5
	T.shoot(Vector3.new(20, 60 + off, 60), Vector3.new(1, 0, 0), { r = Config.Shell.Radius })
	T.run(0.5, 0.25)
	expect(P.rec(b).shields == 5, "base misses at " .. off)
	P.rec(b).invulnUntil = 0
	T.shoot(Vector3.new(20, 60 + off, 60), Vector3.new(1, 0, 0), { r = big })
	T.run(0.5, 0.25)
	expect(P.rec(b).shields == 4, "bigger hits at " .. off)
end)

test("Splash Shot: a shell bursting 5.5 studs from a pigeon pops it only with the card", function()
	local a, b = setup(211)
	local dir = Vector3.new(0.35, -0.22, 1).Unit
	local muzzle = T.anchors().pivot + dir * Config.Turret.Barrel
	local hit = workspace:Raycast(muzzle, dir * 300, Ctx.solidParams())
	expect(hit ~= nil, "the test shot hits the world")
	local side = dir:Cross(Vector3.new(0, 1, 0)).Unit
	local spot = (hit :: RaycastResult).Position + side * 5.5 - dir * 1
	P.rec(b).shields = 5
	T.place(b, spot)
	expect(T.fire(a, dir), "fire 1")
	runFor(2.25)
	T.place(b, spot)
	expect(P.rec(b).shields == 5, "no splash: untouched")
	T.give(a, "SplashShot", 1)
	expect(workspace:GetAttribute("Splash") == Config.Cards.Turret.SplashBase, "splash base")
	expect(T.fire(a, dir), "fire 2")
	runFor(2.25)
	expect(P.rec(b).shields == 4, "splash popped a shield: " .. P.rec(b).shields)
	T.give(a, "SplashShot", 10)
	expect(T.turret().derived.splash == 8.5, "cap 8.5")
end)

test("Radar Ping: a ping every 6 s of the Crossing (3 s at the cap)", function()
	local a = setup(212, true)
	T.give(a, "RadarPing", 1)
	expect(workspace:GetAttribute("RadarEvery") == 6, "every 6")
	expect(runUntil("Crossing"), "crossing")
	local n0 = #T.events(a, "radar")
	runFor(13)
	local n = #T.events(a, "radar") - n0
	expect(n == 2, "2 pings in 13 s: " .. n)
	T.give(a, "RadarPing", 5)
	expect(T.turret().derived.radarEvery == 3, "floor 3")
end)

test("Double Shot: 2 shells in a 6 deg V per click (cap 4)", function()
	local a = setup(213)
	T.give(a, "DoubleShot", 1)
	local n0 = #Kit.Test.outbox(a, "Snowballs")
	expect(T.fire(a, Vector3.new(1, 0.3, 0).Unit), "fire")
	tick()
	local sp = spawnsSince(a, n0)
	expect(#sp == 2, "2 shells: " .. #sp)
	local ang = math.deg(math.acos(math.clamp(sp[1].d:Dot(sp[2].d), -1, 1)))
	expect(math.abs(ang - Config.Turret.VolleySpread) < 0.5, "V angle " .. ang)
	T.give(a, "DoubleShot", 10)
	expect(T.turret().derived.shots == 4, "cap 4")
end)

test("Barrage: clicks refused during the storm, ~4 volleys/s, StormLeft refills each round", function()
	local a, b = setup(214, true)
	T.give(a, "Barrage", 1)
	expect(runUntil("Crossing"), "crossing")
	runFor(1.25)
	expect(workspace:GetAttribute("StormLeft") == 1, "1 use")
	local s0 = T.turret().stats.shots
	expect(T.ability(a, "Barrage"), "barrage")
	local ok, why = T.fire(a, Vector3.new(1, 0, 0))
	expect(not ok and why == "storm", "click refused in storm: " .. tostring(why))
	runFor(3)
	local shots = T.turret().stats.shots - s0
	expect(shots >= 11 and shots <= 13, "volleys in 3 s: " .. shots)
	T.place(b, T.anchors().goalCenter + Vector3.new(0, 5, 0))
	expect(runUntil("Recap", 40) and runUntil("Crossing", 25), "next round")
	expect(workspace:GetAttribute("StormLeft") == 1, "refilled")
end)

test("stacking caps: 20 of every card never exceed the max; maxed cards leave the offer; all maxed = no draft", function()
	local a, b = setup(215, true)
	for id, def in Cards.Defs do
		local h = if def.side == "turret" then a else b
		T.give(h, id, 20)
		local st = T.state(h).stacks
		expect(st[id] == def.max, id .. " stacks " .. tostring(st[id]) .. " > max " .. def.max)
	end
	local pd = Cards.derive("pigeon", T.state(b).stacks, 3)
	expect(math.abs(pd.speedMult - 1.6) < 1e-6 and pd.shieldsPerRound == 3 and pd.poopUses == 3, "pigeon caps 1")
	expect(pd.dashMax == 3 and pd.dashCooldown == 1.5 and pd.scale >= 0.5 and pd.invisSecs == 9 and pd.secondChances == 2, "pigeon caps 2")
	local td = T.turret().derived
	expect(td.cooldown == 1.0 and td.radius == 2.5 and td.speed == 240 and td.splash == 8.5 and td.radarEvery == 3 and td.shots == 4 and td.stormSecs == 5, "turret caps")
	local rng = Random.new(5)
	for _ = 1, 50 do
		local o = Cards.offer(rng, "pigeon", { SpeedFeathers = 5, FeatherShield = 3 }, 4, 3, 3, 1)
		expect(not table.find(o, "SpeedFeathers") and not table.find(o, "FeatherShield"), "maxed card offered")
	end
	expect(#Cards.offer(rng, "pigeon", T.state(b).stacks, 4, 3, 3, 1) == 0, "all maxed: empty offer")
	-- the next Draft skips the maxed players instead of waiting on them
	expect(runUntil("Crossing"), "crossing")
	T.place(b, T.anchors().goalCenter + Vector3.new(0, 5, 0))
	expect(runUntil("Recap", 40) and runUntil("Draft", 10), "next draft")
	expect(#T.offer(a) == 0 and #T.offer(b) == 0, "no offers for maxed players")
end)
