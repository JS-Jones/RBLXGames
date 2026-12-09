--!strict
-- 80_qa_pacing (qa-playtester): a fresh-account bot plays optimal untimed trips (highest unlocked deck, spray centred
-- on the board, greedy cheapest upgrade after every slam) on the fake clock. Walking is MODELLED from the built stair
-- geometry (Models/Climb flight plan: 20-stud flights, switchback turns, approach and deck bridge) at the current
-- WalkSpeed, and the clock is advanced by it. Reports the 1st / 5th / 10th / 20th upgrade, Mid / Top unlock, trip
-- times and level pacing against gdd.md §2 / §6.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local Config = require(RS.Shared.Config)
local Formula = require(RS.Shared.Formula)
local Game = require(SSS.Server.Game)
local T = Game.Test
local Kit = T.Ctx.Kit

local function data(h: any): any
	return Kit.Store.get(h).game
end

-- flights per deck from the stair builder's plan (MAX_RISE 11: odd count for the first gap, then even counts)
local function flights(): { number }
	local out = {}
	local h, total = 0, 0
	for d = 1, 3 do
		local gap = Config.Decks[d].Y - h
		local n = if d == 1 then 1 else 2
		while gap / n > 11 do
			n += 2
		end
		total += n
		out[d] = total
		h = Config.Decks[d].Y
	end
	return out
end
local FLIGHTS = flights()
local APPROACH = 3 + 57 -- slide exit -> Pile pick-up, then round the stair's south-east corner to the lane-A foot
local FLIGHT_RUN = 20 -- Geo.Stairs southZ0 - northZ1
local TURN = 10 -- lane A <-> lane B across a landing
local BRIDGE = 26 -- top north landing -> the deck's west end (inside the deck zone)

local function walkStuds(deck: number): number
	local f = FLIGHTS[deck]
	return APPROACH + f * FLIGHT_RUN + (f - 1) * TURN + BRIDGE
end

local function runFor(seconds: number)
	local t = 0
	while t < seconds - 1e-9 do
		local d = math.min(0.25, seconds - t)
		T.step(d)
		t += d
	end
end

