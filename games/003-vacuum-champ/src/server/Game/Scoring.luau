--!strict
--[[
	Game/Scoring: every score event (GDD 12.1), caps, the game-side payout lines (contract 1.4), round stats,
	lifetime counters (Kit.count with game stat names: adv. 17) and one-time tips.

	Scoring.add(h, key, pts)      Kit.Score.add (only in the round) + GameEvent "pop" { key, pts }
	Scoring.slip(a)               +5, scored up to SlipCap per round
	Scoring.bellFree(n)           Scoring.finalBell()   Scoring.teamWin()
	Scoring.count(h, stat, n)     lifetime counter (Kit.count) + this round's stats
	Scoring.mult(h): number       additive pass multipliers x the starter boost
	Scoring.roundEnd(ranking, reason)   Minimum / Boost lines, credit, GameEvent "payoutExtra", analytics
	Scoring.tip(h, id)            once per player per session (M2: saved in data.game.tutorial)
	Scoring.stats(h): { [string]: number }   Scoring.reset()   Scoring.lastPayout(h): number
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local AnalyticsService = game:GetService("AnalyticsService")

local Kit = require(ReplicatedStorage.Lib.Kit.Server)
local Config = require(ReplicatedStorage.Shared.Config)
local Rules = require(ReplicatedStorage.Shared.Rules)
local Ctx = require(script.Parent.Ctx)

local Scoring = {}

local roundStats: { [number]: { [string]: number } } = {}
local tips: { [number]: { [string]: boolean } } = {}
local payouts: { [number]: number } = {}
local teamWon = false

local function bump(h: any, stat: string, n: number)
	local s = roundStats[h.id]
	if not s then
		s = {}
		roundStats[h.id] = s
	end
	s[stat] = (s[stat] or 0) + n
end

function Scoring.count(h: any, stat: string, n: number)
	bump(h, stat, n)
	pcall(Kit.count, h, stat, n)
end

function Scoring.add(h: any, key: string, pts: number)
	if not h or not Kit.Rounds.inRound(h) or pts == 0 then
		return
	end
	Kit.Score.add(h, pts, key)
	bump(h, "score", pts)
	Ctx.emit(h, "pop", { key = key, pts = pts })
end

function Scoring.slip(a: any)
	a.slips += 1
	Scoring.count(a.h, "slips", 1)
	Ctx.emit(a.h, "slip", {})
	if a.slipScore < Config.Score.SlipCap then
		local pts = math.min(Config.Score.Slip, Config.Score.SlipCap - a.slipScore)
		a.slipScore += pts
		Scoring.add(a.h, "Slip", pts)
	end
end

function Scoring.bellFree(_n: number)
	for _, a in Ctx.S.Actors.free() do
		Scoring.add(a.h, "BellSurvived", Config.Score.BellFree)
	end
end

function Scoring.finalBell()
	if teamWon then
		return
	end
	for _, a in Ctx.S.Actors.free() do
		if not Kit.Lives.isOut(a.h) then
			Scoring.add(a.h, "FinalBell", Config.Score.FinalBell)
			Scoring.count(a.h, "fightW", 1)
		end
	end
end

function Scoring.teamWin()
	if teamWon then
		return
	end
	teamWon = true
	for _, h in Kit.Rounds.entered() do
		Scoring.add(h, "NewChampion", Config.Score.NewChampion)
		Scoring.count(h, "teamWins", 1)
		Scoring.count(h, "fightW", 1)
	end
	Ctx.emitAll("teamWin", {})
	Kit.Announce.all("NewChampion", {}, { chat = true, kind = "gold", cooldown = 1 })
end

function Scoring.teamWon(): boolean
	return teamWon
end

function Scoring.mult(h: any): number
	local P = Config.Payout
	local m = 1
	local R = Kit.Robux
	if R.enabled() then
		if R.owns(h, "Vip") then
			m += P.VipAdd
		end
		if R.owns(h, "DoublePopcorn") then
			m += P.DoubleAdd
		end
	end
	local ok, boost = pcall(function()
		return if Kit.Offers.enabled() then Kit.Offers.boostMult(h) else 1
	end)
	if ok and type(boost) == "number" and boost > 1 then
		m *= P.StarterBoost
	end
	return m
end

function Scoring.roundEnd(ranking: { any }, reason: string)
	table.clear(payouts)
	for _, e in ranking do
		local h = Kit.Handles.get(e.id)
		if h and h.present and Kit.Store.isLoaded(h) then
			local friendPct = 0
			pcall(function()
				friendPct = Kit.Social.bonusPercent(h)
			end)
			local _, kitTotal = Kit.Currency.payout({ score = e.score, rank = e.rank, players = #ranking, friendPct = friendPct })
			local lines = Rules.payoutExtra(e.score, kitTotal, Scoring.mult(h))
			local extra = 0
			for _, l in lines do
				extra += l.amount
			end
			if extra > 0 then
				Kit.Currency.credit(h, extra, "RoundBonus")
			end
			payouts[h.id] = kitTotal + extra
			Ctx.emit(h, "payoutExtra", { lines = lines, reason = reason, total = kitTotal + extra })
			local p = h.player
			if p then
				pcall(function()
					AnalyticsService:LogCustomEvent(p, "RoundEnd_" .. reason, Ctx.S.Gloves.knockdowns())
				end)
			end
		end
	end
end

function Scoring.lastPayout(h: any): number
	return payouts[h.id] or 0
end

function Scoring.tip(h: any, id: string)
	if not h then
		return
	end
	local t = tips[h.id]
	if not t then
		t = {}
		tips[h.id] = t
	end
	if t[id] then
		return
	end
	t[id] = true
	Ctx.emit(h, "tip", { id = id })
end

function Scoring.stats(h: any): { [string]: number }
	return roundStats[h.id] or {}
end

function Scoring.reset()
	table.clear(roundStats)
	teamWon = false
end

function Scoring.resetTips()
	table.clear(tips)
end

return Scoring
