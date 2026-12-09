--!strict
--[[
	Game/KitConfig: the Kit.Start config (owner: gameplay-engineer; contract §2-§3, gdd §1).
	KitConfig.build(hooks): cfg     hooks = { onJoin, onLeave, onCharacter }
	Remotes (ReplicatedStorage.Remotes): Pour (in, bool), Upgrade (function, enum id), GameSync (function),
	GameEvent / Balls / Fx (out). The kit adds KitAction / KitEvent.
]]

local KitConfig = {}

KitConfig.UpgradeIds = { "ballValue", "pegBonus", "binPower", "goldRing" }

function KitConfig.saveDefaults(): { [string]: any }
	return {
		upgrades = { ballValue = 1, pegBonus = 1, binPower = 1, goldRing = 1 },
		strength = { level = 1, xp = 0 },
		speed = { level = 1, xp = 0 },
		supersize = 0,
		tutorial = 0,
		stats = { drops = 0, balls = 0, jackpots = 0 },
		last10 = {},
	}
end

function KitConfig.build(hooks: { [string]: any }): { [string]: any }
	return {
		storeName = "MegaBallDrop_v1",
		saveDefaults = KitConfig.saveDefaults(),
		remotes = {
			Pour = { kind = "event", args = { "bool" }, perSec = 10, burst = 12 },
			Upgrade = { kind = "function", args = { { t = "enum", values = KitConfig.UpgradeIds } }, perSec = 6, burst = 10 },
			GameSync = { kind = "function", args = {}, perSec = 2, burst = 4 },
			GameEvent = { kind = "event", dir = "out" },
			Balls = { kind = "event", dir = "out" },
			Fx = { kind = "event", dir = "out" },
		},
		currency = { name = "Tickets", perPoint = 0, minimum = 0, winBonus = 0 },
		score = {
			leaderstats = {},
			top = { store = "MBD_BestDrop_v1", size = 10, refresh = 60, writeEvery = 30 },
		},
		-- Golden Hour (M2) rides on the kit's rounds; in M1 the phases only drive attributes.
		rounds = {
			lobby = 240,
			countdown = 5,
			roundTime = 60,
			results = 5,
			minPlayers = 1,
			entry = "auto",
			earlyEnd = "none",
			lateJoin = true,
			lateJoinUntil = 60,
		},
		podium = false,
		hooks = hooks,
	}
end

return KitConfig
