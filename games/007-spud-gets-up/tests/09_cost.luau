--!strict
-- 09_cost: the cost of one sim step (advice 7: under 30 us), measured on this machine in busy scenes.
local RS = game:GetService("ReplicatedStorage")
local Fork = RS.Shared.Fork
local Sim = require(Fork.Sim)
local Course = require(Fork.Course)
local Tuning = require(Fork.Tuning)

local function measure(name: string, s: any, f: (number) -> (number, number, boolean)): number
	local steps = 24000
	local t0 = os.clock()
	for i = 1, steps // Tuning.InputEvery do
		local ax, ay, h = f(i)
		Sim.setInput(s, ax, ay, h)
		for _ = 1, Tuning.InputEvery do
			Sim.step(s)
		end
	end
	local us = (os.clock() - t0) / steps * 1e6
	print(string.format("[cost] %s: %.2f us per step (%.3f ms per 60 Hz frame at 4 steps)", name, us, us * 4 / 1000))
	return us
end

test("one step costs under 30 us in busy scenes (contacts, the dig, a cake)", function()
	local c = Course.get("test")
	local worst = 0
	-- the cake phase: pinned chair, fork scraping the table and the cake
	worst = math.max(worst, measure("cake table", Sim.new(c, { mode = "pinned" }), function(i)
		return 3 + (i % 40) * 0.12, 0.3 + (i % 9) * 0.1, false
	end))
	-- the chimney: free chair between two walls, HOLD toggling
	local chim = table.clone(c)
	chim.chair, chim.aim = { x = 69.5, y = 6.9 }, { x = 3, y = 0 }
	worst = math.max(worst, measure("chimney", Sim.new(chim), function(i)
		return if (i // 30) % 2 == 0 then 3.4 else -3.4, -1 + (i % 30) * 0.2, (i % 20) > 5
	end))
	-- a vault along the floor with the shaft over the table corner
	local flat = table.clone(c)
	flat.chair, flat.aim = { x = 12, y = 2.9 }, { x = 4, y = -2.6 }
	worst = math.max(worst, measure("flat vaults", Sim.new(flat), function(i)
		return 5 - (i % 40) * 0.2, -2.6 - (i % 40) * 0.1, (i % 40) > 2
	end))
	expect(worst < 30, string.format("a step costs %.1f us", worst))
end)
