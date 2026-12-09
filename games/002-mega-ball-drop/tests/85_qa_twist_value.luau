--!strict
-- 85_qa_twist_value (qa-playtester, rev 4 rules): does the twist pay? Live trips on the fake clock.
--   UNTIMED bot: pours as soon as the spray is centred (no regard for LINED UP).
--   TIMED bot: rides the rail until the cup is PARKED under the ring (LINED UP) and the rail is within GateLane of the
--   ring lane, then pours; its first released ball is the drop's one gold shot.
-- Tickets per minute (walking modelled from Models/Anchors as in 80_qa_pacing), jackpots, the LINED UP wait
-- (gdd §2: average <= 8 s, worst <= 24 s; timed >= 1.4x untimed at every stack), plus the untimed jackpot rate by stack.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local Config = require(RS.Shared.Config)
local Anchors = require(RS.Shared.Models.Anchors)
local Game = require(SSS.Server.Game)
local T = Game.Test
local Kit = T.Ctx.Kit

local EXTRA = 17 -- slide exit -> pick-up -> stair foot beyond Anchors.walk (measured in 80_qa_pacing)

local function runFor(seconds: number)
	local t = 0
	while t < seconds - 1e-9 do
		local d = math.min(0.25, seconds - t)
		T.step(d)
		t += d
	end
end

local function play(deck: number, strength: number, timed: boolean, trips: number): any
	T.start()
	local h = T.addFake("Twist")
	local d = Kit.Store.get(h).game
	d.tutorial = 4
	d.upgrades.ballValue, d.upgrades.pegBonus, d.upgrades.binPower = 5, 4, 3
	T.setLevel(h, "speed", Config.Decks[deck].Speed)
	local P = T.P(h)
	local machine = T.Ctx.sys.Machine
	local t0 = T.Ctx.now()
	local res = { jackpots = 0, gold = 0, waitSum = 0, waitMax = 0, waits = 0 }
	for _ = 1, trips do
		T.setLevel(h, "strength", strength)
		runFor((Anchors.walk(deck) + EXTRA) / Game.state(h).walkSpeed)
		Kit.Test.clearOutbox(h)
		local carry = T.pickUp(h)
		T.climb(h, Config.Decks[deck].Y + 1)
		T.enterDeck(h, deck, -55)
		if timed then
			local w = 0
			while w < 120 do
				local now = T.Ctx.now()
				local lx = machine.laneX(now)
				if lx and machine.linedUp(now) and math.abs(T.Ctx.sys.Trips.railX(P, now) - lx) <= Config.Tutorial.GateLane then
					break
				end
				T.step(0.125)
				w += 0.125
			end
			res.waitSum += w
			res.waits += 1
			res.waitMax = math.max(res.waitMax, w)
		else
			local spread = (carry - 1) / Config.Pour.Rate * Config.Rail.Speed
			local startX = math.max(Config.Rail.XMin, -spread / 2)
			runFor((startX - Config.Rail.XMin) / Config.Rail.Speed)
		end
		Kit.Test.remote(h, "Pour", true)
		local slam = nil
		local t = 0
		while t < 120 and (slam == nil or P.slideDeck > 0 or P.deck > 0) do
			T.step(0.125)
			t += 0.125
			slam = slam or T.outbox(h, "Slam")[1]
		end
		Kit.Test.remote(h, "Pour", false)
		if slam then
			res.jackpots += if slam.jackpot then 1 else 0
			res.gold += if slam.gold then 1 else 0
		end
	end
	local minutes = (T.Ctx.now() - t0) / 60
	res.perMin = Kit.Currency.balance(h) / minutes
	res.secPerTrip = minutes * 60 / trips
	expect(#T.Ctx.errors == 0, "errors: " .. table.concat(T.Ctx.errors, " | "))
	return res
end

for deck = 1, 3 do
	test(("qa twist deck %d: timed (LINED UP) vs untimed Tickets per minute, stacks 1 / 40"):format(deck), function()
		local worstRatio = math.huge
		for _, s in { 1, 40 } do
			local n = 80
			local u = play(deck, s, false, n)
			task.wait()
			local tm = play(deck, s, true, n)
			task.wait()
			local ratio = tm.perMin / math.max(1, u.perMin)
			worstRatio = math.min(worstRatio, ratio)
			print(("qa twist: deck %d stack %2d | untimed %8.0f/min %d JP %d gold %.1f s/trip | timed %8.0f/min %d JP %d gold %.1f s/trip, wait avg %.1f max %.1f | x%.2f")
				:format(deck, s, u.perMin, u.jackpots, u.gold, u.secPerTrip, tm.perMin, tm.jackpots, tm.gold, tm.secPerTrip,
					tm.waitSum / math.max(1, tm.waits), tm.waitMax, ratio))
		end
		expect(worstRatio >= 1.4, ("timed/untimed x%.2f under the gdd's 1.4"):format(worstRatio))
	end)
end

test("qa twist: UNTIMED jackpot rate by stack size (SimulateDrops with balls = 1 / 10 / 40)", function()
	local lines = {}
	for deck = 1, 3 do
		local parts = {}
		for _, balls in { 1, 10, 40 } do
			local n = if balls == 1 then 2000 elseif balls == 10 then 400 else 200
			local chunk = math.max(10, math.floor(400 / balls))
			local r = { gold = 0, jackpots = 0 }
			local done = 0
			while done < n do
				local k = math.min(chunk, n - done)
				local c = Game.SimulateDrops(k, { deck = deck, balls = balls, seed = 500 + deck * 10 + balls + done })
				r.gold += c.gold
				r.jackpots += c.jackpots
				done += k
				task.wait()
			end
			table.insert(parts, ("%d balls: gold %.0f%%, 1/%s"):format(balls, 100 * r.gold / n,
				if r.jackpots > 0 then ("%.0f"):format(n / r.jackpots) else ">" .. n))
		end
		table.insert(lines, ("deck %d  %s"):format(deck, table.concat(parts, " | ")))
	end
	for _, l in lines do
		print("qa untimed by stack: " .. l)
	end
end)

test("qa twist: LINED UP schedule over 30 min (window lengths, gaps, share of time)", function()
	T.start()
	local machine = T.Ctx.sys.Machine
	local was, startAt, endAt = false, nil :: number?, nil :: number?
	local lens, gaps = {}, {}
	local on = 0
	local t = 0
	while t < 1800 do
		T.step(0.125)
		t += 0.125
		local now = T.Ctx.now()
		local lu = machine.linedUp(now) and machine.laneX(now) ~= nil
		if lu then
			on += 0.125
		end
		if lu and not was then
			startAt = now
			if endAt then
				table.insert(gaps, now - endAt)
			end
		elseif was and not lu then
			endAt = now
			if startAt then
				table.insert(lens, now - startAt)
			end
		end
		was = lu
		if t % 60 == 0 then
			task.wait()
		end
	end
	local function stats(list: { number }): string
		if #list == 0 then
			return "none"
		end
		local s, mx, mn = 0, 0, math.huge
		for _, v in list do
			s += v
			mx = math.max(mx, v)
			mn = math.min(mn, v)
		end
		return ("n %d avg %.1f min %.1f max %.1f"):format(#list, s / #list, mn, mx)
	end
	print(("qa lined up: %.0f%% of the time; windows %s; gaps %s"):format(100 * on / 1800, stats(lens), stats(gaps)))
end)
