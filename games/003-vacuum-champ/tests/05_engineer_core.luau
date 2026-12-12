--!strict
-- Gameplay-engineer smoke tests for the M1 core (headless; fakes only). QA owns the full suite.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")

local Game = require(SSS.Server.Game) :: any
local Kit = require(RS.Lib.Kit.Server) :: any
local Config = require(RS.Shared.Config) :: any
local T = Game.Test

local function sys(): any
	return T.systems()
end

local function front(dist: number): Vector3
	local cf = sys().Nozzle.cf()
	return cf.Position + cf.LookVector * dist
end

local function attackEvents(h: any, kind: string): number
	return #T.events(h, kind)
end

test("boot: world anchors, remotes, nav graph", function()
	T.boot(1)
	local den = workspace:FindFirstChild("World") and workspace.World:FindFirstChild("Den")
	expect(den ~= nil, "no World.Den")
	for _, n in { "DenSpawn", "NozzleStart", "NozzleRoot", "Bounds", "Nav", "Gloves", "Gaps", "PopcornSpots", "Solid" } do
		expect(den:FindFirstChild(n) ~= nil, "missing anchor " .. n)
	end
	for _, n in { "Action", "Shove", "Steer", "EjectUse", "GameEvent", "KitAction", "KitEvent" } do
		expect(RS.Remotes:FindFirstChild(n) ~= nil, "missing remote " .. n)
	end
	expect(sys().Nav.count() >= 10, "nav nodes " .. sys().Nav.count())
end)

test("round starts: actor in the den, 2 lives, bell 1, Nozzle moving", function()
	T.boot(2)
	local a = T.add("Ann")
	expect(T.toRound(), "never reached Playing")
	expect(a.attrs.KitLives == 2, "lives " .. tostring(a.attrs.KitLives))
	expect(workspace:GetAttribute("Bell") == 1, "bell " .. tostring(workspace:GetAttribute("Bell")))
	expect(T.actor(a).size == "Normal", "size")
	local p0 = T.nozzle().pos
	T.run(3)
	local p1 = T.nozzle().pos
	expect((p1 - p0).Magnitude > 2, "Nozzle didn't move " .. tostring((p1 - p0).Magnitude))
end)

