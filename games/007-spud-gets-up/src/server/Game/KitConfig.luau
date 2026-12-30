--!strict
--[[
	Game/KitConfig: the Kit.Start config for Spud Gets Up (contract 1, 4). Owner: gameplay-engineer.
	KitConfig.remotes(): { [name]: spec }     every Net remote (ForkSegment / ForkState are raw: array arguments)
	KitConfig.build(hooks, prestige): cfg     rounds off (a persistent solo climb), Prestige = PLANT ME (cost 0,
	                                          the game's own reset and busy rule), session-locked saves
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config")) :: any
local Profile = require(script.Parent:WaitForChild("Profile")) :: any

local KitConfig = {}

function KitConfig.remotes(): { [string]: any }
	local keys = {}
	for k in Config.Settings do
		table.insert(keys, k)
	end
	table.sort(keys)
	return {
		GameSync = { kind = "function", args = { "int?" }, perSec = 1, burst = 3 },
		GameEvent = { kind = "event", dir = "out" },
		ResetClimb = { kind = "event", args = { { t = "enum", values = { "confirm" } } }, perSec = 1, burst = 2 },
		Wiggle = { kind = "event", args = {}, perSec = 1, burst = 2 },
		SetSetting = { kind = "event", args = { { t = "enum", values = keys }, "scalar" }, perSec = 4, burst = 8 },
		HintSeen = { kind = "event", args = { "id" }, perSec = 2, burst = 6 },
		ClientError = { kind = "event", args = { { t = "str", len = 300 } }, perSec = 1, burst = 5, needsLoaded = false },
	}
end

function KitConfig.build(hooks: { [string]: any }, prestige: { reset: any, busy: any }): { [string]: any }
	return {
		storeName = Config.StoreName,
		saveDefaults = Profile.defaults(),
		-- Lib.Data session lock (006): hop, crash and shutdown safe; a load that still fails after 25 s kicks
		saveOptions = { sessionLock = true, loadFail = "kick" },
		remotes = KitConfig.remotes(),
		rounds = false,
		score = { leaderstats = {}, top = false },
		currency = { name = "Crumbs", perPoint = 0, minimum = 0, winBonus = 0, maxPerRound = 0 },
		podium = false,
		prestige = { base = 0, growth = 1, bonus = 0, spendAll = false, reset = prestige.reset, busy = prestige.busy },
		hooks = hooks,
	}
end

return KitConfig
