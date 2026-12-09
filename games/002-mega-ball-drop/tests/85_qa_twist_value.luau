--!strict
-- 85_qa_twist_value (qa-playtester): does the twist change play? Tickets per minute for an UNTIMED bot (pour at
-- once, spray centred) vs a TIMED bot (rides the rail until LINED UP and over the ring lane, then pours), on the
-- Low and Mid decks at stack sizes 1, 5 and 15, with the walking time modelled as in 80_qa_pacing.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local Config = require(RS.Shared.Config)
local Motion = require(RS.Shared.Motion)
local Game = require(SSS.Server.Game)
local T = Game.Test
local Kit = T.Ctx.Kit

local WALK = { 226, 346, 466 } -- studs per deck (see 80_qa_pacing)

local function runFor(seconds: number)
	local t = 0
	while t < seconds - 1e-9 do
		local d = math.min(0.25, seconds - t)
		T.step(d)
		t += d
	end
end

local function play(deck: number, strength: number, timed: boolean, trips: number): (number, number, number)
	T.start()
	local h = T.addFake("Twist")
	local d = Kit.Store.get(h).game
	d.tutorial = 4
	d.upgrades.ballValue, d.upgrades.pegBonus, d.upgrades.binPower = 5, 4, 3
	T.setLevel(h, "strength", strength)
	T.setLevel(h, "speed", if deck == 3 then 12 elseif deck == 2 then 5 else 1)
	-- drop the strength / speed XP gain side effects on carry size: lock the level each trip
	local P = T.P(h)
	local t0 = T.Ctx.now()
	local jackpots = 0
	local machine = T.Ctx.sys.Machine
	for _ = 1, trips do
		T.setLevel(h, "strength", strength)
		local ws = Game.state(h).walkSpeed
		runFor(WALK[deck] / ws)
		Kit.Test.clearOutbox(h)
		local carry = T.pickUp(h)
		T.climb(h, Config.Decks[deck].Y + 1)
		T.enterDeck(h, deck, -55)
		if timed then
			local w = 0
			while w < 180 do
				local now = T.Ctx.now()
				local lx = machine.laneX(now)
				if lx and Motion.linedUp(now, machine.attrs, deck)
					and math.abs(T.Ctx.sys.Trips.railX(P, now) - lx) <= Config.Tutorial.GateLane then
					break
				end
				T.step(0.125)
				w += 0.125
			end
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
		if slam and slam.jackpot then
			jackpots += 1
		end
	end
	local minutes = (T.Ctx.now() - t0) / 60
	return Kit.Currency.balance(h) / minutes, jackpots, minutes * 60 / trips
end

test("qa twist: Tickets per minute, timed (wait for LINED UP) vs untimed", function()
	local lines = {}
	for _, deck in { 1, 2 } do
		for _, s in { 1, 5, 15 } do
			local n = 80
			local u, uj, ut = play(deck, s, false, n)
			task.wait()
			local tm, tj, tt = play(deck, s, true, n)
			task.wait()
			table.insert(lines, ("deck %d stack %2d: untimed %7.0f/min (%d JP, %.1f s/trip) | timed %7.0f/min (%d JP, %.1f s/trip) | timed/untimed %.2f")
				:format(deck, s, u, uj, ut, tm, tj, tt, tm / math.max(1, u)))
		end
	end
	for _, l in lines do
		print("qa twist: " .. l)
	end
	expect(#T.Ctx.errors == 0, "errors: " .. table.concat(T.Ctx.errors, " | "))
end)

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
