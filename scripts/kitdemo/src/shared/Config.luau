--!strict
--[[
	Kit demo "Target Rush" numbers and catalogs (shared, so the UI reads the same tables).
	Owner: gameplay-engineer. Every kit module is configured from here; the Demo module reads Config.Targets.
]]
local Config = {}

Config.StoreName = "KitDemo_v1"

Config.Rounds = {
	lobby = 15,
	countdown = 5,
	roundTime = 90,
	results = 8,
	minPlayers = 1,
	entry = "auto",
	earlyEnd = "allOut",
	lateJoin = true,
	lateJoinUntil = 45,
}

Config.Lives = { perRound = 3 }

Config.Score = { leaderstats = { "Score", "Lives", "Best" }, top = { store = "KitDemoTop_v1", size = 10, refresh = 60, writeEvery = 30 } }

Config.Currency = { name = "Coins", perPoint = 0.2, minimum = 10, winBonus = 25, maxPerRound = 500 }

Config.Shop = {
	items = {
		{ id = "skin_mint", kind = "skin", price = 100, name = "Mint", look = { color = Color3.fromRGB(110, 240, 190) } },
		{
			id = "skin_sunset",
			kind = "skin",
			price = 250,
			name = "Sunset",
			look = { color = Color3.fromRGB(255, 140, 70), color2 = Color3.fromRGB(255, 80, 140) },
		},
		{
			id = "trail_comet",
			kind = "trail",
			price = 200,
			name = "Comet",
			look = { color = Color3.fromRGB(120, 200, 255), color2 = Color3.fromRGB(255, 255, 255) },
		},
		{
			id = "ability_freeze",
			kind = "ability",
			price = 300,
			name = "Freeze",
			look = { color = Color3.fromRGB(150, 220, 255) },
			cooldown = 20,
			duration = 3,
		},
	},
}

Config.Collection = {
	tiers = {
		{ id = "Common", odds = 70, dupeCoins = 5 },
		{ id = "Rare", odds = 25, dupeCoins = 15 },
		{ id = "Epic", odds = 5, dupeCoins = 50 },
	},
	items = {
		{ id = "star_red", tier = "Common", name = "Red Star", look = { color = Color3.fromRGB(255, 90, 90) } },
		{ id = "star_blue", tier = "Common", name = "Blue Star", look = { color = Color3.fromRGB(90, 150, 255) } },
		{ id = "star_green", tier = "Common", name = "Green Star", look = { color = Color3.fromRGB(100, 230, 120) } },
		{ id = "star_prism", tier = "Rare", name = "Prism Star", look = { color = Color3.fromRGB(200, 120, 255) } },
		{ id = "star_frost", tier = "Rare", name = "Frost Star", look = { color = Color3.fromRGB(170, 240, 255) } },
		{ id = "star_gold", tier = "Epic", name = "Golden Star", look = { color = Color3.fromRGB(255, 205, 60) } },
	},
	slots = 2,
}

Config.Daily = {
	streak = { 10, 15, 20, 25, 30, 40, 75 },
	perDay = 3,
	pool = {
		{ id = "hits30", stat = "hits", target = 30, reward = 30 },
		{ id = "rounds3", stat = "rounds", target = 3, reward = 25 },
		{ id = "score200", stat = "score", target = 200, reward = 35 },
		{ id = "win1", stat = "wins", target = 1, reward = 40 },
		{ id = "coins100", stat = "coins", target = 100, reward = 20 },
	},
}

Config.Social = { percentPerFriend = 10, cap = 30 }

-- Target Rush itself
Config.Targets = {
	maxPerPlayer = 2, -- live targets per player at once
	firstDelay = 1, -- s after the round starts
	intervalStart = 1.6, -- s between spawns per player at the start ...
	intervalMin = 0.6, -- ... shrinking to this
	intervalRamp = 0.012, -- s less per second of round time
	lifeStart = 4.0, -- s a target lives at the start ...
	lifeMin = 2.0,
	lifeRamp = 0.02,
	points = 10, -- per hit
	comboStep = 2, -- extra points per combo step
	comboCap = 10,
	collectEvery = 5, -- every Nth hit rolls a collectible
	size = 3,
	-- the range, relative to the arena centre (targets float in front of the players)
	areaX = 20,
	areaYMin = 4,
	areaYMax = 16,
	areaZ = -14,
}

Config.Arena = {
	center = Vector3.new(0, 0, -140), -- floor top centre; the lobby sits at the origin
	size = Vector3.new(64, 2, 44),
}

return Config
