--!strict
-- 11_ge_twist (gameplay-engineer): 4B-1 step 1, contract §11 test 4: timing the drop line pays (pure shared layer).
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.Shared.Config)
local Batch = require(RS.Shared.Sim.Batch)

-- n is limited by the Luau Execution time budget (about +-0.12 per floor at n = 24), so: mean >= 1.4, every floor >= 1.25.
test("twist: policy 'line' beats 'now' (mean >= 1.4x, each floor >= 1.25x; rail paused while pouring)", function()
	expect(Config.Pour.PauseRail, "the measured twist needs Config.Pour.PauseRail")
	local worst, sum, count = math.huge, 0, 0
	for _, floor in { 2, 4, 6, 8, 10 } do
		local n = 24
		local now = Batch.trips(n, { floor = floor, policy = "now", seed = floor })
		local line = Batch.trips(n, { floor = floor, policy = "line", seed = floor })
		local ratio = line.avgPayNoJackpot / math.max(1, now.avgPayNoJackpot)
		worst = math.min(worst, ratio)
		sum += ratio
		count += 1
		print(("F%d now rings %.2f pay %.0f | line rings %.2f lit %.2f wait %.1fs pay %.0f | ratio %.2f")
			:format(floor, now.avgRings, now.avgPayNoJackpot, line.avgRings, line.avgLineRings, line.avgWait, line.avgPayNoJackpot, ratio))
	end
	print(("mean %.2f, worst %.2f"):format(sum / count, worst))
	expect(sum / count >= 1.4, ("mean line/now %.2f < 1.4"):format(sum / count))
	expect(worst >= 1.25, ("worst line/now %.2f < 1.25"):format(worst))
end)
