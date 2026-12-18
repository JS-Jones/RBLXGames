--!strict
-- 86_qa_m2_money (qa-playtester, round 3, M2): Shop buy / equip (trail on the wire, pickaxe skin), Robux with every
-- id 0 ("SOON": never prompted, Kit catalog ids 0), stub receipts granted exactly once (every product), every pass's
-- effect granted once, the can't-afford offer only from a failed click with its guardrails, and the ClientError beacon
-- rate limit window.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local Config = require(RS.Shared.Config) :: any
local Wire = require(RS.Shared.Wire) :: any
local World = require(SSS.Server.World) :: any
local Game = require(SSS.Server.Game) :: any
local Kit = require(RS.Lib.Kit.Server) :: any
local T = Game.Test

World.Build()
T.start()

local function fresh(): any
	World.resetPads()
	T.reset()
	local h = T.addFake("Qa5", -631)
	T.data(h).stats.drops = 1
	return h
end

test("qa3 shop: buy, equip, the trail rides the wire, skins equip, guards hold", function()
	local h = fresh()
	local A = Kit.Test.action
	expect(not A(h, "Buy", "trail_dust").ok, "can't buy without Cash")
	T.run(1.1)
	T.grant(h, 1e4)
	local r = A(h, "Buy", "trail_dust")
	expect(r.ok and Kit.Currency.balance(h) == 1e4 - 500, "bought dust for $500: " .. tostring(r.reason))
	T.run(1.1)
	expect(not A(h, "Buy", "trail_dust").ok, "no double buy")
	T.run(1.1)
	r = A(h, "Equip", "trail_dust")
	-- Kit Shop runs onEquip (the BallTrail / PickSkin attributes) only for real players with a character, so the
	-- headless check is the equipped slot and the wire trail byte
	expect(r.ok and Kit.Shop.equipped(h, "trail") == "trail_dust", "equipped trail: " .. tostring(Kit.Shop.equipped(h, "trail")))
	T.setPlatform(h, { { k = "stone", v = 5, n = 4 } })
	T.drop(h, 0)
	local trails = {}
	for _, buf in T.outbox(h, "Balls") do
		for _, m in Wire.decode(buf[1]) do
			trails[m.trail] = true
		end
	end
	expect(trails[1] == true and trails[0] == nil, "every rep carries trail 1 (dust)")
	T.run(1.1)
	expect(A(h, "Buy", "pick_copper").ok, "copper skin")
	T.run(1.1)
	expect(A(h, "Equip", "pick_copper").ok and Kit.Shop.equipped(h, "skin") == "pick_copper", "skin equipped")
	T.run(1.1)
	expect(not A(h, "Buy", "pick_golden").ok and not A(h, "Buy", "trail_gold").ok, "pass-only items are not for Cash")
	T.run(1.1)
	expect(not A(h, "Equip", "trail_sparkle").ok, "can't equip what you don't own")
	-- shop items survive a rejoin
	local h2 = T.rejoin(h)
	expect(Kit.Shop.owns(h2, "trail_dust") and Kit.Shop.owns(h2, "pick_copper"), "owned after rejoin")
end)

