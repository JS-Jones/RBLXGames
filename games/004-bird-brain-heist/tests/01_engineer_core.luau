--!strict
-- Gameplay-engineer tests, build steps 1-2 (contract §4.2, §7, §10 must-pass subset): pure Flight + Dash, Rules,
-- Cards; then the headless boot (anchors, remotes, StarterCharacter, Dash remote, Guard). Fakes only.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")

local Config = require(RS.Shared.Config) :: any
local Flight = require(RS.Shared.Flight) :: any
local Rules = require(RS.Shared.Rules) :: any
local Cards = require(RS.Shared.Cards) :: any

local GROUND = Config.Flight.RootSize / 2
local BOUNDS = { min = Config.Field.Min, max = Config.Field.Max }

local function sim(b: any, input: any, seconds: number, m: any?, zone: any?, until_: ((any) -> boolean)?): (any, number)
	local mods = m or Flight.mods({})
	local dt = 1 / 60
	local t = 0
	local first = true
	while t < seconds do
		local i = { move = input.move or Vector3.zero, flap = input.flap == true, flapPressed = input.flapPressed == true and first }
		b = Flight.step(b, i, mods, dt, zone, BOUNDS, GROUND)
		first = false
		t += dt
		if until_ and until_(b) then
			break
		end
	end
	return b, t
end

local FWD = Vector3.new(0, 0, -1)

test("flight: ground to y 40 in under 2 s holding FLAP", function()
	local b = Flight.body(Vector3.new(0, GROUND, 0))
	b.grounded = true
	local _, t = sim(b, { flap = true, flapPressed = true }, 4, nil, nil, function(x)
		return x.pos.Y >= 40
	end)
	expect(t < 2, "took " .. t)
end)

test("flight: glide sinks at 16, cap 42 x mult, drift 10, ceiling, edge push", function()
	local b = Flight.body(Vector3.new(0, 80, 0))
	b = sim(b, { move = FWD }, 3)
	expect(math.abs(b.vel.Y + 16) < 0.5, "sink " .. b.vel.Y)
	local h = Vector3.new(b.vel.X, 0, b.vel.Z).Magnitude
	expect(math.abs(h - 42) < 0.5, "max " .. h)
	local fast = sim(Flight.body(Vector3.new(0, 80, 0)), { move = FWD }, 3, Flight.mods({ speedMult = 1.24 }))
	expect(math.abs(Vector3.new(fast.vel.X, 0, fast.vel.Z).Magnitude - 42 * 1.24) < 0.5, "speed mult")
	local drift = sim(Flight.body(Vector3.new(0, 80, 0)), {}, 3)
	expect(math.abs(Vector3.new(drift.vel.X, 0, drift.vel.Z).Magnitude - 10) < 0.5, "drift")
	local top = sim(Flight.body(Vector3.new(0, 100, 0)), { flap = true }, 4)
	expect(top.pos.Y <= Config.Flight.Ceiling + 1.5, "ceiling " .. top.pos.Y)
	local edge = Flight.body(Vector3.new(Config.Field.Max.X + 5, 50, 0), Vector3.new(1, 0, 0))
	edge = sim(edge, { move = Vector3.new(1, 0, 0) }, 0.5)
	expect(edge.vel.X <= -29, "edge push " .. edge.vel.X)
end)

test("flight: sealed nest holds the bird in, pushOut pushes it out, goal keeps it in", function()
	local c = Vector3.new(0, 0, 260)
	local sealed = { kind = "sealed", center = c, radius = 22 }
	local b = sim(Flight.body(c + Vector3.new(0, 6, 0)), { move = FWD }, 6, nil, sealed)
	expect((b.pos - c).Magnitude < 22 + 1, "sealed escaped " .. (b.pos - c).Magnitude)
	local push = { kind = "pushOut", center = c, radius = 22 }
	local p = sim(Flight.body(c + Vector3.new(3, 6, 0)), {}, 1.5, nil, push)
	expect((Vector3.new(p.pos.X, 0, p.pos.Z) - Vector3.new(c.X, 0, c.Z)).Magnitude > 22, "push-out")
	local goal = { kind = "goal", center = Vector3.new(0, 0, -260), radius = 22 }
	local g = sim(Flight.body(Vector3.new(0, 6, -260)), { move = FWD }, 6, nil, goal)
	expect((g.pos - goal.center).Magnitude < 23, "goal escaped")
end)

