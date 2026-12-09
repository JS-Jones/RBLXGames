--!strict
--[[
	Formula: pure payout, cost and training maths (owner: gameplay-engineer; gdd §5-§8, §12). Numbers from Config.

	Formula.binMult(bin): number                      the Prize Bin multiplier (1..11)
	Formula.binPower(level): number                   1 + 0.2 * (level - 1)
	Formula.mult(c): number                           deck x Supersize x FEVER x friends (everything but bin/gold)
	Formula.ballPay(c): number                        a whole number:
		round((ballValue + hits * pegValue) * bin * binPower * deck * gold(x3) * supersize * fever * friends)
		c = { ballValue, pegValue, hits, bin, binPower (LEVEL), deck (index 1..3), gold, supersize (level)?,
		      fever (multiplier)?, friendPct? }
	Formula.jackpotPay(c): number                     rev 3: round((ballValue + hits * pegValue) * binPower * 1000
	                                                  * stackBonus(c.stack) * deck * supersize * fever * friends)
	                                                  (instead of the bin; gold x3 doesn't apply)
	Formula.stackBonus(stack): number                 1 + 0.15 * (balls in the drop - 1)
	Formula.pegPts(c): number                         the tally step the client shows per peg hit (pegValue x mult x gold)
	Formula.cost(id, level): number?                  cost to go level -> level + 1; nil at max (or unknown id)
	Formula.xpNeed(level): number                     floor(40 * level^1.25)
	Formula.walkSpeed(level): number                  16 + 0.6 * (level - 1), max 40
	Formula.carryCap(strength): number                strength, max 40
	Formula.strengthXp(studs, balls): number          studs * (1 + 0.05 * (balls - 1))
]]

local Config = require(script.Parent.Config)

local Formula = {}

export type PayCtx = {
	ballValue: number,
	pegValue: number,
	hits: number,
	bin: number,
	binPower: number,
	deck: number,
	gold: boolean?,
	supersize: number?,
	fever: number?,
	friendPct: number?,
	stack: number?,
}

function Formula.binMult(bin: number): number
	return Config.Bins.Mult[bin] or 0
end

function Formula.binPower(level: number): number
	return 1 + Config.Pay.BinPowerStep * (math.max(1, level) - 1)
end

function Formula.mult(c: PayCtx): number
	local deck = Config.Decks[c.deck]
	local m = if deck then deck.Mult else 1
	m *= 1 + Config.Pay.Supersize * (c.supersize or 0)
	m *= c.fever or 1
	m *= 1 + (c.friendPct or 0) / 100
	return m
end

function Formula.ballPay(c: PayCtx): number
	local base = c.ballValue + c.hits * c.pegValue
	local v = base * Formula.binMult(c.bin) * Formula.binPower(c.binPower) * Formula.mult(c)
	if c.gold then
		v *= Config.Pay.Gold
	end
	return math.floor(v + 0.5)
end

function Formula.stackBonus(stack: number?): number
	return 1 + Config.Pay.StackBonus * (math.max(1, stack or 1) - 1)
end

function Formula.jackpotPay(c: PayCtx): number
	local base = c.ballValue + c.hits * c.pegValue
	local v = base * Formula.binPower(c.binPower) * Config.Pay.Jackpot * Formula.stackBonus(c.stack) * Formula.mult(c)
	return math.floor(v + 0.5)
end

function Formula.pegPts(c: PayCtx): number
	local v = c.pegValue * Formula.mult(c)
	if c.gold then
		v *= Config.Pay.Gold
	end
	return v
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

function Formula.xpNeed(level: number): number
	local T = Config.Training
	return math.floor(T.XpBase * level ^ T.XpExp)
end

function Formula.walkSpeed(level: number): number
	local T = Config.Training
	return math.min(T.WalkMax, T.WalkBase + T.WalkPer * (level - 1))
end

function Formula.carryCap(strength: number): number
	return math.clamp(math.floor(strength), 1, Config.Ball.MaxCarry)
end

function Formula.strengthXp(studs: number, balls: number): number
	return studs * (1 + Config.Training.StrengthPerBall * (math.max(1, balls) - 1))
end

return Formula
