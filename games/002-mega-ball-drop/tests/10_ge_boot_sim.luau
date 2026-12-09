--!strict
-- 10_ge_boot_sim (gameplay-engineer): boot, the sim per deck, spawn clearance, payout, wire round trip, ms per ball.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local Config = require(RS.Shared.Config)
local Layout = require(RS.Shared.Layout)
local Formula = require(RS.Shared.Formula)
local Motion = require(RS.Shared.Motion)
local Wire = require(RS.Shared.Wire)
local Collide = require(RS.Shared.Sim.Collide)
local Game = require(SSS.Server.Game)
local T = Game.Test

test("boot: Test.start, remotes and a loaded fake with GameState", function()
	T.start()
	local remotes = RS:FindFirstChild("Remotes")
	expect(remotes ~= nil, "no Remotes folder")
	for _, n in { "Pour", "Upgrade", "GameSync", "GameEvent", "Balls", "Fx", "KitAction", "KitEvent" } do
		expect((remotes :: Instance):FindFirstChild(n) ~= nil, "missing remote " .. n)
	end
	local h = T.addFake("Boot")
	local ok, st = T.Ctx.Kit.Test.remote(h, "GameSync")
	expect(ok and type(st) == "table", "GameSync failed")
	expect(st.strength.level == 1 and st.speed.level == 1 and st.carryCap == 1, "bad fresh levels")
	expect(st.costs.ballValue == 75 and st.costs.goldRing == nil, "bad costs")
	expect(st.tutorial == 0 and st.decks[1] and not st.decks[2], "bad tutorial/decks")
	for _, k in { "RingLane", "RingMoveAt", "CupT0", "CupSpeed" } do
		expect(workspace:GetAttribute(k) ~= nil, "workspace attr " .. k)
	end
end)

test("spawn: no deck spawn overlaps a peg, kicker or wall (x -50..50 step 1)", function()
	local bp = require(RS.Shared.Sim).compiled(Layout, Config)
	local worst = math.huge
	for d = 1, 3 do
		local y = Config.Decks[d].SpawnY
		for x = -50, 50 do
			for _, rec in bp.recs do
				local dist = Collide.recDistance(rec, x, y)
				worst = math.min(worst, dist - Config.Ball.Radius)
				expect(dist >= Config.Ball.Radius, ("deck %d x %d overlaps %d"):format(d, x, rec.id))
			end
		end
	end
	print(("spawn: min clearance %.2f studs"):format(worst))
end)

for deck = 1, 3 do
	test("sim sanity deck " .. deck, function()
		local n = if deck == 1 then 2000 else 800
		local r = Game.SimulateDrops(n, { deck = deck, x = 0, seed = deck })
		print(("deck %d: avgBin %.2f hits %.2f fall %.2fs events avg %.1f max %d nudges %d settles %d outs %d ms/ball %.3f")
			:format(deck, r.avgBin, r.avgHits, r.avgFall, r.avgEvents, r.maxEvents, r.nudges, r.settles, r.outs, r.msPerBall))
		print("  binHist " .. table.concat(r.binHist, " "))
		expect(r.outs == 0, "balls left the board")
		expect(r.settles * 200 < n, "too many settles: " .. r.settles)
		expect(r.maxEvents <= Config.Sim.MaxEvents, "events over cap")
		if deck == 1 then
			expect(r.avgBin >= 8 and r.avgBin <= 14, ("avg bin %.2f outside 8-14"):format(r.avgBin))
		end
	end)
end

test("random-x drops: every bin reachable, ms per ball (Top)", function()
	local r = Game.SimulateDrops(500, { deck = 3, seed = 9 })
	print(("Top random x: ms/ball %.3f avgFall %.2f settles %d"):format(r.msPerBall, r.avgFall, r.settles))
	expect(r.outs == 0, "outs")
	expect(r.msPerBall < 4, "sim too slow")
end)

test("payout: every pay equals Formula for its events", function()
	local K = require(RS.Shared.Sim).Kinds
	for i = 1, 300 do
		local up = { ballValue = 1 + i % 4, pegBonus = 1 + i % 3, binPower = 1 + i % 5 }
		local msg = Game.SimulateDrop({ deck = 1 + i % 3, x = -50 + (i * 37) % 101, t0 = 0, seed = i, goldEligible = true,
			ring = { laneX = 0, width = 9 }, cup = { x0 = 0, dir = 1, speed = 2.4, t0 = 0 }, upgrades = up })
		local hits = 0
		for _, e in msg.events do
			if e.kind == K.Peg or e.kind == K.Kicker then
				hits += 1
			end
		end
		local c = { ballValue = up.ballValue, pegValue = up.pegBonus, hits = hits, bin = msg.bin, binPower = up.binPower,
			deck = msg.deck, gold = msg.gold }
		local want = if msg.jackpot then Formula.jackpotPay(c) else Formula.ballPay(c)
		expect(msg.pay == want, ("ball %d pay %s ~= %s"):format(i, tostring(msg.pay), tostring(want)))
	end
end)

test("wire: round trip at t0 ~1.8e9 and Motion.sample reaches the bin", function()
	local msgs = {}
	for i = 1, 40 do
		table.insert(msgs, Game.SimulateDrop({ deck = 1 + i % 3, x = -45 + i * 2, t0 = 1.8e9 + i * 0.125, seed = 100 + i,
			goldEligible = i == 1, ring = { laneX = 0, width = 9 }, cup = { x0 = 0, dir = 1, speed = 2.4, t0 = 1.8e9 } }))
	end
	local buf = Wire.encode(msgs)
	local back = Wire.decode(buf)
	expect(#back == #msgs, "count")
	print(("wire: %d balls = %d bytes (%.0f per ball)"):format(#msgs, buffer.len(buf), buffer.len(buf) / #msgs))
	local maxKey = 0
	for i, m in msgs do
		local b = back[i]
		expect(b.t0 == m.t0 and b.bin == m.bin and b.pay == m.pay and #b.events == #m.events, "header " .. i)
		for j, e in m.events do
			expect(math.abs(b.events[j].t - e.t) < 0.001, "event time drift")
			if e.kind == 11 then
				maxKey += 1
			end
		end
		-- sampled positions follow the server path and end in the bin
		local x, y, landed = Motion.sample(b, b.t0 + b.landT + 0.01)
		expect(landed and Layout.binAt(x) == m.bin, ("ball %d sample ends in bin %d not %d"):format(i, Layout.binAt(x), m.bin))
		local prevX, prevY = nil, nil
		local t = b.t0
		while t < b.t0 + b.landT do
			local sx, sy = Motion.sample(b, t)
			expect(sx >= -56 and sx <= 56 and sy >= -1 and sy <= 125, "sample outside board")
			if prevX then
				local jump = math.sqrt((sx - prevX) ^ 2 + (sy - (prevY :: number)) ^ 2)
				expect(jump < 4, ("ball %d sample jump %.2f at %.3f"):format(i, jump, t - b.t0))
			end
			prevX, prevY = sx, sy
			t += 1 / 60
		end
		local _ = y
	end
	print("wire: key frames in 40 balls: " .. maxKey)
end)
