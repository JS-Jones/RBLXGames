--!strict
--[[
	Game/KitConfig: the Kit.Start config for Don't Shoot the Pigeons! (contract §1.1). Values come from Shared/Config.
	KitConfig.build(hooks, extra): cfg     extra = { won = fn(h, reason, entry) -> boolean?, qualifies = fn(h)? }
	rounds (1 kit round = 1 match), score (Crumbs label + Wins), currency (+ K5 boost = Kit.boost: VIP x1.25, 2x,
	Rookie Flock x2, Bread Rain FEVER), podium, nextGoal, remotes, shop (6 kinds, K6 pass items), robux, offers,
	events (FEVER only). Lives OFF. extra = { won, qualifies, onEquip, breadRain(h), busy(h) }
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Content = require(ReplicatedStorage.Shared.Content)

local KitConfig = {}

-- every game remote (contract §5); inbound need a loaded player
function KitConfig.remotes(): { [string]: any }
	return {
		TurretAim = { kind = "unreliable", args = { "vec3", "bool" }, perSec = 20, burst = 24 },
		TurretFire = { kind = "event", args = { "vec3" }, perSec = 6, burst = 6 },
		TurretAbility = { kind = "event", args = { { t = "enum", values = { "Barrage", "EmpPulse", "MegaShell", "Lockdown" } } }, perSec = 2, burst = 2 },
		Dash = { kind = "event", args = { "vec3" }, perSec = 4, burst = 4 },
		PigeonAbility = {
			kind = "event",
			args = { { t = "enum", values = { "PoopBomb", "Invisibility", "ShowOff", "Blink", "MindSwap", "DiscoPigeon", "FlockShield" } }, { t = "vec3", optional = true } }, -- Blink steer dir
			perSec = 3,
			burst = 3,
		},
		Ready = { kind = "event", args = { "bool" }, perSec = 3, burst = 4 },
		DraftPick = { kind = "event", args = { "id" }, perSec = 2, burst = 3 },
		Snowballs = { kind = "event", dir = "out" }, -- paint shells (name kept from contract v3 for the views)
		GameEvent = { kind = "event", dir = "out" },
	}
end

-- a shop tile colour per item from the world-builder's Models.Looks (rarity colour if a look is missing)
local function looks(): any
	local models = ReplicatedStorage.Shared:FindFirstChild("Models")
	local mod = models and models:FindFirstChild("Looks")
	if mod and mod:IsA("ModuleScript") then
		local ok, L = pcall(require, mod)
		if ok then
			return L
		end
	end
	return nil
end

local function lookOf(L: any, id: string, kind: string, rarity: number): { [string]: any }
	local c1, c2 = nil, nil
	if L then
		if kind == "bird" and L.Birds and L.Birds[id] then
			c1, c2 = L.Birds[id].body, L.Birds[id].wings
		elseif kind == "turret" and L.Turrets and L.Turrets[id] then
			c1 = L.Turrets[id].tint
		elseif kind == "trail" and L.Trails and L.Trails[id] then
			local cs = L.Trails[id].colors or {}
			c1, c2 = cs[1], cs[2]
		elseif kind == "poof" and L.Poofs and L.Poofs[id] then
			local cs = L.Poofs[id].colors or {}
			c1, c2 = cs[1], cs[2]
		elseif kind == "shell" and L.Shells and L.Shells[id] then
			c1 = L.Shells[id].color
		end
		if typeof(c1) ~= "Color3" and L.rarityColor then
			local ok, c = pcall(L.rarityColor, rarity)
			c1 = if ok then c else nil
		end
	end
	local look: { [string]: any } = {}
	look.color = if typeof(c1) == "Color3" then c1 else Color3.fromRGB(200, 200, 210)
	look.color2 = if typeof(c2) == "Color3" then c2 else look.color
	return look
end

function KitConfig.shopItems(): { any }
	local L = looks()
	local out = {}
	for _, it in Config.Shop.items do
		table.insert(out, {
			id = it.id,
			kind = it.kind,
			price = it.price,
			rarity = it.rarity,
			pass = it.pass,
			name = (Content.Items :: any)[it.id] or it.id,
			look = lookOf(L, it.id, it.kind, it.rarity),
		})
	end
	return out
end

function KitConfig.build(hooks: { [string]: any }, extra: { [string]: any }?): { [string]: any }
	local x = extra or {}
	local cur = table.clone(Config.Currency) :: { [string]: any }
	cur.won = x.won
	cur.qualifies = x.qualifies
	cur.boost = x.boost
	local robux = table.clone(Config.Robux) :: { [string]: any }
	robux.products = table.clone(Config.Robux.products)
	robux.products.BreadRain = table.clone(Config.Robux.products.BreadRain) :: any;
	(robux.products.BreadRain :: any).grant = x.breadRain
	local offers = table.clone(Config.Offers) :: { [string]: any }
	offers.afford = table.clone(Config.Offers.afford) :: any
	offers.afford.busy = x.busy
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
		shop = { items = KitConfig.shopItems(), starter = Config.Shop.starter, kinds = Config.Shop.kinds, onEquip = x.onEquip },
		robux = robux,
		offers = offers,
		events = { order = {}, length = 60, gap = 240, feverMult = Config.Events.feverMult },
		hooks = hooks,
	}
end

return KitConfig
