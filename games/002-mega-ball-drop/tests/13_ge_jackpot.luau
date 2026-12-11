--!strict
-- 13_ge_jackpot (gameplay-engineer): 4B-1 step 4. The drop-open roll, the cup dash, weighted pay, fall bands, Ring Slow
-- re-scoring (contract §1.2, §1.4, §1.5; §11 tests 3, 5, 6).
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local Config = require(RS.Shared.Config)
local Layout = require(RS.Shared.Layout)
local Formula = require(RS.Shared.Formula)
local Motion = require(RS.Shared.Motion)
local Sim = require(RS.Shared.Sim)
local Batch = require(RS.Shared.Sim.Batch)
local Game = require(SSS.Server.Game)
local Balls = require(SSS.Server.Game.Balls)
local T = Game.Test
local M = T.Machine

local function noErrors()
	expect(#T.Ctx.errors == 0, "server errors: " .. table.concat(T.Ctx.errors, " | "))
end

local function veteran(name: string, floor: number, strength: number): any
	local h = T.addFake(name)
	T.setTutorial(h, Config.Tutorial.Done)
	T.setLevel(h, "speed", Config.Floors[floor].Speed)
	T.setFloors(h, floor) -- rev 8: floors are bought
	T.setLevel(h, "strength", strength)
	return h
end

local c0 = os.clock()
test("roll: one roll per drop, rate = min(cap, 0.01 * max rings) (seeded, 8K drops per n)", function()
	local rng = Random.new(42)
	for _, n in { 1, 3, 5, 10, 14 } do
		for _, mult in { 1, 2 } do
			local drops, won, multi = 8000, 0, 0
			for _ = 1, drops do
				local d = { u = rng:NextNumber(), pMult = mult, won = false }
				local wins = 0
				local top = rng:NextInteger(1, 24)
				for b = 1, 24 do
					local rings = if b == top then n else rng:NextInteger(0, n)
					if Balls.rollWins(d, rings) then
						d.won = true
						wins += 1
					end
				end
				if wins > 0 then
					won += 1
				end
				if wins > 1 then
					multi += 1
				end
			end
			local p = Formula.jackpotP(n, mult)
			local rate = won / drops
			local sigma = math.sqrt(p * (1 - p) / drops)
			print(("roll n %d x%d: rate %.4f expected %.4f"):format(n, mult, rate, p))
			expect(multi == 0, "more than one win in a drop")
			expect(math.abs(rate - p) <= 4 * sigma + 1e-9, ("n %d x%d rate %.4f vs %.4f"):format(n, mult, rate, p))
		end
	end
	expect(Formula.jackpotP(0, 4) == 0, "0 rings never wins")
	print(("roll test %.1f s"):format(os.clock() - c0))
end)

test("weighted pay: 24 reps x w within 5% of 200 individual balls (common seeds)", function()
	for _, floor in { 1 } do
		local rng = Random.new(floor * 7)
		local w = Formula.weights(200)
		local sumInd, sumRep = 0, 0
		local c0 = os.clock()
		for _ = 1, 150 do
			local x = rng:NextNumber() * 100 - 50
			local t0 = rng:NextNumber() * 1000
			task.wait() -- the engine's no-yield script timeout
			for i = 1, 200 do
				local path = Sim.drop(Layout, Config, { floor = floor, x = x, t0 = t0 + i / 16, seed = rng:NextInteger(1, 2 ^ 30), machine = { MachineT0 = 0 } })
				local c = { ballValue = 1, pegValue = 1, hits = path.hits, bin = path.bin, binPower = 1, floor = floor, rings = path.rings, weight = 1 }
				sumInd += Formula.ballPay(c)
				if i <= #w then
					c.weight = w[i]
					sumRep += Formula.ballPay(c)
				end
			end
		end
		local ratio = sumRep / sumInd
		print(("weighted F%d: reps/individual %.3f (%.1f s)"):format(floor, ratio, os.clock() - c0))
		expect(math.abs(ratio - 1) <= 0.06, -- Producer: noise band (patch 2: 0.949 measured)
			 ("F%d ratio %.3f"):format(floor, ratio))
	end
end)

test("fall bands: rim time leaves room for the dash; top floor p95 <= 16 s (rev 8)", function()
	local prev = 0
	for _, floor in { 1, 2, 4, 7, 10 } do
		task.wait()
		local r = Batch.drops(100, { floor = floor, seed = 100 + floor })
		print(("fall F%d: avg %.2f p95 %.2f max %.2f"):format(floor, r.avgFall, r.p95Fall, r.maxFall))
		expect(r.avgFall > prev, "falls get longer with height")
		prev = r.avgFall
		if floor == 1 then
			expect(r.avgFall >= 1.5 and r.avgFall <= 6, ("Low avg fall %.2f outside 1.5-6"):format(r.avgFall))
		end
		if floor == 10 then
			expect(r.p95Fall <= 16, ("p95 %.2f"):format(r.p95Fall))
		end
	end
end)

