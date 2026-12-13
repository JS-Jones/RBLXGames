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
	expect(st.balls == 1 and st.topFloor == 1 and st.binMult[6] == 25 and st.costs.ballValue == Formula.cost("ballValue", 1), "fresh state")
	expect(st.ringReach == 0 and st.jump == nil and st.floorsOwned == 1 and st.nextFloorCost == Config.Floors[2].Cost and st.goal ~= nil, "fresh state 2")
	expect(T.data(h).rev == 5 and T.data(h).floorsOwned == 1 and T.data(h).jump == nil, "fresh blob stamped rev 5")
	expect((remotes :: Instance):FindFirstChild("BuyFloor") ~= nil and (remotes :: Instance):FindFirstChild("SuperJump") == nil, "BuyFloor, no SuperJump")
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
	T.setFloors(h, 3)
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

test("weighted balls: Strength 40 = 80 balls as Pour.Reps reps, sum of w = N, pay sum = credit, moving rail", function()
	T.start()
	local h = T.addFake("Weights")
	T.setTutorial(h, 2) -- past the tutorial gate (tests 14)
	T.setLevel(h, "strength", 40)
	local n = T.pickUp(h)
	expect(n == Formula.balls(40) and n == 80, "carry " .. n)
	T.climb(h, 41)
	expect(T.enterDeck(h, 1, -1), "enter")
	T.run(1.3) -- let the rail move first
	local msgs = T.pour(h, Config.Pour.MaxPourTime + 0.5)
	local sumW, sumPay = 0, 0
	for _, m in msgs do
		if not m.child then
			sumW += m.weight
		end
		sumPay += m.pay
	end
	expect(sumW == 80, ("sum w %d"):format(sumW))
	T.run(15)
	local slams = T.outbox(h, "Slam")
	expect(#slams == 1, "one slam")
	local s = slams[1]
	expect(s.balls == 80 and s.reps >= Config.Pour.Reps, "slam N/M")
	expect(s.lines[1].amount == math.floor(sumPay), ("Drop line %d vs sum pay %d"):format(s.lines[1].amount, math.floor(sumPay)))
	-- owner patch 3: 75 real balls thread 15+ rings, so the Kit daily "rings" quest may pay on top of the drop
	expect(Kit.Currency.balance(h) >= s.total, "credit >= total")
	expect(T.P(h).deck == 0, "home after the slam")
	noErrors()
end)

test("rail rev 8: never stops (pouring or watching); a ball every Pour.Gap from the moving x; down at pour end + 8 s", function()
	T.start()
	local h = T.addFake("Rail")
	T.setTutorial(h, 2)
	T.setLevel(h, "strength", 60)
	T.setFloors(h, 10)
	T.pickUp(h)
	T.climb(h, Config.Floors[10].Y + 1)
	expect(T.enterDeck(h, 10, -1), "deck 10")
	local p = T.P(h)
	local Trips = require(SSS.Server.Game.Trips)
	local x0, t0 = p.railX0, p.railT0
	local msgs = T.pour(h, Config.Pour.MaxPourTime + 0.5)
	expect(p.railX0 == x0 and p.railT0 == t0, "never rebased")
	local parents = {}
	for _, m in msgs do
		if not m.child then
			table.insert(parents, m)
		end
	end
	msgs = parents
	expect(#msgs == Config.Pour.Reps, "all reps out: " .. #msgs)
	table.sort(msgs, function(a, b)
		return a.t0 < b.t0
	end)
	-- owner patch 3: 0.2 s for the first 16, then compressed so 75 balls leave within MaxPourTime
	for i = 2, math.min(#msgs, Config.Pour.GapFirst) do
		local dt = msgs[i].t0 - msgs[i - 1].t0
		expect(dt >= Config.Pour.Gap - 0.11, ("gap %.2f"):format(dt))
	end
	local dur = msgs[#msgs].t0 - msgs[1].t0
	expect(dur <= Config.Pour.MaxPourTime + 0.15, ("75 balls in %.2f s"):format(dur))
	local spread = math.abs(msgs[#msgs].events[1].x - msgs[1].events[1].x)
	expect(spread > 10, ("the sweep moved %.1f studs"):format(spread))
	local xa = Trips.railX(p)
	T.run(0.5)
	expect(Trips.railX(p) ~= xa, "keeps moving while watching")
	-- sent down at pour end + HomeMax (before the floor-10 balls have landed)
	local tEnd = T.Ctx.now()
	local guard = 0
	while p.deck > 0 and guard < 200 do
		T.step(0.1)
		guard += 1
	end
	local wait = T.Ctx.now() - tEnd
	expect(p.deck == 0 and wait <= Config.Trip.HomeMax + 0.6, ("down after %.1f s"):format(wait))
	noErrors()
end)

test("floors: bought in order with Tickets (atomic, rate limited), events, locks, first-visit 25% once", function()
	T.start()
	local h = T.addFake("Floors")
	local function buy(k: number): any
		T.run(0.6) -- BuyFloor is rate limited (2/s)
		return T.buyFloor(h, k)
	end
	expect(buy(3).reason == "order", "in order only")
	expect(buy(2).reason == "funds", "funds")
	T.grant(h, Config.Floors[2].Cost + Config.Floors[3].Cost - 1)
	local b = buy(2)
	expect(b.ok and b.floor == 2 and Kit.Currency.balance(h) == Config.Floors[3].Cost - 1, "bought Treetops")
	expect(buy(2).reason == "order", "already owned")
	expect(buy(3).reason == "funds" and T.data(h).floorsOwned == 2, "one short: nothing spent")
	local ups = T.outbox(h, "FloorUnlocked")
	expect(#ups == 1 and ups[1].floor == 2 and #T.fx(h, "FloorReached") == 1, "events")
	expect(Kit.Handles.getAttr(h, "OwnedFloor") == 2 and h.stats.Floor == 2, "attribute + leaderstat")
	T.grant(h, 1)
	expect(buy(3).ok, "Rooftop Rush")
	-- spam is rate limited by Kit Net (never errors)
	local limited = 0
	for _ = 1, 10 do
		local ok, why = Kit.Test.remote(h, "BuyFloor", 4)
		if not ok and why == "limited" then
			limited += 1
		end
	end
	expect(limited > 0, "rate limited")
	T.pickUp(h)
	T.climb(h, Config.Floors[4].Y + 1)
	local ok, why = T.enterDeck(h, 4, 1)
	expect(not ok and why == "locked", "floor 4 not owned")
	require(SSS.Server.Game.Trips).returnStack(T.P(h), "test")
	T.run(1)
	local r1 = T.runTrip(h, 3, { side = 1 })
	expect(r1.error == nil, "trip " .. tostring(r1.error))
	expect(#r1.lines == 2 and r1.lines[2].key == "FirstVisit" and r1.lines[2].amount == 0.25 * Config.Floors[3].Cost, "first visit 25%")
	local r2 = T.runTrip(h, 3, { side = -1 })
	expect(#r2.lines == 1, "no second first-visit reward")
	print(("Rooftop trips: %d then %d; fall slam at %.1f"):format(r1.total, r2.total, r2.slamAt))
	noErrors()
end)

test("migration rev 5: floors from the old Speed, visited, milestones, jump dropped; idempotent; Supersize keeps", function()
	local Floors = T.Ctx.sys.Floors
	local d = { rev = 4, speed = { level = 26, xp = 3 }, strength = { level = 17, xp = 0 }, jump = { level = 8, xp = 1 },
		visited = 1, upgrades = { ballValue = 3, pegBonus = 1, binPower = 1, ringReach = 1 } }
	expect(Players.migrate(d) == true and d.rev == 5, "migrates")
	expect(d.floorsOwned == 6 and d.jump == nil, "floors from Speed 26 = 6")
	expect(d.visited == 63 and d.milestones.speed == 25 and d.milestones.strength == 15, "visited 1-6, milestones claimed")
	local copy = table.clone(d)
	expect(Players.migrate(d) == false and d.floorsOwned == copy.floorsOwned and d.visited == 63, "idempotent")
	local fresh = { upgrades = {}, tutorial = 0 }
	Players.migrate(fresh)
	expect(fresh.rev == 5 and fresh.floorsOwned == 1 and fresh.visited == 1, "fresh / rev < 4")
	T.start()
	local h = T.addFake("Legacy", -4300)
	local gd = T.data(h)
	gd.rev, gd.floorsOwned, gd.speed, gd.jump = 4, nil, { level = 40, xp = 0 }, { level = 3, xp = 0 }
	gd.visited, gd.milestones = 1, nil
	local blob = Kit.Store.get(h)
	blob.shop.owned.ability_superjump = true
	blob.shop.equipped.ability = "ability_superjump"
	T.leave(h)
	h = T.addFake("Legacy", -4300)
	gd = T.data(h)
	expect(gd.rev == 5 and Floors.owned(h) == 7 and gd.jump == nil, "rejoin migrated: floor 7")
	blob = Kit.Store.get(h)
	expect(blob.shop.owned.ability_superjump == nil and blob.shop.equipped.ability == nil, "removed ability dropped")
	-- no first-visit windfall on migrated floors
	T.setTutorial(h, Config.Tutorial.Done)
	local r = T.runTrip(h, 7)
	expect(r.error == nil and #r.lines == 1, "no FirstVisit on an old floor")
	T.grant(h, Config.Supersize.Base)
	expect(T.supersize(h, true).ok and Floors.owned(h) == 7, "Supersize keeps floorsOwned")
	noErrors()
end)
test("no climb gate (owner 2026-12-12): an owned deck can be entered without climbing; no climb XP for it", function()
	T.start()
	local h = T.addFake("NoClimb")
	T.setTutorial(h, 2)
	T.pickUp(h)
	local p = T.P(h)
	local ok, why = T.enterDeck(h, 1, -1)
	expect(ok, "entered: " .. tostring(why))
	expect(p.climbed == 0, "no climb credited")
	noErrors()
end)

test("migration: rev < 4 blobs migrate once; saves persist across leave + rejoin", function()
	local old = { upgrades = { ballValue = 7, pegBonus = 3, binPower = 2, goldRing = 5 }, tutorial = 4, deck = 2 }
	expect(Players.migrate(old) == true, "migrates")
	expect(old.upgrades.ringReach == 5 and old.upgrades.goldRing == nil and old.tutorial == 2 and old.rev == 5 and old.deck == nil, "mapped (rev 4 + rev 5)")
	expect(Players.migrate(old) == false, "only once")
	local mid = { upgrades = {}, tutorial = 2 }
	Players.migrate(mid)
	expect(mid.tutorial == 1, "tutorial 1-3 -> 1")
	T.start()
	local h = T.addFake("Saver", -4242)
	T.grant(h, Formula.cost("ringReach", 1) :: number)
	T.upgrade(h, "ringReach", 1)
	T.leave(h)
	local h2 = T.addFake("Saver", -4242)
	expect(T.data(h2).upgrades.ringReach == 2 and Kit.Currency.balance(h2) == 0, "persisted")
	noErrors()
end)

test("upgrades: BUY MAX buys in order, unknown ids and funds are rejected", function()
	T.start()
	local h = T.addFake("Buyer")
	local _, three = Formula.buyMax("ballValue", 1, math.huge, 3)
	T.grant(h, three)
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

test("load: 6 fakes x 80 balls on the top floor never exceed Pour.PerServer live; every drop slams; leave mid-drop", function()
	T.start()
	local hs = {}
	for i = 1, 6 do
		local h = T.addFake("Load" .. i)
		T.setLevel(h, "strength", 40)
		T.setLevel(h, "speed", 65)
		T.setFloors(h, Config.FloorCount)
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
	expect(peak <= Config.Pour.PerServer, "peak " .. peak)
	expect(slams == 5, "slams " .. slams)
	expect(T.liveBalls() == 0, "nothing left in flight")
	noErrors()
end)
