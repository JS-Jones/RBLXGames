--!strict
-- Rarity (pure): rarity and species rolls, Index entry ids and the bad-luck counters (GDD 10.1, 13.5).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)

local Rarity = {}

export type Pity = { epic: number, legendary: number, everEpic: boolean }

-- Rolls a tier 1..7 from Config.Rarity odds, restricted to tiers >= minTier (relative odds).
function Rarity.roll(rng: Random, minTier: number?): number
	local lo = math.clamp(minTier or 1, 1, #Config.Rarity)
	local total = 0
	for i = lo, #Config.Rarity do
		total += Config.Rarity[i].odds
	end
	local r = rng:NextNumber() * total
	for i = lo, #Config.Rarity do
		r -= Config.Rarity[i].odds
		if r < 0 then
			return i
		end
	end
	return #Config.Rarity
end

function Rarity.rollSpecies(rng: Random): string
	local total = 0
	for _, name in Config.SpeciesOrder do
		total += Config.Species[name].weight
	end
	local r = rng:NextNumber() * total
	for _, name in Config.SpeciesOrder do
		r -= Config.Species[name].weight
		if r < 0 then
			return name
		end
	end
	return Config.SpeciesOrder[1]
end

function Rarity.entryId(species: string, tier: number): string
	return species .. "_" .. Config.Rarity[tier].id
end

function Rarity.parseEntry(id: string): (string?, number?)
	if type(id) ~= "string" then
		return nil, nil
	end
	local species, tierId = string.match(id, "^(%a+)_(%a+)$")
	if not species or not Config.Species[species] then
		return nil, nil
	end
	for i, t in Config.Rarity do
		if t.id == tierId then
			return species, i
		end
	end
	return nil, nil
end

-- 14 entries: the Raptor row then the Trike row, tiers left to right.
function Rarity.allEntries(): { string }
	local out = {}
	for _, species in Config.SpeciesOrder do
		for tier = 1, #Config.Rarity do
			table.insert(out, Rarity.entryId(species, tier))
		end
	end
	return out
end

-- The chance that one ghost is this entry (tier odds x species weight).
function Rarity.entryOdds(id: string): number
	local species, tier = Rarity.parseEntry(id)
	if not species or not tier then
		return 0
	end
	return Config.Rarity[tier].odds * Config.Species[species].weight
end

-- After crediting a catch or assist of `tier`: the new counters and the Lure that fires, if any.
function Rarity.afterCredit(pity: Pity, tier: number): (Pity, ("Epic" | "Legendary")?)
	local P = Config.Pity
	local out: Pity = { epic = pity.epic, legendary = pity.legendary, everEpic = pity.everEpic }
	local lure: ("Epic" | "Legendary")? = nil
	if tier >= P.LegendaryMinTier then
		out.legendary = 0
	else
		out.legendary += 1
		if out.legendary >= P.LegendaryAt then
			out.legendary = 0
			lure = "Legendary"
		end
	end
	if not out.everEpic then
		if tier >= P.EpicMinTier then
			out.everEpic = true
			out.epic = 0
		else
			out.epic += 1
			if out.epic >= P.EpicAt then
				out.epic = 0
				if lure == nil then
					lure = "Epic"
				end
			end
		end
	end
	return out, lure
end

function Rarity.lureMinTier(kind: string): number
	local P = Config.Pity
	if kind == "Legendary" then
		return P.LegendaryMinTier
	elseif kind == "Epic" then
		return P.EpicMinTier
	end
	return P.RareLureMinTier
end

return Rarity
