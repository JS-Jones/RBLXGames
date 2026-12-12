--!strict
-- Gameplay-engineer tests: attacks, fairness rules, KO'd / respawn, rookie window (GDD §5.2-§5.3, §6, rev 5).
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")

local Game = require(SSS.Server.Game) :: any
local Kit = require(RS.Lib.Kit.Server) :: any
local Config = require(RS.Shared.Config) :: any
local Rules = require(RS.Shared.Rules) :: any
local T = Game.Test
local S = T.systems()

-- boss at (x, 0, 0) facing +X
local function bossAt(x: number, state: string?)
	T.setBoss(CFrame.lookAt(Vector3.new(x, 0, 0), Vector3.new(x + 1, 0, 0)), state or "ROAM")
end

local function has(list: { number }, id: number): boolean
	return table.find(list, id) ~= nil
end

test("Haymaker: inside the red wedge = KO'd; outside = fine; the Corner is never hit", function()
	T.boot(11)
	local a = T.add("In")
	local b = T.add("Out")
	T.toFight()
	bossAt(-30)
	T.place(a, T.front(15.5 + 8)) -- 8 ahead of F, on the bisector
	T.place(b, T.front(15.5 + 8, 14)) -- 60 deg off the bisector
	T.run(0.2, 0.05)
	local r = T.attack("Haymaker", nil)
	expect(has(r.ko, a.id), "In not KO'd")
	expect(not has(r.ko, b.id), "Out KO'd")
	expect(T.actor(a).koUntil > 0, "koUntil")
	-- the Corner
	T.boot(12)
	local c = T.add("Corner")
	T.toFight()
	bossAt(43)
	T.place(c, T.front(15.5 + 4))
	T.run(0.2, 0.05)
	local r2 = T.attack("Haymaker", nil)
	expect(#r2.ko == 0, "the Corner was hit")
end)

test("hits favour the dodger: in at impact only, or out at impact = no hit", function()
	T.boot(13)
	local stay = T.add("Stay")
	local late = T.add("LateIn")
	local left = T.add("LeftEarly")
	T.toFight()
	bossAt(-30)
	local inside = T.front(15.5 + 6)
	local outside = T.front(15.5 + 6, 30)
	T.place(stay, inside)
	T.place(late, outside)
	T.place(left, T.front(15.5 + 6, 2))
	T.run(0.2, 0.05)
	S.Boss.begin("Haymaker", nil)
	S.Boss.record()
	local impact = T.boss().impactAt
	while Kit.Clock.now() < impact - 0.15 do
		Kit.Test.step(0.05)
	end
	S.Actors.setPos(T.actor(left), outside + Vector3.new(0, 0, -8))
	while Kit.Clock.now() < impact - 0.06 do
		Kit.Test.step(0.05)
	end
	S.Actors.setPos(T.actor(late), inside + Vector3.new(0, 0, 2))
	while T.boss().state == "TELL" do
		Kit.Test.step(0.05)
	end
	expect(T.actor(stay).koUntil > 0, "Stay not hit")
	expect(T.actor(late).koUntil == 0, "LateIn hit (in at impact only)")
	expect(T.actor(left).koUntil == 0, "LeftEarly hit")
end)

test("no chains: ragdolled and freshly-up players are immune", function()
	T.boot(14)
	local a = T.add("Rag")
	T.toFight()
	bossAt(-30)
	T.place(a, T.front(15.5 + 6))
	T.run(0.2, 0.05)
	S.Ragdoll.bonk(T.actor(a), 3, Vector3.zero)
	local r = T.attack("Haymaker", nil)
	expect(#r.ko == 0, "ragdolled player KO'd")
	local x = T.actor(a)
	local limit = Kit.Clock.now() + 5
	while x.ragdollUntil > 0 and Kit.Clock.now() < limit do
		Kit.Test.step(0.05)
	end
	expect(x.ragdollUntil == 0, "never got up")
	expect(x.immuneUntil > Kit.Clock.now() + 0.8, "no 1 s immunity after getup")
end)

test("Canvas Slam: disc KO'd; the ring ragdolls a grounded player, a lagged jump at Tr - 0.05 is safe", function()
	T.boot(15)
	local disc = T.add("Disc")
	local still = T.add("Still")
	local jumper = T.add("Jumper")
	T.toFight()
	bossAt(-40)
	local center = T.front(20.5)
	T.place(disc, center + Vector3.new(2, 0, 0))
	T.place(still, center + Vector3.new(0, 0, 30))
	T.place(jumper, center + Vector3.new(30, 0, 0))
	T.run(0.2, 0.05)
	local r = T.attack("Slam", nil)
	expect(has(r.ko, disc.id), "disc not KO'd")
	local shockAt = workspace.World.Den.BossRoot:GetAttribute("ShockAt")
	expect(type(shockAt) == "number" and shockAt > 0, "no ShockAt")
	local Tr = shockAt + (30 - 12) / 30
	T.jump(jumper, 0.6, Tr - 0.05 + 0.15) -- jumped at Tr - 0.05, seen 0.15 s late
	T.run(2.5, 0.05)
	expect(T.actor(still).ragdolls >= 1, "still not ragdolled")
	expect(T.actor(jumper).ragdolls == 0, "jumper ragdolled")
	expect(T.actor(still).koUntil == 0, "ring must not KO")
end)

test("Suction: pulled toward the floor head; reaching it = BAGGED; running sideways escapes", function()
	T.boot(16)
	local a = T.add("Close")
	local b = T.add("Far")
	T.toFight()
	bossAt(-40)
	T.place(a, T.front(15.5 + 3))
	T.place(b, T.front(15.5 + 30, 6))
	T.run(0.2, 0.05)
	S.Boss.begin("Suction", nil)
	S.Boss.record()
	local r = { bagged = {} }
	local limit = Kit.Clock.now() + 4
	while Kit.Clock.now() < limit and T.boss().state ~= "RECOVER" do
		Kit.Test.step(0.05)
		if T.actor(a).bagged then
			r.bagged = { a.id }
		end
	end
	expect(has(r.bagged, a.id), "Close not bagged")
	-- Far stood still in the cone: 2.5 s at 11 studs/s pulls it the 25 studs into the nozzle
	expect(T.actor(b).bagged, "Far (standing still in the pull) wasn't bagged")
	-- a fair bot escapes sideways
	T.boot(17)
	local c = T.add("Fair", { policy = "fair" })
	T.toFight()
	bossAt(-40)
	T.place(c, T.front(15.5 + 20, 3))
	T.run(0.2, 0.05)
	local res = T.attack("Suction", nil)
	expect(not has(res.bagged, c.id) and not has(res.ko, c.id), "fair bot bagged")
end)

test("KO'd: respawn after 4 s solo in the Corner with 3 s protection; reset = KO'd", function()
	T.boot(18)
	local a = T.add("Ann")
	T.toFight()
	T.place(a, Vector3.new(0, 0, 0))
	T.run(0.5, 0.25)
	local t0 = Kit.Clock.now()
	expect(T.ko(a) == "ko", "ko")
	local x = T.actor(a)
	expect(math.abs(x.koUntil - (t0 + 4)) < 0.01, "delay " .. (x.koUntil - t0))
	T.run(4.1, 0.05)
	expect(x.koUntil == 0, "not respawned")
	local depth = require(SSS.Server.Game.Ctx).inCorner(S.Actors.pos(x))
	expect(depth > 0, "not in the Corner")
	expect(x.protectedUntil > Kit.Clock.now() + 2.5, "protection")
	-- a reset during a fight is a KO (same delay)
	T.place(a, Vector3.new(0, 0, 0))
	x.protectedUntil = 0
	S.KOs.onDied(x)
	expect(x.koUntil > 0, "reset not KO'd")
	expect(#T.events(a, "koPlayer") >= 2, "events")
end)

test("rookie window: no targeting for ~5 s, tells +30 %, one-shots only ragdoll", function()
	T.boot(19)
	local r = T.add("Rookie", { rookie = true })
	T.toFight()
	T.place(r, Vector3.new(0, 0, 0))
	-- toFight took > 5 s of fake time since the join, so he is eligible now
	T.run(1, 0.25)
	expect(T.boss().target == r.id or T.boss().state == "FLEX", "rookie not targeted after 5 s")
	bossAt(-30)
	T.place(r, T.front(15.5 + 6))
	T.run(0.2, 0.05)
	S.Boss.begin("Haymaker", T.actor(r))
	local tell = T.boss().tell
	expect(math.abs(tell - 1.3 * Config.Grace.tellMult) < 1e-6, "tell " .. tostring(tell))
	while T.boss().state == "TELL" do
		Kit.Test.step(0.05)
	end
	local x = T.actor(r)
	expect(x.koUntil == 0, "rookie KO'd")
	expect(x.bonked == 1 and x.ragdollUntil > 0, "rookie not ragdolled")
	-- a fresh rookie is not a target in its first 5 s
	T.boot(20)
	local old = T.add("Old")
	T.toFight()
	T.place(old, Vector3.new(68, 0, 30)) -- in the Corner: never a target
	local n = T.add("New", { rookie = true })
	T.place(n, Vector3.new(0, 0, 0))
	T.run(3, 0.25)
	expect(T.boss().target ~= n.id, "targeted at 3 s")
	T.run(3, 0.25)
	expect(T.boss().target == n.id, "not targeted at 6 s")
end)

test("advisor #2 item 5: the pivot never translates in TELL / RECOVER / GASSED", function()
	T.boot(21)
	local a = T.add("Ann")
	T.toFight()
	bossAt(-30)
	T.place(a, T.front(15.5 + 6))
	T.run(0.2, 0.05)
	S.Boss.begin("Haymaker", T.actor(a))
	local p0 = S.Boss.pivot().Position
	for _ = 1, 60 do
		Kit.Test.step(0.05)
		local st = T.boss().state
		if st == "TELL" or st == "RECOVER" or st == "GASSED" then
			expect((S.Boss.pivot().Position - p0).Magnitude < 1e-3, "moved in " .. st)
		end
	end
end)

test("anti-kite: a target > 40 studs away gets a Canvas Slam within RoamMax", function()
	T.boot(22)
	local a = T.add("Far")
	T.toFight()
	bossAt(-40)
	T.place(a, Vector3.new(40, 0, 20))
	S.Boss.setState("ROAM")
	local saw = nil
	for _ = 1, 30 do
		Kit.Test.step(0.25)
		local atk = workspace.World.Den.BossRoot:GetAttribute("Attack")
		if T.boss().state == "TELL" then
			saw = atk
			break
		end
		local pv = S.Boss.pivot()
		local d = Vector3.new(40, 0, 20) - pv.Position
		T.place(a, pv.Position + Vector3.new(d.X, 0, d.Z).Unit * (15.5 + 50)) -- keeps its distance (a kiter)
	end
	expect(saw == "Slam", "attack " .. tostring(saw))
end)

test("pickAttack: ranges, crowd, never 3x, one-shot gap", function()
	local base = { dist = 30, off = 5, inWedge = false, nearCount = 1, roamed = 0, last1 = "", last2 = "", oneShotOk = true }
	local function p(over: { [string]: any }): string?
		local c = table.clone(base)
		for k, v in over do
			c[k] = v
		end
		return Rules.pickAttack(c)
	end
	expect(p({}) == "Suction", "16-40 -> Suction")
	expect(p({ inWedge = true, dist = 8 }) == "Haymaker", "wedge -> Haymaker")
	expect(p({ nearCount = 3 }) == "Slam", "crowd -> Slam")
	expect(p({ off = 120 }) == "Slam", "behind -> Slam")
	expect(p({ dist = 50, off = 40 }) == nil, "far: keep roaming")
	expect(p({ dist = 50, off = 40, roamed = 3 }) == "Slam", "far after 3 s -> Slam")
	expect(p({ last1 = "Suction", last2 = "Suction" }) ~= "Suction", "3x in a row")
	expect(p({ inWedge = true, dist = 8, oneShotOk = false }) == nil, "one-shot gap")
end)
