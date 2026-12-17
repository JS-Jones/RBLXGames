--!strict
--[[
	Game/KitConfig rev 4: the Kit.Start config (owner: gameplay-engineer; contract §2-§3).
	KitConfig.build(hooks): cfg     hooks = { onJoin, onLeave, onCharacter }
	Remotes (ReplicatedStorage.Remotes): Pour (in, bool), Upgrade (function, enum id, count?), GameSync (function),
	BuyFloor (function, int 1..#Floors; rev 8, SuperJump removed), Train (event, int 0..#Layout.Stations), SkipSlide (event), GameEvent / Balls / Fx (out); rev 7: StoreQuote
	(function, product key), Tool (event, tool key, bool), Carpet (function, int 1..#Floors). The kit adds
	KitAction / KitEvent. Patch 4: GuideSeen (event, str <= 32; "upgrades" only, Game/Guide). Shop: skins, trails (gdd §10) and the 5 abilities (Game/Abilities). (Supersize: 4B-3.)
	saveDefaults has NO `rev`: Store.fill would stamp it onto old blobs and skip their migration (Players.migrate).
]]

local Abilities = require(script.Parent.Abilities)
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
local Layout = require(game:GetService("ReplicatedStorage").Shared.Layout)
local Content = require(game:GetService("ReplicatedStorage").Shared.Content)

local KitConfig = {}

-- gdd rev 8 §11 cosmetics: { id, kind, price, look color, material? } (Wire indices: Config.Cosmetics)
-- patch 4 (owner: "raise all the prices significantly ... some items really late game"): x10 at the low end, up to the
-- late floors' economy at the top (Floors.Cost reaches 1e14): Moon Rock 5e12, Black Hole 5e13, Rocket Flame 1e12.
local COSMETICS = {
	{ "skin_classic", "skin", 0, Color3.fromRGB(230, 40, 50) },
	{ "skin_sky", "skin", 5e3, Color3.fromRGB(90, 180, 255) },
	{ "skin_beachball", "skin", 25e3, Color3.fromRGB(255, 255, 255) },
	{ "skin_bubblegum", "skin", 25e3, Color3.fromRGB(255, 120, 200) }, -- rev 4 (kept for owners)
	{ "skin_lime", "skin", 250e3, Color3.fromRGB(150, 255, 60), Enum.Material.Neon },
	{ "skin_watermelon", "skin", 1e6, Color3.fromRGB(60, 170, 70) },
	{ "skin_lava", "skin", 10e6, Color3.fromRGB(255, 90, 20), Enum.Material.Neon },
	{ "skin_disco", "skin", 100e6, Color3.fromRGB(230, 230, 240), Enum.Material.Glass },
	{ "skin_galaxy", "skin", 2.5e9, Color3.fromRGB(90, 40, 200), Enum.Material.Neon },
	{ "skin_chrome", "skin", 50e9, Color3.fromRGB(210, 215, 225), Enum.Material.Metal },
	{ "skin_prism", "skin", 500e9, Color3.fromRGB(0, 255, 230), Enum.Material.Neon },
	{ "skin_moonrock", "skin", 5e12, Color3.fromRGB(130, 130, 140), Enum.Material.Slate },
	{ "skin_blackhole", "skin", 50e12, Color3.fromRGB(15, 10, 25) },
	{ "trail_sparkle", "trail", 10e3, Color3.fromRGB(255, 240, 150) },
	{ "trail_cloudpuff", "trail", 150e3, Color3.fromRGB(245, 245, 255) },
	{ "trail_comet", "trail", 1e6, Color3.fromRGB(120, 200, 255) },
	{ "trail_rainbow", "trail", 25e6, Color3.fromRGB(255, 80, 200) },
	{ "trail_lightning", "trail", 1e9, Color3.fromRGB(255, 255, 90) },
	{ "trail_starfall", "trail", 50e9, Color3.fromRGB(200, 220, 255) },
	{ "trail_rocketflame", "trail", 1e12, Color3.fromRGB(255, 140, 40) },
}

-- owner 2026-12-13: the Shapes tab (visual only; Config.CosmeticMult pays x1.25 .. x6). { id, price, swatch colour }
local SHAPES = {
	{ "shape_ball", 0, Color3.fromRGB(230, 40, 50) },
	{ "shape_cube", 50e3, Color3.fromRGB(90, 180, 255) },
	{ "shape_oval", 1e6, Color3.fromRGB(150, 255, 60) },
	{ "shape_octagon", 50e6, Color3.fromRGB(255, 140, 40) },
	{ "shape_smiley", 2.5e9, Color3.fromRGB(255, 220, 40) },
	{ "shape_star", 100e9, Color3.fromRGB(255, 200, 40) },
	{ "shape_diamond", 5e12, Color3.fromRGB(120, 240, 255) },
}

function KitConfig.shopItems(): { any }
	local items = {}
	for _, c in COSMETICS do
		table.insert(items, { id = c[1], kind = c[2], price = c[3], look = { color = c[4], material = c[5] } })
	end
	local names = Content.ShopItems or {}
	for _, s in SHAPES do
		table.insert(items, { id = s[1], kind = "shape", price = s[2], name = names[s[1]], look = { color = s[3] } })
	end
	for _, a in Abilities.items() do
		table.insert(items, a)
	end
	-- VIP pass rewards (Game/Robux grants them): never buyable with Tickets (price = inf); the UI hides unowned ones
	table.insert(items, { id = "skin_vipgold", kind = "skin", price = math.huge, vip = true, look = { color = Color3.fromRGB(255, 196, 40), material = Enum.Material.Neon } })
	table.insert(items, { id = "trail_golddust", kind = "trail", price = math.huge, vip = true, look = { color = Color3.fromRGB(255, 215, 90) } })
	-- rev 10: the Starter Bundle's exclusive skin (Game/Offers grants it; never sold for Tickets; hidden until owned)
	table.insert(items, { id = "skin_sunburst", kind = "skin", price = math.huge, exclusive = true, look = { color = Color3.fromRGB(255, 170, 30), material = Enum.Material.Neon } })
	return items
end

KitConfig.UpgradeIds = { "ballValue", "pegBonus", "binPower", "ringReach" }
KitConfig.ProductKeys = { "TicketHandful", "TicketBucket", "TicketCrate", "TicketVault", "ServerFever", "StarterBundle" }

function KitConfig.saveDefaults(): { [string]: any }
	return {
		upgrades = { ballValue = 1, pegBonus = 1, binPower = 1, ringReach = 1 },
		strength = { level = 1, xp = 0 },
		speed = { level = 1, xp = 0 },
		supersize = 0,
		visited = 1,
		tutorial = 0,
		stats = { drops = 0, balls = 0, jackpots = 0, rings = 0 },
		last10 = {},
	}
end

function KitConfig.build(hooks: { [string]: any }): { [string]: any }
	return {
		storeName = "MegaBallDrop_v5", -- owner resets 2026-12-11 (v1), 2026-12-13 (v2, v3, v4); old stores kept on Roblox
		saveDefaults = KitConfig.saveDefaults(),
		remotes = {
			Pour = { kind = "event", args = { "bool" }, perSec = 10, burst = 12 },
			Upgrade = {
				kind = "function",
				args = { { t = "enum", values = KitConfig.UpgradeIds }, { t = "int", min = 1, max = 1000, optional = true } },
				perSec = 6,
				burst = 10,
			},
			GameSync = { kind = "function", args = {}, perSec = 2, burst = 4 },
			BuyFloor = { kind = "function", args = { { t = "int", min = 1, max = #Config.Floors } }, perSec = 2, burst = 3 },
			ClaimMilestone = { kind = "function", args = { { t = "enum", values = Config.Goals.Order } }, perSec = 4, burst = 6 },
			Train = { kind = "event", args = { { t = "int", min = 0, max = #Layout.Stations } }, perSec = 2, burst = 4 },
			SkipSlide = { kind = "event", args = {}, perSec = 2, burst = 2 },
			Supersize = { kind = "function", args = { "bool" }, perSec = 1, burst = 2 },
			StoreQuote = {
				kind = "function",
				args = { { t = "enum", values = KitConfig.ProductKeys } },
				perSec = 2,
				burst = 4,
			},
			Tool = {
				kind = "event",
				args = { { t = "enum", values = { "SpeedCoil", "JumpCoil" } }, "bool" },
				perSec = 2,
				burst = 4,
			},
			CantAfford = { kind = "function", args = { { t = "str", len = 64 } }, perSec = 2, burst = 3 }, -- rev 10 §18.4; patch 4: every click
			GuideSeen = { kind = "event", args = { { t = "str", len = 32 } }, perSec = 2, burst = 4 }, -- patch 4 (Game/Guide)
			Carpet = {
				kind = "function",
				args = { { t = "int", min = 1, max = #Config.Floors } },
				perSec = 1,
				burst = 2,
			},
			TasteTop = { kind = "function", args = {}, perSec = 1, burst = 2 }, -- owner 2026-12-17 (Tools.taste)
			GameEvent = { kind = "event", dir = "out" },
			Balls = { kind = "event", dir = "out" },
			Fx = { kind = "event", dir = "out" },
		},
		currency = { name = "Tickets", perPoint = 0, minimum = 0, winBonus = 0 },
		score = {
			leaderstats = {},
			live = false,
			top = { store = "MBD_BestDrop_v5", size = 10, refresh = 60, writeEvery = 30 },
		},
		-- Golden Hour rides on the kit's rounds (Game/Events): no score, no payout, no winner screen.
		rounds = {
			lobby = Config.Golden.Lobby,
			countdown = Config.Golden.Countdown,
			roundTime = Config.Golden.Round,
			results = Config.Golden.Results,
			minPlayers = 1,
			entry = "auto",
			earlyEnd = "none",
			lateJoin = true,
			lateJoinUntil = 60,
		},
		shop = {
			items = KitConfig.shopItems(),
			starter = { "skin_classic", "shape_ball" },
			onEquip = hooks.onEquip,
			kinds = { "shape" }, -- owner 2026-12-13: the Shapes tab (needs the Kit's shop.kinds)
			onAbility = hooks.onAbility,
			abilityNeedsRound = false,
		},
		daily = { streak = Config.Daily.Streak, perDay = Config.Daily.PerDay, pool = Config.Daily.Pool },
		social = { percentPerFriend = Config.Social.PerFriend, cap = Config.Social.Cap },
		podium = false,
		hooks = hooks,
	}
end

return KitConfig
