--!strict
-- 12_ge_arrive (gameplay-engineer): measures Config.Fall.Arrive (mean s from release to each ring, top ring first).
local RS = game:GetService("ReplicatedStorage")
local Batch = require(RS.Shared.Sim.Batch)

test("arrive table (for Config.Fall.Arrive)", function()
	for floor = 6, 10 do
		print(("F%d { %s }"):format(floor, table.concat(Batch.measureArrive(floor, 80), ", ")))
	end
end)
