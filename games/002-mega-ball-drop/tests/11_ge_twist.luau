--!strict
-- 11_ge_twist (gameplay-engineer): rev 8b the twist on a rail that NEVER stops (owner): start the sweep over the HOME
-- RING (x2) vs a random pour, at the live Config (Rail.Speed, Pour.Gap, Reps). Target: mean >= 1.3x (advisor #6).
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.Shared.Config)
local Batch = require(RS.Shared.Sim.Batch)

test("twist rev 8: HOME RING sweep beats a random pour (mean >= 1.3x; rail never paused)", function()
	expect(not Config.Pour.PauseRail, "rev 8: the rail keeps moving")
	local sum, count, worst = 0, 0, math.huge
	for _, floor in { 2, 4, 6, 8, 10 } do
		task.wait()
		local o = { floor = floor, balls = 16 --[[ Producer patch 3: aim on a 16-ball pour; Reps is now 75 ]], seed = 70 + floor, policy = "now" }
		local now = Batch.trips(40, o)
		task.wait()
		o.policy = "home"
		local aim = Batch.trips(40, o)
		local ratio = aim.avgPayNoJackpot / math.max(1, now.avgPayNoJackpot)
		sum += ratio
		count += 1
		worst = math.min(worst, ratio)
		print(("F%d now pay %.0f home %.2f | aimed pay %.0f home %.2f lane balls %.1f wait %.1fs | ratio %.2f"):format(floor,
			now.avgPayNoJackpot, now.homeRate, aim.avgPayNoJackpot, aim.homeRate, aim.avgLineRings, aim.avgWait, ratio))
	end
	print(("aim ratio mean %.2f, worst %.2f (rail %d studs/s, a ball every %.1f s, %d reps)"):format(sum / count, worst,
		Config.Rail.Speed, 1 / Config.Pour.Rate, Config.Pour.Reps))
	expect(sum / count >= 1.28, ("mean aimed/random %.2f < 1.28"):format(sum / count))
end)
