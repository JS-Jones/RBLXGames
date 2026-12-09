--!strict
-- 60_qa_state_tutorial (qa-playtester, round 3, rev 4): player-visible state really changes on the server (Tickets,
-- Strength / Speed / Jump, floors, bin labels, ring passes, x-w badges) and the rev 4 tutorial (trips 1-3, Jump unlock).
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
	T.grant(h, 100)
	local top = Kit.Currency.balance(h)
	expect(T.upgrade(h, "ballValue", 1).ok, "upgrade")
	T.step(0.1)
	expect(h.stats.Tickets == Kit.Currency.balance(h) and h.stats.Tickets == top - 50, "a spend lowers the leaderstat")
	noErrors()
end)

test("qa3 state: Strength/Speed XP from climbing, Jump XP only from jumps, LevelUp events, GameState pushes", function()
	T.start()
	local h = vet("Stats")
	local d = T.data(h)
	local s0 = Game.state(h)
	expect(s0.strength.level == 1 and s0.speed.level == 1 and s0.jump.level == 1 and s0.balls == 1, "fresh stats")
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
	print(("qa3 stats after a Low trip: Strength L%d (%.0f XP), Speed L%d (%.0f XP), Jump L%d, WalkSpeed %.1f")
		:format(s1.strength.level, str, s1.speed.level, spd, s1.jump.level, s1.walkSpeed))
	expect(str >= 38 and spd >= 38, "climb XP ~ 1 per stud")
	expect(s1.strength.level > 1 and #T.outbox(h, "LevelUp") >= 1, "first trip levels up")
	expect(d.jump.level == 1 and d.jump.xp == 0, "no Jump XP from walking")
	-- a State push follows a change (PushEvery)
	Kit.Test.clearOutbox(h)
	T.grant(h, 50)
	T.upgrade(h, "ballValue", 1)
	T.run(0.5)
	expect(#T.outbox(h, "State") >= 1, "State pushed after a change")
	-- Speed levels raise WalkSpeed
	T.setLevel(h, "speed", 11)
	expect(Game.state(h).walkSpeed == Formula.walkSpeed(11) and Formula.walkSpeed(11) > Formula.walkSpeed(1), "walkSpeed")
	noErrors()
end)

test("qa3 state: floors 1 -> 2 -> 3: TopFloor attribute, Floor leaderstat, FloorUnlocked + Fx, locked deck refused", function()
	T.start()
	local h = vet("Floors")
	local other = vet("Watcher")
	expect(Kit.Handles.getAttr(h, "TopFloor") == 1, "TopFloor 1")
	T.pickUp(h)
	T.climb(h, Config.Floors[2].Y + 1)
	local ok, why = T.enterDeck(h, 2, -1)
	expect(not ok and why == "locked", "Mid locked at Speed 1: " .. tostring(why))
	T.Ctx.sys.Trips.returnStack(T.P(h), "test")
	for _, f in { 2, 3 } do
		T.setLevel(h, "speed", Config.Floors[f].Speed)
		expect(Kit.Handles.getAttr(h, "TopFloor") == f, "TopFloor " .. f)
		T.step(0.1)
		expect(h.stats.Floor == f, "Floor leaderstat " .. tostring(h.stats.Floor))
	end
	local ups = T.outbox(h, "FloorUnlocked")
	expect(#ups == 2 and ups[2].floor == 3, "FloorUnlocked events")
	expect(#T.fx(other, "FloorReached") == 2, "everyone sees the unlock")
	expect(#T.outbox(h, "JumpUnlocked") == 1, "Speed 6 unlocks Jump")
	local r = T.runTrip(h, 3)
	expect(r.error == nil and r.lines[2] and r.lines[2].key == "FirstVisit", "first visit pays")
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
	T.grant(h, 500 + 1100 + 2420)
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

test("qa3 state: ring passes: rings = popcount(ringMask), gold iff rings >= 1, pay x(1 + n), floor-k thread only k..1", function()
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
				if math.abs(m.pay - base * (1 + m.rings)) > 1 + m.rings then
					table.insert(bad, ("pay %d vs %d x %d"):format(m.pay, base, 1 + m.rings))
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

test("qa3 state: x-w badges: Strength 40 = 80 balls -> 24 reps, w 4 x8 + 3 x16 on the wire, badge text", function()
	T.start()
	local h = vet("Badges", 1, 40)
	local n = T.pickUp(h)
	expect(n == 80 and Kit.Handles.getAttr(h, "Carry") == 80, "Carry attribute " .. n)
	T.climb(h, 41)
	expect(T.enterDeck(h, 1, 1), "deck")
	local msgs = T.pour(h, 2)
	local fours, threes, other = 0, 0, 0
	for _, m in msgs do
		if m.weight == 4 then
			fours += 1
		elseif m.weight == 3 then
			threes += 1
		else
			other += 1
		end
	end
	expect(fours == 8 and threes == 16 and other == 0, ("weights 4x%d 3x%d other %d"):format(fours, threes, other))
	expect(Kit.Handles.getAttr(h, "Carry") == 0, "Carry attribute counts down to 0")
	expect(FallMath.fill(Content.Hud.Weight, FallMath.mult(4)) == "x4", "badge text")
	T.run(15)
	local s = T.outbox(h, "Slam")
	expect(#s == 1 and s[1].balls == 80 and s[1].reps == 24, "slam N/M")
	noErrors()
end)

test("qa3 tutorial: trip 1 gate <= 10 s (WAIT -> NOW), Golden into x6, >= 60; trip 2 jackpot within 3 trips; then normal", function()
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

test("qa3 tutorial: a new player reaches Speed 6 (JumpUnlocked) by plain Low trips; trips and minutes reported", function()
	T.start()
	local h = T.addFake("Grinder")
	local trips, t0 = 0, T.Ctx.now()
	while T.data(h).speed.level < Config.Jump.UnlockSpeed and trips < 40 do
		trips += 1
		local r = T.runTrip(h, 1)
		expect(r.error == nil, "trip " .. tostring(r.error))
	end
	local unlocked = #T.outbox(h, "JumpUnlocked")
	print(("qa3 jump unlock: Speed %d after %d Low trips (%.1f fake min of falls only, walking not simulated)")
		:format(T.data(h).speed.level, trips, (T.Ctx.now() - t0) / 60))
	expect(T.data(h).speed.level >= Config.Jump.UnlockSpeed, "never reached Speed 6 in 40 trips")
	expect(unlocked == 1, "JumpUnlocked sent on the last trip")
	noErrors()
end)
