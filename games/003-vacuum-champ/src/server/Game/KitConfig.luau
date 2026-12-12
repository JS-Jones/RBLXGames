--!strict
--[[
	Game/KitConfig: the Kit.Start config for Escape the Vacuum Champ (contract 1.1). Values come from Shared/Config.
	KitConfig.build(hooks, extra): cfg    hooks = the Kit hooks table from Game; extra = { grantSelfEject, grantParty, podiumSpots }
	M1 turns on: rounds, lives, score, currency, podium, remotes, robux (ids 0 until create_products runs).
	M2 adds shop, collection, daily, social, nextGoal, offers, milestones, boards, invites.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local KitConfig = {}

local function remotes(): { [string]: any }
	local R = Config.Remotes
	return {
		Action = { kind = "event", args = { "bool" }, perSec = R.Action.perSec, burst = R.Action.burst },
		Shove = { kind = "event", args = {}, perSec = R.Shove.perSec, burst = R.Shove.burst },
		Steer = { kind = "event", args = { { t = "int", min = -1, max = 1 } }, perSec = R.Steer.perSec, burst = R.Steer.burst },
		EjectUse = { kind = "event", args = {}, perSec = R.EjectUse.perSec, burst = R.EjectUse.burst },
		GameEvent = { kind = "event", dir = "out" },
	}
end

local function robux(extra: { [string]: any }): { [string]: any }
	local products = {}
	for key, def in Config.Robux.products do
		products[key] = table.clone(def)
	end
	products.SelfEject.grant = extra.grantSelfEject
	products.PopcornParty.grant = extra.grantParty
	local passes = {}
	for key, def in Config.Robux.passes do
		passes[key] = table.clone(def) -- no `mult`: GDD multipliers are additive (Scoring.mult)
	end
	return {
		products = products,
		passes = passes,
		receiptStore = Config.ReceiptStore,
		ledger = Config.Robux.ledger,
		passRetry = Config.Robux.passRetry,
		quoteTtl = Config.Robux.quoteTtl,
	}
end

function KitConfig.build(hooks: { [string]: any }, extra: { [string]: any }): { [string]: any }
	return {
		storeName = Config.StoreName,
		saveDefaults = {
			ejectCredit = 0,
			titles = {},
			record = { w = 0, l = 0, streak = 0, bestStreak = 0 },
			tutorial = {},
		},
		remotes = remotes(),
		rounds = Config.Rounds,
		lives = Config.Lives,
		score = {
			leaderstats = { "Coins", "Score", "Lives" },
			top = { store = Config.TopStore, size = 10, refresh = 60, writeEvery = 30 },
		},
		currency = Config.Currency,
		podium = { anchor = "PodiumAnchor", spots = extra.podiumSpots },
		robux = robux(extra),
		hooks = hooks,
	}
end

return KitConfig