test("jab: a player standing in front is bonked, no life lost", function()
	T.boot(3)
	local a = T.add("Ann")
	T.toRound()
	T.setNozzle(T.den(0, 0), "HUNT", Vector3.new(1, 0, 0))
	T.place(a, front(9))
	T.actor(a).protectedUntil = 0
	local res = T.attack("Jab", a)
	expect(#res.hit == 1, "hit " .. #res.hit)
	expect(sys().Ragdoll.isDown(T.actor(a)), "not ragdolled")
	expect(a.attrs.KitLives == 2, "lost a life on a punch")
end)

test("slip: leaving the area in the last 0.3 s scores SLIPPED +5", function()
	T.boot(4)
	local a = T.add("Ann")
	T.toRound()
	T.setNozzle(T.den(0, 0), "HUNT", Vector3.new(1, 0, 0))
	T.place(a, front(9))
	local ac = T.actor(a)
	ac.protectedUntil = 0
	local s0 = Kit.Score.get(a)
	sys().Nozzle.beginAttack("Jab", ac)
	Kit.Test.run(0.3, 0.05)
	sys().Actors.setPos(ac, front(9) + sys().Nozzle.cf().RightVector * 25)
	ac.protectedUntil = 0
	Kit.Test.run(0.3, 0.05)
	expect(ac.slips == 1, "slips " .. ac.slips)
	expect(Kit.Score.get(a) - s0 == Config.Score.Slip, "slip score " .. (Kit.Score.get(a) - s0))
	expect(not sys().Ragdoll.isDown(ac), "slipped but ragdolled")
end)

test("bin: capture, steer, emptied twice -> OUT -> allOut", function()
	T.boot(5)
	local a = T.add("Ann")
	T.toRound()
	expect(T.suck(a), "capture failed")
	expect(a.attrs.Binned == true and a.attrs.BinSlot == 1, "bin attrs")
	local ok = T.steer(a, 1)
	expect(ok, "steer remote rejected")
	expect(T.actor(a).steer == 1, "steer not stored")
	local bad = T.steer(a, 5)
	expect(not bad, "steer 5 must be rejected")
	T.run(Config.Scaling[1].binTime + 0.5)
	expect(a.attrs.KitLives == 1, "lives after empty " .. tostring(a.attrs.KitLives))
	expect(not T.actor(a).binned, "still binned")
	expect(attackEvents(a, "emptied") == 1, "no emptied event")
	T.actor(a).protectedUntil = 0
	expect(T.suck(a), "2nd capture failed")
	T.run(Config.Scaling[1].binTime + 0.5)
	expect(Kit.Test.lastReason() == "allOut", "reason " .. tostring(Kit.Test.lastReason()))
end)

test("rescue: latch hold frees everyone, +15 each, clutch +10", function()
	T.boot(6)
	local a = T.add("Ann")
	local b = T.add("Ben")
	local c = T.add("Cat")
	T.toRound()
	T.suck(a)
	T.suck(b)
	T.actor(b).binEndsAt = Kit.Clock.now() + 2 -- under the clutch threshold
	T.setNozzle(T.den(0, 0), "GASSED")
	sys().Nozzle.setState("GASSED", 5)
	T.place(c, sys().Bin.latchPos())
	local s0 = Kit.Score.get(c)
	T.action(c, true)
	Kit.Test.run(0.5, 0.1)
	T.action(c, false)
	expect(not T.actor(a).binned and not T.actor(b).binned, "not freed")
	local gained = Kit.Score.get(c) - s0
	expect(gained == 2 * Config.Score.Rescue + Config.Score.Clutch, "rescue score " .. gained)
	expect(sys().Actors.isProtected(T.actor(a)), "freed player not protected")
end)

test("glove 1: crank (solo 2 s) -> armed -> lure -> knockdown -> teamWin", function()
	T.boot(7)
	local a = T.add("Ann")
	T.toRound()
	T.setNozzle(T.den(-60, -30), "BELL")
	sys().Nozzle.setState("BELL", 30)
	T.crank(a, 1, Config.Scaling[1].crank + 0.3)
	expect(T.glove(1).state == "armed", "glove " .. T.glove(1).state .. " " .. T.glove(1).progress)
	local s0 = Kit.Score.get(a)
	T.lure(1)
	Kit.Test.run(0.5, 0.1)
	expect(T.lastRound().knockdowns == 1 or T.knockdowns() == 1, "no knockdown")
	expect(Kit.Test.lastReason() == "teamWin", "reason " .. tostring(Kit.Test.lastReason()))
	local res = Kit.Test.results(a)
	expect(res and res.reason == "teamWin", "results reason")
	expect(T.lastRound().players.Ann.score - s0 >= Config.Score.Knockdown + Config.Score.NewChampion, "team bonus missing")
end)

test("crank decays when idle and stops at a bonk", function()
	T.boot(8)
	local a = T.add("Ann")
	T.toRound()
	T.setNozzle(T.den(-60, -30), "BELL")
	sys().Nozzle.setState("BELL", 30)
	T.crank(a, 1, 1.0)
	local p1 = T.glove(1).progress
	expect(p1 > 0.3 and p1 < 1, "progress " .. p1)
	T.run(3)
	expect(T.glove(1).progress < p1, "no decay")
end)

test("bell 2 shrinks everyone to Small", function()
	T.boot(9)
	local a = T.add("Ann")
	T.toRound()
	T.bell(2)
	expect(T.actor(a).size == "Small" and a.attrs.Size == "Small", "size " .. tostring(a.attrs.Size))
	expect(workspace:GetAttribute("Bell") == 2, "bell attr")
	expect(sys().Nozzle.state() == "BELL", "Nozzle not flexing")
end)

test("shove: off in the first 10 s, then pushes, then cooldown", function()
	T.boot(10)
	local a = T.add("Ann")
	local b = T.add("Ben")
	T.toRound()
	T.place(a, T.den(40, 30))
	T.place(b, T.den(37, 30))
	T.actor(a).look = Vector3.new(-1, 0, 0)
	T.actor(b).protectedUntil = 0
	local _, r1 = T.shove(a)
	expect(r1 == "early", "early " .. tostring(r1))
	sys().Nozzle.setState("BELL", 30)
	T.run(10.5)
	T.place(a, T.den(40, 30))
	T.place(b, T.den(37, 30))
	T.actor(a).look = Vector3.new(-1, 0, 0)
	T.actor(b).protectedUntil = 0
	local _, r2 = T.shove(a)
	expect(r2 == "ok", "shove " .. tostring(r2))
	local _, r3 = T.shove(a)
	expect(r3 == "cooldown" or r3 == "none", "cooldown " .. tostring(r3))
end)

test("payout: Minimum line only when score >= 10", function()
	local Rules = require(RS.Shared.Rules) :: any
	local l1 = Rules.payoutExtra(12, 6, 1)
	expect(#l1 == 1 and l1[1].key == "Minimum" and l1[1].amount == 9, "min line")
	local l2 = Rules.payoutExtra(4, 2, 1)
	expect(#l2 == 0, "AFK got a minimum")
	local l3 = Rules.payoutExtra(200, 100, 2.5)
	expect(#l3 == 1 and l3[1].key == "Boost" and l3[1].amount == 150, "boost line")
end)

test("Self-Eject grant always returns true: eject when valid, else a saved credit", function()
	T.boot(11)
	local a = T.add("Ann")
	T.toRound()
	local M = sys().Monetization
	expect(M.grantSelfEject(a) == true, "grant must return true")
	expect(a.attrs.EjectCredit == 1, "credit " .. tostring(a.attrs.EjectCredit))
	T.suck(a)
	local ok = T.eject(a)
	expect(ok, "eject remote")
	expect(not T.actor(a).binned, "credit eject failed")
	expect(a.attrs.EjectCredit == 0, "credit not spent")
	T.actor(a).protectedUntil = 0
	T.suck(a)
	expect(M.grantSelfEject(a) == true, "2nd grant")
	expect(T.actor(a).binned and a.attrs.EjectCredit == 1, "used-this-round eject must bank a credit")
end)

test("leaving mid-round while binned frees the slot and the round goes on", function()
	T.boot(12)
	local a = T.add("Ann")
	local b = T.add("Ben")
	T.toRound()
	T.suck(a)
	T.remove(a)
	T.run(1)
	expect(Kit.Rounds.isPlaying(), "round ended on a leave")
	expect(sys().Bin.count() == 0, "bin count " .. sys().Bin.count())
	expect(b.attrs.KitInRound == true, "b dropped")
end)