test("qa3 robux: every pass and product is id 0 = SOON, never prompted; the catalog says id 0", function()
	local h = fresh()
	local keys = {}
	for k in Config.Robux.passes do
		table.insert(keys, k)
	end
	for k in Config.Robux.products do
		table.insert(keys, k)
	end
	local n0 = #Kit.Robux.prompts
	local bad = {}
	for _, k in keys do
		local r = Kit.Test.action(h, "RobuxBuy", k)
		if r.ok or r.reason ~= "soon" then
			table.insert(bad, k .. ":" .. tostring(r.reason))
		end
		T.run(1.1)
	end
	expect(#bad == 0, "not SOON: " .. table.concat(bad, ","))
	expect(#Kit.Robux.prompts == n0, "nothing was prompted")
	local cat = Kit.Robux.catalog()
	local nonZero = {}
	for _, list in { cat.passes, cat.products } do
		for _, d in list do
			if (d.id or 0) ~= 0 then
				table.insert(nonZero, d.key)
			end
		end
	end
	expect(#cat.passes == 6 and #cat.products == 6, ("catalog %d passes, %d products"):format(#cat.passes, #cat.products))
	expect(#nonZero == 0, "ids not 0 (the UI would not say SOON): " .. table.concat(nonZero, ","))
end)

test("qa3 robux: stub receipts grant exactly once per PurchaseId (every product)", function()
	local h = fresh()
	local g = T.data(h)
	g.last10 = { 2000 }
	local rows = {}
	for key, p in Config.Robux.products do
		local b0 = Kit.Currency.balance(h)
		local rich0 = g.richLeft or 0
		local amt = Kit.Robux.amount(h, key)
		local r1 = Kit.Robux.processCore(h, key, "qa3-" .. key)
		local b1 = Kit.Currency.balance(h)
		local r2 = Kit.Robux.processCore(h, key, "qa3-" .. key)
		local b2 = Kit.Currency.balance(h)
		expect(r1 == "PurchaseGranted" and r2 == "PurchaseGranted", key .. " receipts: " .. r1 .. "/" .. r2)
		expect(b2 == b1, key .. " the repeat receipt paid again")
		if p.k then
			-- the quote may include today's Daily Deal (+50%) on one pack
			local base = math.floor(math.max(p.min, p.k * 2000))
			expect(b1 - b0 == amt and (amt == base or amt == math.floor(base * 1.5)), ("%s paid %d, quoted %d, base %d"):format(key, b1 - b0, amt, base))
		else
			expect((g.richLeft or 0) - rich0 == p.secs, key .. " rich boost once: " .. tostring(g.richLeft))
		end
		table.insert(rows, ("%s +%d"):format(key, b1 - b0))
	end
	print("qa3 receipts: " .. table.concat(rows, ", "))
	expect(Kit.Robux.processCore(h, "Nope", "qa3-x") == "NotProcessedYet", "unknown key")
	-- the starter bundle: copper skin + 30 min x2
	expect(Kit.Shop.owns(h, "pick_copper"), "starter bundle gives the copper skin")
	expect(Kit.Offers.boostMult(h) == 2, "starter boost x2")
end)

test("qa3 robux: every pass grants its effect once (mid-session), effects follow derive", function()
	local h = fresh()
	local P = T.P(h)
	T.setPads(h, { "pick1", "tank", "furnace", "pack5", "smelt2" })
	local pack0, smelt0, swing0 = P.d.pack, P.d.smelt, P.d.swing
	for key in Config.Robux.passes do
		Kit.Robux.grantPass(h, key)
		Kit.Robux.grantPass(h, key)
	end
	T.run(0.5)
	expect(P.d.pack == 2 * pack0, ("BigBackpack x2: %d vs %d"):format(P.d.pack, pack0))
	expect(math.abs(P.d.smelt - smelt0 / 2) < 1e-9, "FastFurnace /2")
	expect(math.abs(P.d.swing - swing0 * 0.7) < 1e-9, "GoldenPickaxe x0.7 swing")
	expect(Kit.Shop.owns(h, "pick_golden") and Kit.Shop.owns(h, "trail_gold"), "pass items")
	expect(P.d.autobelt == true and T.data(h).autoDrop == true and workspace:GetAttribute("AutoBelt") == true, "AutoCarry: the Cliff Belt from the start, AUTO on")
	expect(math.abs(Kit.Robux.passMult(h) - 2.2) < 1e-9, "DoubleCash x VIP = 2.2: " .. Kit.Robux.passMult(h))
	local purchases = #T.outbox(h, "Purchase")
	expect(purchases == 6, "one Purchase event per pass: " .. purchases)
	-- after a rebirth the AutoCarry pass keeps the belt; AUTO state reported
	T.setPads(h, (function()
		local t = {}
		for _, p in Config.Pads do
			table.insert(t, p.id)
		end
		return t
	end)())
	T.grant(h, 1e12)
	local r = T.rebirth(h, true)
	expect(r.ok, "rebirth " .. tostring(r.reason))
	T.run(0.5)
	print(("qa3 after rebirth with AutoCarry: autobelt %s, AUTO %s"):format(tostring(P.d.autobelt), tostring(T.data(h).autoDrop)))
	expect(P.d.autobelt == true and P.d.pack == 2 * 3, "passes survive the rebirth")
	-- QA m-1 (round 4 regression): the Auto Carry holder's AUTO choice survives the rebirth
	expect(T.data(h).autoDrop == true and workspace:GetAttribute("AutoDrop") == true, "AUTO kept through rebirth")
end)

test("qa4 monetization off (ids 0): a failed click never runs the can't-afford offer", function()
	local h = fresh()
	expect(Config.Monetization.Enabled == false, "Monetization.Enabled is false while every id is 0")
	local n, okOffers = 0, 0
	local real = Kit.Offers.cantAfford
	Kit.Offers.cantAfford = function(...): any
		n += 1
		local r = real(...)
		if r.ok then
			okOffers += 1
		end
		return r
	end
	T.run(Config.Offers.afford.firstSession + 1, 1)
	local ok, why = T.buy(h, "pick1")
	local padCalls = n
	T.run(1.1)
	-- the kit's own Buy may still ask Offers, which must refuse (afford.busy = not Monetization.Enabled)
	local kitBuy = Kit.Test.action(h, "Buy", "trail_dust")
	Kit.Offers.cantAfford = real
	expect(not ok and why == "funds" and not kitBuy.ok, "both clicks fail for funds")
	expect(padCalls == 0, "pad click ran can't-afford " .. padCalls .. " times")
	expect(okOffers == 0, "an offer went out while monetization is off: " .. okOffers)
	expect(#T.outbox(h, "Offer") == 0, "no KitEvent Offer from the kit's own Buy")
	local r = Kit.Offers.cantAfford(h, "pad:pick1")
	expect(not r.ok, "the offer path refuses while off: " .. tostring(r.reason))
end)

test("qa3 can't afford: only a failed click asks, with every guardrail; a step never does", function()
	local h = fresh()
	local P = T.P(h)
	local calls = {}
	local real = Kit.Offers.cantAfford
	local was = Config.Monetization.Enabled
	Config.Monetization.Enabled = true -- this case tests the live path (real ids)
	Kit.Offers.cantAfford = function(hh: any, item: string): any
		local res = real(hh, item)
		table.insert(calls, item .. "=" .. tostring(res.reason or (res.ok and "ok")))
		return res
	end
	-- a step onto an unaffordable pad: no offer
	T.moveTo(h, "spawn")
	T.run(0.3)
	T.moveTo(h, "pad:pick1")
	T.run(0.5)
	expect(#calls == 0, "a step never asks: " .. table.concat(calls, ","))
	-- a click in the first 2 minutes: the "new" guardrail
	T.moveTo(h, "spawn")
	T.run(0.3)
	local ok, why = T.buy(h, "pick1")
	expect(not ok and why == "funds" and calls[1] == "pad:pick1=new", "new account: " .. table.concat(calls, ","))
	T.run(Config.Offers.afford.firstSession + 1, 1)
	-- during a pour: "busy"
	T.setPlatform(h, { { k = "stone", v = 5, n = 30 } })
	T.grab(h)
	T.ledge(h, 0)
	T.sys.Balls.pour(P, true)
	T.run(0.3)
	T.sys.Balls.pour(P, false)
	T.moveTo(h, "pad:tank")
	local res = Kit.Offers.cantAfford(h, "pad:tank")
	expect(res.reason == "busy", "busy during a fall: " .. tostring(res.reason))
	T.run(45, 0.25)
	-- with every product at id 0 there is no pack to prompt: the toast-only "nopack" (never a prompt)
	local before = #Kit.Offers.prompts
	T.data(h).pads = { pick1 = true }
	T.sys.Players.rederive(P)
	T.sys.Pads.refresh(P)
	local bal = Kit.Currency.balance(h)
	local spend = Kit.Currency.spend(h, bal)
	expect(spend or bal == 0, "emptied")
	table.clear(calls)
	T.run(1.1)
	ok, why = T.buy(h, "tank")
	expect(not ok and why == "funds", "tank click without Cash: " .. tostring(why))
	expect(#calls == 1 and (calls[1] == "pad:tank=nopack" or calls[1] == "pad:tank=limited"), "click -> offer path: " .. table.concat(calls, ","))
	expect(#Kit.Offers.prompts == before, "id 0: nothing prompted")
	-- affordable: no offer
	T.grant(h, 1000)
	expect(Kit.Offers.cantAfford(h, "pad:tank").reason == "affordable", "affordable")
	Kit.Offers.cantAfford = real
	Config.Monetization.Enabled = was
end)

test("qa3 beacon: 5 lines per minute, the window reopens after 60 s, control chars stripped, a stranger is limited too", function()
	local h = fresh()
	local acc = 0
	for i = 1, 8 do
		T.run(1.1)
		local ok = T.clientError(h, "line\n" .. i)
		if ok then
			acc += 1
		end
	end
	expect(#T.errorRing() == 5, "5 per minute: " .. #T.errorRing())
	expect(not string.find(T.errorRing()[1].line, "\n", 1, true), "newline stripped")
	T.run(61, 1)
	T.clientError(h, "after the window")
	expect(#T.errorRing() == 6, "accepted after 60 s: " .. #T.errorRing())
	local h2 = T.addFake("Stranger", -632)
	for _ = 1, 8 do
		T.run(1.1)
		T.clientError(h2, "x")
	end
	expect(#T.errorRing() == 11, "the second player has its own 5/min: " .. #T.errorRing())
	expect(acc >= 5, "accepted " .. acc)
end)
