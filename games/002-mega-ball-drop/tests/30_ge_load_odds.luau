--!strict
-- 30_ge_load_odds (gameplay-engineer): caps with 4 fakes, Balls bytes/s, odds and ring hit rate via SimulateDrops.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local Config = require(RS.Shared.Config)
local Layout = require(RS.Shared.Layout)
local Game = require(SSS.Server.Game)
local T = Game.Test
local Kit = T.Ctx.Kit

test("caps: 4 fakes x 40 balls stay <= 120 live, every pour finishes, bytes/s per client", function()
	T.start()
	local fakes = {}
	for i = 1, 4 do
		local h = T.addFake("Load" .. i)
		Kit.Store.get(h).game.tutorial = 4
		T.setLevel(h, "strength", 40)
		T.pickUp(h)
		T.climb(h, 41)
		local ok = T.enterDeck(h, 1, -50 + i * 20)
		expect(ok, "enter " .. i)
		Kit.Test.clearOutbox(h)
		Kit.Test.remote(h, "Pour", true)
		table.insert(fakes, h)
	end
	local maxLive, peak, prevBytes = 0, 0, 0
	local slams = 0
	local t = 0
	local clock0 = os.clock()
	while t < 60 do
		T.run(1)
		t += 1
		maxLive = math.max(maxLive, T.liveBalls())
		local b = T.ballBytes(fakes[1])
		peak = math.max(peak, b - prevBytes)
		prevBytes = b
		slams = 0
		for _, h in fakes do
			slams += #T.outbox(h, "Slam")
		end
		if slams == 4 then
			break
		end
	end
	local st = T.Ctx.sys.Balls.stats
	print(("caps: maxLive %d, slams %d after %ds, peak %.1f KB/s per client, sims %d at %.3f ms each, wall %.2fs")
		:format(maxLive, slams, t, peak / 1024, st.sims, st.simMs / math.max(1, st.sims), os.clock() - clock0))
	expect(maxLive <= Config.Pour.PerServer, "over the server cap")
	expect(slams == 4, "not every pour finished")
	expect(peak < 20 * 1024, "over 20 KB/s")
	expect(#T.Ctx.errors == 0, "errors: " .. table.concat(T.Ctx.errors, " | "))
end)

test("odds: untimed <= 1/150 and timed 1 per 15-25 on every deck; ring hit per lane", function()
	for deck = 1, 3 do
		local un = Game.SimulateDrops(3000, { deck = deck, seed = 21 + deck })
		task.wait()
		local tm = Game.SimulateDrops(2000, { deck = deck, timed = true, seed = 31 + deck })
		task.wait()
		local tmRate = tm.n / math.max(1, tm.jackpots)
		print(("deck %d (open %.2f): untimed 1/%.0f, timed 1/%.1f (gold %.1f%%, kicked out %d, near %.1f%%)")
			:format(deck, Config.Cup.OpenChance[deck], un.n / math.max(1, un.jackpots), tmRate, 100 * tm.gold / tm.n,
				tm.kicked, 100 * tm.nearMiss / tm.n))
		expect(un.jackpots * 150 <= un.n, "untimed jackpots too common on deck " .. deck)
		expect(tmRate >= 15 and tmRate <= 25, ("timed 1/%.1f outside 1/15-1/25 on deck %d"):format(tmRate, deck))
		-- 40-ball stacks (rev 3: only balls released while LINED UP can turn gold; report, gdd §2 asks timed >= 1.4x)
		local un40 = Game.SimulateDrops(150, { deck = deck, balls = 40, seed = 61 + deck })
		task.wait()
		local tm40 = Game.SimulateDrops(150, { deck = deck, balls = 40, timed = true, seed = 71 + deck })
		task.wait()
		print(("  deck %d 40 balls: untimed 1/%.1f (gold %.0f%%), timed 1/%.1f (gold %.0f%%)"):format(deck,
			un40.n / math.max(1, un40.jackpots), 100 * un40.gold / un40.n, tm40.n / math.max(1, tm40.jackpots), 100 * tm40.gold / tm40.n))
		local line = {}
		for lane = 1, #Config.Ring.Lanes do
			task.wait()
			local r = Game.SimulateDrops(120, { deck = deck, lane = lane, x = Layout.laneX(lane), seed = lane * 7 + deck, anyGold = true })
			table.insert(line, ("%d"):format(math.floor(100 * r.gold / r.n + 0.5)))
		end
		print(("  deck %d ring hit %% by lane: %s"):format(deck, table.concat(line, " ")))
	end
end)

test("cup roll: a kicked gold ball lands x3 and round-trips the wire flag", function()
	local Wire = require(RS.Shared.Wire)
	local found = nil
	for seed = 1, 4000 do
		local m = Game.SimulateDrop({ deck = 1, x = 5, t0 = 0, seed = seed, goldEligible = true, jackpotChance = 0,
			ring = { laneX = 5, width = 9 }, cup = { x0 = 5, dir = 1, speed = 2.4, t0 = 0 } })
		expect(not m.jackpot, "jackpot with chance 0")
		if m.kicked then
			found = m
			break
		end
	end
	expect(found ~= nil, "no kicked ball found")
	local m = found :: any
	expect(m.gold and m.nearMiss and m.events[#m.events].kind == 8, "kicked ball must be gold, near miss, then Land")
	local back = Wire.decode(Wire.encode({ m }))[1]
	expect(back.kicked == true and back.gold == true, "kicked flag lost on the wire")
	local hit = Game.SimulateDrop({ deck = 1, x = 5, t0 = 0, seed = 1, goldEligible = true, jackpotChance = 1,
		ring = { laneX = 5, width = 9 }, cup = { x0 = 5, dir = 1, speed = 2.4, t0 = 0 } })
	expect(not hit.kicked, "chance 1 must never kick")
end)