test("qa pacing: fresh bot, optimal untimed trips + greedy upgrades vs gdd §2 targets", function()
	T.start()
	local h = T.addFake("PaceBot")
	local P = T.P(h)
	local t0 = T.Ctx.now()
	local wall0 = os.clock()
	local function gameMin(): number
		return (T.Ctx.now() - t0) / 60
	end
	local upgradesAt: { number } = {}
	local midAt, topAt = nil, nil
	local tripLog = {}
	local lowTrip, topTrip = nil, nil
	local levelAt: { [number]: string } = {}
	local checkpoints = { 3, 6, 13, 28 }
	local cp = 1
	local trips, jackpots = 0, 0
	local lowSum, lowN, midSum, midN = 0, 0, 0, 0
	local balance0 = 0
	while gameMin() < 40 and os.clock() - wall0 < 170 do
		trips += 1
		local st = Game.state(h)
		local deck = if st.decks[3] then 3 elseif st.decks[2] then 2 else 1
		if deck >= 2 and not midAt then
			midAt = gameMin()
		end
		if deck == 3 and not topAt then
			topAt = gameMin()
		end
		local tripStart = T.Ctx.now()
		local tutorialDone = (data(h).tutorial or 0) >= 4
		-- walk + climb (modelled distance at the WalkSpeed at the start of the trip)
		local walk = walkStuds(deck) / st.walkSpeed
		runFor(walk)
		Kit.Test.clearOutbox(h)
		local carry = T.pickUp(h)
		expect(carry > 0, "no pick-up")
		T.climb(h, Config.Decks[deck].Y + 1)
		local ok, why = T.enterDeck(h, deck, -55)
		expect(ok, "enterDeck: " .. tostring(why))
		-- centre the spray: start when the rail reaches -spread / 2
		if (data(h).tutorial or 0) >= 4 then
			local spread = (carry - 1) / Config.Pour.Rate * Config.Rail.Speed
			local startX = math.max(Config.Rail.XMin, -spread / 2)
			runFor(math.max(0, (startX - Config.Rail.XMin) / Config.Rail.Speed))
		end
		Kit.Test.remote(h, "Pour", true)
		local slam = nil
		local t = 0
		while t < 300 and (slam == nil or P.slideDeck > 0 or P.deck > 0) do
			T.step(0.125)
			t += 0.125
			if not slam then
				local s = T.outbox(h, "Slam")
				slam = s[1]
			end
		end
		Kit.Test.remote(h, "Pour", false)
		expect(slam ~= nil, "no slam on trip " .. trips)
		local s = slam :: any
		if s.jackpot then
			jackpots += 1
		end
		local tripTime = T.Ctx.now() - tripStart
		if deck == 1 and tutorialDone then
			lowSum += tripTime
			lowN += 1
		end
		if deck == 1 and not lowTrip and tutorialDone then
			lowTrip = tripTime
		end
		if deck == 2 then
			midSum += tripTime
			midN += 1
		end
		if deck == 3 and not topTrip then
			topTrip = tripTime
		end
		-- greedy: buy the cheapest affordable upgrade until none is affordable (walk to the booth: +2 s)
		local bought = false
		while true do
			local costs = Game.state(h).costs
			local best, bestCost = nil, math.huge
			for _, id in { "ballValue", "pegBonus", "binPower" } do
				local c = costs[id]
				if c and c < bestCost then
					best, bestCost = id, c
				end
			end
			if not best or bestCost > Kit.Currency.balance(h) then
				break
			end
			local r = T.upgrade(h, best)
			expect(r.ok, "upgrade failed: " .. tostring(r.reason))
			table.insert(upgradesAt, gameMin())
			bought = true
			T.step(0.25)
		end
		if bought then
			runFor(2)
		end
		while cp <= #checkpoints and gameMin() >= checkpoints[cp] do
			local d = data(h)
			levelAt[checkpoints[cp]] = ("S%d/V%d"):format(d.strength.level, d.speed.level)
			cp += 1
		end
		if trips <= 6 or trips % 10 == 0 then
			table.insert(tripLog, ("#%d d%d %.1fs %dballs +%d%s"):format(trips, deck, tripTime, s.balls, s.total,
				if s.jackpot then " JP" else ""))
		end
		balance0 = Kit.Currency.balance(h)
	end
	local function at(n: number): string
		local v = upgradesAt[n]
		return if v then ("%.2f min"):format(v) else "not reached"
	end
	local d = data(h)
	print("qa pacing trips: " .. table.concat(tripLog, " | "))
	print(("qa pacing: walk model Low %d / Mid %d / Top %d studs (flights %d/%d/%d)")
		:format(walkStuds(1), walkStuds(2), walkStuds(3), FLIGHTS[1], FLIGHTS[2], FLIGHTS[3]))
	print(("qa pacing: upgrade #1 %s (target trip 1), #5 %s (<= 2), #10 %s (<= 4), #20 %s (5-8), #30 %s")
		:format(at(1), at(5), at(10), at(20), at(30)))
	print(("qa pacing: Mid unlocked %s (target 3-6 min), Top %s (target 20-30 min)")
		:format(if midAt then ("%.2f min"):format(midAt) else "no", if topAt then ("%.2f min"):format(topAt) else "no"))
	print(("qa pacing: average post-tutorial trip Low %.1f s (%d trips), Mid %.1f s (%d trips)"):format(lowSum / math.max(1, lowN), lowN,
		midSum / math.max(1, midN), midN))
	print(("qa pacing: first normal Low trip %.1f s (target 14-18), first Top trip %s (target 22-28)")
		:format(lowTrip or -1, if topTrip then ("%.1f s"):format(topTrip) else "n/a"))
	local cps = {}
	for _, c in checkpoints do
		table.insert(cps, ("%d min %s"):format(c, levelAt[c] or "-"))
	end
	print(("qa pacing: levels %s (gdd §6: ~4 by 3, 6 by 6, 9 by 13, 13 by 28)"):format(table.concat(cps, ", ")))
	print(("qa pacing: %d trips in %.1f game min (%.1f s wall), %d jackpots, %d upgrades, balance %d, S%d V%d, up %d/%d/%d")
		:format(trips, gameMin(), os.clock() - wall0, jackpots, #upgradesAt, balance0, d.strength.level, d.speed.level,
			d.upgrades.ballValue, d.upgrades.pegBonus, d.upgrades.binPower))
	expect(#T.Ctx.errors == 0, "errors: " .. table.concat(T.Ctx.errors, " | "))
	expect(#upgradesAt >= 1, "no upgrade at all")
	expect(Formula.cost("ballValue", 1) == 75, "first cost")
end)
