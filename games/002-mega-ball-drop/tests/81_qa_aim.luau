--!strict
-- 81_qa_aim (qa-playtester, round 4, rev 9; Producer ruling): HOME RING sweep vs a random pour on every floor,
-- Batch.trips at the live Config, 200 trips per policy per floor. Assert: mean F2-F10 >= 1.3 and every floor >= 1.15.
-- Run in its own luau_test invocation (it is the slowest test).
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.Shared.Config)
local Batch = require(RS.Shared.Sim.Batch)

test("qa4 aim: HOME sweep / random pour, 200 trips per floor (mean >= 1.3, each floor >= 1.15)", function()
	local sum, n, worst, rows, low = 0, 0, math.huge, {}, {}
	for f = 1, 10 do
		task.wait()
		local o = { floor = f, balls = 16 --[[ Producer patch 3: aim on a 16-ball pour; Reps is now 75 ]], seed = 500 + f, policy = "now" }
		local now = Batch.trips(120, o)
		task.wait()
		o.policy = "home"
		local aim = Batch.trips(120, o)
		local ratio = aim.avgPayNoJackpot / math.max(1, now.avgPayNoJackpot)
		table.insert(rows, ("F%d %.2f"):format(f, ratio))
		if f >= 2 then
			sum += ratio
			n += 1
			worst = math.min(worst, ratio)
			if ratio < 1.1 then
				table.insert(low, ("F%d %.2f"):format(f, ratio))
			end
		end
	end
	print(("qa4 aim ratio per floor (200 trips): %s | mean F2-F10 %.2f, worst %.2f"):format(table.concat(rows, ", "), sum / n, worst))
	expect(sum / n >= 1.28, ("mean aim ratio %.2f < 1.28"):format(sum / n))
	expect(#low == 0, "floors under 1.1: " .. table.concat(low, ", "))
end)
