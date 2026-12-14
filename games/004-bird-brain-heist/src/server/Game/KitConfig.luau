--!strict
--[[
	Game/KitConfig: the Kit.Start config for Don't Shoot the Pigeons! (contract §1.1). Values come from Shared/Config.
	KitConfig.build(hooks, extra): cfg     extra = { won = fn(h, reason, entry) -> boolean?, qualifies = fn(h)? }
	M1: rounds (1 kit round = 1 match), score (Crumbs label + Wins), currency, podium, nextGoal, remotes. Lives OFF.
	M2 adds shop (K3), boards, daily, milestones, social, invites, robux, offers, events.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local KitConfig = {}

-- every game remote (contract §5); inbound need a loaded player
function KitConfig.remotes(): { [string]: any }
	return {
		TurretAim = { kind = "unreliable", args = { "vec3", "bool" }, perSec = 20, burst = 24 },
		TurretFire = { kind = "event", args = { "vec3" }, perSec = 6, burst = 6 },
		TurretAbility = { kind = "event", args = { { t = "enum", values = { "Barrage" } } }, perSec = 2, burst = 2 },
		Dash = { kind = "event", args = { "vec3" }, perSec = 4, burst = 4 },
		PigeonAbility = { kind = "event", args = { { t = "enum", values = { "PoopBomb", "Invisibility" } } }, perSec = 3, burst = 3 },
		DraftPick = { kind = "event", args = { "id" }, perSec = 2, burst = 3 },
		Snowballs = { kind = "event", dir = "out" }, -- paint shells (name kept from contract v3 for the views)
		GameEvent = { kind = "event", dir = "out" },
	}
end

function KitConfig.build(hooks: { [string]: any }, extra: { [string]: any }?): { [string]: any }
	local x = extra or {}
	local cur = table.clone(Config.Currency) :: { [string]: any }
	cur.won = x.won
	cur.qualifies = x.qualifies
	return {
		storeName = Config.StoreName,
		saveDefaults = {
			stats = { crossings = 0, fullFlights = 0, turretPoofs = 0, turretWipes = 0, matches = 0, dashes = 0, splats = 0 },
			hints = {},
		},
		remotes = KitConfig.remotes(),
		rounds = Config.Rounds,
		score = {
			leaderstats = Config.Score.leaderstats,
			labels = Config.Score.labels,
			top = { store = Config.Score.topStore, size = 10, refresh = 60, writeEvery = 30 },
		},
		currency = cur,
		podium = { anchor = "PodiumAnchor" },
		hooks = hooks,
	}
end

return KitConfig
