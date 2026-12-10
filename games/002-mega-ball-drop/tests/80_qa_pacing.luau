--!strict
-- 80_qa_pacing (qa-playtester, round 4, rev 8b): MEASURE against GDD rev 8b §2. Bands are reported (a MISS is a MAJOR
-- for the game-designer in the review); only "the bot ran clean" and the aim floor (>= 1.3x mean, advisor #6) assert.
-- 1. First run without Supersize: floor PURCHASE times F2..F7, upgrades, longest gap with nothing new.
-- 2. First run with Supersize allowed: the first Supersize.
-- 3. Trip times per floor (slide and SKIP), walking climb to each floor at a typical Speed, fall times per floor.
-- 4. Aim: HOME RING sweep vs a random pour, every floor (Batch.trips, live Config: rail 10/s, gap 0.2 s, 16 reps).
-- 5. Difficulty: live jackpot rate from your top floor (balls >= 16).
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local Config = require(RS.Shared.Config)
local Formula = require(RS.Shared.Formula)
local Layout = require(RS.Shared.Layout)
local Batch = require(RS.Shared.Sim.Batch)
local Game = require(SSS.Server.Game)
local T = Game.Test

local function noErrors()
	expect(#T.Ctx.errors == 0, "server errors: " .. table.concat(T.Ctx.errors, " | "))
end

local function band(out: { string }, misses: { string }, name: string, v: number?, lo: number, hi: number)
	local ok = v ~= nil and v >= lo and v <= hi
	table.insert(out, ("  %-26s %8s   target %g-%g%s"):format(name, if v then ("%.1f"):format(v) else "never", lo, hi, if ok then "" else "   MISS"))
	if not ok then
		table.insert(misses, name)
	end
end

test("qa4 pacing A (measure): 60-min first run, no Supersize, 10% AFK: floor purchases, upgrades, gaps", function()
	local r = T.session({ minutes = 60, seed = 9, walk = "anchors", afkShare = 0.1, supersize = false, wallMax = 80 })
	local out, misses = {}, {}
	band(out, misses, "F2 Treetops bought (min)", r.unlockAt[2], 1, 2)
	band(out, misses, "F3 Rooftop Rush", r.unlockAt[3], 2, 4)
	band(out, misses, "F4 Cloud Hopper", r.unlockAt[4], 4, 7)
	band(out, misses, "F5 Cloud Nine", r.unlockAt[5], 8, 12)
	band(out, misses, "F6 Jet Stream", r.unlockAt[6], 16, 24)
	band(out, misses, "F7 Thin Air", r.unlockAt[7], 35, 50)
	band(out, misses, "1st upgrade (min)", r.upgradeAt[1], 0, 1)
	band(out, misses, "10th upgrade", r.upgradeAt[10], 0, 3)
	band(out, misses, "20th upgrade", r.upgradeAt[20], 0, 8)
	band(out, misses, "max gap new thing (s)", r.newEvery, 0, 75)
	local trips = {}
	for f = 1, 10 do
		if r.trips[f] then
			table.insert(trips, ("F%d x%d %.1fs"):format(f, r.trips[f], r.tripSec[f]))
		end
	end
	print(("qa4 pacing A (no Supersize, slide ridden, 10%% AFK): %.1f sim min in %.1f s wall%s, %d upgrade levels, %d level-ups, %d jackpots\n%s\n  trips: %s\n  misses: %s")
		:format(r.minutes, r.wall, if r.truncated then " TRUNCATED" else "", #r.upgradeAt, #r.levelUps, r.jackpots,
			table.concat(out, "\n"), table.concat(trips, ", "), if #misses == 0 then "none" else table.concat(misses, ", ")))
	noErrors()
end)

test("qa4 pacing B (measure): 60-min first run with Supersize allowed: the first Supersize (35-50 min)", function()
	local r = T.session({ minutes = 60, seed = 21, walk = "anchors", afkShare = 0.1, wallMax = 80 })
	local out, misses = {}, {}
	band(out, misses, "1st Supersize (min)", r.supersizeAt, 35, 50)
	band(out, misses, "max gap new thing (s)", r.newEvery, 0, 75)
	local unl = {}
	for f = 2, 10 do
		if r.unlockAt[f] then
			table.insert(unl, ("F%d %.1f"):format(f, r.unlockAt[f]))
		end
	end
	print(("qa4 pacing B (Supersize on): %.1f sim min in %.1f s wall%s; floors bought %s; Supersizes %d\n%s\n  misses: %s")
		:format(r.minutes, r.wall, if r.truncated then " TRUNCATED" else "", table.concat(unl, ", "), r.supersizes or 0,
			table.concat(out, "\n"), if #misses == 0 then "none" else table.concat(misses, ", ")))
	noErrors()
end)

test("qa4 trips (measure): walking climb, slide vs SKIP trip times, fall times per floor", function()
	-- walking climb to each floor at the Speed a first-run player has around its purchase (Speed grows ~1 level/trip early)
	local typical = { 1, 4, 7, 10, 14, 18, 24, 30, 36, 42 }
	local climb = {}
	for f = 1, 10 do
		local w = Layout.walk(-1, f)
		local route = Layout.route(-1, f)
		local c = Layout.Pile.Center
		local toFoot = Vector3.new(route[1].X - c.X, 0, route[1].Z - c.Z).Magnitude
		local s = (w + toFoot) / Formula.walkSpeed(typical[f])
		table.insert(climb, ("F%d %.1fs@%d"):format(f, s, Formula.walkSpeed(typical[f])))
	end
	print("qa4 walking climb (W stairs, Pile -> deck, at a typical WalkSpeed; target <= 12 s): " .. table.concat(climb, ", "))
	-- falls per floor: pure sim, 120 balls each
	local falls = {}
	for f = 1, 10 do
		task.wait()
		local s = Batch.drops(100, { floor = f, seed = 300 + f })
		table.insert(falls, ("F%d %.1f/%.1f/%.1f"):format(f, s.p50Fall, s.p95Fall, s.maxFall))
	end
	print("qa4 fall time p50/p95/max (s): " .. table.concat(falls, ", "))
	-- live trips: deck entry -> home, slide ridden vs SKIP (walking excluded), 16 reps
	T.start()
	local h = T.addFake("Timer")
	T.setTutorial(h, Config.Tutorial.Done)
	T.setLevel(h, "speed", 30)
	T.setLevel(h, "strength", 13)
	T.setFloors(h, 10)
	local rows = {}
	for _, f in { 1, 2, 4, 6, 8, 10 } do
		local sums = { ride = 0, skip = 0 }
		for _, mode in { "ride", "skip" } do
			for _ = 1, 3 do
				local t0 = T.Ctx.now()
				local r = T.runTrip(h, f, { ride = mode == "ride" })
				expect(r.error == nil, "trip " .. tostring(r.error))
				sums[mode] += T.Ctx.now() - t0
			end
		end
		table.insert(rows, ("F%d slide %.1fs / SKIP %.1fs"):format(f, sums.ride / 3, sums.skip / 3))
	end
	print("qa4 deck -> home, without the walk up (GDD with walk: Low 17-24 / 11-15 s, Summit 40-50 / 24-30 s): " .. table.concat(rows, ", "))
	noErrors()
end)

test("qa4 aim (measure): HOME RING sweep vs a random pour on every floor (rev 9: >= 1.3 per floor; F6/F7 misses accepted)", function()
	local sum, n, worst, rows = 0, 0, math.huge, {}
	for f = 1, 10 do
		task.wait()
		local o = { floor = f, balls = Config.Pour.Reps, seed = 500 + f, policy = "now" }
		local now = Batch.trips(60, o)
		task.wait()
		o.policy = "home"
		local aim = Batch.trips(60, o)
		local ratio = aim.avgPayNoJackpot / math.max(1, now.avgPayNoJackpot)
		table.insert(rows, ("F%d %.2f"):format(f, ratio))
		if f >= 2 then
			sum += ratio
			n += 1
			worst = math.min(worst, ratio)
		end
	end
	print(("qa4 aim ratio per floor: %s | mean F2-F10 %.2f, worst %.2f"):format(table.concat(rows, ", "), sum / n, worst))
	-- rev 9 target >= 1.3 on every floor; decisions.md accepts F6 1.24 / F7 1.27, so the hard floor is mean >= 1.3, worst >= 1.2
	expect(sum / n >= 1.3, ("mean aim ratio %.2f < 1.3"):format(sum / n))
	expect(worst >= 1.2, ("worst floor %.2f < 1.2 (beyond the accepted misses)"):format(worst))
end)

test("qa4 difficulty (measure): live jackpot rate from your top floor, 16+ balls (target 1 in 15-40)", function()
	local lines = {}
	for _, floor in { 3, 6, 10 } do
		T.start()
		local h = T.addFake("Jackpot" .. floor)
		T.setTutorial(h, Config.Tutorial.Done)
		T.setLevel(h, "speed", 40)
		T.setLevel(h, "strength", 13)
		T.setFloors(h, floor)
		local n, jp, gold, rings = 0, 0, 0, 0
		local t0 = os.clock()
		while n < 60 and os.clock() - t0 < 25 do
			task.wait()
			local r = T.runTrip(h, floor, { policy = "line" })
			if r.error == nil then
				n += 1
				if r.jackpot then
					jp += 1
				end
				if r.gold then
					gold += 1
				end
				rings += r.rings
			end
		end
		table.insert(lines, ("floor %d: %d jackpots in %d drops (1 in %s), gold drops %d%%, rings/drop %.1f")
			:format(floor, jp, n, if jp > 0 then ("%.0f"):format(n / jp) else "inf", math.floor(100 * gold / math.max(1, n)), rings / math.max(1, n)))
		noErrors()
	end
	print("qa4 jackpot rate (live trips):\n  " .. table.concat(lines, "\n  "))
end)
