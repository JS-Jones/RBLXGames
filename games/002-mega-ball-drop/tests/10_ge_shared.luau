--!strict
-- 10_ge_shared (gameplay-engineer): 4B-1 step 1, the pure shared layer only (contract §11 tests 1 and 2; the twist is 11).
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.Shared.Config)
local Layout = require(RS.Shared.Layout)
local Formula = require(RS.Shared.Formula)
local Motion = require(RS.Shared.Motion)
local Wire = require(RS.Shared.Wire)
local Sim = require(RS.Shared.Sim)
local Batch = require(RS.Shared.Sim.Batch)
local Collide = require(RS.Shared.Sim.Collide)

test("layout rev 8: 31 rows every 8 studs, rings mid-gap, 10 decks", function()
	expect(Layout.PegRows == 31 and #Layout.Pegs >= 280, ("rows %d slots %d"):format(Layout.PegRows, #Layout.Pegs))
	for r = 2, Layout.PegRows do
		local gap = Layout.RowY[r] - Layout.RowY[r - 1]
		expect(gap >= 8 - 1e-9 and gap <= 10 + 1e-9, ("row gap %d: %.1f"):format(r, gap))
	end
	expect(#Layout.Kickers >= 8, "kickers " .. #Layout.Kickers)
	expect(#Layout.Rings == 10 and #Layout.Decks == 10, "rings/decks")
	for _, r in Layout.Rings do
		for _, p in Layout.Pegs do
			expect(math.abs(p.y - r.y) >= 3.5, ("ring %d at y %.1f too close to row y %.1f"):format(r.k, r.y, p.y))
		end
	end
	for k = 1, 10 do
		expect(Layout.Rings[k].y < Config.Floors[k].SpawnY - 3, "ring above its floor's spawn " .. k)
	end
	expect(Layout.Pads == nil and Layout.padAt == nil, "Jump Pads removed (review F7)")
end)

test("spawn: no floor spawn overlaps a collider (floors 1-10, x -50..50)", function()
	local bp = Sim.compiled(Layout, Config)
	local worst = math.huge
	for f = 1, 10 do
		local y = Config.Floors[f].SpawnY
		for x = -50, 50 do
			for _, rec in bp.recs do
				if rec.trig then
					-- Portal / Vortex: triggers fire only with the centre inside; the spawn centre must stay outside
					local d = Collide.recDistance(rec, x, y)
					expect(d > 0.5, ("floor %d x %d inside trigger %d"):format(f, x, rec.id))
					continue
				end
				local dist = Collide.recDistance(rec, x, y)
				worst = math.min(worst, dist - Config.Ball.Radius)
				expect(dist >= Config.Ball.Radius, ("floor %d x %d overlaps %d"):format(f, x, rec.id))
			end
		end
	end
	print(("spawn: min clearance %.2f studs"):format(worst))
end)

for floor = 1, 10 do
	test("sim floor " .. floor, function()
		local n = if floor == 1 or floor == 10 then 300 else 120 -- Producer patch 3: runtime budget
		local r = Batch.drops(n, { floor = floor, seed = floor })
		print(("F%d: avgBin %.2f hits %.1f rings %.2f gold %d%% fall avg %.2f p95 %.2f max %.2f cruise %.2f ev avg %.0f max %d nudges %d settles %d outs %d ms/ball %.3f B/ball %.0f")
			:format(floor, r.avgBin, r.avgHits, r.avgRings, math.floor(r.gold * 100 / n), r.avgFall, r.p95Fall, r.maxFall,
				r.avgCruise, r.avgEvents, r.maxEvents, r.nudges, r.settles, r.outs, r.msPerBall, r.bytesPerBall))
		local rates = {}
		for k, v in r.ringRate do
			rates[k] = ("%d:%.0f%%"):format(k, v * 100)
		end
		print("  rings " .. table.concat(rates, " ") .. " | bins " .. table.concat(r.binHist, " "))
		expect(r.outs == 0, "balls left the board")
		expect(r.settles * 200 < n, "too many settles: " .. r.settles)
		expect(r.maxEvents <= Config.Sim.MaxEvents, "events over cap")
		if floor == 1 then
			local c = Batch.drops(300, { floor = 1, x = 0, seed = 11 })
			print(("F1 at x 0: avgBin %.2f"):format(c.avgBin))
			expect(c.avgBin >= 8 and c.avgBin <= 14, ("avg bin at x 0 %.2f outside 8-14 (M1 band)"):format(c.avgBin))
		end
		if floor == 10 then
			expect(r.p95Fall <= 16, ("p95 fall %.2f s > 16 (rev 8 dense shafts)"):format(r.p95Fall))
			expect(r.msPerBall <= 7, ("%.2f ms/ball"):format(r.msPerBall)) -- Producer patch 3: solid pegs; load test passes
		end
	end)
end

test("wire + replay: round trip at t0 ~1.8e9, sample continuity, Cruise", function()
	local t0 = 1.8e9 + 0.123
	local worstT, worstP, worstJump = 0, 0, 0
	local cruises = 0
	for f = 1, 10 do
		for i = 1, 20 do
			local path = Sim.drop(Layout, Config, { floor = f, x = -45 + 4.5 * i, t0 = t0, seed = f * 100 + i, machine = { MachineT0 = 0 } })
			local msg = { t0 = t0, ballId = i, owner = 1, dropId = 1, floor = f, gold = path.gold, jackpot = false,
				nearMiss = path.nearMiss, split = false, bin = path.bin, landT = path.landT, pay = 123456789012, pegPts = 1.5,
				rings = path.rings, ringMask = path.ringMask, weight = 4096.5, events = path.events }
			local back = Wire.decode(Wire.encode({ msg }))[1]
			expect(back.t0 == t0 and back.floor == f and back.weight == 4096.5 and back.pay == 123456789012, "header")
			expect(back.rings == path.rings and back.ringMask == path.ringMask and back.bin == path.bin, "rings/bin")
			for j, e in path.events do
				local d = back.events[j]
				worstT = math.max(worstT, math.abs(d.t - e.t))
				worstP = math.max(worstP, math.abs(d.x - e.x), math.abs(d.y - e.y))
				if e.kind == Sim.Kinds.Cruise then
					cruises += 1
				end
			end
			-- continuity: just before each state event, the replayed position is close to the event's position
			for j = 2, #back.events do
				local e = back.events[j]
				local K = Sim.Kinds
				local jump = e.kind == K.Portal or e.kind == K.VortexIn or e.kind == K.VortexOut -- intended teleports
				if e.kind ~= K.RingPass and not jump and e.t > back.events[j - 1].t + 1e-3 then
					local x, y = Motion.sample(back, t0 + e.t - 1e-4)
					worstJump = math.max(worstJump, math.sqrt((x - e.x) ^ 2 + (y - e.y) ^ 2))
				end
			end
			local lx, _, landed = Motion.sample(back, t0 + back.landT + 0.01)
			expect(landed and Layout.binAt(lx) == path.bin, "replay lands in the paid bin")
		end
	end
	print(("wire: worst dt %.3f ms, worst pos %.4f, worst replay jump %.3f studs, cruise events %d"):format(worstT * 1000, worstP, worstJump, cruises))
	expect(worstT <= 0.001 and worstP <= 0.01, "quantisation")
	expect(worstJump <= 1.0, "replay discontinuity " .. worstJump)
	expect(cruises > 0, "no Cruise events on 10 floors")
end)

test("formula: pay, weights, jackpot p, split, costs, training", function()
	expect(Formula.ballPay({ ballValue = 1, pegValue = 1, hits = 4, bin = 5, binPower = 1, floor = 1, rings = 1 }) == 60, "trip 1 = 60")
	expect(Formula.jackpotPay({ ballValue = 2, pegValue = 1, hits = 4, bin = 1, binPower = 1, floor = 1, rings = 1 }) == 12000, "jackpot 12K")
	for _, N in { 1, 5, 24, 25, 1000, 123457 } do
		local w = Formula.weights(N)
		local sum = 0
		for _, v in w do
			sum += v
		end
		expect(sum == N and #w == math.min(N, Config.Pour.Reps), "weights " .. N)
	end
	local J = Config.Jackpot
	expect(Formula.jackpotP(0) == 0 and Formula.jackpotP(1) == J.Per and Formula.jackpotP(20) == J.Cap and Formula.jackpotP(20, 4) == J.CapBoosted, "jackpotP")
	expect(Formula.splitMult(3) == 8 and Formula.splitMult(40) == 64, "split")
	expect(Formula.balls(1) == 1 and Formula.balls(10) == 12 and Formula.balls(20) == 30 and Formula.balls(100) == 350, "balls")
	expect(Formula.walkSpeed(1) == 16 and Formula.walkSpeed(11) == 26 and Formula.walkSpeed(13) == 27 and Formula.walkSpeed(71) == 56
		and Formula.walkSpeed(500) == 56, "rev 8 walk curve")
	-- patch 4 prices: ballValue 250 x 2.25^(L - 1) -> 250 + 563 + 1266 = 2079 for 3 levels
	expect(Formula.cost("ballValue", 1) == 250 and Formula.cost("ballValue", 2) == 563 and Formula.cost("ringReach", 11) == nil, "costs")
	local lv, c = Formula.buyMax("ballValue", 1, 2079)
	expect(lv == 3 and c == 2079, "buyMax " .. lv .. " " .. c)
	expect(Formula.legacyTopFloor(1) == 1 and Formula.legacyTopFloor(14) == 4 and Formula.legacyTopFloor(99) == 10, "legacy floors")
	expect(Formula.floorCost(2) == 3e3 and Formula.floorCost(10) == 100e12 and Formula.floorCost(11) == nil, "floor costs")
	expect(Formula.floorReward(1) == 0 and Formula.floorReward(2) == 750 and Formula.floorReward(10) == 25e12, "rewards 25%")
	expect(Formula.sink(2 ^ 60) == 2 ^ 53, "sink")
end)

test("motion: warp, rings, cup dash, lineRings", function()
	local a = { MachineT0 = 100 }
	expect(math.abs(Motion.tau(a, 150) - 50) < 1e-9, "tau")
	local w = { MachineT0 = 0, SlowFrom = 10, SlowUntil = 30, SlowFactor = 0.4 }
	expect(math.abs(Motion.tau(w, 20) - 14) < 1e-9 and math.abs(Motion.tau(w, 40) - 28) < 1e-9, "warp tau")
	for k = 1, 10 do
		local x = Motion.ringX(k, 1234.5)
		expect(x >= -45 and x <= 45, "ring range")
		expect(math.abs(Config.Rings.List[k].Speed - (3.0 + 1.2 * (k - 1))) < 1e-9, "rev 8 ring speed " .. k)
	end
	-- the dash: lands where asked, refuses when too late, blends back
	local c = { MachineT0 = 0, CupX0 = -40, CupDir = 1, CupSpeed = 2.4 }
	local plan = Motion.planDash(c, 10, 40, 14, 14.5)
	expect(plan ~= nil, "dash plan")
	expect(Motion.planDash(c, 10, 40, 11, 11.5) == nil, "dash too late refused")
	local p = plan :: { [string]: number }
	for key, v in p do
		c[key] = v
	end
	expect(math.abs(Motion.cupX(c, p.CupDashT1 + 0.01) - 40) < 1e-6, "cup at target")
	expect(math.abs(Motion.cupX(c, p.CupDashBack + 0.01) - Motion.cupBase(c, p.CupDashBack + 0.01)) < 1e-6, "back on base")
	expect(Motion.cupBusy(c, p.CupDashHold) and not Motion.cupBusy(c, p.CupDashBack + 0.1), "busy window")
	local mid = Motion.cupX(c, (p.CupDashHold + p.CupDashBack) / 2)
	expect(mid > math.min(40, Motion.cupBase(c, p.CupDashHold)) - 1, "blend")
	local lit = Motion.lineRings(10, 0, 500, { MachineT0 = 0 }, 0)
	expect(type(lit) == "table", "lineRings")
end)

test("rescore: same attrs = same result; Ring Slow re-tests markers only", function()
	local changed = 0
	for i = 1, 200 do
		local path = Sim.drop(Layout, Config, { floor = 10, x = -50 + (i % 101), t0 = 1000 + i, seed = i, machine = { MachineT0 = 0 } })
		local same = Sim.rescore(path, 1000 + i, { MachineT0 = 0 }, 0)
		expect(same.rings == path.rings and same.ringMask == path.ringMask and #same.events == #path.events, "same attrs")
		local slow = Sim.rescore(path, 1000 + i, { MachineT0 = 0, SlowFrom = 1000, SlowUntil = 1020, SlowFactor = 0.4 }, 0)
		if slow.ringMask ~= path.ringMask then
			changed += 1
		end
		expect(slow.landT == path.landT and slow.bin == path.bin, "path unchanged")
	end
	print("rescore: " .. changed .. "/200 top-floor balls changed rings under a slow")
	expect(changed > 0, "a slow changes some ring results")
end)
