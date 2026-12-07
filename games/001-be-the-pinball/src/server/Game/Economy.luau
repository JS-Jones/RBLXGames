--!strict
-- Economy: Fossils (GDD 16.1; design/contract.md 5.3).
--   Economy.gameFossils(input) -> FossilsEarned   pure; the one per-game formula with its hub lines
--   Economy.credit(ps, amount, reason)            live credit (balance + lifetime); "also earned" extras per game
--   Economy.payGame(ps, run, how) -> FossilsEarned
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Protocol = require(ReplicatedStorage.Shared.Protocol)
local Registry = require(script.Parent.Registry)
local Sys = require(script.Parent.Sys)

type PState = Registry.PState
type GameRun = Registry.GameRun

local Economy = {}

export type FossilInput = {
	gameScore: number,
	echoPoints: number,
	catchFossils: number,
	assistFossils: number,
	serverRexBonks: number,
	squadPct: number,
	reactionFossils: number,
	maxFriends: number,
	flips: number,
	gameNumber: number,
	balanceBefore: number,
	how: "Over" | "Afk" | "Leave" | "Shutdown",
	catches: number?,
	assists: number?,
}

local EXTRA_IDS = { Medals = true, Stars = true, Eggs = true, Podium = true, Challenges = true, Streak = true }

function Economy.gameFossils(input: FossilInput): Protocol.FossilsEarned
	local E = Config.Economy
	local scoreFossils = math.min(math.floor(math.max(0, input.gameScore - input.echoPoints) / E.ScorePerFossil), E.ScoreFossilCap)
	local rexFossils = Config.Rex.BonkFossils * input.serverRexBonks
	local base = scoreFossils + input.catchFossils + input.assistFossils + rexFossils
	local squad = math.floor(base * input.squadPct) + input.reactionFossils
	local subtotal = base + squad
	local friends = math.min(Config.Social.FriendBoostMaxFriends, math.max(0, input.maxFriends))
	local friendPct = Config.Social.FriendBoostPer * friends
	local friendBonus = math.floor(subtotal * friendPct)
	local total = subtotal + friendBonus
	local onboarding = input.how == "Over" or input.how == "Afk"
	local minimum = 0
	if input.how == "Over" and input.flips >= E.MinFlipsForMinimum and total < E.MinGameFossils then
		minimum = E.MinGameFossils - total
		total += minimum
	end
	local firstGame, welcome, capCut = 0, 0, 0
	if input.gameNumber == 1 then
		if onboarding and total < E.FirstGameMin then
			firstGame = E.FirstGameMin - total
			total += firstGame
		end
		if total > E.FirstGameMax then
			capCut = total - E.FirstGameMax
			total = E.FirstGameMax
		end
	elseif input.gameNumber == 2 and onboarding then
		welcome = math.max(0, E.CheapestItemGuarantee - (input.balanceBefore + total))
		total += welcome
	end
	-- The game-1 cap comes off the Score line first, then the others, so the shown lines always add up.
	local amounts = {
		Score = scoreFossils,
		Catches = input.catchFossils,
		Assists = input.assistFossils,
		RexBonk = rexFossils,
		Squad = squad,
		FriendBoost = friendBonus,
	}
	for _, id in { "Score", "Catches", "Assists", "RexBonk", "Squad", "FriendBoost" } do
		if capCut <= 0 then
			break
		end
		local cut = math.min(capCut, amounts[id])
		amounts[id] -= cut
		capCut -= cut
	end
	local lines: { Protocol.FossilLine } = {}
	local function add(id: string, amount: number, extra: { count: number?, pct: number? }?)
		if amount > 0 then
			table.insert(lines, { id = id, amount = amount, count = extra and extra.count, pct = extra and extra.pct })
		end
	end
	add("Score", amounts.Score)
	add("Catches", amounts.Catches, { count = input.catches })
	add("Assists", amounts.Assists, { count = input.assists })
	add("RexBonk", amounts.RexBonk, { count = input.serverRexBonks })
	add("Squad", amounts.Squad, { pct = math.floor(input.squadPct * 100 + 0.5) })
	add("FriendBoost", amounts.FriendBoost, { pct = math.floor(friendPct * 100 + 0.5) })
	add("FirstGame", firstGame)
	add("Welcome", welcome)
	add("Minimum", minimum)
	table.insert(lines, { id = "Total", amount = total })
	return {
		lines = lines,
		extras = {},
		total = total,
		balance = input.balanceBefore + total,
		companionsEarned = amounts.Squad,
	}
end

function Economy.credit(ps: PState, amount: number, reason: string)
	if amount == 0 then
		return
	end
	local d = ps.data
	d.fossils = math.max(0, (d.fossils or 0) + amount)
	if amount > 0 then
		d.fossilsLifetime = (d.fossilsLifetime or 0) + amount
	end
	Registry.setAttr(ps, "Fossils", d.fossils)
	local run = ps.run
	if run and EXTRA_IDS[reason] and amount > 0 then
		run.extrasPaid[reason] = (run.extrasPaid[reason] or 0) + amount
	end
end

function Economy.payGame(ps: PState, run: GameRun, how: "Over" | "Afk" | "Leave" | "Shutdown"): Protocol.FossilsEarned
	local data = ps.data
	local squadPct = if Sys.Collection then Sys.Collection.squadPct(data) else 0
	local friends = run.maxFriends
	if Sys.Social then
		friends = math.max(friends, Sys.Social.friendCount(ps))
	end
	local earned = Economy.gameFossils({
		gameScore = run.score,
		echoPoints = run.echoPoints,
		catchFossils = run.catchFossils,
		assistFossils = run.assistFossils,
		serverRexBonks = run.rexBonks,
		squadPct = squadPct,
		reactionFossils = run.reactionFossils,
		maxFriends = friends,
		flips = run.flips,
		gameNumber = run.number,
		balanceBefore = data.fossils or 0,
		how = how,
		catches = run.catches,
		assists = run.assists,
	})
	Economy.credit(ps, earned.total, "Game")
	for _, id in Protocol.FossilExtraIds do
		local amount = run.extrasPaid[id]
		if amount and amount > 0 then
			table.insert(earned.extras, { id = id, amount = amount })
		end
	end
	earned.balance = data.fossils
	return earned
end

return Economy
