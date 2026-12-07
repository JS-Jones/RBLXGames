--!strict
-- Collection: the Ghost Dino Index, Mastery stars, companions (squad), reactions and the bad-luck counters
-- (GDD 13; design/contract.md 5.3).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Registry = require(script.Parent.Registry)
local Net = require(script.Parent.Net)
local Rarity = require(script.Parent.Rarity)
local Economy = require(script.Parent.Economy)
local Sys = require(script.Parent.Sys)

type PState = Registry.PState

local Collection = {}

export type Reaction = { slot: number, kind: "Sparkle" | "Chirp" | "SquadMatch", fossils: number }

-- Pure, GDD 13.3: each companion plays only its best match; SQUAD MATCH pays once per event.
function Collection.reactions(companions: { string }, species: string, tier: number): { Reaction }
	local out: { Reaction } = {}
	local matched = false
	for slot, id in companions do
		local cs, ct = Rarity.parseEntry(id)
		if cs and ct then
			if cs == species and ct == tier then
				table.insert(out, { slot = slot, kind = "SquadMatch", fossils = if matched then 0 else Config.Index.ReactExactFossils })
				matched = true
			elseif ct == tier then
				table.insert(out, { slot = slot, kind = "Chirp", fossils = tier })
			elseif cs == species then
				table.insert(out, { slot = slot, kind = "Sparkle", fossils = Config.Index.ReactSpeciesFossils })
			end
		end
	end
	return out
end

local function starFor(count: number): number
	local s = 0
	for i, th in Config.Index.StarThresholds do
		if count >= th then
			s = i
		end
	end
	return s
end

function Collection.squadPct(data: { [string]: any }): number
	local pct = 0
	for _, id in data.companions or {} do
		local _, tier = Rarity.parseEntry(id)
		if tier then
			pct += Config.Rarity[tier].companionPct + ((data.stars and data.stars[id]) or 0) * Config.Index.StarCompanionPct
		end
	end
	return pct / 100
end

function Collection.ownedCount(data: { [string]: any }): number
	local n = 0
	for _, c in data.index or {} do
		if c > 0 then
			n += 1
		end
	end
	return n
end

function Collection.refreshAttrs(ps: PState)
	local stars = {}
	for i, id in ps.data.companions do
		stars[i] = tostring(ps.data.stars[id] or 0)
	end
	Registry.setAttr(ps, "Companions", table.concat(ps.data.companions, ","))
	Registry.setAttr(ps, "CompanionStars", table.concat(stars, ","))
end

function Collection.credit(
	ps: PState,
	species: string,
	tier: number,
	kind: "Catch" | "Assist"
): { fossils: number, reactions: { Reaction }, newEntry: boolean, star: number? }
	local data = ps.data
	local entry = Rarity.entryId(species, tier)
	local before = data.index[entry] or 0
	local count = before + 1
	data.index[entry] = count
	local newEntry = before == 0
	if newEntry then
		local owned = Collection.ownedCount(data)
		Net.send(ps, "IndexNew", { entryId = entry, count = count, owned = owned })
		local skin = Config.Index.UnlockSkins[owned]
		if skin and not data.owned[skin] then
			data.owned[skin] = true
			Net.send(ps, "IndexSkinUnlocked", { itemId = skin })
		end
	end
	-- Mastery stars, paid at once.
	local star: number? = nil
	local paid = data.stars[entry] or 0
	local reached = starFor(count)
	if reached > paid then
		for s = paid + 1, reached do
			local f = Config.Index.StarFossils[s]
			Economy.credit(ps, f, "Stars")
			Net.send(ps, "MasteryStar", { entryId = entry, star = s, fossils = f })
		end
		data.stars[entry] = reached
		star = reached
		if table.find(data.companions, entry) then
			Collection.refreshAttrs(ps)
		end
	end
	-- Bad-luck counters.
	local pity, lure = Rarity.afterCredit({ epic = data.pityEpic, legendary = data.pityLegendary, everEpic = data.everEpic }, tier)
	data.pityEpic = pity.epic
	data.pityLegendary = pity.legendary
	data.everEpic = pity.everEpic
	if lure and Sys.Ghosts then
		Sys.Ghosts.grantLure(ps, lure)
	end
	-- Reactions (everyone sees the spin).
	local reactions = Collection.reactions(data.companions, species, tier)
	for _, r in reactions do
		local name = if r.kind == "Sparkle" then "CompanionSparkle" elseif r.kind == "Chirp" then "CompanionChirp" else "SquadMatch"
		Net.broadcast(name, { player = ps.id, slot = r.slot, tier = tier, fossils = r.fossils })
	end
	-- Challenges.
	if Sys.Daily then
		Sys.Daily.count(ps, "CATCH_5", 1)
		if tier >= 3 then
			Sys.Daily.count(ps, "CATCH_RARE", 1)
		end
	end
	local _ = kind
	return { fossils = Config.Rarity[tier].fossils, reactions = reactions, newEntry = newEntry, star = star }
end

function Collection.reactionFossils(reactions: { Reaction }): number
	local n = 0
	for _, r in reactions do
		n += r.fossils
	end
	return n
end

function Collection.setCompanions(ps: PState, ids: any): (boolean, string?)
	if type(ids) ~= "table" then
		return false, "BadArg"
	end
	local out, seen = {}, {}
	local n = 0
	for k, id in ids do
		n += 1
		if type(k) ~= "number" or type(id) ~= "string" or seen[id] then
			return false, "BadArg"
		end
		if n > Config.Index.MaxCompanions then
			return false, "BadArg"
		end
		local species = Rarity.parseEntry(id)
		if not species then
			return false, "BadArg"
		end
		if (ps.data.index[id] or 0) < 1 then
			return false, "NotOwned"
		end
		seen[id] = true
		out[k] = id
	end
	local list = {}
	for i = 1, n do
		if out[i] == nil then
			return false, "BadArg"
		end
		list[i] = out[i]
	end
	ps.data.companions = list
	Collection.refreshAttrs(ps)
	return true, nil
end

return Collection
