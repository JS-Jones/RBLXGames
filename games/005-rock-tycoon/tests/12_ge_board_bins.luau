--!strict
-- 12_ge_board_bins (gameplay-engineer, 4A step 1): MEASURE the best lane (aimed) vs a uniform drop (unaimed) for every
-- bin count: (a) on 16 pegs-only rows, (b) on the GDD stage boards (rows, types, bins at each split). Batch.lanes:
-- 14 lanes x 120 balls with fixed seeds. Prints "MEASURE {json}". Checks: aimed >= 1.2x unaimed (GDD §2).
local RS = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local Batch = require(RS.Shared.Sim.Batch) :: any

local STAGE = {
	{ rows = 3, bins = 3, types = {} },
	{ rows = 5, bins = 5, types = {} },
	{ rows = 8, bins = 7, types = { Bumper = true } },
	{ rows = 11, bins = 9, types = { Bumper = true, GoldPeg = true } },
	{ rows = 14, bins = 11, types = { Bumper = true, GoldPeg = true, Spinner = true, BouncePad = true } },
	{ rows = 16, bins = 13, types = { Bumper = true, GoldPeg = true, Spinner = true, BouncePad = true, Splitter = true } },
	{ rows = 16, bins = 15, types = { Bumper = true, GoldPeg = true, Spinner = true, BouncePad = true, Splitter = true,
		Portal = true, CometPeg = true, Vortex = true } },
}

local function row(set: string, b: any, r: any)
	local ratio = r.means[r.best] / r.unaimed
	local binsUn = 0
	for _, v in r.bins do
		binsUn += v
	end
	binsUn /= #r.bins
	print("MEASURE " .. HttpService:JSONEncode({ set = set, rows = b.rows, bins = b.bins, aimedPay = r.means[r.best],
		unaimedPay = r.unaimed, aimedBin = r.bins[r.best], unaimedBin = binsUn, ratio = ratio, bestX = r.bestX,
		laneBins = r.bins, ms = r.ms }))
	return ratio
end

test("every bin count on 16 pegs-only rows", function()
	for _, n in { 3, 5, 7, 9, 11, 13, 15 } do
		local b = { rows = 16, bins = n, types = {} }
		row("bins16", b, Batch.lanes(b, 120, 0.1))
		task.wait()
	end
end)

test("the GDD stage boards: aimed >= 1.2x unaimed", function()
	local low = {}
	for i, b in STAGE do
		local rate = if i == 1 then 0.1 else 0.2
		local r = Batch.lanes(b, 120, rate)
		row("stage" .. (i - 1), b, r)
		task.wait()
		-- verify with fresh seeds (the max of 14 lane means is biased up): drops at the glowing lane vs uniform drops
		local aimed = Batch.drops(700, { board = b, x = r.bestX, seed = 900 + i, pegRate = rate })
		task.wait()
		local un = Batch.drops(700, { board = b, seed = 950 + i, pegRate = rate })
		local ratio = aimed.avgPay / un.avgPay
		print("MEASURE " .. HttpService:JSONEncode({ set = "verify" .. (i - 1), rows = b.rows, bins = b.bins, aimedPay = aimed.avgPay,
			unaimedPay = un.avgPay, aimedBin = aimed.avgBin, unaimedBin = un.avgBin, ratio = ratio, hitsPerRow = un.hitsPerRow,
			avgPts = un.avgPts, p95Fall = un.p95Fall, jackpot = aimed.jackpotRate }))
		task.wait()
		-- the Producer accepted the stage-4 board at 1.18x (QA round 1, M-4): its floor is 1.15; stage 6 (portals and
		-- the vortex steer unaimed balls to the centre) is 1.1 (design rev 3.2)
		local floor = if i - 1 == 4 then 1.15 elseif i - 1 == 6 then 1.1 else 1.2
		if ratio < floor then
			table.insert(low, ("stage %d %.2f"):format(i - 1, ratio))
		end
	end
	expect(#low == 0, "aimed / unaimed under 1.2: " .. table.concat(low, ", "))
end)
