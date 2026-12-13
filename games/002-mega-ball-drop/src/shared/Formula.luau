--!strict
--[[
	Formula rev 4: pure payout, cost and training maths (owner: gameplay-engineer; gdd §5-§13, contract §1, §10).
	Numbers from Config. Every result that becomes Tickets is a whole number.

	Formula.binMult(bin, binPowerLevel?): number      bin x BinPower (the label on each bin)
	Formula.binPower(level): number                   1 + 0.25 (level - 1)
	Formula.mult(c): number                           floor x 2^rings x weight x split x Supersize x FEVER x friends
	                                                  x boost (x2 Tickets, VIP, invite bonus; rev 7)
	Formula.ballPay(c): number                        floor((BallValue + pts PegValue) x bin x BinPower x mult(c))
	                                                  rev 8: pts = element points (default hits); mult adds the
	                                                  home ring (x HomeRing.Mult) and Comet (x1.5)
	  c = { ballValue, pegValue, hits, bin, binPower (LEVEL), floor, rings?, weight?, split?, supersize?, fever?, friendPct?, boost? }
	Formula.jackpotPay(c): number                     as ballPay with Jackpot (1000) instead of the bin
	Formula.pegPts(c): number                         one hit at weight 1 with no rings and no split (the tally step)
	Formula.splitMult(hits): number                   2^min(SplitMax, hits)
	Formula.jackpotP(S, mult?): number                min(cap, Per x S x mult); Cap, or CapBoosted when mult > 1 (rev 9:
	                                                  S = the running sum of Formula.ringCount over the drop's balls)
	Formula.ringCount(rings, home?): number           rings + (HomeRing.Count - 1) if the home ring was threaded
	Formula.weights(N, M?): { number }                M = min(N, Reps) weights summing to N
	Formula.releaseT(M, i) / gapAfter(M, i) / pourGap2(M)   the pour schedule (owner patch 3: <= 6 s for 75)
	Formula.balls(strength): number                   L + floor(L^2 / 40)
	Formula.walkSpeed(speed): number                  min(56, 16 + (L - 1)) to L 11, then + 0.5 / level
	Formula.xpNeed(level): number                     floor(20 L^1.15)
	Formula.strengthXp(studs, N): number              studs x min(3, 1 + 0.01 (N - 1))
	Formula.cost(id, level): number?                  level -> level + 1; nil at max or unknown
	Formula.buyMax(id, level, balance, count?): (levels, cost)   up to `count` levels affordable in order
	Formula.ringReach(level): number                  0.4 (level - 1) studs
	Formula.afkXp(topY, S): number                    max(2, topY / 40) x bonus(S) per second
	Formula.hypeGain(M): number                       min(5, 1 + floor(M / 6))
	Formula.supersizeCost(S): number                  Base x 5^S, or math.huge = MAX (past Pay.BalanceCap)
	Formula.supersizeMaxed(S): boolean       Formula.bonus(S): number   1 + 0.5 S
	Formula.floorReward(k): number                    FirstVisit.Share x Floors[k].Cost (0 for floor 1)
	Formula.floorCost(k): number?                     Tickets to buy floor k (rev 8)
	Formula.legacyTopFloor(speed): number             rev 4-7 Speed unlocks (migration only)
	Formula.sink(v): number                           clamp for int64 sinks (IntValues, ODS); never for the balance
]]

local Config = require(script.Parent.Config)

local Formula = {}

export type PayCtx = {
	ballValue: number,
	pegValue: number,
	hits: number,
	bin: number,
	binPower: number,
	floor: number,
	rings: number?,
	weight: number?,
	split: boolean?,
	supersize: number?,
	fever: number?,
	friendPct: number?,
	boost: number?,
	pts: number?, -- rev 8: element points (default hits)
	home: boolean?, -- rev 8: the home ring was threaded (x HomeRing.Mult)
	comet: boolean?, -- rev 8: a Comet Peg (x Elements.CometPeg.Mult)
}

function Formula.binPower(level: number): number
	return 1 + Config.Pay.BinPowerStep * (math.max(1, level) - 1)
end

function Formula.binMult(bin: number, binPowerLevel: number?): number
	local b = Config.Bins.Mult[bin] or 0
	if binPowerLevel then
		b *= Formula.binPower(binPowerLevel)
	end
	return b
end

function Formula.splitMult(hits: number): number
	return 2 ^ math.min(Config.Pay.SplitMax, math.max(0, hits))
end

function Formula.bonus(S: number?): number
	return 1 + Config.Supersize.Bonus * (S or 0)
end

function Formula.mult(c: PayCtx): number
	local f = Config.Floors[c.floor]
	local m = if f then f.Mult else 1
	m *= 2 ^ math.max(0, c.rings or 0) -- owner patch 3: every ring DOUBLES the ball (x2, x4 ... x1024)
	if c.home then
		m *= Config.HomeRing.Mult
	end
	if c.comet then
		m *= Config.Elements.CometPeg.Mult
	end
	m *= c.weight or 1
	if c.split then
		m *= Formula.splitMult(c.hits)
	end
	m *= Formula.bonus(c.supersize)
	m *= c.fever or 1
	m *= 1 + (c.friendPct or 0) / 100
	m *= c.boost or 1
	return m
end

function Formula.ballPay(c: PayCtx): number
	local base = c.ballValue + (c.pts or c.hits) * c.pegValue
	return math.floor(base * (Config.Bins.Mult[c.bin] or 0) * Formula.binPower(c.binPower) * Formula.mult(c))
end

function Formula.jackpotPay(c: PayCtx): number
	local base = c.ballValue + (c.pts or c.hits) * c.pegValue
	return math.floor(base * Config.Pay.Jackpot * Formula.binPower(c.binPower) * Formula.mult(c))
end

function Formula.pegPts(c: PayCtx): number
	local f = Config.Floors[c.floor]
	local m = (if f then f.Mult else 1) * Formula.bonus(c.supersize) * (c.fever or 1) * (1 + (c.friendPct or 0) / 100)
		* (c.boost or 1)
	return c.pegValue * m
end

-- rev 9: one ball's share of the jackpot sum S (the home ring counts HomeRing.Count rings)
function Formula.ringCount(rings: number, home: boolean?): number
	if rings <= 0 then
		return 0
	end
	return rings + (if home then Config.HomeRing.Count - 1 else 0)
end

function Formula.jackpotP(n: number, mult: number?): number
	local J = Config.Jackpot
	if n <= 0 then
		return 0
	end
	local mm = mult or 1
	return math.min(if mm > 1 then J.CapBoosted else J.Cap, J.Per * n * mm)
end

-- owner patch 3: the release schedule of a pour of M balls. Ball i (1-based) leaves releaseT(M, i) s after the first:
-- Pour.Gap for the first GapFirst, then the gap that ends the pour by MaxPourTime (>= GapMin).
function Formula.pourGap2(M: number): number
	local P = Config.Pour
	if M <= P.GapFirst then
		return P.Gap
	end
	return math.max(P.GapMin, (P.MaxPourTime - P.GapFirst * P.Gap) / (M - P.GapFirst))
end

function Formula.releaseT(M: number, i: number): number
	local P = Config.Pour
	return (math.min(i, P.GapFirst) - 1) * P.Gap + math.max(0, i - P.GapFirst) * Formula.pourGap2(M)
end

-- the gap after ball i of M (before ball i + 1)
function Formula.gapAfter(M: number, i: number): number
	return if i < Config.Pour.GapFirst then Config.Pour.Gap else Formula.pourGap2(M)
end

function Formula.weights(N: number, M: number?): { number }
	N = math.max(0, math.floor(N))
	local m = math.min(N, M or Config.Pour.Reps)
	local out = table.create(m)
	if m <= 0 then
		return out
	end
	local each = N // m
	local extra = N - each * m
	for i = 1, m do
		out[i] = each + (if i <= extra then 1 else 0)
	end
	return out
end

function Formula.balls(strength: number): number
	local L = math.max(1, math.floor(strength))
	return L + (L * L) // Config.Training.BallsDiv
end

function Formula.walkSpeed(speed: number): number
	local T = Config.Training
	local L = math.max(1, speed)
	local w = T.WalkBase + T.WalkPer * (math.min(L, T.WalkKnee) - 1) + T.WalkPer2 * math.max(0, L - T.WalkKnee)
	return math.min(T.WalkMax, w)
end

-- owner 2026-12-13: the equipped cosmetics' Ticket multiplier (Config.CosmeticMult; unknown / nil = x1)
function Formula.cosmeticMult(skin: string?, trail: string?, shape: string?): number
	local M = Config.CosmeticMult or {}
	local m = 1
	for _, id in { skin, trail, shape } do
		if type(id) == "string" then
			m *= tonumber(M[id]) or 1
		end
	end
	return m
end

function Formula.xpNeed(level: number): number
	local T = Config.Training
	local early = T.XpEarly and T.XpEarly[level]
	if early then
		return early
	end
	return math.floor(T.XpBase * math.max(1, level) ^ T.XpExp)
end

function Formula.strengthXp(studs: number, N: number): number
	local T = Config.Training
	return studs * math.min(T.StrengthXpMax, 1 + T.StrengthPerBall * (math.max(1, N) - 1))
end

function Formula.cost(id: string, level: number): number?
	local u = (Config.Upgrades :: any)[id]
	if type(u) ~= "table" or u.Base == nil then
		return nil
	end
	if level >= u.Max then
		return nil
	end
	return math.floor(u.Base * u.Growth ^ (level - 1) + 0.5)
end

function Formula.buyMax(id: string, level: number, balance: number, count: number?): (number, number)
	local levels, total = 0, 0
	local lim = count or math.huge
	while levels < lim do
		local c = Formula.cost(id, level + levels)
		if c == nil or total + c > balance then
			break
		end
		total += c
		levels += 1
	end
	return levels, total
end

function Formula.ringReach(level: number): number
	return Config.Rings.ReachStep * (math.max(1, level) - 1)
end

function Formula.afkXp(topY: number, S: number?): number
	local St = Config.Stations
	return math.max(St.XpMin, topY / St.XpDiv) * Formula.bonus(S)
end

function Formula.hypeGain(M: number): number
	local H = Config.Hype
	return math.min(H.MaxPerDrop, H.PerDrop + math.max(0, M) // H.PerReps)
end

function Formula.supersizeCost(S: number): number
	local Su = Config.Supersize
	local s = if S == S then math.max(0, math.floor(S)) else 0
	local c = Su.Base * Su.Growth ^ s -- unlimited tiers, x5 per tier in doubles (no clamp: only the int64 sinks clamp)
	if c ~= c or c > Config.Pay.BalanceCap then
		return math.huge -- MAX: unreachable (the balance never passes BalanceCap)
	end
	return c
end

function Formula.supersizeMaxed(S: number): boolean
	return Formula.supersizeCost(S) == math.huge
end

function Formula.floorReward(k: number): number
	local f = Config.Floors[k]
	if not f or k < 2 then
		return 0
	end
	return math.floor(Config.FirstVisit.Share * f.Cost)
end

function Formula.floorCost(k: number): number?
	local f = Config.Floors[k]
	return if f then f.Cost else nil
end

-- rev 4-7 only: the highest floor a Speed level unlocked (the rev 5 migration)
function Formula.legacyTopFloor(speed: number): number
	local top = 1
	for k, need in Config.LegacyFloorSpeed do
		if speed >= need then
			top = k
		end
	end
	return top
end

function Formula.sink(v: number): number
	return math.clamp(math.floor(v), 0, Config.Pay.SinkMax)
end

return Formula
