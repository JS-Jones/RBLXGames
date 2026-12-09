--!strict
-- 20_ge_trips (gameplay-engineer): tutorial trips, payout + upgrade, persistence, best, validation, training, gating.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local Config = require(RS.Shared.Config)
local Game = require(SSS.Server.Game)
local T = Game.Test
local Kit = T.Ctx.Kit

local function data(h: any): any
	return Kit.Store.get(h).game
end

local function noErrors()
	expect(#T.Ctx.errors == 0, "game errors: " .. table.concat(T.Ctx.errors, " | "))
end

test("trip 1: steered gold, pays >= 75, then Ball Value is affordable", function()
	T.start()
	local h = T.addFake("New")
	local r = T.runTrip(h, 1)
	expect(r and r.error == nil, "trip failed: " .. tostring(r and r.error))
	print(("trip1: balls %d total %d bonus %d hits %d gold %s jackpot %s waited %.1fs"):format(r.balls, r.total, r.bonus, r.hits,
		tostring(r.gold), tostring(r.jackpot), r.waited))
	expect(r.gold, "trip 1 ball not gold")
	expect(r.total >= 75, "trip 1 paid " .. r.total)
	expect(data(h).tutorial == 1 or data(h).tutorial == 4, "tutorial not advanced")
	local bal = Kit.Currency.balance(h)
	local u = T.upgrade(h, "ballValue")
	expect(u.ok and u.level == 2 and u.balance == bal - 75, "upgrade failed: " .. tostring(u.reason))
	expect(h.stats.Tickets == bal - 75, "Tickets leaderstat not mirrored")
	noErrors()
end)

test("trips 2-3 open within the cap; trip 4 is a guaranteed jackpot", function()
	T.start()
	local h = T.addFake("Tut")
	T.Ctx.Kit.Store.get(h).game.tutorial = 1
	for trip = 2, 3 do
		if data(h).tutorial >= 4 then
			break
		end
		local r = T.runTrip(h, 1)
		expect(r and r.error == nil, "trip failed")
		local opened = nil
		for _, e in T.outbox(h, "Tutorial") do
			if e.gate then
				opened = e
				break
			end
		end
		expect(opened ~= nil, "gate never opened on trip " .. trip)
		print(("trip %d: waited %.1fs gold %s jackpot %s total %d"):format(trip, r.waited, tostring(r.gold), tostring(r.jackpot), r.total))
		expect(r.waited <= Config.Tutorial.WaitCap + 8.5, "trip " .. trip .. " waited too long")
	end
	local wins = 0
	for i = 1, 4 do
		local f = T.addFake("G" .. i)
		data(f).tutorial = 3
		T.setCup(-40 + i * 17, if i % 2 == 0 then 1 else -1)
		local r = T.runTrip(f, 1)
		expect(r and r.error == nil, "guaranteed trip failed: " .. tostring(r and r.error))
		print(("trip 4 #%d: waited %.1fs jackpot %s total %d"):format(i, r.waited, tostring(r.jackpot), r.total))
		if r.jackpot then
			wins += 1
			expect(data(f).tutorial == 4, "tutorial not done after the jackpot")
		end
		T.leave(f)
	end
	expect(wins == 4, "guaranteed jackpots " .. wins .. "/4")
	noErrors()
end)

test("tickets persist, Best Drop = the largest drop, leaderstats names", function()
	T.start()
	local h = T.addFake("Saver", -4242)
	data(h).tutorial = 4
	local best = 0
	for _ = 1, 3 do
		local r = T.runTrip(h, 1)
		expect(r and r.error == nil, "trip failed")
		best = math.max(best, r.total)
	end
	local bal = Kit.Currency.balance(h)
	expect(Kit.Score.best(h) == best, ("best %d ~= %d"):format(Kit.Score.best(h), best))
	expect(h.stats["Best Drop"] == best and h.stats.Tickets == bal, "leaderstats")
	T.leave(h)
	local h2 = T.addFake("Saver", -4242)
	expect(Kit.Currency.balance(h2) == bal, "tickets lost")
	expect(Kit.Score.best(h2) == best, "best lost")
	expect(data(h2).stats.drops == 3, "stats.drops")
end)

test("validation: Pour off-deck / empty / sliding, Upgrade ids, funds, rate limit", function()
	T.start()
	local h = T.addFake("Val")
	data(h).tutorial = 4
	local ok, res = Kit.Test.remote(h, "Pour", true)
	expect(ok and res == "deck", "off-deck pour: " .. tostring(res))
	ok, res = Kit.Test.remote(h, "Pour", "yes")
	expect(not ok and res == "bad", "bad arg accepted")
	local u = T.upgrade(h, "rocket")
	expect(not u.ok and u.reason == "bad", "unknown id: " .. tostring(u.reason))
	u = T.upgrade(h, "pegBonus")
	expect(not u.ok and u.reason == "funds", "funds: " .. tostring(u.reason))
	u = T.upgrade(h, "goldRing")
	expect(not u.ok and u.reason == "off", "goldRing must be off in M1")
	T.pickUp(h)
	T.climb(h, 41)
	expect(T.enterDeck(h, 1), "enter")
	local p = T.P(h)
	p.carry = 0
	ok, res = Kit.Test.remote(h, "Pour", true)
	expect(res == "empty", "empty pour: " .. tostring(res))
	T.step(0.1)
	expect(p.slideDeck == 1, "slide didn't start")
	ok, res = Kit.Test.remote(h, "Pour", true)
	expect(res == "slide", "sliding pour: " .. tostring(res))
	local limited = 0
	for _ = 1, 30 do
		local ok2, r2 = Kit.Test.remote(h, "Pour", false)
		if not ok2 and r2 == "limited" then
			limited += 1
		end
	end
	expect(limited > 0, "no rate limit")
	noErrors()
end)

test("training: 40 studs -> Strength 2 + Speed 2, farming gives nothing, Speed (Mid unlock) opens Mid", function()
	T.start()
	local h = T.addFake("Climber")
	expect(T.pickUp(h) == 1, "first pick-up carries 1")
	local ok, why = T.enterDeck(h, 1)
	expect(not ok and why == "climb", "deck entry without climbing: " .. tostring(why))
	T.climb(h, 40)
	local d = data(h)
	expect(d.strength.level == 2 and d.speed.level == 2, ("levels %d/%d"):format(d.strength.level, d.speed.level))
	expect(#T.outbox(h, "LevelUp") == 2, "LevelUp events")
	-- up and down: no new max height, no XP
	local xp = d.speed.xp
	T.sample(h, 10)
	T.sample(h, 43)
	T.sample(h, 20)
	T.sample(h, 43)
	expect(d.speed.xp == xp, "farming gave XP")
	-- teleport: one sample is capped
	T.sample(h, 140)
	expect(d.speed.xp - xp <= 0.1 * Game.state(h).walkSpeed + 1.01, "teleport not capped")
	ok, why = T.enterDeck(h, 2)
	expect(not ok and why == "locked", "Mid deck not locked")
	T.Ctx.sys.Trips.returnStack(T.P(h), "test")
	expect(T.pickUp(h) == 2, "Strength 2 carries 2")
	local st = Game.state(h)
	expect(st.walkSpeed > Config.Training.WalkBase, "walk speed didn't rise")
	T.setLevel(h, "speed", Config.Decks[2].Speed)
	expect(#T.outbox(h, "DeckUnlocked") == 1, "DeckUnlocked event")
	T.climb(h, 80)
	ok, why = T.enterDeck(h, 2)
	expect(ok, "Mid deck entry: " .. tostring(why))
	noErrors()
end)

test("leave mid-drop: landed balls are credited, the rest dropped", function()
	T.start()
	local h = T.addFake("Leaver", -5151)
	data(h).tutorial = 4
	T.setLevel(h, "strength", 20)
	T.pickUp(h)
	T.climb(h, 41)
	T.enterDeck(h, 1)
	local msgs = T.pour(h, 1.6)
	T.run(1.2)
	local now = T.Ctx.now()
	local landed = 0
	for _, m in msgs do
		if m.t0 + m.landT <= now then
			landed += m.pay
		end
	end
	expect(#msgs > 5 and landed > 0, "too few balls poured or none landed")
	local before = Kit.Currency.balance(h)
	T.leave(h)
	expect(T.liveBalls() == 0, "balls left in play")
	local h2 = T.addFake("Leaver", -5151)
	print(("leave: %d balls poured, landed pay %d, credited %d"):format(#msgs, landed, Kit.Currency.balance(h2) - before))
	expect(math.abs(Kit.Currency.balance(h2) - before - math.floor(landed)) <= 1, "landed pay not credited")
	noErrors()
end)