test("dash: 31.5 +- 2 studs, flat, eases back to max (no stop)", function()
	local m = Flight.mods({})
	local b = sim(Flight.body(Vector3.new(0, 50, 100)), { move = FWD }, 2, m)
	local y0 = b.pos.Y
	local p0 = b.pos
	b = Flight.dash(b, { move = FWD, flap = false, flapPressed = false }, m)
	local d = sim(b, { move = FWD }, Config.Dash.Time - 1e-6, m)
	local dist = (Vector3.new(d.pos.X, 0, d.pos.Z) - Vector3.new(p0.X, 0, p0.Z)).Magnitude
	expect(math.abs(dist - 31.5) <= 2, "dash dist " .. dist)
	expect(math.abs(d.pos.Y - y0) < 0.5, "not flat " .. (d.pos.Y - y0))
	local after = sim(d, { move = FWD }, 0.1, m)
	local hs = Vector3.new(after.vel.X, 0, after.vel.Z).Magnitude
	expect(hs > 42 and hs < 105, "ease " .. hs)
	after = sim(after, { move = FWD }, 0.3, m)
	hs = Vector3.new(after.vel.X, 0, after.vel.Z).Magnitude
	expect(math.abs(hs - 42) < 0.5, "back to max " .. hs)
end)

test("dashUse: 1 charge, 3.0 s cooldown from dash start, sequential refill", function()
	local s = { charges = 1, max = 1, cooldown = 3, nextAt = 0 }
	local ok, s2 = Rules.dashUse(s, 100)
	expect(ok and s2.charges == 0 and s2.nextAt == 103, "first")
	expect(not (Rules.dashUse(s2, 102.9)), "too early")
	local ok3 = Rules.dashUse(s2, 103)
	expect(ok3, "refilled at 3.0")
	local m = { charges = 3, max = 3, cooldown = 2, nextAt = 0 }
	local _, a = Rules.dashUse(m, 10)
	local _, b = Rules.dashUse(a, 10.1)
	expect(b.charges == 1 and b.nextAt == 12, "timer from the first dash")
	local c = Rules.dashState(b, 12.5)
	expect(c == 2, "one back " .. c)
	local c2 = Rules.dashState(b, 14)
	expect(c2 == 3, "both back " .. c2)
end)

test("Rules.intercept: a shell fired along it meets a moving bird; a still bird = straight at it", function()
	local pivot = Vector3.new(0, 40, 0)
	local speed = Config.Shell.Speed
	for _, c in { { Vector3.new(80, 20, 100), Vector3.new(-42, 0, 0) }, { Vector3.new(-60, 30, 150), Vector3.new(10, 0, -40) } } do
		local p, v = c[1], c[2]
		local d = Rules.intercept(pivot, p, v, speed)
		local best = math.huge
		for k = 0, 400 do
			local t = k / 200
			local shell = pivot + d * (Config.Turret.Barrel + speed * t)
			best = math.min(best, (shell - (p + v * t)).Magnitude)
		end
		expect(best < 0.5, "miss by " .. best)
	end
	local still = Rules.intercept(pivot, Vector3.new(0, 40, 100), Vector3.zero, speed)
	expect(still:Dot(Vector3.new(0, 0, 1)) > 0.9999, "still bird")
end)

