--!strict
-- Kit v2: Kit.Server.Robux. Passes (join check, mid-session grant, retry), products, the idempotent receipt ledger,
-- durable-save failure, quotes and prompts.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
require(SSS.Server.Demo).Start({ manual = true })
local Kit = require(RS.Lib.Kit.Server) :: any
local T = Kit.Test
local R = Kit.Robux

test("passes: join check grants owned passes, items and the KitPass attributes", function()
	T.reset()
	R.setOwnership(function(_uid: number, passId: number): boolean
		return passId == 8002 -- Vip
	end)
	local a = T.addFake("Ann")
	expect(R.owns(a, "Vip") and not R.owns(a, "DoubleCoins"), "Vip owned only")
	expect(a.attrs.KitPass_Vip == true and a.attrs.KitPass_DoubleCoins == false, "attributes")
	expect(Kit.Shop.owns(a, "skin_sunset"), "Vip items not granted")
	expect(R.passMult(a) == 1, "passMult without x2")
	R.grantPass(a, "DoubleCoins")
	expect(R.owns(a, "DoubleCoins") and R.passMult(a) == 2, "mid-session grant")
	expect(#T.outbox(a, "Purchase") >= 2, "Purchase events")
	local n = #T.outbox(a, "Purchase")
	R.grantPass(a, "DoubleCoins")
	expect(#T.outbox(a, "Purchase") == n, "a second grant is a no-op")
	expect(table.find(T.state(a).robux.passes, "Vip") ~= nil, "State.robux.passes")
end)

test("passes: a failed ownership check retries after passRetry", function()
	T.reset()
	local fail = true
	R.setOwnership(function(_uid: number, passId: number): boolean
		if fail then
			error("http down")
		end
		return passId == 8001
	end)
	local a = T.addFake("Ann")
	expect(not R.owns(a, "DoubleCoins"), "granted while failing")
	fail = false
	T.run(30, 1)
	expect(not R.owns(a, "DoubleCoins"), "retried too early")
	T.run(31, 1)
	expect(R.owns(a, "DoubleCoins"), "never retried")
end)

test("receipts: a currency pack grants once per PurchaseId", function()
	T.reset()
	local a = T.addFake("Ann")
	local before = Kit.Currency.balance(a)
	expect(R.processCore(a, "CoinPouch", "p1") == "PurchaseGranted", "first")
	expect(Kit.Currency.balance(a) == before + 400, "amount " .. Kit.Currency.balance(a) - before)
	expect(R.processCore(a, "CoinPouch", "p1") == "PurchaseGranted", "repeat must still be Granted")
	expect(Kit.Currency.balance(a) == before + 400, "double grant")
	expect(R.processCore(a, "Nope", "p2") == "NotProcessedYet", "unknown key")
	expect(R.processCore(a, "CoinPouch", "") == "NotProcessedYet", "empty id")
	local ev = T.outbox(a, "Purchase")
	expect(ev[#ev].key == "CoinPouch" and ev[#ev].amount == 400, "Purchase event")
end)

test("receipts: a failed durable save returns NotProcessedYet and the retry never double-grants", function()
	T.reset()
	local a = T.addFake("Ann")
	local before = Kit.Currency.balance(a)
	Kit.Store.failSaves(1)
	expect(R.processCore(a, "CoinChest", "p3") == "NotProcessedYet", "save failure must not grant")
	local after1 = Kit.Currency.balance(a)
	expect(after1 > before, "granted in memory (kept for the retry)")
	expect(R.processCore(a, "CoinChest", "p3") == "PurchaseGranted", "retry")
	expect(Kit.Currency.balance(a) == after1, "retry double-granted")
	R.failReceipts(1)
	expect(R.processCore(a, "CoinPouch", "p4") == "NotProcessedYet", "receipt store failure")
	expect(R.processCore(a, "CoinPouch", "p4") == "PurchaseGranted", "after the store recovers")
end)

test("receipts: the ledger survives a rejoin (no double grant on another server)", function()
	T.reset()
	local a = T.addFake("Ann", -1500)
	expect(R.processCore(a, "CoinPouch", "p5") == "PurchaseGranted", "grant")
	local bal = Kit.Currency.balance(a)
	T.removeFake(a)
	R.reset() -- a new server: no memory receipt store
	local b = T.addFake("Ann", -1500)
	expect(Kit.Currency.balance(b) == bal, "balance not saved")
	expect(R.processCore(b, "CoinPouch", "p5") == "PurchaseGranted", "ledger hit")
	expect(Kit.Currency.balance(b) == bal, "ledger miss: double grant")
end)

test("custom grant products run the game's code (Server FEVER)", function()
	T.reset()
	local a = T.addFake("Ann")
	expect(R.processCore(a, "Fever", "p6") == "PurchaseGranted", "fever grant")
	expect(Kit.Events.fever(), "fever not running")
end)

test("quotes snapshot the amount; prompts: soon, owned, logged", function()
	T.reset()
	local a = T.addFake("Ann")
	local q = R.quote(a, "CoinPouch")
	expect(q.amount == 400 and q.expires > Kit.Clock.now(), "quote")
	local r = T.action(a, "RobuxBuy", "Later")
	expect(not r.ok and r.reason == "soon", "id 0 must be soon: " .. tostring(r.reason))
	r = T.action(a, "RobuxBuy", "CoinPouch")
	expect(r.ok, "RobuxBuy " .. tostring(r.reason))
	expect(R.prompts[#R.prompts].key == "CoinPouch", "prompt not logged")
	R.grantPass(a, "Vip")
	r = T.action(a, "RobuxBuy", "Vip")
	expect(not r.ok and r.reason == "owned", "owned pass prompt")
	local qr = T.action(a, "Quote", "CoinChest")
	expect(qr.ok and qr.data.amount >= 2000, "Quote action")
	local cat = T.action(a, "Sync").data
	expect(cat.robux and #cat.robux.passes == 2 and #cat.robux.products == 6, "catalog.robux")
end)
