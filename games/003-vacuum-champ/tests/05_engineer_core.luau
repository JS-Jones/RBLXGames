--!strict
-- Gameplay-engineer tests: fight loop, HP, shots (contract v2 §5.4, advisor #2 items 1-3). Headless; fakes only.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")

local Game = require(SSS.Server.Game) :: any
local Kit = require(RS.Lib.Kit.Server) :: any
local Rules = require(RS.Shared.Rules) :: any
local BossRig = require(RS.Shared.BossRig) :: any
local T = Game.Test
local S = T.systems()

local function bossAt(x: number, z: number, state: string?)
	T.setBoss(CFrame.lookAt(Vector3.new(x, 0, z), Vector3.new(x + 1, 0, z)), state)
end

test("boot: anchors, remotes, boss root", function()
	T.boot(1)
	local den = workspace.World:FindFirstChild("Den")
	expect(den ~= nil, "no Den")
	for _, n in { "Ring", "BossStart", "BossRoot", "Corner" } do
		expect(den:FindFirstChild(n) ~= nil, "missing " .. n)
	end
	for _, n in { "Shot", "FireState", "GunBuy", "GunEquip", "GameEvent", "KitAction", "KitEvent" } do
		expect(RS.Remotes:FindFirstChild(n) ~= nil, "missing remote " .. n)
	end
end)

test("fight: HP from the ladder, the 4:00 clock, he roams and attacks", function()
	T.boot(2)
	local a = T.add("Ann")
	expect(T.toFight(), "never reached Playing")
	local b = T.boss()
	expect(b.maxHP == Rules.maxHP({ 25 }) and b.maxHP == math.floor(290 * 0.7 * 25 ^ 0.75 + 0.5), "maxHP " .. b.maxHP)
	expect(math.abs(Kit.Rounds.timeLeft() - 240) <= 1, "clock " .. Kit.Rounds.timeLeft())
	T.place(a, Vector3.new(0, 0, 0))
	local sawTell = false
	for _ = 1, 40 do
		T.run(0.25)
		if T.boss().state == "TELL" then
			sawTell = true
			break
		end
	end
	expect(sawTell, "never attacked")
end)

test("HP rules: min 2000, crowd, rescale keeps % and freezes below 10 %", function()
	expect(Rules.maxHP({}) >= 2000, "min")
	expect(Rules.maxHP({ 25, 25, 25, 25 }) > Rules.maxHP({ 25 }) * 3, "4 players")
	expect(math.abs(Rules.rescale(500, 1000, 3000) - 1500) < 1e-6, "keep %")
	expect(Rules.rescale(50, 1000, 3000) == 50, "frozen below 10 %")
end)

test("a valid shot pays cash; each refusal reason", function()
	T.boot(3)
	local a = T.add("Ann")
	T.toFight()
	T.place(a, Vector3.new(0, 0, 0))
	bossAt(-30, 0, "GASSED")
	T.run(0.3, 0.05)
	local hp0 = T.boss().hp
	local ok, why, dmg = T.shoot(a, "Torso")
	expect(ok, "refused " .. tostring(why))
	expect(dmg == 15, "gassed body dmg " .. tostring(dmg))
	expect(math.abs(T.boss().hp - (hp0 - 15)) < 1e-6, "hp")
	T.run(0.5, 0.05)
	expect(Kit.Currency.balance(a) >= 15, "cash " .. Kit.Currency.balance(a))
	local now = Kit.Clock.now()
	local cases = {
		{ { tier = 2 }, "tier" },
		{ { t = now - 1 }, "time" },
		{ { t = now + 1 }, "time" },
		{ { origin = Vector3.new(20, 4.5, 20) }, "origin" },
		{ { dir = Vector3.new(0, 1, 0) }, "angle" },
		{ { pos = Vector3.new(0, 40, 0), dir = (Vector3.new(0, 40, 0) - Vector3.new(0, 4.5, 0)).Unit }, "box" },
	}
	for _, c in cases do
		T.run(1, 0.25)
		S.Boss.setState("GASSED")
		S.Boss.record()
		local ok2, why2 = T.shoot(a, "Torso", c[1])
		expect(not ok2 and why2 == c[2], c[2] .. " got " .. tostring(why2))
	end
	-- rate: a burst far above 2.5/s is cut by the token bucket
	T.run(2, 0.25)
	S.Boss.setState("GASSED")
	S.Boss.record()
	local acc = 0
	for _ = 1, 10 do
		if T.shoot(a, "Torso") then
			acc += 1
		end
	end
	expect(acc <= 3, "rate let " .. acc .. " through")
	expect((T.stats().refused.rate or 0) >= 7, "rate count")
end)

test("Corner, KO'd and ragdolled shooters are refused", function()
	T.boot(4)
	local a = T.add("Ann")
	T.toFight()
	bossAt(20, 0, "GASSED")
	T.place(a, Vector3.new(66, 0, 0))
	T.run(1, 0.25)
	local ok, why = T.shoot(a, "Torso")
	expect(not ok and why == "corner", "corner " .. tostring(why))
	T.place(a, Vector3.new(50, 0, 10))
	T.run(1, 0.25)
	T.ko(a)
	local ok2, why2 = T.shoot(a, "Torso")
	expect(not ok2 and why2 == "down", "ko " .. tostring(why2))
end)

test("LOS: a solid wall between you and the box refuses", function()
	T.boot(5)
	local a = T.add("Ann")
	T.toFight()
	bossAt(-20, 0, "GASSED")
	T.place(a, Vector3.new(10, 0, 0))
	T.run(0.5, 0.05)
	local wall = Instance.new("Part")
	wall.Anchored = true
	wall.Size = Vector3.new(1, 40, 40)
	wall.Position = Vector3.new(3, 10, 0)
	wall.Parent = workspace.World.Den.Solid
	local ok, why = T.shoot(a, "Torso")
	wall:Destroy()
	expect(not ok and why == "los", "los " .. tostring(why))
end)

test("advisor #2 item 1: the Tooth mid-swing at t = now - 0.3 is accepted (rewind)", function()
	T.boot(6)
	local a = T.add("Ann")
	T.toFight()
	bossAt(-30, 0, "ROAM")
	T.place(a, Vector3.new(0, 0, 14)) -- in front, outside the wedge
	T.run(0.3, 0.05)
	S.Boss.begin("Haymaker", nil)
	S.Boss.record()
	local impact = T.boss().impactAt
	while Kit.Clock.now() < impact + 0.35 do
		Kit.Test.step(1 / 60)
	end
	expect(T.boss().state == "RECOVER", "state " .. T.boss().state)
	local now = Kit.Clock.now()
	local then_ = BossRig.box(T.hitboxes(now - 0.3), "Tooth")
	local nowB = BossRig.box(T.hitboxes(now), "Tooth")
	expect((then_.cf.Position - nowB.cf.Position).Magnitude > 0.5, "the tooth didn't move mid-swing")
	-- shoot exactly where the tooth was 0.3 s ago, stamped with that time
	local ok, why, dmg = T.shoot(a, "Tooth", { t = now - 0.3 })
	expect(ok, "refused " .. tostring(why))
	expect(dmg == 20, "tooth crit dmg " .. tostring(dmg))
end)

test("advisor #2 item 2: Jab Revolver on the GASSED tooth at 1.5/s +-0.1 s is never capped", function()
	T.boot(7)
	local a = T.add("Ann", { owned = 2, gun = 2 })
	T.toFight()
	T.place(a, Vector3.new(0, 0, 0))
	bossAt(-30, 0, "GASSED")
	T.run(1, 0.05)
	local gaps = { 0.567, 0.767, 0.567, 0.667, 0.567, 0.767 }
	for i = 1, #gaps + 1 do
		S.Boss.setState("GASSED")
		S.Boss.record()
		local ok, why, dmg = T.shoot(a, "Tooth")
		expect(ok, "shot " .. i .. " refused " .. tostring(why))
		expect(dmg == 90, "shot " .. i .. " dmg " .. tostring(dmg))
		if gaps[i] then
			Kit.Test.run(gaps[i], 0.05)
		end
	end
	expect((T.stats().refused.cap or 0) == 0, "capped")
end)

test("DPS cap formula (advisor #2 item 2)", function()
	local g = Rules.gun(2)
	expect(math.abs(Rules.dpsCap(g, false) - (45 + 30) * 3 * 1.1) < 1e-6, "revolver cap")
	local p = Rules.gun(4)
	expect(math.abs(Rules.dpsCap(p, true) - (144 + 160) * 3 * 1.5 * 1.1) < 1e-6, "pump golden cap")
end)

test("Final Blow: the first hit to 0 HP; later shots refused", function()
	T.boot(8)
	local a = T.add("Ann")
	local b = T.add("Bo")
	T.toFight()
	T.place(a, Vector3.new(0, 0, -5))
	T.place(b, Vector3.new(0, 0, 5))
	bossAt(-30, 0, "GASSED")
	T.run(1, 0.25)
	T.setHP(0)
	local hp = T.boss().hp
	expect(hp >= 1 and hp <= 15, "hp " .. hp)
	local ok = T.shoot(b, "Torso")
	expect(ok, "fb shot")
	local ok2, why2 = T.shoot(a, "Torso")
	expect(not ok2 and why2 == "ko", "after ko " .. tostring(why2))
	expect(S.Fight.finalBlow() == T.actor(b), "fb owner")
end)