test("rules: lagPos clamp, hitRadius, segSphere, volley, pickTurret", function()
	expect(Rules.lagPos(Vector3.zero, Vector3.new(40, 0, 0), 1).X == 40 * Config.Hit.MaxLag, "lag clamp")
	expect(math.abs(Rules.hitRadius(1, 1.5, false) - (3.7 + Config.Hit.Tolerance)) < 1e-6, "hit radius")
	expect(Rules.segSphere(Vector3.new(-10, 0, 0), Vector3.new(10, 0, 0), Vector3.new(0, 1, 0), 2) ~= nil, "seg hit")
	expect(Rules.segSphere(Vector3.new(-10, 0, 0), Vector3.new(10, 0, 0), Vector3.new(0, 3, 0), 2) == nil, "seg miss")
	local v = Rules.volley(FWD, 2, 6)
	expect(#v == 2 and math.abs(math.deg(math.acos(v[1]:Dot(v[2]))) - 6) < 0.01, "V spread")
	local pick = Rules.pickTurret({
		{ id = 1, turns = 1, lastAt = 5, roll = 0.1 },
		{ id = 2, turns = 0, lastAt = 9, roll = 0.9 },
		{ id = 3, turns = 0, lastAt = 2, roll = 0.5 },
	}, 3)
	expect(pick == 2, "fewest turns, never twice " .. tostring(pick))
	expect(Rules.pickTurret({ { id = 3, turns = 4, lastAt = 1, roll = 0 } }, 3) == 3, "alone may repeat")
	expect(not Rules.unit(Vector3.new(0 / 0, 0, 0)) and Rules.unit(FWD), "unit")
end)

test("cards: odds sum 100 every s, offers distinct, caps, derive, small flock", function()
	for s = 0, 10 do
		local o = Cards.odds("pigeon", s, 3)
		expect(math.abs(o[1] + o[2] + o[3] + o[4] - 100) < 1e-6, "odds sum s=" .. s)
	end
	local rng = Random.new(4)
	for _ = 1, 200 do
		local offer = Cards.offer(rng, "pigeon", {}, 3, 3, 3, 1)
		expect(#offer == 3, "3 cards")
		expect(offer[1] ~= offer[2] and offer[2] ~= offer[3] and offer[1] ~= offer[3], "distinct")
	end
	local full = { SpeedFeathers = 5, FeatherShield = 3, PoopBomb = 3, DashPlus = 5, SmallerBird = 3, Invisibility = 3 }
	local last = Cards.offer(rng, "pigeon", full, 0, 3, 3, 1)
	expect(#last == 1 and last[1] == "SecondChance", "only eligible left")
	expect(Cards.offerSize("pigeon", 1) == 4 and Cards.offerSize("pigeon", 3) == 3, "lone offer 4")
	expect(Cards.catchUp(1) == 2 and Cards.catchUp(2) == 1 and Cards.catchUp(4) == 1 and Cards.catchUp(5) == 0, "survivor catch-up by alive")
	local d = Cards.derive("pigeon", { DashPlus = 5, SmallerBird = 3, Invisibility = 2, SpeedFeathers = 2 }, 3)
	expect(d.dashMax == 3 and d.dashCooldown == 1.5, "dash+ " .. d.dashMax .. " " .. d.dashCooldown)
	expect(math.abs(d.scale - 0.512) < 1e-6 and d.invisSecs == 7 and math.abs(d.speedMult - 1.24) < 1e-6, "derive")
	local t = Cards.derive("turret", { FasterReload = 6, BiggerShells = 4, FasterShot = 4, SplashShot = 4, DoubleShot = 3, Barrage = 3 }, 3)
	expect(t.cooldown == 1.0 and t.radius == 2.5 and t.speed == 240 and t.splash == 8.5 and t.shots == 4 and t.stormSecs == 5, "turret caps (Balance v2)")
	for id, def in Cards.Defs do
		expect(not Cards.canPick(id, { [id] = def.max }), "cap " .. id)
	end
end)

-- headless boot ------------------------------------------------------------------------------------------------
local Game = require(SSS.Server.Game) :: any
local T = Game.Test

test("boot: anchors, remotes, StarterCharacter rig", function()
	T.boot(1)
	local w = workspace:FindFirstChild("World")
	expect(w ~= nil, "no World")
	for _, path in { { "Nests", "Start" }, { "Nests", "Goal" }, { "Tower", "Pivot" }, { "Bounds" }, { "Solid" }, { "Lobby", "Spawn" } } do
		local cur = w
		for _, n in path do
			cur = cur and cur:FindFirstChild(n)
		end
		expect(cur ~= nil, "missing " .. table.concat(path, "."))
	end
	local A = T.anchors()
	expect(math.abs(A.startCenter.Z - 260) < 1 and math.abs(A.goalCenter.Z + 260) < 1, "nests at z +-260")
	for _, n in { "Dash", "TurretAim", "TurretFire", "DraftPick", "Snowballs", "GameEvent", "KitAction", "KitEvent" } do
		expect(RS.Remotes:FindFirstChild(n) ~= nil, "missing remote " .. n)
	end
	local sc = game:GetService("StarterPlayer"):FindFirstChild("StarterCharacter")
	expect(sc ~= nil and sc:FindFirstChild("HumanoidRootPart") ~= nil, "StarterCharacter")
	local hum = sc:FindFirstChildOfClass("Humanoid")
	expect(hum and hum.RequiresNeck == false and hum.BreakJointsOnDeath == false and hum.JumpPower == 0, "rig settings")
end)

test("character: the Look dresses a rig with node joints (fallback)", function()
	local Character = require(SSS.Server.Game.Character) :: any
	local sc = game:GetService("StarterPlayer").StarterCharacter:Clone()
	sc.Parent = workspace
	sc:PivotTo(CFrame.new(0, 50, 0))
	Character.dress(sc)
	local look = sc:FindFirstChild("Look")
	expect(look ~= nil, "no Look")
	for _, n in { "Body", "Head", "WingL", "WingR", "Tail" } do
		local p = look:FindFirstChild(n)
		local jn = if n == "Body" then "RootJoint" else n
		local j = look.Body:FindFirstChild(jn)
		expect(p ~= nil and j ~= nil and j:IsA("Motor6D"), "joint " .. n)
		expect(p.CanCollide == false and p.Massless, "look part physics " .. n)
	end
	local feet = (look :: any).Body.Position.Y - 1.671
	expect(math.abs(feet - (50 - Config.Flight.RootSize / 2)) < 0.5, "feet at the root bottom " .. feet)
	sc:Destroy()
end)

test("dash remote: spends the charge, refused on cooldown, refills after 3 s, refused in nest", function()
	T.boot(2)
	local a = T.add("Dasher")
	expect(a.attrs.PigeonState == "free" and a.attrs.Role == "pigeon", "free pigeon")
	local ok, why = T.dash(a, FWD)
	expect(ok, "first dash " .. tostring(why))
	expect(a.attrs.DashCharges == 0, "charge spent")
	local ok2, why2 = T.dash(a, FWD)
	expect(not ok2 and why2 == "cooldown", "cooldown " .. tostring(why2))
	T.run(3.0, 0.25)
	local ok3 = T.dash(a, FWD)
	expect(ok3, "refilled")
	a.attrs.PigeonState = "nest"
	T.run(3.5, 0.25)
	local ok4, why4 = T.dash(a, FWD)
	expect(not ok4 and why4 == "state", "nest refuses")
	local ok5 = T.dash(a, Vector3.new(0 / 0, 0, 0))
	expect(not ok5, "NaN rejected")
	expect(T.stats().dashes == 2, "dash count " .. T.stats().dashes)
end)

test("guard: a 2x-speed mover flags, a 300 ms burst of normal flight does not", function()
	T.boot(3)
	local a = T.add("Fast")
	local speed = Flight.guardSpeed(Flight.mods({}))
	for _ = 1, 80 do
		T.guard(a, Vector3.new(speed * 2 * 0.1, 0, 0), 0.1)
	end
	expect(T.stats().guard >= 1, "2x mover not flagged")
	local b = T.add("Bursty")
	local before = T.stats().guard
	for _ = 1, 20 do
		-- 0.3 s of nothing, then 0.3 s of normal 42-stud/s flight arriving in one packet
		T.guard(b, Vector3.zero, 0.1)
		T.guard(b, Vector3.zero, 0.1)
		T.guard(b, Vector3.new(42 * 0.4, 0, 0), 0.1)
		T.guard(b, Vector3.new(42 * 0.1, 0, 0), 0.1)
	end
	expect(T.stats().guard == before, "burst false flag")
	local c = T.add("DashGuard")
	for _ = 1, 10 do
		T.guard(c, Vector3.new(42 * 0.1, 0, 0), 0.1)
	end
	expect(T.dash(c, FWD), "dash")
	T.guard(c, Vector3.new(31.5, 0, 0), 0.3)
	T.guard(c, Vector3.new(4, 0, 0), 0.1)
	expect(T.stats().guard == before, "a dash false-flagged")
end)

test("fake flight via the test hook climbs and moves", function()
	T.boot(4)
	local a = T.add("Flyer")
	local p0 = T.pos(a)
	T.fly(a, { move = FWD, flap = true, flapPressed = true }, 2)
	local p1 = T.pos(a)
	expect(p1.Y > p0.Y + 30 and p0.Z - p1.Z > 60, "flew " .. tostring(p1 - p0))
end)
