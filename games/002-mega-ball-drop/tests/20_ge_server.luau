--!strict
-- 20_ge_server (gameplay-engineer): 4B-1 step 3, the server loop with the jackpot at p = 0 (contract §11 tests 3, 7, 11, 13).
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local Config = require(RS.Shared.Config)
local Layout = require(RS.Shared.Layout)
local Formula = require(RS.Shared.Formula)
local Game = require(SSS.Server.Game)
local Players = require(SSS.Server.Game.Players)
local T = Game.Test
local Kit = T.Ctx.Kit

local function noErrors()
	expect(#T.Ctx.errors == 0, "server errors: " .. table.concat(T.Ctx.errors, " | "))
end

test("boot: remotes, machine attributes, a fresh GameState", function()
	T.start()
	local remotes = RS:FindFirstChild("Remotes")
	expect(remotes ~= nil, "no Remotes")
	for _, n in { "Pour", "Upgrade", "GameSync", "GameEvent", "Balls", "Fx", "KitAction", "KitEvent" } do
		expect((remotes :: Instance):FindFirstChild(n) ~= nil, "missing remote " .. n)
	end
	for _, k in { "MachineT0", "WarpLost", "CupX0", "CupDir", "CupSpeed" } do
		expect(workspace:GetAttribute(k) ~= nil, "workspace attr " .. k)
	end
	local h = T.addFake("Boot")
	local ok, st = Kit.Test.remote(h, "GameSync")
	expect(ok and type(st) == "table", "GameSync")
	expect(st.balls == 1 and st.topFloor == 1 and st.binMult[6] == 25 and st.costs.ballValue == 50, "fresh state")
	expect(st.ringReach == 0 and st.jump.level == 1 and st.jumpUnlocked == false and st.goal ~= nil, "fresh state 2")
	expect(T.data(h).rev == 4, "fresh blob stamped rev 4")
	noErrors()
end)

test("trip: Low from the WEST stairs pays, slams and teleports home", function()
	T.start()
	local h = T.addFake("West")
	local r = T.runTrip(h, 1, { side = -1 })
	expect(r.error == nil, "trip error " .. tostring(r.error))
	expect(r.total > 0 and r.tickets == r.total, ("total %s tickets %s"):format(tostring(r.total), tostring(r.tickets)))
	expect(r.balls == 1 and r.reps == 1 and r.lines[1].key == "Drop", "slam payload")
	local p = T.P(h)
	expect(p.deck == 0 and p.carry == 0, "back on the ground")
	expect(r.homeAt ~= nil, "home event")
	expect(r.home ~= nil and (r.home.Position - Layout.Pile.Home).Magnitude < 0.01, "teleported to Pile.Home")
	print(("Low trip: total %d, rings %d, slam->home %.2f s"):format(r.total, r.rings, (r.homeAt or 0) - r.slamAt))
	noErrors()
end)

test("trip: EAST stairs enter at x +50 heading west; both ends work on every unlocked floor", function()
	T.start()
	local h = T.addFake("East")
	T.setLevel(h, "speed", 9)
	for _, f in { 1, 2, 3 } do
		for _, side in { -1, 1 } do
			T.pickUp(h)
			T.climb(h, Config.Floors[f].Y + 1)
			local ok, why = T.enterDeck(h, f, side)
			expect(ok, ("floor %d side %d: %s"):format(f, side, tostring(why)))
			local p = T.P(h)
			expect(p.railX0 == (if side < 0 then -50 else 50) and p.railDir == -side, "rail start")
			require(SSS.Server.Game.Trips).returnStack(p, "test")
		end
	end
	noErrors()
end)

test("weighted balls: Strength 40 = 80 balls as 24 reps, sum of w = N, pay sum = credit, rail stopped", function()
	T.start()
	local h = T.addFake("Weights")
	T.setTutorial(h, 2) -- past the tutorial gate (tests 14)
	T.setLevel(h, "strength", 40)
	local n = T.pickUp(h)
	expect(n == Formula.balls(40) and n == 80, "carry " .. n)
	T.climb(h, 41)
	expect(T.enterDeck(h, 1, -1), "enter")
	T.run(1.3) -- let the rail move first
	local msgs = T.pour(h, 3)
	local sumW, sumPay = 0, 0
	local x0 = nil
	for _, m in msgs do
		sumW += m.weight
		sumPay += m.pay
		local sx = m.events[1].x
		x0 = x0 or sx
		expect(math.abs(sx - (x0 :: number)) < 0.01, "every ball drops from the stopped rail x")
	end
	expect(#msgs == 24 and sumW == 80, ("reps %d, sum w %d"):format(#msgs, sumW))
	T.run(15)
	local slams = T.outbox(h, "Slam")
	expect(#slams == 1, "one slam")
	local s = slams[1]
	expect(s.balls == 80 and s.reps == 24, "slam N/M")
	expect(s.lines[1].amount == math.floor(sumPay), ("Drop line %d vs sum pay %d"):format(s.lines[1].amount, math.floor(sumPay)))
	expect(Kit.Currency.balance(h) == s.total, "credit = total")
	expect(T.P(h).deck == 0, "home after the slam")
	noErrors()
end)

test("rail: stops while pouring (RailX0 rebased), restarts on release", function()
	T.start()
	local h = T.addFake("Rail")
	T.setTutorial(h, 2) -- past the tutorial gate (tests 14)
	T.setLevel(h, "strength", 60)
	T.pickUp(h)
	T.climb(h, 41)
	T.enterDeck(h, 1, -1)
	T.run(2)
	local p = T.P(h)
	local Trips = require(SSS.Server.Game.Trips)
	local xBefore = Trips.railX(p)
	Kit.Test.remote(h, "Pour", true)
	T.step(0.1)
	expect(p.stopped and math.abs(p.railX0 - xBefore) < 2, "stopped at the current x")
	local xa = Trips.railX(p)
	T.run(0.5)
	expect(Trips.railX(p) == xa, "stays still while pouring")
	Kit.Test.remote(h, "Pour", false)
	T.step(0.1)
	expect(not p.stopped or p.carry == 0, "restarts on release (or watching)")
	noErrors()
end)

test("floors: Speed unlocks, events, locks, first-visit reward once", function()
	T.start()
	local h = T.addFake("Floors")
	T.setLevel(h, "speed", 9)
	local ups = T.outbox(h, "FloorUnlocked")
	expect(#ups == 2 and ups[1].floor == 2 and ups[2].floor == 3, "FloorUnlocked 2, 3")
	expect(#T.fx(h, "FloorReached") == 2, "Fx FloorReached")
	expect(#T.outbox(h, "JumpUnlocked") == 1, "JumpUnlocked at Speed 6")
	T.pickUp(h)
	T.climb(h, Config.Floors[4].Y + 1)
	local ok, why = T.enterDeck(h, 4, 1)
	expect(not ok and why == "locked", "floor 4 locked at Speed 9")
	require(SSS.Server.Game.Trips).returnStack(T.P(h), "test")
	T.setLevel(h, "speed", 9)
	local r1 = T.runTrip(h, 3, { side = 1 })
	expect(r1.error == nil, "trip " .. tostring(r1.error))
	expect(#r1.lines == 2 and r1.lines[2].key == "FirstVisit" and r1.lines[2].amount == 2000, "first visit 2K")
	local r2 = T.runTrip(h, 3, { side = -1 })
	expect(#r2.lines == 1, "no second first-visit reward")
	print(("High trips: %d then %d; fall slam at %.1f"):format(r1.total, r2.total, r2.slamAt))
	noErrors()
end)

test("climb check: a deck can't be entered without climbing", function()
	T.start()
	local h = T.addFake("NoClimb")
	T.pickUp(h)
	local ok, why = T.enterDeck(h, 1, -1)
	expect(not ok and why == "climb", "climb check: " .. tostring(why))
	noErrors()
end)

test("migration: rev < 4 blobs migrate once; saves persist across leave + rejoin", function()
	local old = { upgrades = { ballValue = 7, pegBonus = 3, binPower = 2, goldRing = 5 }, tutorial = 4, deck = 2 }
	expect(Players.migrate(old) == true, "migrates")
	expect(old.upgrades.ringReach == 5 and old.upgrades.goldRing == nil and old.tutorial == 2 and old.rev == 4 and old.deck == nil, "mapped")
	expect(Players.migrate(old) == false, "only once")
	local mid = { upgrades = {}, tutorial = 2 }
	Players.migrate(mid)
	expect(mid.tutorial == 1, "tutorial 1-3 -> 1")
	T.start()
	local h = T.addFake("Saver", -4242)
	T.grant(h, 5000)
	T.upgrade(h, "ringReach", 1)
	T.leave(h)
	local h2 = T.addFake("Saver", -4242)
	expect(T.data(h2).upgrades.ringReach == 2 and Kit.Currency.balance(h2) == 0, "persisted")
	noErrors()
end)

test("upgrades: BUY MAX buys in order, unknown ids and funds are rejected", function()
	T.start()
	local h = T.addFake("Buyer")
	T.grant(h, 350)
	local r = T.upgrade(h, "ballValue", 1000)
	expect(r.ok and r.bought == 3 and r.level == 4 and r.balance == 0, ("buy max: %s %s"):format(tostring(r.bought), tostring(r.level)))
	local bad = T.upgrade(h, "goldRing")
	expect(not bad.ok, "goldRing is gone")
	local poor = T.upgrade(h, "pegBonus")
	expect(not poor.ok and poor.reason == "funds", "funds")
	local okp, res = Kit.Test.remote(h, "Pour", true)
	expect(okp and res == "deck", "Pour off-deck: " .. tostring(res))
	noErrors()
end)

test("load: 6 fakes x 80 balls on the top floor never exceed 120 live; every drop slams; leave mid-drop", function()
	T.start()
	local hs = {}
	for i = 1, 6 do
		local h = T.addFake("Load" .. i)
		T.setLevel(h, "strength", 40)
		T.setLevel(h, "speed", 65)
		T.pickUp(h)
		T.climb(h, 264)
		expect(T.enterDeck(h, 10, if i % 2 == 0 then 1 else -1), "enter top " .. i)
		Kit.Test.remote(h, "Pour", true)
		table.insert(hs, h)
	end
	local peak = 0
	local t0 = os.clock()
	for step = 1, 400 do
		T.step(0.1)
		peak = math.max(peak, T.liveBalls())
		if step == 20 then
			T.leave(hs[6])
		end
	end
	local slams = 0
	for i = 1, 5 do
		slams += #T.outbox(hs[i], "Slam")
		expect(T.P(hs[i]).deck == 0, "home " .. i)
	end
	local b = Game.Test.Ctx.sys.Balls.stats
	print(("load: peak live %d, slams %d/5, sims %d at %.2f ms avg, wall %.1f s"):format(peak, slams, b.sims, b.simMs / math.max(1, b.sims), os.clock() - t0))
	expect(peak <= 120, "peak " .. peak)
	expect(slams == 5, "slams " .. slams)
	expect(T.liveBalls() == 0, "nothing left in flight")
	noErrors()
end)
