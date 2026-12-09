--!strict
-- 60_qa_state_tutorial (qa-playtester): player-visible state matches the server, climb XP really levels Strength /
-- Speed, deck locks flip, the full tutorial trips 1-4 on ONE account (misses forced on trips 2-3), upgrades buy /
-- persist / reject, and the HUD's pure derivations (FallMath) match Formula.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local Config = require(RS.Shared.Config)
local Layout = require(RS.Shared.Layout)
local Formula = require(RS.Shared.Formula)
local Game = require(SSS.Server.Game)
local T = Game.Test
local Kit = T.Ctx.Kit

local function data(h: any): any
	return Kit.Store.get(h).game
end

local function noErrors()
	expect(#T.Ctx.errors == 0, "game errors: " .. table.concat(T.Ctx.errors, " | "))
end

local function lastState(h: any): any
	local st = T.outbox(h, "State")
	return st[#st]
end

local function count(h: any, name: string): number
	return #T.outbox(h, name)
end

test("qa hud state: Carry / Deck / KitCoins / leaderstats / pushed State follow the server through a trip", function()
	T.start()
	local h = T.addFake("Hud")
	data(h).tutorial = 4
	expect(h.attrs.Carry == 0 and h.attrs.Deck == 0, "fresh Carry/Deck attrs")
	expect(h.attrs.KitCoins == 0, "fresh KitCoins attr: " .. tostring(h.attrs.KitCoins))
	expect(T.pickUp(h) == 1 and h.attrs.Carry == 1, "Carry attr after pick-up")
	T.climb(h, 41)
	T.run(0.5)
	local st = lastState(h)
	expect(st ~= nil, "no State pushed after the climb")
	local srv = Game.state(h)
	expect(st.strength.level == srv.strength.level and st.speed.level == srv.speed.level, "pushed State levels stale")
	expect(math.abs(st.strength.xp - srv.strength.xp) < 1e-6 and st.speed.need == Formula.xpNeed(srv.speed.level), "pushed XP stale")
	expect(T.enterDeck(h, 1, 0), "enter deck")
	expect(h.attrs.Deck == 1 and type(h.attrs.RailT0) == "number" and h.attrs.RailX0 == 0, "rail attrs")
	local msgs = T.pour(h, 0.5)
	expect(#msgs == 1 and h.attrs.Carry == 0, "Carry attr after the pour: " .. tostring(h.attrs.Carry))
	T.step(0.25)
	expect(h.attrs.Deck == 0 and h.attrs.SlideDeck == 1, "slide attrs after the stack emptied")
	T.run(6)
	local slam = T.outbox(h, "Slam")
	expect(#slam == 1, "slams: " .. #slam)
	local bal = Kit.Currency.balance(h)
	expect(bal == slam[1].total and bal == msgs[1].pay, ("balance %d slam %d pay %d"):format(bal, slam[1].total, msgs[1].pay))
	expect(h.attrs.KitCoins == bal, "KitCoins attr " .. tostring(h.attrs.KitCoins) .. " ~= balance " .. bal)
	expect(h.stats.Tickets == bal and h.stats["Best Drop"] == bal, "leaderstats Tickets / Best Drop")
	expect(slam[1].balance == bal, "Slam.balance (the HUD's ticket burst) ~= balance")
	expect(h.attrs.SlideDeck == 0, "slide never ended")
	T.run(0.5)
	expect(lastState(h).stats.drops == 1, "pushed State stats.drops")
	noErrors()
end)

test("qa training: real trips level Strength and Speed; stack, WalkSpeed and deck locks follow", function()
	T.start()
	local h = T.addFake("Trainer")
	data(h).tutorial = 4
	local log = {}
	local prevCarry = 0
	local midAt, topAt = nil, nil
	for trip = 1, 40 do
		local carry = T.pickUp(h)
		expect(carry == Formula.carryCap(data(h).strength.level), "pick-up ~= carryCap(Strength)")
		expect(carry >= prevCarry, "stack shrank")
		prevCarry = carry
		T.Ctx.sys.Trips.returnStack(T.P(h), "test")
		local deck = if Game.state(h).decks[3] then 3 elseif Game.state(h).decks[2] then 2 else 1
		local r = T.runTrip(h, deck, { x = 0 })
		expect(r and r.error == nil, "trip failed: " .. tostring(r and r.error))
		if deck >= 2 and not midAt then
			midAt = trip
		end
		if deck == 3 and not topAt then
			topAt = trip
		end
		if trip == 1 or trip == 2 or trip == 4 or trip == 6 then
			local want = ({ [1] = 2, [2] = 3, [4] = 4, [6] = 5 })[trip]
			expect(r.xp.strength == want and r.xp.speed == want, ("after trip %d levels S%d/V%d, gdd says %d"):format(trip, r.xp.strength, r.xp.speed, want))
		end
		if trip <= 6 or trip % 10 == 0 then
			table.insert(log, ("t%d d%d S%d/V%d c%d"):format(trip, deck, r.xp.strength, r.xp.speed, r.balls))
		end
	end
	print("qa training: " .. table.concat(log, "  "))
	print(("qa training: Mid deck first used on trip %s, Top on trip %s"):format(tostring(midAt), tostring(topAt)))
	local st = Game.state(h)
	expect(st.strength.level >= 5 and st.speed.level >= 5, "levels after 40 trips: " .. st.strength.level .. "/" .. st.speed.level)
	expect(st.walkSpeed == Formula.walkSpeed(st.speed.level) and st.walkSpeed > 16, "walkSpeed")
	expect(st.decks[2] == (st.speed.level >= Config.Decks[2].Speed) and st.decks[3] == (st.speed.level >= Config.Decks[3].Speed), "deck lock booleans")
	expect(midAt ~= nil, "Mid deck never unlocked in 40 trips")
	noErrors()
end)

test("qa training: LevelUp effects, DeckUnlocked once per deck, locked decks bounce, max levels clamp", function()
	T.start()
	local h = T.addFake("Levels")
	data(h).tutorial = 4
	T.pickUp(h)
	T.climb(h, 40)
	local ups = T.outbox(h, "LevelUp")
	local seen = {}
	for _, u in ups do
		seen[u.stat] = u
	end
	expect(seen.strength and seen.strength.level == 2 and seen.strength.effect == 2, "strength LevelUp effect = balls")
	expect(seen.speed and seen.speed.level == 2 and math.abs(seen.speed.effect - Formula.walkSpeed(2)) < 1e-6, "speed LevelUp effect = WalkSpeed")
	T.setLevel(h, "speed", Config.Decks[3].Speed)
	local unl = T.outbox(h, "DeckUnlocked")
	expect(#unl == 2 and unl[1].deck == 2 and unl[2].deck == 3, "DeckUnlocked events: " .. #unl)
	T.setLevel(h, "speed", 99)
	T.setLevel(h, "strength", 99)
	local st = Game.state(h)
	expect(st.speed.level == Config.Training.SpeedMax and st.walkSpeed == 40, "speed clamp")
	expect(st.strength.level == 40 and st.carryCap == 40, "strength clamp")
	T.Ctx.sys.Training.addXp(T.P(h), "strength", 1e9)
	expect(data(h).strength.level == 40 and data(h).strength.xp == 0, "XP past max")
	expect(#T.outbox(h, "DeckUnlocked") == 2, "DeckUnlocked repeated")
	noErrors()
end)

test("qa tutorial: one account, trips 1-4 in order (misses forced on 2-3), the trip-4 jackpot, then normal play", function()
	T.start()
	local h = T.addFake("Newbie")
	local tripLog = {}
	-- trip 1: steered gold into a x6 bin
	local r1 = T.runTrip(h, 1)
	expect(r1 and r1.error == nil, "trip 1 failed")
	expect(r1.gold and not r1.jackpot and r1.total >= 75, ("trip 1 gold %s total %d"):format(tostring(r1.gold), r1.total))
	expect(data(h).tutorial == 1, "tutorial after trip 1: " .. data(h).tutorial)
	local toasts = {}
	for _, t in T.outbox(h, "Toast") do
		toasts[t.key] = true
	end
	expect(toasts["Onboarding.BuyFirst"], "no BuyFirst toast after trip 1")
	table.insert(tripLog, ("1: %d waited %.1f"):format(r1.total, r1.waited))
	local u = T.upgrade(h, "ballValue")
	expect(u.ok, "Ball Value not affordable after trip 1")
	-- trips 2-3: cup far from the ring and heading away, so no reachable window inside the 10 s cap
	-- trips 2-3: no LINED UP window at all (the cup is pushed away from the ring lane every step), so the gate
	-- opens on the 10 s cap over the lane: gold, no jackpot, NextTimeLinedUp
	local P = T.P(h)
	for trip = 2, 3 do
		T.setRing(1) -- x -45
		T.setCup(40, 1)
		local before = data(h).tutorial
		Kit.Test.clearOutbox(h)
		T.pickUp(h)
		T.climb(h, Config.Decks[1].Y + 1)
		expect(T.enterDeck(h, 1, Config.Rail.XMin), "enter")
		Kit.Test.remote(h, "Pour", true)
		local slam, t, waited = nil, 0, nil
		while t < 120 and (slam == nil or P.slideDeck > 0 or P.deck > 0) do
			if math.abs(T.Ctx.sys.Machine.cupX(T.Ctx.now()) - (-45)) < 40 then
				T.setRing(1)
				T.setCup(40, 1)
			end
			T.step(0.125)
			t += 0.125
			if waited == nil and P.carry == 0 then
				waited = t
			end
			slam = slam or T.outbox(h, "Slam")[1]
		end
		Kit.Test.remote(h, "Pour", false)
		expect(slam ~= nil, "no slam on trip " .. trip)
		local gates = 0
		for _, e in T.outbox(h, "Tutorial") do
			if e.gate then
				gates += 1
			end
		end
		expect(gates >= 1, "gate never opened on trip " .. trip)
		expect(slam.gold and not slam.jackpot, ("trip %d gold %s jackpot %s"):format(trip, tostring(slam.gold), tostring(slam.jackpot)))
		expect(data(h).tutorial == before + 1, ("tutorial %d -> %d"):format(before, data(h).tutorial))
		local nt = false
		for _, e in T.outbox(h, "Toast") do
			nt = nt or e.key == "Onboarding.NextTimeLinedUp"
		end
		expect(nt, "no NextTimeLinedUp toast on trip " .. trip)
		expect((waited or 99) <= Config.Tutorial.WaitCap + 8.5, ("trip %d waited %.1f s"):format(trip, waited or -1))
		table.insert(tripLog, ("%d: %d waited %.1f"):format(trip, slam.total, waited or -1))
	end
	expect(data(h).tutorial == 3, "not on the guaranteed trip")
	-- trip 4: worst case, the cup is far and heading away from the ring
	T.setRing(1)
	T.setCup(45, 1)
	local r4 = T.runTrip(h, 1)
	expect(r4 and r4.error == nil, "trip 4 failed: " .. tostring(r4 and r4.error))
	table.insert(tripLog, ("4: %d waited %.1f jackpot %s"):format(r4.total, r4.waited, tostring(r4.jackpot)))
	print("qa tutorial: " .. table.concat(tripLog, " | "))
	expect(r4.jackpot, "trip 4 was not a jackpot")
	expect(r4.total >= 1000 * data(h).upgrades.ballValue, "jackpot pay " .. r4.total)
	expect(data(h).tutorial == 4 and data(h).stats.jackpots == 1, "tutorial/jackpots after trip 4")
	local spend = false
	for _, t in T.outbox(h, "Toast") do
		spend = spend or t.key == "Onboarding.SpendJackpot"
	end
	expect(spend, "no SpendJackpot toast")
	-- trip 5: no tutorial events, the LINED UP tip on deck entry
	local r5 = T.runTrip(h, 1, { x = 0 })
	expect(r5 and r5.error == nil, "trip 5")
	expect(#T.outbox(h, "Tutorial") == 0, "tutorial events after the tutorial")
	local tip = false
	for _, t in T.outbox(h, "Toast") do
		tip = tip or t.key == "Onboarding.WaitLinedUp"
	end
	expect(tip, "no WaitLinedUp tip on the first normal trip")
	-- the tutorial survives a rejoin
	local id = h.id
	T.leave(h)
	local h2 = T.addFake("Newbie", id)
	expect(data(h2).tutorial == 4, "tutorial progress not saved")
	noErrors()
end)

test("qa tutorial: the trip-4 jackpot from every cup start (worst-case wait measured)", function()
	T.start()
	local worst, sum, n = 0, 0, 0
	for i = 0, 7 do
		local f = T.addFake("W" .. i)
		data(f).tutorial = 3
		T.setRing(1 + (i * 3) % 10)
		T.setCup(-44 + i * 12, if i % 2 == 0 then 1 else -1)
		local r = T.runTrip(f, 1)
		expect(r and r.error == nil and r.jackpot, ("case %d: jackpot %s"):format(i, tostring(r and r.jackpot)))
		worst = math.max(worst, r.waited)
		sum += r.waited
		n += 1
		T.leave(f)
	end
	print(("qa tutorial: trip-4 wait avg %.1f s, worst %.1f s (8 starts)"):format(sum / n, worst))
	expect(worst <= Config.Tutorial.Trip4Cap + 8, ("trip-4 wait %.1f s over the cap + one rail pass"):format(worst))
	noErrors()
end)

test("qa upgrades: buy, effect on pay, persist across a rejoin, reject when short / max / off", function()
	T.start()
	local h = T.addFake("Buyer", -7070)
	data(h).tutorial = 4
	local u = T.upgrade(h, "ballValue")
	expect(not u.ok and u.reason == "funds" and Kit.Currency.balance(h) == 0, "short purchase not rejected cleanly")
	T.grant(h, 100000)
	local spent = 0
	for _, id in { "ballValue", "ballValue", "pegBonus", "binPower" } do
		local lvl = data(h).upgrades[id]
		local cost = Formula.cost(id, lvl) :: number
		local bal = Kit.Currency.balance(h)
		local r = T.upgrade(h, id)
		expect(r.ok and r.level == lvl + 1 and r.balance == bal - cost, ("%s buy: %s"):format(id, tostring(r.reason)))
		spent += cost
		T.step(0.25)
	end
	expect(Kit.Currency.balance(h) == 100000 - spent, "balance after buys")
	expect(h.attrs.KitCoins == 100000 - spent, "KitCoins attr after buys")
	local ev = T.outbox(h, "Upgraded")
	expect(#ev == 4 and ev[4].id == "binPower" and ev[4].level == 2, "Upgraded events")
	T.run(0.5)
	local st = lastState(h)
	expect(st and st.upgrades.ballValue == 3 and st.costs.ballValue == Formula.cost("ballValue", 3), "pushed State costs")
	-- effect: a drop pays with the new levels
	T.pickUp(h)
	T.climb(h, 41)
	T.enterDeck(h, 1, 0)
	local msgs = T.pour(h, 0.5)
	local m = msgs[1]
	local hits = 0
	for _, e in m.events do
		if e.kind == 2 or e.kind == 4 then
			hits += 1
		end
	end
	local want = Formula.ballPay({ ballValue = 3, pegValue = 2, hits = hits, bin = m.bin, binPower = 2, deck = 1, gold = m.gold })
	if m.jackpot then
		want = Formula.jackpotPay({ ballValue = 3, pegValue = 2, hits = hits, bin = m.bin, binPower = 2, deck = 1, gold = m.gold })
	end
	expect(m.pay == want, ("pay %d ~= %d with the bought levels"):format(m.pay, want))
	T.run(6)
	local bal = Kit.Currency.balance(h)
	T.leave(h)
	local h2 = T.addFake("Buyer", -7070)
	local d2 = data(h2)
	expect(d2.upgrades.ballValue == 3 and d2.upgrades.pegBonus == 2 and d2.upgrades.binPower == 2, "upgrades not saved")
	expect(Kit.Currency.balance(h2) == bal, "balance not saved")
	-- max and off
	d2.upgrades.pegBonus = Config.Upgrades.pegBonus.Max
	local r = T.upgrade(h2, "pegBonus")
	expect(not r.ok and r.reason == "max", "max level not rejected: " .. tostring(r.reason))
	expect(Game.state(h2).costs.pegBonus == nil, "max level still priced")
	r = T.upgrade(h2, "goldRing")
	expect(not r.ok and r.reason == "off" and Kit.Currency.balance(h2) == bal, "goldRing")
	for _, bad in { 5, "", "BALLVALUE", "__index" } do
		r = T.upgrade(h2, bad)
		expect(not r.ok, "bad id accepted: " .. tostring(bad))
		T.step(0.25)
	end
	expect(Kit.Currency.balance(h2) == bal, "rejected buys changed the balance")
	noErrors()
end)

test("qa hud math: FallMath upgrade texts match Formula, fill never errors", function()
	local Client = game:GetService("StarterPlayer"):FindFirstChild("StarterPlayerScripts")
	local fm = Client and Client:FindFirstChild("FallMath", true)
	expect(fm ~= nil, "FallMath not found under StarterPlayerScripts")
	local FallMath = require(fm :: ModuleScript) :: any
	for lvl = 1, 10 do
		local now, nxt = FallMath.upgradeValues("binPower", lvl)
		expect(math.abs(tonumber(now) :: number - Formula.binPower(lvl)) < 0.05, "binPower now text " .. now)
		expect(math.abs(tonumber(nxt) :: number - Formula.binPower(lvl + 1)) < 0.05, "binPower next text " .. nxt)
		local a, b = FallMath.upgradeValues("ballValue", lvl)
		expect(tonumber(a) == lvl and tonumber(b) == lvl + 1, "ballValue text")
	end
	expect(FallMath.fill("Speed %d", { 3 }) == "Speed 3", "fill")
	expect(FallMath.fill("Speed %d", { "x" }) == "Speed %d", "fill must not error on a bad param")
	expect(FallMath.fill("%s more Tickets for %s", { "75", "Ball Value Lv 2" }) == "75 more Tickets for Ball Value Lv 2", "fill 2")
	-- bins the HUD labels with Fall.Bin come from Config
	for i, m in Config.Bins.Mult do
		expect(Layout.Bins[i] ~= nil and m > 0, "bin " .. i)
	end
end)
