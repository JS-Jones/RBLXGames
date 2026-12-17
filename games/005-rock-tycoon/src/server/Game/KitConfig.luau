--!strict
--[[
	Game/KitConfig: the Kit.Start config (owner: gameplay-engineer; contract §1.1, §3).
	KitConfig.build(hooks): cfg     hooks = { onJoin, onLeave, onCharacter }
	Remotes (ReplicatedStorage.Remotes): Pour (event, bool), Mine (event, str <= 24), BuyPad (function, id), SetAuto
	(event, bool), GameSync (function), GuideSeen (event, str <= 16); out: GameEvent (name, payload), Balls (buffer).
	The kit adds KitAction / KitEvent. M2 adds Shop, Prestige, Milestones, Daily, Events, Boards, Robux, Offers here.
	saveDefaults has NO `rev` key (Store.fill would stamp it onto old blobs).
]]

local KitConfig = {}

KitConfig.saveDefaults = {
	pads = {},
	veins = {},
	pack = {},
	tank = {},
	platform = { { k = "starter", v = 10, n = 3 } },
	autoDrop = false,
	tutorial = { intro = false, done = false, filled = false },
	stats = { rocks = 0, drops = 0, pads = 0, smelted = 0, jackpots = 0, nets = 0, treks = 0, iron = 0 },
	lifetime = 0,
	last10 = {},
	savedAt = 0,
	saveSeq = 0,
}

function KitConfig.build(hooks: { [string]: any }): { [string]: any }
	return {
		storeName = "RockTycoon_v1",
		saveDefaults = KitConfig.saveDefaults,
		remotes = {
			Pour = { kind = "event", args = { "bool" }, perSec = 10, burst = 12 },
			Mine = { kind = "event", args = { { t = "str", len = 24 } }, perSec = 6, burst = 8 },
			BuyPad = { kind = "function", args = { "id" }, perSec = 2, burst = 3 },
			SetAuto = { kind = "event", args = { "bool" }, perSec = 2, burst = 2 },
			GameSync = { kind = "function", args = {}, perSec = 2, burst = 3 },
			GuideSeen = { kind = "event", args = { { t = "str", len = 16 } }, perSec = 2, burst = 3 },
			GameEvent = { kind = "event", dir = "out" },
			Balls = { kind = "event", dir = "out" },
		},
		currency = { name = "Cash", perPoint = 0, minimum = 0, winBonus = 0 },
		score = { leaderstats = {}, top = { store = "RT_BestDrop_v1", size = 10 } },
		podium = false,
		hooks = hooks,
	}
end

return KitConfig
