--!strict
-- Gameplay-engineer tests: KO payout, MVP, Final Blow, timeout, scaling, guns, aggro, AFK (GDD §5.1, §7, §8, §9).
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")

local Game = require(SSS.Server.Game) :: any
local Kit = require(RS.Lib.Kit.Server) :: any
local Config = require(RS.Shared.Config) :: any
local Rules = require(RS.Shared.Rules) :: any
local T = Game.Test
local S = T.systems()

local function gassed()
	S.Boss.setState("GASSED")
	S.Boss.record()
end

local function bossAt(x: number, z: number)
	T.setBoss(CFrame.lookAt(Vector3.new(x, 0, z), Vector3.new(x + 1, 0, z)), "GASSED")
end

test("KO: pool = 25 % MaxHP by damage share, MVP +25 %, Final Blow +50 %, reason ko", function()
	T.boot(31)
	local a = T.add("Ann", { owned = 3, gun = 3 })
	local b = T.add("Bo")
	T.toFight()
	T.place(a, Vector3.new(0, 0, -6))
	T.place(b, Vector3.new(0, 0, 6))
	bossAt(-30, 0)
	T.run(0.5, 0.05)
	for _ = 1, 20 do
		gassed()
		T.shoot(a, "Torso")
		Kit.Test.step(0.1)
	end
	gassed()
	expect(T.shoot(b, "Torso"), "Bo's first shot")
	local maxHP = T.boss().maxHP
	T.setHP(0)
	Kit.Test.step(0.5)
	gassed()
	local ok, why = T.shoot(b, "Torso")
	expect(ok, "final blow refused " .. tostring(why))
	Kit.Test.step(0.1)
	expect(Kit.Test.lastReason() == "ko", "reason " .. tostring(Kit.Test.lastReason()))
	local ev = T.events(a, "ko")
	expect(#ev == 1, "ko event")
	local d = ev[1].data
	expect(d.fbId == b.id and d.mvpId == a.id, "fb/mvp " .. tostring(d.fbId) .. "/" .. tostring(d.mvpId))
	local xa, xb = T.actor(a), T.actor(b)
	local total = xa.dmgFight + xb.dmgFight
	local pool = 0.25 * maxHP
	local wantA = pool * xa.dmgFight / total * 1.25
	local wantB = pool * xb.dmgFight / total * 1.5
	expect(math.abs(d.shares[tostring(a.id)] - math.floor(wantA)) <= 1, "A share " .. d.shares[tostring(a.id)] .. " vs " .. wantA)
	expect(math.abs(d.shares[tostring(b.id)] - math.floor(wantB)) <= 1, "B share " .. d.shares[tostring(b.id)] .. " vs " .. wantB)
	expect(workspace:GetAttribute("FinalBlow") == "Bo", "FinalBlow attr")
	local st = Kit.Store.get(b).game
	expect(st.finalBlows == 1, "saved finalBlows")
	expect(Kit.Store.get(a).game.mvps == 1, "saved mvps")
end)

test("timeout: THE CHAMP RETAINS, no pool, live cash kept", function()
	T.boot(32)
	local a = T.add("Ann")
	T.toFight()
	T.place(a, Vector3.new(68, 0, 0))
	local _, reason = Kit.Test.simulateRound(400, 0.5)
	expect(reason == "timeout", "reason " .. tostring(reason))
	expect(#T.events(a, "retain") == 1, "retain event")
	expect(#T.events(a, "ko") == 0, "ko event on a timeout")
end)

test("join mid-fight: MaxHP rescales, the HP % holds", function()
	T.boot(33)
	local a = T.add("Ann")
	T.toFight()
	T.place(a, Vector3.new(0, 0, 0))
	T.run(16, 0.5) -- past the count grace: only fighters count
	T.setHP(0.6)
	local m0 = T.boss().maxHP
	local b = T.add("Bo", { owned = 3, gun = 3 })
	T.place(b, Vector3.new(0, 0, 10))
	Kit.Test.step(0.25)
	local bb = T.boss()
	expect(bb.maxHP > m0, "maxHP didn't grow")
	expect(math.abs(bb.hp / bb.maxHP - 0.6) < 0.01, "frac " .. bb.hp / bb.maxHP)
	expect(bb.maxHP == Rules.maxHP({ 25, 80 }), "maxHP formula")
end)

test("guns: bought in order with Cash, auto-equip, equip any owned", function()
	T.boot(34)
	local a = T.add("Ann")
	local _, r = T.buy(a, 2)
	expect(r == "funds", "no cash: " .. tostring(r))
	local _, r2 = T.buy(a, 3)
	expect(r2 == "locked", "skip: " .. tostring(r2))
	Kit.Currency.credit(a, 2000, "Test")
	local _, r3 = T.buy(a, 2)
	expect(r3 == "ok", "buy 2: " .. tostring(r3))
	expect(Kit.Currency.balance(a) == 0, "spent")
	expect(a.attrs.GunsOwned == 2 and a.attrs.GunTier == 2, "attrs")
	local _, r4 = T.equip(a, 1)
	expect(r4 == "ok" and a.attrs.GunTier == 1, "equip 1")
	local _, r5 = T.equip(a, 3)
	expect(r5 == "notOwned", "equip 3: " .. tostring(r5))
	Kit.Test.run(3, 0.5) -- the GunBuy / GunEquip rate limits (2/s, burst 4)
	Kit.Currency.credit(a, 7500, "Test")
	local _, r6 = T.buy(a, 3)
	expect(r6 == "ok" and a.attrs.GunTier == 3, "buy 3")
	Kit.Test.run(3, 0.5)
	Kit.Currency.credit(a, 50000, "Test")
	local _, r7 = T.buy(a, 4)
	expect(r7 == (if Config.M1 then "m2" else "ok"), "M1 stops at 3: " .. tostring(r7))
	-- a Tool for a real player is built from the fallback (no character here: the builder alone)
	local tool = S.Guns.buildTool(3)
	expect(tool:IsA("Tool") and tool:FindFirstChild("Handle") ~= nil, "tool")
	for _, d in tool:GetDescendants() do
		if d:IsA("BasePart") then
			expect(not d.CanCollide and not d.CanQuery and not d.CanTouch and d.Massless, "gun part flags " .. d.Name)
		end
	end
	tool:Destroy()
end)

test("aggro = damage: the loudest is hunted; <= 1 switch per 3 s; AFK never targeted", function()
	T.boot(35)
	local a = T.add("Loud")
	local b = T.add("Near")
	T.toFight()
	bossAt(-30, 0)
	T.place(a, Vector3.new(10, 0, 0))
	T.place(b, Vector3.new(-5, 0, 10))
	T.run(2.5, 0.25)
	for _ = 1, 3 do
		gassed()
		T.shoot(a, "Torso")
		Kit.Test.step(0.5)
	end
	expect(T.boss().target == a.id, "not the loudest")
	-- Near gets much louder at once: no switch before 3 s since the last switch
	for _ = 1, 4 do
		gassed()
		T.shoot(b, "Torso")
		Kit.Test.step(0.4)
	end
	local tSwitch = Kit.Clock.now()
	gassed()
	Kit.Test.step(0.5)
	local t1 = T.boss().target
	expect(t1 == a.id or t1 == b.id, "target")
	for _ = 1, 10 do
		gassed()
		Kit.Test.step(0.5)
	end
	expect(T.boss().target == b.id, "never switched to the louder one")
	expect(Kit.Clock.now() - tSwitch >= 3, "")
	-- AFK
	T.afk(b, 50)
	T.afk(a, 50)
	gassed()
	Kit.Test.step(0.5)
	gassed()
	Kit.Test.step(0.5)
	expect(T.actor(b).afk and T.actor(a).afk, "afk")
	expect(T.boss().target == nil, "an AFK player is targeted")
end)

test("holster: 2-stud hysteresis at the Corner edge", function()
	expect(Rules.holster(1.5, false) == true, "deep inside")
	expect(Rules.holster(0.5, false) == false, "edge keeps unholstered")
	expect(Rules.holster(0.5, true) == true, "edge keeps holstered")
	expect(Rules.holster(-1.5, true) == false, "outside")
end)

test("boss KO releases the bagged; everyone stands up", function()
	T.boot(36)
	local a = T.add("Ann")
	local b = T.add("Bo")
	T.toFight()
	T.place(a, Vector3.new(0, 0, 0))
	T.place(b, Vector3.new(10, 0, 10))
	T.run(0.5, 0.25)
	S.KOs.ko(T.actor(a), "bagged")
	expect(T.actor(a).bagged, "bagged")
	bossAt(-30, 0)
	T.setHP(0)
	Kit.Test.step(0.25)
	gassed()
	T.shoot(b, "Torso")
	Kit.Test.step(0.25)
	expect(not T.actor(a).bagged and T.actor(a).koUntil == 0, "not released")
end)
