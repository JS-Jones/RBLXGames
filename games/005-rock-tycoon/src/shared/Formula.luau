--!strict
--[[
	Formula: pure economy maths (owner: gameplay-engineer; contract §2, §5; GDD §5-§7). Numbers from Config. No services.

	Formula.derive(pads: { [id]: boolean }, passes?): Derived   folds every owned pad's effect (contract §4.2):
		{ pickaxe, swing, pack, walk, tank, furnace, smelt, mold, platform, gates = { [slot]: mult }, gateList = { number }
		  (8 entries, 1 = not owned), pegRate, rows, types = { string }, typeSet = { [el]: true }, bins, binValues,
		  binBoost, areas = { [area]: boolean }, producers = { string }, autobelt }
	Formula.board(d): Board                     { rows, bins, types = typeSet } for Layout.build
	Formula.visible(pads, id, drops): boolean    not owned, needs owned, needsDrop, area pads after the rest of the stage
	Formula.visibleList(pads, drops): { string } in Config.Pads order
	Formula.hits(tier, pickaxe): number          swings per rock: ceil(hits x max(MinHits, 1 - HitDrop x levels above))
	Formula.canMine(tier, pickaxe): boolean
	Formula.ballValue(kind, rich?): number       starter / rock / elemental base value (x2 for a Rich Rocks rock)
	Formula.weights(N, M): { number }            M weights summing to N (the first N mod M get +1)
	Formula.groups(runs, M): { { w, vSum, kind } }   runs = { { k, v, n } } oldest first -> M reps (w balls each)
	Formula.repPay(c): number                    floor(vSum x boardMult x binBoost x goldHour x boost); c = { vSum, pegRate,
	                                             pts, bin, binBoost, comet?, portal?, vortex?, jackpot?, goldHour?, boost }
	Formula.boardMult(pegRate, pts, bin, flags): number   (1 + pegRate x pts) x (jackpot ? 100 : bin) x comet x portal x vortex
	Formula.pegPop(vSum, pegRate, boost): number one point at a rep (the tally step)
	Formula.kindIndex(kind): number              Config.BallKinds index (Wire)
	Formula.runsCount(runs) / runsValue(runs): number
	Formula.addRun(runs, k, v, n)                appends, merging with the last run when kind and value match
	Formula.takeRuns(runs, n): runs              removes the oldest n balls (in place), returns them as runs
	Formula.padDesc(id, desc): string            fills a row pad's "Row %d of 16: +%d pegs" (row, pegs in that row:
	                                             11 on odd rows, 10 on even); any other pad's desc unchanged
]]

local Config = require(script.Parent.Config)

local Formula = {}

export type Run = { k: string, v: number, n: number }

local KIND_INDEX: { [string]: number } = {}
for i, k in Config.BallKinds do
	KIND_INDEX[k] = i
end

function Formula.kindIndex(kind: string): number
	return KIND_INDEX[kind] or 1
end

function Formula.derive(pads: { [string]: any }, passes: { [string]: boolean }?): any
	local B = Config.Base
	local d: any = {
		pickaxe = 0, swing = 0, pack = B.pack, walk = B.walk, tank = B.tank, furnace = false, smelt = 0, mold = B.mold,
		platform = B.platform, gates = {}, pegRate = B.pegRate, rows = B.rows, types = {}, typeSet = {}, bins = B.bins,
		binBoost = B.binBoost, areas = {}, producers = {}, autobelt = false,
	}
	for area, a in Config.Areas do
		d.areas[area] = a.open == true
	end
	for _, p in Config.Pads do
		if not pads[p.id] then
			continue
		end
		local e = p.effect
		if e.pickaxe then
			d.pickaxe = math.max(d.pickaxe, e.pickaxe)
		end
		if e.tank then
			d.tank = math.max(d.tank, e.tank)
		end
		if e.furnace then
			d.furnace = true
			d.smelt = if d.smelt > 0 then math.min(d.smelt, e.furnace) else e.furnace
		end
		if e.smelt then
			d.smelt = if d.smelt > 0 then math.min(d.smelt, e.smelt) else e.smelt
		end
		if e.gate then
			d.gates[e.gate] = Config.Gates[e.gate]
		end
		if e.pack then
			d.pack = math.max(d.pack, e.pack)
		end
		if e.rows then
			d.rows = math.max(d.rows, e.rows)
		end
		if e.pegRate then
			d.pegRate = math.max(d.pegRate, e.pegRate)
		end
		if e.bins then
			d.bins = math.max(d.bins, e.bins)
		end
		if e.boost then
			d.binBoost = math.max(d.binBoost, e.boost)
		end
		if e.type then
			d.typeSet[e.type] = true
		end
		if e.walk then
			d.walk = math.max(d.walk, e.walk)
		end
		if e.platform then
			d.platform = math.max(d.platform, e.platform)
		end
		if e.area then
			d.areas[e.area] = true
		end
		if e.mold then
			d.mold = math.max(d.mold, e.mold)
		end
		if e.autobelt then
			d.autobelt = true
		end
		if e.producer then
			table.insert(d.producers, e.producer)
		end
	end
	if passes then
		if passes.BigBackpack then
			d.pack *= 2
		end
		if passes.FastFurnace and d.smelt > 0 then
			d.smelt /= 2
		end
		if passes.AutoCarry then
			d.autobelt = true
		end
	end
	local pick = Config.Pickaxes[d.pickaxe]
	d.swing = if pick then pick.swing else 0
	if passes and passes.GoldenPickaxe and d.swing > 0 then
		d.swing *= 0.7
	end
	for el in d.typeSet do
		table.insert(d.types, el)
	end
	table.sort(d.types)
	d.gateList = {}
	for i = 1, #Config.Gates do
		d.gateList[i] = d.gates[i] or 1
	end
	d.binValues = Config.Bins.Values[d.bins]
	return d
