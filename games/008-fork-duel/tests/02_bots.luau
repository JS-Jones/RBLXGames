--!strict
-- Bots through Sim: symmetry, match length, skill ladder, beginner win rate. Prints the numbers.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Bot = require(Shared.Duel.Bot)
local Config = require(Shared.Config)

local function series(pA, pB, n, seed0)
	local splatMatches = 0
	local w1, w2, none, tsum, splats, pops, knocks, timeouts = 0, 0, 0, 0, 0, 0, 0, 0
	local tmin, tmax = math.huge, 0
	for i = 1, n do
		local r = Bot.playMatch(pA, pB, seed0 + i)
		if r.winner == 1 then
			w1 += 1
		elseif r.winner == 2 then
			w2 += 1
		else
			none += 1
		end
		tsum += r.time
		tmin = math.min(tmin, r.time)
		tmax = math.max(tmax, r.time)
		splats += r.events.Splat or 0
		if (r.events.Splat or 0) > 0 then
			splatMatches += 1
		end
		pops += r.events.Unhook_grip or 0
		knocks += r.events.Knock or 0
		timeouts += r.events.Timeout or 0
	end
	local out = { w1 = w1 / n, w2 = w2 / n, none = none, avg = tsum / n, min = tmin, max = tmax,
		splats = splats / n, pops = pops / n, knocks = knocks / n, timeouts = timeouts / n, splatMatches = splatMatches / n }
	print(string.format("  side1 %.0f%% side2 %.0f%% unfinished %d | avg %.1fs (%.0f-%.0f) | per match: splats %.2f pops %.2f knocks %.2f timeouts %.2f",
		out.w1 * 100, out.w2 * 100, none, out.avg, tmin, tmax, out.splats, out.pops, out.knocks, out.timeouts))
	return out
end

test("symmetry: equal bots ~50/50 over 200 matches, length 1-2 min", function()
	local p = Bot.params(0.5)
	local r = series(p, p, 200, 1000)
	expect(r.none == 0, "every match finished")
	expect(r.w1 >= 0.40 and r.w1 <= 0.60, "side 1 win rate " .. r.w1)
	expect(r.avg >= 60 and r.avg <= 120, "average match length " .. r.avg)
	expect(r.knocks <= 8, "knocks per match " .. r.knocks)
	print(string.format("  matches with a splat: %.0f%%", r.splatMatches * 100))
	expect(r.splatMatches >= 0.2, "bots overshoot into a splat now and then: " .. r.splatMatches)
end)

test("default bot vs default bot also finishes in 1-2 min", function()
	local p = Bot.params(Config.Bot.StartSkill)
	local r = series(p, p, 60, 5000)
	expect(r.none == 0, "finished")
	expect(r.avg >= 60 and r.avg <= 120, "average " .. r.avg)
end)
