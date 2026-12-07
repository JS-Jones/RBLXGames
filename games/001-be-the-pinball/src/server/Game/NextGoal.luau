--!strict
-- NextGoal (pure): always exactly one goal, never empty (GDD 17.3 with its overrides; design/contract.md 5.3).
-- The server sends the ids and numbers; the UI formats them with Content.NextGoal.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Protocol = require(ReplicatedStorage.Shared.Protocol)
local Rarity = require(script.Parent.Rarity)

local NextGoal = {}

export type Input = {
	gamesPlayed: number,
	fossils: number,
	owned: { [string]: boolean },
	index: { [string]: number },
	stars: { [string]: number },
	best: number,
	cycleLeft: number?, -- seconds of the cycle window left
	cyclePoints: number?,
	medal: number?, -- 0..3 medals reached this cycle
	avgFossils: number?, -- per game (last 5 games)
	avgScore: number?, -- per game (last 5 games)
	catchesPerGame: number?,
}

local function cheapest(owned: { [string]: boolean }, maxPrice: number?): ({ id: string, price: number })?
	local best: { id: string, price: number }? = nil
	for _, it in Config.Shop.Items do
		if not owned[it.id] and (maxPrice == nil or it.price <= maxPrice) and (best == nil or it.price < best.price) then
			best = { id = it.id, price = it.price }
		end
	end
	return best
end

function NextGoal.pick(input: Input): Protocol.NextGoal
	local E = Config.Economy
	local O = Config.Onboarding
	local gp = input.gamesPlayed
	local shopOpen = gp >= O.ShopStage
	local cheap = cheapest(input.owned)
	-- Overrides.
	if gp == 1 and cheap then
		return { kind = "Shop", itemId = cheap.id, n = math.max(0, cheap.price - input.fossils) }
	end
	if shopOpen then
		local afford = cheapest(input.owned, input.fossils)
		if afford then
			return { kind = "Afford", itemId = afford.id }
		end
	end
	local avgF = math.max(1, input.avgFossils or E.DefaultAvgFossils)
	local cpg = math.max(0.1, input.catchesPerGame or E.DefaultCatchesPerGame)
	local best: Protocol.NextGoal? = nil
	local bestEst = math.huge
	local function consider(goal: Protocol.NextGoal, est: number)
		if est < bestEst then
			best, bestEst = goal, est
		end
	end
	-- Shop.
	if shopOpen and cheap then
		local gap = cheap.price - input.fossils
		consider({ kind = "Shop", itemId = cheap.id, n = gap }, gap / avgF)
	end
	-- Index: the most likely missing entry.
	local ownedCount, missingOdds = 0, 0
	local likely, likelyOdds = nil, -1
	for _, id in Rarity.allEntries() do
		if (input.index[id] or 0) > 0 then
			ownedCount += 1
		else
			local o = Rarity.entryOdds(id)
			missingOdds += o
			if o > likelyOdds then
				likely, likelyOdds = id, o
			end
		end
	end
	if likely and missingOdds > 0 then
		consider({ kind = "Index", entryId = likely, n = ownedCount, owned = ownedCount }, 1 / (missingOdds * cpg))
	end
	-- Mastery (the next star of the closest entry).
	local th = Config.Index.StarThresholds
	for _, id in Rarity.allEntries() do
		local count = input.index[id] or 0
		if count > 0 then
			local star = (input.stars[id] or 0) + 1
			if star <= #th then
				local k = th[star] - count
				if k > 0 then
					consider({ kind = "Mastery", entryId = id, star = star, n = k }, k / (Rarity.entryOdds(id) * cpg))
				end
			end
		end
	end
	-- Medal (from game 2).
	if gp >= 1 and input.cycleLeft and input.cycleLeft >= 60 and input.cyclePoints then
		local m = (input.medal or 0) + 1
		local medal = Config.Cycle.Medals[m]
		local avgScore = math.max(1, input.avgScore or 15000)
		if medal then
			local pts = medal.points - input.cyclePoints
			if pts > 0 and pts <= 2 * avgScore then
				consider({ kind = "Medal", medal = medal.id, n = pts }, pts / avgScore)
			end
		end
	end
	if best then
		return best
	end
	return { kind = "Best", best = input.best }
end

return NextGoal
