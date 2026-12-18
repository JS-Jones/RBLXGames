--!strict
-- 15_ge_board_rows_tall (gameplay-engineer, 4A step 1): MEASURE pegs-only boards, rows 14..16 of 3..16 (split in 3 files for the
-- 300 s task limit, QA M-3) (5 bins), uniform x: hits and
-- points per row, falls, events, stuck balls. Prints one "MEASURE {json}" line per state (economy.py inputs).
local RS = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local Batch = require(RS.Shared.Sim.Batch) :: any

test("rows 14..16: hits per row, falls, settles", function()
	for rows = 14, 16 do
		local s = Batch.drops(500, { board = { rows = rows, bins = 5, types = {} }, seed = rows })
		print("MEASURE " .. HttpService:JSONEncode({ set = "rows", rows = rows, bins = 5, hitsPerRow = s.hitsPerRow,
			avgPts = s.avgPts, avgBin = s.avgBin, avgFall = s.avgFall, p95Fall = s.p95Fall, maxFall = s.maxFall,
			p99Events = s.p99Events, maxEvents = s.maxEvents, nudges = s.nudges, settles = s.settles, outs = s.outs,
			msPerBall = s.msPerBall }))
		expect(s.outs == 0, "outs at rows " .. rows)
		expect(s.settles <= 500 / 200, ("settles %d at rows %d"):format(s.settles, rows))
		expect(s.p95Fall <= 15, ("p95 fall %.1f at rows %d"):format(s.p95Fall, rows))
		expect(s.maxEvents <= 200, ("max events %d at rows %d"):format(s.maxEvents, rows))
	end
end)
