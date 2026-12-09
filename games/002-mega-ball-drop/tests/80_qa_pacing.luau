--!strict
-- 80_qa_pacing (qa-playtester, round 3, rev 4): MEASURE ONLY (the designer is retuning pacing). Reports the first-run
-- session against the GDD rev 4 / sheet targets, trip times per floor, and the live jackpot rate from a top floor.
-- No pacing band fails a test this round; only "the bot ran without errors" is asserted.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local Config = require(RS.Shared.Config)
local Game = require(SSS.Server.Game)
local T = Game.Test

local function noErrors()
	expect(#T.Ctx.errors == 0, "server errors: " .. table.concat(T.Ctx.errors, " | "))
end

local function band(out: { string }, misses: { string }, name: string, v: number?, lo: number, hi: number)
	local ok = v ~= nil and v >= lo and v <= hi
	table.insert(out, ("  %-22s %8s   target %g-%g%s"):format(name, if v then ("%.1f"):format(v) else "never", lo, hi, if ok then "" else "   MISS"))
	if not ok then
		table.insert(misses, name)
	end
end

test("qa3 pacing (measure): a 60-minute first run with jumps and 10% AFK", function()
	local r = T.session({ minutes = 60, seed = 9, walk = "anchors", jump = true, afkShare = 0.1 })
	local out, misses = {}, {}
	band(out, misses, "Mid unlock (min)", r.unlockAt[2], 1.5, 3)
	band(out, misses, "High unlock", r.unlockAt[3], 3, 6)
	band(out, misses, "Extra High unlock", r.unlockAt[4], 8, 12)
	band(out, misses, "Really High unlock", r.unlockAt[5], 15, 22)
	band(out, misses, "Crazy High unlock", r.unlockAt[6], 28, 38)
	band(out, misses, "Sky High unlock", r.unlockAt[7], 45, 60)
	band(out, misses, "1st upgrade (min)", r.upgradeAt[1], 0, 1)
	band(out, misses, "10th upgrade", r.upgradeAt[10], 0, 3)
	band(out, misses, "20th upgrade", r.upgradeAt[20], 5, 8)
	band(out, misses, "1st Supersize", r.supersizeAt, 35, 50)
	band(out, misses, "Jump unlock", r.jumpAt, 1.5, 3)
	band(out, misses, "max gap new thing (s)", r.newEvery, 0, 60)
	local trips = {}
	for f = 1, 10 do
		if r.trips[f] then
			table.insert(trips, ("F%d x%d %.1fs"):format(f, r.trips[f], r.tripSec[f]))
		end
	end
	print(("qa3 pacing A (jump, 10%% AFK): %.1f sim min in %.1f s wall%s, %d upgrades, %d level-ups, %d jackpots\n%s\n  trips: %s\n  misses: %s")
		:format(r.minutes, r.wall, if r.truncated then " TRUNCATED" else "", #r.upgradeAt, #r.levelUps, r.jackpots,
			table.concat(out, "\n"), table.concat(trips, ", "), if #misses == 0 then "none" else table.concat(misses, ", ")))
	expect(r.wall < 60, "session wall " .. r.wall)
	noErrors()
end)

test("qa3 pacing (measure): walking climb at unlock and trip times per floor (sheet: Low 9-12 s ... Top 23-28 s)", function()
	local Layout = require(RS.Shared.Layout)
	local Formula = require(RS.Shared.Formula)
	local lines = {}
	for f = 1, 10 do
		local speed = Config.Floors[f].Speed
		local w = Layout.walk(-1, f)
		local route = Layout.route(-1, f)
		local c = Layout.Pile.Center
		local toFoot = Vector3.new(route[1].X - c.X, 0, route[1].Z - c.Z).Magnitude
		local climb = (w + toFoot) / Formula.walkSpeed(speed)
		table.insert(lines, ("F%d at Speed %d (WalkSpeed %.1f): walk %.0f studs = %.1f s%s"):format(f, speed, Formula.walkSpeed(speed), w + toFoot, climb, if climb > 11 then "  > 11 s" else ""))
	end
	print("qa3 climb at unlock (W stairs, from the Pile centre):\n  " .. table.concat(lines, "\n  "))
	-- the falls: rail entry -> slam (pour 1.5 s + fall + slam grace), 24 reps, line policy
	T.start()
	local h = T.addFake("Timer")
	T.setTutorial(h, Config.Tutorial.Done)
	T.setLevel(h, "speed", 65)
	T.setLevel(h, "strength", 20)
	local falls = {}
	for _, f in { 1, 2, 3, 5, 7, 10 } do
		local sum, n = 0, 0
		for _ = 1, 4 do
			local t0 = T.Ctx.now()
			local r = T.runTrip(h, f, { policy = "line" })
			if r.error == nil then
				sum += r.slamAt - t0
				n += 1
			end
		end
		table.insert(falls, ("F%d %.1fs"):format(f, sum / math.max(1, n)))
	end
	print("qa3 deck entry -> slam (line policy, 30 balls): " .. table.concat(falls, ", "))
	noErrors()
end)

test("qa3 difficulty (measure): live jackpot rate from a top floor, 30 balls, line policy (target 1 in 15-40)", function()
	local lines = {}
	for _, cfg in { { 3, 9 }, { 6, 27 }, { 10, 65 } } do
		T.start()
		local floor, speed = cfg[1], cfg[2]
		local h = T.addFake("Jackpot" .. floor)
		T.setTutorial(h, Config.Tutorial.Done)
		T.setLevel(h, "speed", speed)
		T.setLevel(h, "strength", 20)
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
		table.insert(lines, ("floor %d: %d jackpots in %d drops (1 in %s), gold drops %d%%, rings/drop %.1f, held now %d")
			:format(floor, jp, n, if jp > 0 then ("%.0f"):format(n / jp) else "inf", math.floor(100 * gold / math.max(1, n)),
				rings / math.max(1, n), T.P(h).pendingJackpot or 0))
		noErrors()
	end
	print("qa3 jackpot rate (live trips):\n  " .. table.concat(lines, "\n  "))
end)
