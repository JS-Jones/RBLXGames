--!strict
--[[
	Kit.Server.Rarity (pure): weighted rarity rolls.
	Rarity.roll(rng: Random, tiers: { { id, odds } }, minIndex?): number   a tier index; odds are relative weights,
	                                                                        restricted to tiers >= minIndex
	Rarity.chance(tiers, index): number                                     the 0..1 chance of that tier
	Rarity.pick(rng, list): any?                                            a uniform pick (nil when empty)
]]
local Rarity = {}

export type Tier = { id: string, odds: number }

function Rarity.roll(rng: Random, tiers: { Tier }, minIndex: number?): number
	local lo = math.clamp(minIndex or 1, 1, #tiers)
	local total = 0
	for i = lo, #tiers do
		total += math.max(0, tiers[i].odds)
	end
	if total <= 0 then
		return lo
	end
	local r = rng:NextNumber() * total
	for i = lo, #tiers do
		r -= math.max(0, tiers[i].odds)
		if r < 0 then
			return i
		end
	end
	return #tiers
end

function Rarity.chance(tiers: { Tier }, index: number): number
	local total = 0
	for _, t in tiers do
		total += math.max(0, t.odds)
	end
	local t = tiers[index]
	return if t and total > 0 then math.max(0, t.odds) / total else 0
end

function Rarity.pick<T>(rng: Random, list: { T }): T?
	if #list == 0 then
		return nil
	end
	return list[rng:NextInteger(1, #list)]
end

return Rarity