end

function Formula.board(d: any): any
	return { rows = d.rows, bins = d.bins, types = d.typeSet }
end

local function stageOthersOwned(pads: { [string]: any }, stage: number, except: string): boolean
	for _, p in Config.Pads do
		if p.stage == stage and p.id ~= except and not pads[p.id] then
			return false
		end
	end
	return true
end

function Formula.visible(pads: { [string]: any }, id: string, drops: number): boolean
	local p = Config.PadById[id]
	if not p or pads[id] then
		return false
	end
	if p.needsDrop and drops < 1 then
		return false
	end
	for _, n in p.needs do
		if not pads[n] then
			return false
		end
	end
	if p.area and not stageOthersOwned(pads, p.stage, id) then
		return false
	end
	return true
end

function Formula.visibleList(pads: { [string]: any }, drops: number): { string }
	local out = {}
	for _, p in Config.Pads do
		if Formula.visible(pads, p.id, drops) then
			table.insert(out, p.id)
		end
	end
	return out
end

function Formula.canMine(tier: string, pickaxe: number): boolean
	local r = Config.Rocks[tier]
	return r ~= nil and pickaxe >= r.n
end

function Formula.hits(tier: string, pickaxe: number): number
	local r = Config.Rocks[tier]
	if not r then
		return math.huge
	end
	local M = Config.Mine
	return math.max(1, math.ceil(r.hits * math.max(M.MinHits, 1 - M.HitDrop * math.max(0, pickaxe - r.n)) - 1e-9))
end

function Formula.ballValue(kind: string, rich: boolean?): number
	local v = 0
	if kind == "starter" then
		v = Config.Starter.Value
	elseif Config.Rocks[kind] then
		v = Config.Rocks[kind].value
	elseif Config.Elementals[kind] then
		v = Config.Elementals[kind].value
	end
	return if rich then v * 2 else v
end

function Formula.weights(N: number, M: number): { number }
	local m = math.max(1, math.min(N, M))
	local base = N // m
	local extra = N % m
	local w = table.create(m, base)
	for i = 1, extra do
		w[i] += 1
	end
	return w
end

function Formula.runsCount(runs: { Run }): number
	local n = 0
	for _, r in runs do
		n += r.n
	end
	return n
end

function Formula.runsValue(runs: { Run }): number
	local v = 0
	for _, r in runs do
		v += r.v * r.n
	end
	return v
end

function Formula.addRun(runs: { Run }, k: string, v: number, n: number)
	if n <= 0 then
		return
	end
	local last = runs[#runs]
	if last and last.k == k and last.v == v then
		last.n += n
	else
		table.insert(runs, { k = k, v = v, n = n })
	end
end

function Formula.takeRuns(runs: { Run }, n: number): { Run }
	local out: { Run } = {}
	local left = n
	while left > 0 and #runs > 0 do
		local r = runs[1]
		local take = math.min(left, r.n)
		Formula.addRun(out, r.k, r.v, take)
		r.n -= take
		left -= take
		if r.n <= 0 then
			table.remove(runs, 1)
		end
	end
	return out
end

function Formula.groups(runs: { Run }, M: number): { { w: number, vSum: number, kind: string } }
	local N = Formula.runsCount(runs)
	if N <= 0 then
		return {}
	end
	local copy: { Run } = {}
	for _, r in runs do
		table.insert(copy, { k = r.k, v = r.v, n = r.n })
	end
	local out = {}
	for _, w in Formula.weights(N, M) do
		local part = Formula.takeRuns(copy, w)
		local best = 1
		for _, r in part do
			best = math.max(best, Formula.kindIndex(r.k))
		end
		table.insert(out, { w = w, vSum = Formula.runsValue(part), kind = Config.BallKinds[best] })
	end
	return out
end

function Formula.pegPop(vSum: number, pegRate: number, boost: number): number
	return vSum * pegRate * boost
end

-- one ball path's multiplier on the board (no V, no boosts): (1 + pegRate x pts) x bin (x100 in the cup) x comet x
-- portal x vortex. Shared by the pay, the best lane and the pacing measurements.
function Formula.boardMult(pegRate: number, pts: number, bin: number, flags: any): number
	local E = Config.Elements
	local b = if flags.jackpot then Config.Bins.Jackpot else bin
	local m = (1 + pegRate * pts) * b
	if flags.comet then
		m *= E.CometPeg.Mult
	end
	if flags.portal then
		m *= E.Portal.Mult
	end
	if flags.vortex then
		m *= E.Vortex.Mult
	end
	return m
end

function Formula.repPay(c: any): number
	local gold = if c.goldHour then 2 else 1
	local v = c.vSum * Formula.boardMult(c.pegRate, c.pts, c.bin, c) * (c.binBoost or 1) * gold * (c.boost or 1)
	if v ~= v or v == math.huge then
		return 0
	end
	return math.floor(math.max(0, v))
end

function Formula.padDesc(id: string, desc: string): string
	local def = Config.PadById[id]
	local rows = def and def.effect.rows
	if type(rows) ~= "number" or not string.find(desc, "%%d") then
		return desc
	end
	local ok, out = pcall(string.format, desc, rows, if rows % 2 == 1 then 11 else 10)
	return if ok then out else desc
end

return Formula
