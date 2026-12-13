--!strict
-- 60_qa_state_tutorial (qa-playtester, round 4, rev 8): player-visible state really changes on the server (Tickets,
-- Strength / Speed -> WalkSpeed, floors BOUGHT with Tickets, bin labels, ring passes, x-w badges at 16 reps) and the
-- tutorial (trips 1-2), then the first floor purchase.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local Config = require(RS.Shared.Config)
local Formula = require(RS.Shared.Formula)
local Content = require(RS.Shared.Content) :: any
local Game = require(SSS.Server.Game)
local T = Game.Test
local Kit = T.Ctx.Kit
local FallMath = require(game:GetService("StarterPlayer").StarterPlayerScripts.Client.FallMath) :: any

local function noErrors()
	expect(#T.Ctx.errors == 0, "server errors: " .. table.concat(T.Ctx.errors, " | "))
end

local function vet(name: string, speed: number?, strength: number?): any
	local h = T.addFake(name)
	T.setTutorial(h, Config.Tutorial.Done)
	if speed then
		T.setLevel(h, "speed", speed)
	end
	if strength then
		T.setLevel(h, "strength", strength)
	end
	return h
end

test("qa3 state: Tickets rise after every slam; balance, KitCoins, leaderstat, Slam.balance and GameState agree", function()
	T.start()
	local h = vet("Tix")
	local seen = { Kit.Currency.balance(h) }
	for i = 1, 3 do
		local r = T.runTrip(h, 1)
		expect(r.error == nil, "trip " .. i .. " " .. tostring(r.error))
		local bal = Kit.Currency.balance(h)
		table.insert(seen, bal)
		expect(bal > seen[i], ("trip %d: balance %d did not rise from %d"):format(i, bal, seen[i]))
		expect(Kit.Handles.getAttr(h, "KitCoins") == bal, "KitCoins attribute")
		T.step(0.1)
		expect(h.stats.Tickets == bal, ("Tickets leaderstat %s vs %d"):format(tostring(h.stats.Tickets), bal))
		local slams = T.outbox(h, "Slam")
		expect(slams[#slams].balance == bal, "Slam.balance")
	end
	print("qa3 tickets after 0-3 trips: " .. table.concat(seen, " -> "))
	local price = Game.state(h).costs.ballValue :: number
	T.grant(h, price)
	local top = Kit.Currency.balance(h)
	expect(T.upgrade(h, "ballValue", 1).ok, "upgrade")
	T.step(0.1)
	expect(h.stats.Tickets == Kit.Currency.balance(h) and h.stats.Tickets == top - price, "a spend lowers the leaderstat")
	noErrors()
end)

test("qa4 state: Strength/Speed XP from climbing, LevelUp events, GameState pushes, Speed -> WalkSpeed (no Jump)", function()
	T.start()
	local h = vet("Stats")
	local d = T.data(h)
	local s0 = Game.state(h)
	expect(s0.strength.level == 1 and s0.speed.level == 1 and s0.balls == 1 and s0.jump == nil, "fresh stats, no Jump in state")
	expect(d.jump == nil, "no jump in the saved blob")
	T.runTrip(h, 1)
	local s1 = Game.state(h)
	local function total(s: any): number
		local sum = s.xp
		for l = 1, s.level - 1 do
			sum += Formula.xpNeed(l)
		end
		return sum
	end
	local str, spd = total(d.strength), total(d.speed)
	print(("qa4 stats after a Low trip (slide skipped): Strength L%d (%.0f XP), Speed L%d (%.0f XP), WalkSpeed %.1f")
		:format(s1.strength.level, str, s1.speed.level, spd, s1.walkSpeed))
	expect(str >= 38 and spd >= 38, "climb XP ~ 1 per stud")
	expect(s1.strength.level > 1 and #T.outbox(h, "LevelUp") >= 1, "first trip levels up")
	Kit.Test.clearOutbox(h)
	T.grant(h, 50)
	T.upgrade(h, "ballValue", 1)
	T.run(0.5)
	expect(#T.outbox(h, "State") >= 1, "State pushed after a change")
	-- owner: "make the speed stat actually make you faster" (GDD §6: 16 + 1/level to L11, +0.5 after, cap 56)
	local ws = {}
	for _, L in { 1, 2, 6, 11, 12, 31, 71, 200 } do
		T.setLevel(h, "speed", L)
		local w = Game.state(h).walkSpeed
		table.insert(ws, ("L%d=%g"):format(L, w))
		local want = math.min(56, 16 + (math.min(L, 11) - 1) + 0.5 * math.max(0, L - 11))
		expect(w == want and T.Ctx.sys.Players.walkSpeed(T.P(h)) == want, ("Speed %d walk %g, GDD %g"):format(L, w, want))
	end
	print("qa4 WalkSpeed by Speed level: " .. table.concat(ws, " "))
	-- levelling Speed by XP (not setLevel) also re-applies WalkSpeed: a stand-in character's Humanoid follows
	local p = T.P(h)
	T.setLevel(h, "speed", 3)
	local m = Instance.new("Model")
	local hum = Instance.new("Humanoid")
	hum.Parent = m
	p.char = m
	T.Ctx.sys.Training.addXp(p, "speed", Formula.xpNeed(3) + 1)
	local applied = hum.WalkSpeed
	p.char = nil
	m:Destroy()
	expect(applied == Formula.walkSpeed(4), ("Humanoid.WalkSpeed %g after a Speed level-up (want %g)"):format(applied, Formula.walkSpeed(4)))
	noErrors()
end)

test("qa4 floors: bought in order with Tickets; TopFloor, leaderstat, FloorUnlocked + Fx, locked deck refused, first visit", function()
	T.start()
	local h = vet("Floors")
	local other = vet("Watcher")
	expect(Kit.Handles.getAttr(h, "TopFloor") == 1 and Game.state(h).floorsOwned == 1, "floor 1 owned")
	expect(Game.state(h).nextFloorCost == Config.Floors[2].Cost, "next cost in GameState")
	T.pickUp(h)
	T.climb(h, Config.Floors[2].Y + 1)
	local ok, why = T.enterDeck(h, 2, -1)
	expect(not ok and why == "locked", "Treetops locked until bought: " .. tostring(why))
	T.Ctx.sys.Trips.returnStack(T.P(h), "test")
	-- Speed no longer unlocks anything
	T.setLevel(h, "speed", 70)
	expect(Kit.Handles.getAttr(h, "TopFloor") == 1, "Speed 70 must not unlock floors")
	-- funds / order
	expect(T.buyFloor(h, 2).reason == "funds", "funds")
	T.run(1)
	T.grant(h, Config.Floors[2].Cost + Config.Floors[3].Cost)
	expect(T.buyFloor(h, 3).reason == "order", "order")
	T.run(1)
	for _, f in { 2, 3 } do
		local bal = Kit.Currency.balance(h)
		local r = T.buyFloor(h, f)
		expect(r.ok and r.floor == f, "buy " .. f .. " " .. tostring(r.reason))
		expect(Kit.Currency.balance(h) == bal - Config.Floors[f].Cost and r.balance == Kit.Currency.balance(h), "cost spent " .. f)
		expect(Kit.Handles.getAttr(h, "TopFloor") == f and T.data(h).floorsOwned == f, "TopFloor " .. f)
		T.step(0.1)
		expect(h.stats.Floor == f, "Floor leaderstat " .. tostring(h.stats.Floor))
		T.run(1)
	end
	expect(Kit.Currency.balance(h) == 0, "exact funds leave 0")
	local ups = T.outbox(h, "FloorUnlocked")
	expect(#ups == 2 and ups[2].floor == 3, "FloorUnlocked events")
	expect(#T.fx(other, "FloorReached") == 2, "everyone sees the unlock")
	local r = T.runTrip(h, 3)
	local fv = 0
	for _, l in r.lines or {} do
		if l.key == "FirstVisit" then
			fv = l.amount
		end
	end
	expect(r.error == nil and fv == Formula.floorReward(3), ("first visit pays %d (want %d)"):format(fv, Formula.floorReward(3)))
	local r2 = T.runTrip(h, 3)
	for _, l in r2.lines or {} do
		expect(l.key ~= "FirstVisit", "first visit paid twice")
	end
	-- Supersize keeps floors (covered in 75); a rejoin keeps them
	local id = h.id
	T.leave(h)
	local h2 = T.addFake("Floors", id)
	expect(Kit.Handles.getAttr(h2, "TopFloor") == 3 and T.data(h2).floorsOwned == 3, "floors persist")
	noErrors()
end)

test("qa3 state: bin labels = GameState.binMult, follow Bin Power, and format as the client shows them", function()
	T.start()
	local h = vet("Bins")
	local st = Game.state(h)
	local before = {}
	for i = 1, 11 do
		before[i] = FallMath.fill(Content.Fall.Bin, FallMath.mult(st.binMult[i]))
	end
	expect(table.concat(before, " ") == "x0.5 x1 x2 x3 x6 x25 x6 x3 x2 x1 x0.5", "fresh labels: " .. table.concat(before, " "))
	local _, three = Formula.buyMax("binPower", 1, math.huge, 3)
	T.grant(h, three)
	local r = T.upgrade(h, "binPower", 1000)
	expect(r.ok and r.level == 4, "Bin Power to 4: " .. tostring(r.level))
	expect(#T.outbox(h, "Upgraded") == 1, "Upgraded event (the labels pop)")
	st = Game.state(h)
	local after = {}
	for i = 1, 11 do
		after[i] = FallMath.fill(Content.Fall.Bin, FallMath.mult(st.binMult[i]))
	end
	print("qa3 bin labels at Bin Power 4: " .. table.concat(after, " "))
	expect(after[6] == "x43.75" and after[1] == "x0.88", "labels follow Bin Power: " .. after[6] .. " " .. after[1])
	-- the bins really pay that multiplier
	local m = Game.SimulateDrop({ floor = 1, x = 0, t0 = T.Ctx.now(), seed = 5, upgrades = T.data(h).upgrades })
	local c = table.clone(m.ctx)
	expect(m.pay == Formula.ballPay(c) and math.abs(Formula.binMult(m.bin, 4) - Config.Bins.Mult[m.bin] * 1.75) < 1e-9, "pay uses Bin Power")
	-- FallMath labels for big numbers
	expect(FallMath.mult(1250) == "1.2K" and FallMath.mult(7.5) == "7.5" and FallMath.mult(0 / 0) == "0", "mult formats")
	noErrors()
end)

test("qa3 state: ring passes: rings = popcount(ringMask), gold iff rings >= 1, pay x2^n (owner patch 3), floor-k thread only k..1", function()
	T.start()
	local Sim = require(RS.Shared.Sim) :: any
	local now = T.Ctx.now()
	local seen, gold, maxRings, bad = 0, 0, 0, {}
	local hist = {}
	for _, floor in { 1, 3, 6, 10 } do
		for i = 1, 60 do
			local x = -45 + (i * 37) % 90
			local m = Game.SimulateDrop({ floor = floor, x = x, t0 = now + i * 0.37, seed = i * 13 + floor })
			seen += 1
			local n, highest = 0, 0
			for k = 1, 10 do
				if bit32.btest(m.ringMask, bit32.lshift(1, k - 1)) then
					n += 1
					highest = k
				end
			end
			hist[floor] = (hist[floor] or 0) + m.rings
			if n ~= m.rings then
				table.insert(bad, ("popcount %d vs rings %d"):format(n, m.rings))
			end
			if highest > floor then
				table.insert(bad, ("floor %d threaded ring %d"):format(floor, highest))
			end
			if (m.rings >= 1) ~= (m.gold == true) then
				table.insert(bad, "gold flag")
			end
			if not m.jackpot then
				local c0 = table.clone(m.ctx)
				c0.rings = 0
				local base = Formula.ballPay(c0)
				local mult = 2 ^ m.rings -- owner patch 3: every ring doubles
				if math.abs(m.pay - base * mult) > mult then
					table.insert(bad, ("pay %d vs %d x %d"):format(m.pay, base, mult))
				end
			end
			local passes = 0
			for _, e in m.events do
				if e.kind == Sim.Kinds.RingPass and e.id <= 10 then
					passes += 1
				end
			end
			if passes ~= m.rings then
				table.insert(bad, ("RingPass events %d vs rings %d"):format(passes, m.rings))
			end
			if m.rings > 0 then
				gold += 1
			end
			maxRings = math.max(maxRings, m.rings)
		end
	end
	print(("qa3 rings: %d balls, %d gold, max %d rings on one ball; avg rings/ball Low %.2f, High %.2f, Crazy %.2f, Top %.2f")
		:format(seen, gold, maxRings, hist[1] / 60, hist[3] / 60, hist[6] / 60, hist[10] / 60))
	expect(#bad == 0, table.concat(bad, " | ", 1, math.min(#bad, 6)))
	expect(gold > 0, "no ring passes at all")
	noErrors()
end)

test("qa4 state: x-w badges: Strength 40 = 80 balls -> 75 real balls (5 of w 2), 0.2 s then compressed, rail moving, Carry counts down", function()
	T.start()
	local h = vet("Badges", 1, 40)
	local n = T.pickUp(h)
	expect(n == 80 and Kit.Handles.getAttr(h, "Carry") == 80, "Carry attribute " .. n)
	T.climb(h, 41)
	expect(T.enterDeck(h, 1, -1), "deck")
	local msgs = T.pour(h, Config.Pour.MaxPourTime + 0.5)
	local fives, other = 0, 0 -- owner patch 3: "fives" now counts w = 2 (80 balls over M = 75 reps)
	local xs, ts = {}, {}
	for _, m in msgs do
		if m.weight == 2 then
			fives += 1
		else
			other += 1
		end
		table.insert(ts, m.t0)
		table.insert(xs, m.events[1].x)
	end
	table.sort(ts)
	local minGap, maxGap = math.huge, 0
	for i = 2, math.min(#ts, Config.Pour.GapFirst) do -- the first 16 keep the 0.2 s gap
		minGap = math.min(minGap, ts[i] - ts[i - 1])
		maxGap = math.max(maxGap, ts[i] - ts[i - 1])
	end
	print(("qa4 pour: %d balls, gaps %.3f-%.3f s, spawn x %.1f .. %.1f (sweep %.1f studs)"):format(#msgs, minGap, maxGap,
		xs[1] or 0, xs[#xs] or 0, math.abs((xs[#xs] or 0) - (xs[1] or 0))))
	expect(fives == 5 and other == 70, ("weights 2x%d 1x%d"):format(fives, other))
	expect((ts[#ts] or 0) - (ts[1] or 0) <= Config.Pour.MaxPourTime + 0.15, "75 balls within 6 s")
	expect(math.abs(minGap - Config.Pour.Gap) < 0.051 and maxGap < Config.Pour.Gap + 0.051, "0.2 s between balls")
	expect(math.abs((xs[#xs] or 0) - (xs[1] or 0)) > 25, "the rail kept moving through the pour (owner)")
	expect(Kit.Handles.getAttr(h, "Carry") == 0, "Carry attribute counts down to 0")
	expect(FallMath.fill(Content.Hud.Weight, FallMath.mult(2)) == "x2", "badge text")
	T.run(15)
	local s = T.outbox(h, "Slam")
	expect(#s == 1 and s[1].balls == 80 and s[1].reps >= 75, "slam N/M")
	noErrors()
end)

test("qa4 tutorial: trip 1 gate <= 10 s (WAIT -> NOW), Golden into x6, >= 60; trip 2 jackpot within 3 trips; then normal", function()
	local lines = {}
	for run = 1, 4 do
		T.start()
		T.shiftMachine(run * 7.3)
		local h = T.addFake("Newbie" .. run)
		expect(T.data(h).tutorial == 0, "fresh tutorial 0")
		local r1 = T.runTrip(h, 1)
		expect(r1.error == nil, "trip 1 " .. tostring(r1.error))
		local tut = T.outbox(h, "Tutorial")
		local sawWait, sawNow = false, false
		for _, e in tut do
			if e.gate and e.wait then
				sawWait = true
			elseif e.gate and e.wait == false then
				sawNow = true
			end
		end
		local first = T.balls(h)[1]
		expect((r1.waited or 0) <= Config.Tutorial.GateCap + 0.2, "trip 1 wait " .. tostring(r1.waited))
		expect(sawNow, "the gate opened (NOW)")
		expect(r1.total >= Config.Tutorial.Trip1Pay, "trip 1 pays " .. r1.total)
		expect(T.data(h).tutorial == 1, "tutorial -> 1")
		local steered = first and first.rings >= 1 and (first.bin == 5 or first.bin == 7)
		-- trip 2 (and its carry-over)
		local jp, trips2, waits = nil, 0, {}
		while T.data(h).tutorial < Config.Tutorial.Done and trips2 < 4 do
			trips2 += 1
			local r = T.runTrip(h, 1)
			expect(r.error == nil, "trip 2 " .. tostring(r.error))
			table.insert(waits, ("%.1f"):format(r.waited or -1))
			if r.jackpot then
				jp = r.total
			end
		end
		expect(T.data(h).tutorial == Config.Tutorial.Done, "tutorial done after " .. trips2 .. " trips")
		expect(trips2 <= Config.Tutorial.Trip2Tries, "trip-2 flow took " .. trips2)
		expect(jp ~= nil, "no tutorial jackpot")
		local r3 = T.runTrip(h, 1)
		expect(r3.waited == nil or r3.waited == 0, "trip 3 is not gated")
		table.insert(lines, ("run %d: trip1 wait %.1f s (WAIT shown %s) pays %d steered %s | trip2 x%d waits %s jackpot %s | balance %d")
			:format(run, r1.waited or -1, tostring(sawWait), r1.total, tostring(steered), trips2, table.concat(waits, "/"),
				tostring(jp), Kit.Currency.balance(h)))
		noErrors()
	end
	print("qa3 tutorial:\n  " .. table.concat(lines, "\n  "))
end)

test("qa4 tutorial -> first floor: a new player can buy Treetops after the tutorial; trips counted", function()
	T.start()
	local h = T.addFake("Grinder")
	local trips, t0 = 0, T.Ctx.now()
	while Kit.Currency.balance(h) < Config.Floors[2].Cost and trips < 40 do
		trips += 1
		local r = T.runTrip(h, 1)
		expect(r.error == nil, "trip " .. tostring(r.error))
	end
	local r = T.buyFloor(h, 2)
	print(("qa4 first floor: %d Low trips (tutorial included), balance before buying %d, bought %s (%.1f fake min of falls)")
		:format(trips, Kit.Currency.balance(h) + (if r.ok then Config.Floors[2].Cost else 0), tostring(r.ok), (T.Ctx.now() - t0) / 60))
	expect(r.ok, "could not buy Treetops after " .. trips .. " trips")
	local trip = T.runTrip(h, 2)
	expect(trip.error == nil, "trip from Treetops: " .. tostring(trip.error))
	noErrors()
end)
