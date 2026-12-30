--!strict
-- Bots through Sim: beginner, skill ladder, beginner win rate. Prints the numbers.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Bot = require(Shared.Duel.Bot)
local Config = require(Shared.Config)

local function series(pA, pB, n, seed0)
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
		pops += r.events.Unhook_grip or 0
		knocks += r.events.Knock or 0
		timeouts += r.events.Timeout or 0
	end
	local out = { w1 = w1 / n, w2 = w2 / n, none = none, avg = tsum / n, min = tmin, max = tmax,
		splats = splats / n, pops = pops / n, knocks = knocks / n, timeouts = timeouts / n }
	print(string.format("  side1 %.0f%% side2 %.0f%% unfinished %d | avg %.1fs (%.0f-%.0f) | per match: splats %.2f pops %.2f knocks %.2f timeouts %.2f",
		out.w1 * 100, out.w2 * 100, none, out.avg, tmin, tmax, out.splats, out.pops, out.knocks, out.timeouts))
	return out
end

local function beginnerRate(skill, n, seed)
	local b, d = Bot.beginner(), Bot.params(skill)
	local r1 = series(b, d, n // 2, seed)
	local r2 = series(d, b, n // 2, seed + 500)
	return (r1.w1 + r2.w2) / 2
end

test("a simulated beginner wins ~65% against the default bot", function()
	local rate = beginnerRate(Config.Bot.StartSkill, 200, 9000)
	print(string.format("  beginner win rate vs default bot (skill %.2f): %.0f%%", Config.Bot.StartSkill, rate * 100))
	expect(rate >= 0.55 and rate <= 0.75, "beginner win rate " .. rate)
end)

test("the skill curve is smooth: ~90% at skill 0 down to ~10% at 1", function()
	local r0 = beginnerRate(0, 80, 11000)
	local r1 = beginnerRate(1, 80, 12000)
	print(string.format("  beginner win rate: skill 0 %.0f%%, skill 1 %.0f%%", r0 * 100, r1 * 100))
	expect(r0 >= 0.8, "skill 0: " .. r0)
	expect(r1 <= 0.22, "skill 1: " .. r1)
	-- one result moves skill by at most StepDown; the curve's average slope keeps that under ~5 points
	local slope = (r0 - r1) * Config.Bot.StepDown
	expect(slope <= 0.06, "points per step " .. slope)
end)
