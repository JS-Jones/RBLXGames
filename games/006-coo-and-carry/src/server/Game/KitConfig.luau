--!strict
--[[
	Game/KitConfig: the Kit.Start config for Coo & Carry (contract §1.1). Values come from Shared/Config.
	KitConfig.remotes(): { [name]: spec }   every game remote built so far (contract §9)
	KitConfig.shopItems(): { Item }         the upgrade ladders as Kit Shop items satchel2..6, wings2..5, roost2..4
	KitConfig.build(hooks): cfg
	rounds = false (K7: no round loop). events: Kit Events runs the Big Order schedule (Game/Orders).  Shop = the upgrade ladders with K8 canBuy (next tier only, perched at a Post
	Board or Gus's counter, the SERVER-side PerchAt) and onBuy (republish the bird).
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local KitConfig = {}

function KitConfig.remotes(): { [string]: any }
	return {
		Dash = { kind = "event", args = { "vec3" }, perSec = 4, burst = 4 },
		Buy = { kind = "event", args = { { t = "int", min = 0, max = Config.Goods.MaxBuy } }, perSec = 4, burst = 6 },
		TakeLetter = { kind = "event", args = { { t = "int", min = 1, max = 3 } }, perSec = 3, burst = 3 },
		ReturnLetter = { kind = "event", args = { { t = "int", min = 1, max = 3 } }, perSec = 2, burst = 2 },
		IntroDone = { kind = "event", args = {}, perSec = 1, burst = 1 },
		HintSeen = { kind = "event", args = { "id" }, perSec = 2, burst = 6 },
		GameSync = { kind = "function", args = {}, perSec = 1, burst = 3 },
		Snatch = { kind = "event", args = { "id" }, perSec = 2, burst = 2 },
		Home = { kind = "event", args = {}, perSec = 1, burst = 2 },
		Unstuck = { kind = "event", args = {}, perSec = 1, burst = 2 },
		Dive = { kind = "event", args = { "bool" }, perSec = 6, burst = 8 },
		ClientError = { kind = "event", args = { { t = "str", len = 300 } }, perSec = 1, burst = 5, needsLoaded = false },
		GameEvent = { kind = "event", dir = "out" },
		Actors = { kind = "unreliable", dir = "out" },
	}
end

function KitConfig.shopItems(): { any }
	local items = {}
	for n = 2, #Config.Satchel do
		table.insert(items, { id = "satchel" .. n, kind = "satchel", price = Config.Satchel[n].cost, name = "Satchel " .. n })
	end
	for n = 2, #Config.Wings do
		table.insert(items, { id = "wings" .. n, kind = "wings", price = Config.Wings[n].cost, name = "Wings " .. n })
	end
	for n = 2, #Config.Roost do
		table.insert(items, { id = "roost" .. n, kind = "roost", price = Config.Roost[n].cost, name = Config.Roost[n].name })
	end
	return items
end

function KitConfig.saveDefaults(): { [string]: any }
	return {
		v = Config.Version,
		cargo = {},
		arcs = {},
		playSeconds = 0,
		fledged = false,
		introDone = false,
		plot = 0,
		hintsSeen = {},
		startGiven = false,
		stats = {
			lettersDelivered = 0,
			unitsSold = 0,
			catches = 0,
			dodges = 0,
			snatches = 0,
			snatchDodges = 0,
			bigOrderPodiums = 0,
			arcsDone = 0,
		},
	}
end

function KitConfig.build(hooks: { [string]: any }, shop: { canBuy: any, onBuy: any }): { [string]: any }
	return {
		storeName = Config.Kit.StoreName,
		saveDefaults = KitConfig.saveDefaults(),
		-- Lib.Data session lock (UpdateAsync + JobId heartbeat, takeover after 15 s, parallel shutdown saves); a load
		-- that still fails after 25 s kicks with "please rejoin" instead of playing unsaved
		saveOptions = { sessionLock = true, loadFail = "kick" },
		remotes = KitConfig.remotes(),
		rounds = false,
		score = { leaderstats = { "Coins" }, top = false },
		currency = { name = "Coins", perPoint = 0, minimum = 0, winBonus = 0, maxPerRound = 0 },
		podium = { anchor = "PodiumAnchor" }, -- Big Order podium (Orders moves World.PodiumAnchor to the order town)
		events = { order = { "BigOrder" }, length = Config.BigOrder.Length, gap = Config.BigOrder.Gap - Config.BigOrder.Length },
		shop = { items = KitConfig.shopItems(), kinds = { "satchel", "wings", "roost" }, canBuy = shop.canBuy, onBuy = shop.onBuy },
		hooks = hooks,
	}
end

return KitConfig
