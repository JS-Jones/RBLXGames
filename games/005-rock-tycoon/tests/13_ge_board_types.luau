--!strict
-- 13_ge_board_types (gameplay-engineer, 4A step 1): MEASURE what each element type adds on 16 rows / 15 bins (uniform x,
-- 800 balls, pegRate 0.2): points, Splitter children, Comet hits, fall times. Prints "MEASURE {json}".
local RS = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local Batch = require(RS.Shared.Sim.Batch) :: any

local ORDER = { "Bumper", "GoldPeg", "Spinner", "BouncePad", "Splitter", "CometPeg", "Portal", "Vortex" }

local function measure(set: string, types: any)
	local s = Batch.drops(800, { board = { rows = 16, bins = 15, types = types }, seed = 5, pegRate = 0.2 })
	print("MEASURE " .. HttpService:JSONEncode({ set = set, avgPts = s.avgPts, avgHits = s.avgHits, avgBin = s.avgBin,
		avgPay = s.avgPay, children = s.children / 800, comets = s.comets / 800, jackpotRate = s.jackpotRate,
		avgFall = s.avgFall, p95Fall = s.p95Fall, maxEvents = s.maxEvents, settles = s.settles, outs = s.outs, nudges = s.nudges }))
	expect(s.outs == 0 and s.settles <= 4, set .. ": outs / settles")
	expect(s.p95Fall <= 15 and s.maxEvents <= 200, set .. ": fall / events")
	task.wait()
end

test("pegs only, each type alone, then cumulative", function()
	measure("none", {})
	for _, el in ORDER do
		measure("only:" .. el, { [el] = true })
	end
	local cum = {}
	for _, el in ORDER do
		cum[el] = true
		measure("cum:" .. el, table.clone(cum))
	end
end)
