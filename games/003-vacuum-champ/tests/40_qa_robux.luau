--!strict
-- QA round 1: Kit v2 Robux flows with stubs (checklist item 9): receipts granted exactly once, the game's custom
-- grants (Self-Eject, Popcorn Party), passes (Extra Life, VIP / Double multipliers), prompts with unset ids.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")

local Game = require(SSS.Server.Game) :: any
local Kit = require(RS.Lib.Kit.Server) :: any
local Config = require(RS.Shared.Config) :: any
local Rules = require(RS.Shared.Rules) :: any
local T = Game.Test
local S = T.systems()
local R = Kit.Robux

test("robux is on; every Config product and pass is registered", function()
	T.boot(61)
	expect(R.enabled(), "Kit.Robux not enabled")
	local a = T.add("Ann")
	local cat = Kit.Test.action(a, "Sync").data
	expect(cat and cat.robux, "no catalog.robux")
	local np, nx = 0, 0
	for _ in Config.Robux.products do
		np += 1
	end
	for _ in Config.Robux.passes do
		nx += 1
	end
	expect(#cat.robux.products == np and #cat.robux.passes == nx, string.format("catalog %d/%d vs config %d/%d", #cat.robux.products, #cat.robux.passes, np, nx))
end)

test("Popcorn packs: granted exactly once per PurchaseId, saved across a rejoin", function()
	T.boot(62)
	local a = T.add("Ann")
	local uid = a.id
	local b0 = Kit.Currency.balance(a)
	expect(R.processCore(a, "PopcornHandful", "q1") == "PurchaseGranted", "grant")
	expect(Kit.Currency.balance(a) - b0 == 600, "Handful amount " .. (Kit.Currency.balance(a) - b0))
	expect(R.processCore(a, "PopcornHandful", "q1") == "PurchaseGranted", "repeat must report Granted")
	expect(Kit.Currency.balance(a) - b0 == 600, "double grant")
	expect(R.processCore(a, "PopcornVault", "q2") == "PurchaseGranted", "vault")
	local bal = Kit.Currency.balance(a)
	expect(bal - b0 == 20600, "vault amount " .. (bal - b0))
	Kit.Test.flush()
	T.remove(a)
	R.reset()
	local a2 = Kit.Test.addFake("Ann", uid)
	expect(Kit.Currency.balance(a2) == bal, "balance not saved")
	expect(R.processCore(a2, "PopcornVault", "q2") == "PurchaseGranted" and Kit.Currency.balance(a2) == bal, "ledger miss after rejoin")
	T.remove(a2)
end)

test("Starter Bundle: 3000 Popcorn (no multiplier) + the Day One title, once", function()
	T.boot(63)
	local a = T.add("Ann")
	R.grantPass(a, "DoublePopcorn")
	local b0 = Kit.Currency.balance(a)
	expect(R.processCore(a, "StarterBundle", "s1") == "PurchaseGranted", "grant")
	R.processCore(a, "StarterBundle", "s1")
	expect(Kit.Currency.balance(a) - b0 == 3000, "starter amount " .. (Kit.Currency.balance(a) - b0))
	local d = Kit.Store.get(a)
	expect(d and d.game.titles and d.game.titles.DayOne == true, "Day One title missing")
end)

test("Self-Eject receipt: binned -> ejected once; a replayed receipt does nothing; not binned -> a saved credit", function()
	T.boot(64)
	local a = T.add("Ann")
	T.add("Ben")
	T.toRound()
	T.suck(a)
	expect(R.processCore(a, "SelfEject", "e1") == "PurchaseGranted", "grant")
	expect(not T.actor(a).binned, "not ejected")
	expect((a.attrs.EjectCredit or 0) == 0, "credit given on a used receipt")
	T.actor(a).protectedUntil = 0
	T.suck(a)
	expect(R.processCore(a, "SelfEject", "e1") == "PurchaseGranted", "replay")
	expect(T.actor(a).binned, "a replayed receipt ejected again")
	expect((a.attrs.EjectCredit or 0) == 0, "a replayed receipt gave a credit")
	-- a new purchase while the once-per-round eject is used: banked
	expect(R.processCore(a, "SelfEject", "e2") == "PurchaseGranted", "grant 2")
	expect(T.actor(a).binned and a.attrs.EjectCredit == 1, "used-this-round purchase must bank a credit")
end)

test("Self-Eject with id 0: the EjectUse remote with no credit returns 'soon' (no prompt for an unset product)", function()
	T.boot(65)
	local a = T.add("Ann")
	T.add("Ben")
	T.toRound()
	T.suck(a)
	local _, r = T.eject(a)
	expect(T.actor(a).binned, "freed without a purchase")
	expect(r ~= "ok", "EjectUse ok without credit or purchase: " .. tostring(r))
	print("EjectUse without credit -> " .. tostring(r))
end)

test("Extra Life pass: 3 lives, once per round even after a rejoin", function()
	T.boot(66)
	local a = T.add("Ann")
	local uid = a.id
	T.add("Ben")
	R.grantPass(a, "ExtraLife")
	T.toRound()
	expect(a.attrs.KitLives == Config.Lives.perRound + 1, "lives with Extra Life " .. tostring(a.attrs.KitLives))
	T.remove(a)
	T.run(0.5)
	local a2 = Kit.Test.addFake("Ann", uid)
	R.grantPass(a2, "ExtraLife")
	T.run(0.5)
	expect(a2.attrs.KitLives == Config.Lives.perRound + 1, "rejoin changed lives: " .. tostring(a2.attrs.KitLives))
end)

test("VIP + Double Popcorn: additive x2.5 multiplier on the round payout", function()
	T.boot(67)
	local a = T.add("Ann")
	local b = T.add("Ben")
	R.grantPass(a, "Vip")
	R.grantPass(a, "DoublePopcorn")
	expect(S.Scoring.mult(a) == 2.5 and S.Scoring.mult(b) == 1, "mult " .. S.Scoring.mult(a))
	T.toRound()
	T.actor(a).protectedUntil = math.huge
	T.actor(b).protectedUntil = math.huge
	S.Scoring.add(a, "Kernel", 100)
	S.Scoring.add(b, "Kernel", 100)
	local ba, bb = Kit.Currency.balance(a), Kit.Currency.balance(b)
	Kit.Rounds.endNow("forced")
	Kit.Test.step(0.25)
	local ga, gb = Kit.Currency.balance(a) - ba, Kit.Currency.balance(b) - bb
	expect(gb == 50, "plain payout " .. gb)
	expect(ga == 125, "VIP+Double payout " .. ga .. " (expected 50 x 2.5)")
	local lines = Rules.payoutExtra(100, 50, 2.5)
	expect(#lines == 1 and lines[1].amount == 75, "payoutExtra boost line")
end)

test("Popcorn Party: a vote queues, the next round uses it, the queue counts down", function()
	T.boot(68)
	local a = T.add("Ann")
	expect(R.processCore(a, "PopcornParty", "pp1") == "PurchaseGranted", "grant")
	expect(R.processCore(a, "PopcornParty", "pp1") == "PurchaseGranted", "replay")
	expect(S.Monetization.partyQueue() == 1, "queue " .. S.Monetization.partyQueue())
	T.toRound()
	expect(workspace:GetAttribute("Modifier") == "PopcornParty", "modifier " .. tostring(workspace:GetAttribute("Modifier")))
	expect(S.Monetization.partyQueue() == 0, "queue not spent")
end)

test("RobuxBuy with unset ids (0) answers 'soon' and never prompts", function()
	T.boot(69)
	local a = T.add("Ann")
	local n0 = #R.prompts
	for _, key in { "Vip", "PopcornHandful", "SelfEject" } do
		local r = Kit.Test.action(a, "RobuxBuy", key)
		expect(not r.ok and r.reason == "soon", key .. ": " .. tostring(r.reason))
	end
	expect(#R.prompts == n0, "prompted an unset product")
end)
