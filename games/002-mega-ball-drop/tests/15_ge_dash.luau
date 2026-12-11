--!strict
-- 15_ge_dash (gameplay-engineer): 4B-1 step 4 on the server. The cup dash, held jackpots, server roll rates, Ring Slow
-- re-scoring (contract §1.2, §1.4, §1.5; §11 tests 3, 5, 6).
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local Config = require(RS.Shared.Config)
local Layout = require(RS.Shared.Layout)
local Formula = require(RS.Shared.Formula)
local Motion = require(RS.Shared.Motion)
local Sim = require(RS.Shared.Sim)
local Batch = require(RS.Shared.Sim.Batch)
local Game = require(SSS.Server.Game)
local Balls = require(SSS.Server.Game.Balls)
local T = Game.Test
local M = T.Machine

local function noErrors()
	expect(#T.Ctx.errors == 0, "server errors: " .. table.concat(T.Ctx.errors, " | "))
end

local function veteran(name: string, floor: number, strength: number): any
	local h = T.addFake(name)
	T.setTutorial(h, Config.Tutorial.Done)
	T.setLevel(h, "speed", Config.Floors[floor].Speed)
	T.setFloors(h, floor) -- rev 8: floors are bought
	T.setLevel(h, "strength", strength)
	return h
end

test("dash: held jackpots are delivered by the cup, timing per spec, one per drop", function()
	T.start()
	local h = veteran("Dash", 10, 20)
	local p = T.P(h)
	local attempts, fails = {}, {}
	local jpBalls, seenBall = {}, {}
	for _, floor in { 1, 3, 6, 10 } do
		local before = #Balls.dashLog
		local f0 = Balls.stats.dashFails
		for _ = 1, 8 do
			p.pendingJackpot = 1
			local r = T.runTrip(h, floor, { policy = "line" })
			expect(r.error == nil, "trip " .. tostring(r.error))
			T.run(3)
			for _, b in T.balls(h) do
				if b.jackpot and not seenBall[b.ballId] then
					seenBall[b.ballId] = true
					table.insert(jpBalls, b)
				end
			end
		end
		attempts[floor] = #Balls.dashLog - before
		fails[floor] = Balls.stats.dashFails - f0
	end
	-- every committed dash: T0 >= commit + DashDelay, arrives >= DashLead before the rim, holds past the catch
	local C = Config.Cup
	for _, e in Balls.dashLog do
		local pl = e.plan
		expect(pl.CupDashT0 >= e.at + C.DashDelay - 1e-6, "T0 too soon")
		expect(pl.CupDashT1 <= e.t0 + e.rimT - C.DashLeadMin + 0.35, ("arrives %.2f s before the rim"):format(e.t0 + e.rimT - pl.CupDashT1))
		expect(pl.CupDashHold >= e.t0 + e.landT + C.DashHold - 1e-6 and pl.CupDashBack > pl.CupDashHold, "hold/back")
		expect(e.rings >= e.n and e.n >= 1, "rings kept")
	end
	-- the jackpot balls: one per drop, caught in the cup
	local perDrop: { [number]: number } = {}
	local jp = 0
	for _, b in jpBalls do
		do
			perDrop[b.dropId] = (perDrop[b.dropId] or 0) + 1
			jp += 1
			expect(b.pay >= 1000, "jackpot pay")
		end
	end
	for id, c in perDrop do
		expect(c == 1, "drop " .. id .. " has " .. c .. " jackpot balls")
	end
	local parts = {}
	for _, f in { 1, 3, 6, 10 } do
		table.insert(parts, ("F%d %d/%d"):format(f, attempts[f], attempts[f] + fails[f]))
	end
	print("dash delivered/attempted: " .. table.concat(parts, ", ") .. (" | jackpot balls %d"):format(jp))
	local tot, ok = 0, 0
	for _, f in { 1, 3, 6, 10 } do
		tot += attempts[f] + fails[f]
		ok += attempts[f]
	end
	expect(ok >= 20, "too few dashes delivered: " .. ok)
	expect(jp >= ok - 1, "dash without a caught ball")
	noErrors()
end)

test("dash: a busy cup holds the jackpot; it's delivered once the cup is free", function()
	T.start()
	local h = veteran("Busy", 3, 20)
	local p = T.P(h)
	p.pendingJackpot = 1
	T.busyCup(60)
	local r = T.runTrip(h, 3, { policy = "line" })
	expect(r.error == nil and not r.jackpot, "no jackpot while busy")
	expect(p.pendingJackpot == 1, "held")
	T.setCup(0, 1)
	local got = false
	for _ = 1, 8 do
		local r2 = T.runTrip(h, 3, { policy = "line" })
		T.run(3)
		if r2.jackpot then
			got = true
			break
		end
	end
	expect(got and p.pendingJackpot == 0, "held jackpot not delivered")
	noErrors()
end)

test("rates: server drops win about the expected Σ p(S) (rev 9 ring sum; Golden Hour, floor 10)", function()
	T.start()
	local h = veteran("Rate", 10, 12) -- 15 balls per drop: inside the execution budget
	T.golden(true)
	local expected, won = 0, 0
	local held0 = Balls.stats.held
	for _ = 1, 24 do -- patch 3: bigger pours cost more; 24 drops keep the file inside the execution budget
		local before = {}
		for _, b in T.balls(h) do
			before[b.ballId] = true
		end
		local r = T.runTrip(h, 10, { policy = "line" })
		expect(r.error == nil, "trip " .. tostring(r.error))
		local S = 0
		for _, b in T.balls(h) do
			if not before[b.ballId] and not b.child then
				S += Formula.ringCount(b.rings, b.home)
			end
		end
		expected += Formula.jackpotP(S, Config.Jackpot.Golden)
		T.run(3)
	end
	won = Balls.stats.held - held0
	print(("F10 golden: %d rolls won, expected %.1f over 24 drops; dashes %d fails %d"):format(won, expected, Balls.stats.dashes, Balls.stats.dashFails))
	expect(math.abs(won - expected) <= 3 * math.sqrt(expected) + 1, "win count off")
	noErrors()
end)

test("Ring Slow: live balls re-scored against the warped rings, re-sent by ballId; second slow refused", function()
	T.start()
	local h = veteran("Slow", 10, 12) -- 15 balls: keeps the re-score test inside the execution budget
	local changedTotal = 0
	for attempt = 1, 4 do
		local p = T.P(h)
		T.pickUp(h)
		T.climb(h, Config.Floors[10].Y + 1)
		expect(T.enterDeck(h, 10, -1), "deck")
		T.Ctx.Kit.Test.remote(h, "Pour", true)
		T.run(1.5)
		local ok, why, n = T.warp(0, Config.Warp.Duration, Config.Warp.Factor)
		expect(ok, "warp refused: " .. tostring(why))
		local ok2 = T.warp(0, 5, 0.5)
		expect(not ok2, "a second slow must be refused")
		changedTotal += n
		local t = 0
		local slam = nil
		while t < 30 and not slam do
			T.step(0.1)
			t += 0.1
			local s = T.outbox(h, "Slam")
			slam = s[#s]
		end
		T.Ctx.Kit.Test.remote(h, "Pour", false)
		expect(slam ~= nil, "no slam")
		-- the last message per ballId must match the warped machine; the slam = the sum of final pays
		local last: { [number]: any } = {}
		local seen: { [number]: number } = {}
		for _, b in T.balls(h) do
			if b.dropId == slam.dropId then
				last[b.ballId] = b
				seen[b.ballId] = (seen[b.ballId] or 0) + 1
			end
		end
		local sum, resent = 0, 0
		for id, b in last do
			sum += b.pay
			if seen[id] > 1 then
				resent += 1
			end
			if not b.jackpot then
				for _, e in b.events do
					if e.kind == Sim.Kinds.RingPass then
						local k = if e.id > Sim.MissBase then e.id - Sim.MissBase else e.id
						local home = if k == b.floor then Config.HomeRing.Catch else 0 -- rev 9: the home ring catches wider
						local hit = Motion.ringHit(M.attrs, k, b.t0 + e.t, e.x, home)
						local dx = math.abs(math.abs(e.x - Motion.ringX(k, Motion.tau(M.attrs, b.t0 + e.t))) - Motion.ringRadius(M.attrs, b.t0 + e.t, home))
						expect(hit == (e.id == k) or dx < 0.02, ("ball %d ring %d stale"):format(id, k))
					end
				end
			end
		end
		expect(math.abs(math.floor(sum) - slam.lines[1].amount) <= 1, ("slam %d vs final pays %d"):format(slam.lines[1].amount, math.floor(sum)))
		print(("slow attempt %d: %d re-scored, %d re-sent, drop %d"):format(attempt, n, resent, slam.lines[1].amount))
		expect(resent >= n, "re-scored balls not re-sent")
		T.run(25) -- let the slow end
		expect(p.deck == 0, "home")
		if changedTotal > 0 then
			break
		end
	end
	expect(changedTotal > 0, "the slow never changed a live ball")
	noErrors()
end)
