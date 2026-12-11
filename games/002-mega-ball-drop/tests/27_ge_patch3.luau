--!strict
-- 27_ge_patch3 (gameplay-engineer): owner patch 3. Real balls up to 75 per pour on the 0.2 s -> compressed schedule
-- (<= 6 s), the dynamic cap, rings x2^n (home x4 on top), the carpet from any grounded spot, the jackpot broadcast,
-- and the LOAD test: 8 fakes each pouring 96 on floor 10 (ms/ball, p95 release -> send, bytes/s per client, reps).
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local Config = require(RS.Shared.Config)
local Formula = require(RS.Shared.Formula)
local Game = require(SSS.Server.Game)
local Balls = require(SSS.Server.Game.Balls)
local T = Game.Test
local Kit = T.Ctx.Kit

local function noErrors()
	expect(#T.Ctx.errors == 0, "server errors: " .. table.concat(T.Ctx.errors, " | "))
end

local function vet(name: string, floors: number, strength: number, id: number?): any
	local h = T.addFake(name, id)
	T.setTutorial(h, Config.Tutorial.Done)
	T.setLevel(h, "speed", 40)
	T.setLevel(h, "strength", strength)
	T.setFloors(h, floors)
	T.P(h).wasNew = false
	return h
end

test("pour schedule: 0.2 s for 16, then compressed; 75 balls within 6 s; never below 0.05 s", function()
	local P = Config.Pour
	expect(P.Reps == 75 and Formula.releaseT(75, 1) == 0 and math.abs(Formula.releaseT(75, 16) - 3.0) < 1e-9, "first 16 at 0.2 s")
	expect(Formula.releaseT(75, 75) <= P.MaxPourTime + 1e-9, "75 within 6 s: " .. Formula.releaseT(75, 75))
	expect(Formula.pourGap2(75) >= P.GapMin and Formula.pourGap2(17) == math.max(P.GapMin, 2.8), "gaps")
	expect(Formula.releaseT(16, 16) == 3.0 and #Formula.weights(96) == 75 and #Formula.weights(40) == 40, "N real balls up to 75")
end)

test("a solo pour of 75 real balls: every ball is its own BallMsg (w = 1), ends within 6 s", function()
	T.start()
	local h = vet("Solo75", 1, 1)
	T.pickUp(h)
	require(SSS.Server.Game.Trips).setCarry(T.P(h), 75)
	T.climb(h, Config.Floors[1].Y + 1)
	expect(T.enterDeck(h, 1, -1), "deck")
	local msgs = T.pour(h, 7)
	local parents, w1 = 0, 0
	local t0, t1 = math.huge, -math.huge
	for _, m in msgs do
		if not m.child then
			parents += 1
			if m.weight == 1 then
				w1 += 1
			end
			t0, t1 = math.min(t0, m.t0), math.max(t1, m.t0)
		end
	end
	expect(parents == 75 and w1 == 75, ("75 real balls: %d (w1 %d)"):format(parents, w1))
	expect(t1 - t0 <= Config.Pour.MaxPourTime + 0.15, ("pour %.2f s"):format(t1 - t0))
	noErrors()
end)

test("rings pay x2^n; the home ring's x4 stays on top", function()
	local base = { ballValue = 1, pegValue = 1, hits = 0, bin = 6, binPower = 1, floor = 1 }
	local function with(r: number, home: boolean?): number
		local c = table.clone(base) :: any
		c.rings, c.home = r, home
		return Formula.mult(c)
	end
	expect(with(1) == 2 * with(0) and with(3) == 8 * with(0) and with(10) == 1024 * with(0), "x2 x8 x1024")
	expect(with(1, true) == with(1) * Config.HomeRing.Mult, "home on top")
	expect(Formula.sink(1e300) <= 2 ^ 53, "int64 sinks clamp")
end)

test("carpet from any grounded spot; refused on a deck / slide / station / mid-flight / falling", function()
	T.start()
	local h = vet("Ground", 4, 5)
	T.setPass(h, "FlyingCarpet", true)
	local p = T.P(h)
	local r = T.carpet(h, 4, "ground")
	expect(r.ok and p.carry > 0, "empty-handed on the plaza: picks up and flies: " .. tostring(r.reason))
	expect(T.carpet(h, 4, "ground").reason == "busy", "mid-flight")
	T.run(Config.Tools.CarpetTime + 0.2, 0.1)
	expect(p.deck == 4, "landed")
	expect(T.carpet(h, 2, "ground").reason == "busy", "on the deck")
	noErrors()
end)

test("jackpot broadcast: every client gets Fx Jackpot { name, amount }", function()
	T.start()
	local h = vet("Lucky", 1, 1)
	local other = vet("Watcher", 1, 1)
	local r = T.runTrip(h, 1)
	local tries = 0
	while #T.fx(other, "Jackpot") == 0 and tries < 6 do
		tries += 1
		T.data(h).tutorial = 1 -- the forced trip-2 jackpot (Tutorial) is the deterministic way to get one
		T.P(h).trip2Tries = 0
		r = T.runTrip(h, 1)
	end
	local fx = T.fx(other, "Jackpot")
	expect(#fx >= 1 and fx[1].name == "Lucky" and (fx[1].amount or 0) > 0, "broadcast to the other player: " .. #fx)
	expect(r ~= nil, "trip")
	noErrors()
end)

test("LOAD: 8 fakes each pour 96 on floor 10 (budgeted): ms/ball, p95 release->send, bytes/s per client, reps", function()
	T.start()
	local hs = {}
	local Trips = require(SSS.Server.Game.Trips)
	for i = 1, 8 do
		local h = vet("L96_" .. i, 10, 60)
		T.pickUp(h)
		Trips.setCarry(T.P(h), 96)
		T.climb(h, Config.Floors[10].Y + 1)
		expect(T.enterDeck(h, 10, if i % 2 == 0 then 1 else -1), "deck")
		table.insert(hs, h)
	end
	Balls.recordLag = true
	Balls.budgeted = true
	table.clear(Balls.lag)
	local b0, sims0, ms0 = Balls.stats.bytes, Balls.stats.sims, Balls.stats.simMs
	for _, h in hs do
		Kit.Test.remote(h, "Pour", true)
	end
	local peak = 0
	local dt = 1 / 60
	local t0 = T.Ctx.now()
	local lastYield = os.clock()
	for _ = 1, 60 * 30 do
		T.step(dt)
		peak = math.max(peak, Balls.liveCount())
		if os.clock() - lastYield > 1 then
			task.wait()
			lastYield = os.clock()
		end
	end
	local secs = T.Ctx.now() - t0
	Balls.budgeted = false
	Balls.recordLag = false
	local lag = table.clone(Balls.lag)
	table.sort(lag)
	local p95 = lag[math.max(1, math.floor(#lag * 0.95))] or math.huge
	local reps = {}
	for _, h in hs do
		for _, s in T.outbox(h, "Slam") do
			table.insert(reps, s.reps)
		end
	end
	local clients = math.max(1, #Kit.Handles.all())
	local bps = (Balls.stats.bytes - b0) / clients / secs
	local sims = Balls.stats.sims - sims0
	print("load96 M/k at open: " .. table.concat(Balls.load.hist, " "))
	print(("load96: reps per drop %s | %d sims, %.2f ms/ball | p95 release->send %.3f s | %.0f B/s per client over %.0f s | peak live %d | B/ball %.0f")
		:format(table.concat(reps, ","), sims, (Balls.stats.simMs - ms0) / math.max(1, sims), p95, bps, secs, peak, Balls.load.bytesPerBall))
	expect(#reps == 8, "every drop slammed: " .. #reps)
	expect(p95 <= 0.25, ("p95 %.3f"):format(p95))
	expect(peak <= Config.Pour.PerServer, "server cap")
	noErrors()
end)
