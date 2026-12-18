--!strict
--[[
	Sim/Batch: pure batch measurements on the drop sim (owner: gameplay-engineer; contract §2.6, §9). No services.
	"Pay" here is per unit of ball value V with no boosts: Σ over the ball and its Splitter child of Formula.boardMult
	((1 + pegRate x pts) x bin value (x100 in the cup) x Comet x Portal x Vortex). Release times spread per seed (cup). Bin Boost and every other multiplier are outside the board.

	Batch.drops(n, o): Stats      n balls. o = { board, x? (nil = uniform over the drop range), seed?, pegRate? (0.1) }
		-> { n, avgPay, avgBin, avgPts, avgHits, hitsPerRow, binHist, jackpotRate (cup), portals, vortexes, children, comets, avgFall, p95Fall,
		     maxFall, avgEvents, p99Events, maxEvents, nudges, settles, outs, msPerBall }
	Batch.lanes(board, perLane?, pegRate?): { means = { number }, bins = { number }, best = number, bestX = number,
		unaimed = number, ms = number }   Config.Lanes lanes; fixed seeds and x per lane (deterministic: a cache key
		is just Layout.key); `unaimed` = the mean over all lanes (equal widths = a uniform drop x)
	Batch.ball(layout, x, seed, pegRate): (pay, path, child?)   one ball and its child
]]

local Config = require(script.Parent.Parent.Config)
local Layout = require(script.Parent.Parent.Layout)
local Sim = require(script.Parent)

local Batch = {}

local Formula = require(script.Parent.Parent.Formula)

local function payOf(layout: any, path: any, pegRate: number): number
	return Formula.boardMult(pegRate, path.pts, layout.Bins[path.bin].value, path)
end

-- a spread of release times per seed, so the drifting cup (15 bins) is sampled over its whole sweep
local function t0Of(seed: number): number
	return (seed % 1009) * 0.0731
end

function Batch.ball(layout: any, x: number, seed: number, pegRate: number): (number, any, any)
	local t0 = t0Of(seed)
	local path = Sim.drop(layout, Config, { x = x, t0 = t0, seed = seed })
	local pay = payOf(layout, path, pegRate)
	local child = nil
	if path.split then
		child = Sim.drop(layout, Config, { x = x, t0 = t0, seed = seed + 7919, from = path.split })
		pay += payOf(layout, child, pegRate)
	end
	return pay, path, child
end

local function pct(list: { number }, q: number): number
	if #list == 0 then
		return 0
	end
	table.sort(list)
	return list[math.clamp(math.ceil(#list * q), 1, #list)]
end

function Batch.drops(n: number, o: any): any
	local layout = Layout.build(o.board)
	local pegRate = o.pegRate or 0.1
	local rng = Random.new(o.seed or 1)
	local D = Config.Drop
	local hist = table.create(layout.bins, 0)
	local falls, evs = {}, {}
	local s = { n = n, avgPay = 0, avgBin = 0, avgPts = 0, avgHits = 0, jackpotRate = 0, children = 0, comets = 0, portals = 0, vortexes = 0,
		nudges = 0, settles = 0, outs = 0, avgEvents = 0 }
	local t0 = os.clock()
	for i = 1, n do
		local x = o.x or (D.XMin + rng:NextNumber() * (D.XMax - D.XMin))
		local pay, path, child = Batch.ball(layout, x, (o.seed or 1) * 100003 + i, pegRate)
		s.avgPay += pay
		for _, p in { path, child } do
			if p then
				hist[p.bin] += 1
				s.avgBin += layout.Bins[p.bin].value
				if p.jackpot then
					s.jackpotRate += 1
				end
				s.portals += if p.portal then 1 else 0
				s.vortexes += if p.vortex then 1 else 0
				s.nudges += p.nudges
				s.settles += if p.settled then 1 else 0
				s.outs += if p.out then 1 else 0
				s.comets += if p.comet then 1 else 0
			end
		end
		s.children += if child then 1 else 0
		s.avgPts += path.pts
		s.avgHits += path.hits
		table.insert(falls, path.landT)
		table.insert(evs, #path.events)
		s.avgEvents += #path.events
	end
	s.msPerBall = (os.clock() - t0) * 1000 / n
	for _, k in { "avgPay", "avgBin", "avgPts", "avgHits", "jackpotRate", "avgEvents" } do
		s[k] /= n
	end
	s.hitsPerRow = s.avgHits / layout.rows
	s.binHist = hist
	local sum = 0
	for _, f in falls do
		sum += f
	end
	s.avgFall = sum / n
	s.p95Fall = pct(falls, 0.95)
	s.maxFall = pct(falls, 1)
	s.p99Events = pct(evs, 0.99)
	s.maxEvents = pct(evs, 1)
	return s
end

function Batch.lanes(board: any, perLane: number?, pegRate: number?): any
	local layout = Layout.build(board)
	local L = Config.Lanes
	local per = perLane or L.PerLane
	local rate = pegRate or 0.1
	local means, bins = table.create(L.Count, 0), table.create(L.Count, 0)
	local t0 = os.clock()
	for i = 1, L.Count do
		local x0 = L.From + L.Width * (i - 1)
		for j = 1, per do
			local x = x0 + L.Width * (j - 0.5) / per
			local pay, path, child = Batch.ball(layout, x, i * 100000 + j, rate)
			means[i] += pay
			bins[i] += layout.Bins[path.bin].value + (if child then layout.Bins[child.bin].value else 0)
		end
		means[i] /= per
		bins[i] /= per
	end
	local best, sum = 1, 0
	for i = 1, L.Count do
		sum += means[i]
		if means[i] > means[best] then
			best = i
		end
	end
	return {
		means = means,
		bins = bins,
		best = best,
		bestX = L.From + L.Width * (best - 0.5),
		unaimed = sum / L.Count,
		ms = (os.clock() - t0) * 1000,
	}
end

return Batch
