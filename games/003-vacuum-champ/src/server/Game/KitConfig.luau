--!strict
--[[
	Game/KitConfig: the Kit.Start config for Knock Out the Vacuum (contract v2 §1.1). Values come from Shared/Config.
	KitConfig.build(hooks, extra): cfg    hooks = the Kit hooks table from Game; extra = { nextGun = fn(h) -> Goal? }
	M1 turns on: rounds, score, currency (live pay only), podium, nextGoal, remotes. Lives OFF.
	M2 adds shop (skins/trails), robux, offers, events, stations, daily, milestones, boards, social, invites.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local KitConfig = {}

local function remotes(): { [string]: any }
	local R = Config.Remotes
	return {
		Shot = {
			kind = "event",
			args = {
				{ t = "int", min = 1, max = #Config.Guns },
				"num",
				"vec3",
				"vec3",
				{ t = "enum", values = Config.BoxNames },
				"vec3",
				{ t = "int", min = 0, max = 20 },
			},
			perSec = R.Shot.perSec,
			burst = R.Shot.burst,
		},
		FireState = { kind = "event", args = { "bool" }, perSec = R.FireState.perSec, burst = R.FireState.burst },
		GunBuy = { kind = "event", args = { { t = "int", min = 1, max = #Config.Guns } }, perSec = R.GunBuy.perSec, burst = R.GunBuy.burst },
		GunEquip = { kind = "event", args = { { t = "int", min = 1, max = #Config.Guns } }, perSec = R.GunEquip.perSec, burst = R.GunEquip.burst },
		GameEvent = { kind = "event", dir = "out" },
	}
end

function KitConfig.build(hooks: { [string]: any }, extra: { [string]: any }): { [string]: any }
	return {
		storeName = Config.StoreName,
		saveDefaults = {
			gunsOwned = 1,
			gun = 1,
			dmgTotal = 0,
			kos = 0,
			mvps = 0,
			finalBlows = 0,
			crits = 0,
			hotGuns = 0,
			tipsSeen = {},
			ringCredit = 0,
			firstFight = false,
		},
		remotes = remotes(),
		rounds = Config.Rounds,
		score = {
			leaderstats = { "Coins", "Score" },
			top = { store = Config.TopStore, size = 10, refresh = 60, writeEvery = 30 },
		},
		currency = Config.Currency,
		podium = { anchor = "PodiumAnchor" },
		nextGoal = { sources = { extra.nextGun } },
		hooks = hooks,
	}
end

return KitConfig
