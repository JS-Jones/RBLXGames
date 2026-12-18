--!strict
--[[
	Game/KitConfig: the Kit.Start config (owner: gameplay-engineer; contract §1.1, §3). Data in Shared/Config; the
	functions (rewards, pack amounts, resets, effects) come from the game systems through `fns`.
	KitConfig.build(hooks, fns): cfg
		hooks = { onJoin, onLeave, onCharacter }
		fns = { avg(h): number, rebirthReset(h, d), rebirthBusy(h): string?, ability(h, item): boolean,
		        onEquip(h, item?, kind), richRocks(h): boolean, padPrice(id): number?, busy(h): boolean,
		        total(h), best(h), areas(h), rebirths(h): number, passGranted(h, key),
		        cheapest(h): number? (the cheapest visible pad's price; else the rebirth cost; caps rewards) }
	Remotes (ReplicatedStorage.Remotes): Pour (event, bool), Mine (event, str <= 24), BuyPad (function, id), SetAuto
	(event, bool), GameSync (function), GuideSeen (event, str <= 16), ClientError (event, str <= 300, 1/s burst 5);
	out: GameEvent (name, payload), Balls (buffer). The kit adds KitAction / KitEvent (Shop, Prestige, Milestones,
	Daily, Robux, Offers incl. CantAfford and Quote).
	saveDefaults has NO `rev` key (Store.fill would stamp it onto old blobs).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config) :: any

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
	total = 0,
	richLeft = 0,
	last10 = {},
	runSecs = 0, -- F7: play time this run (s; counts while in game)
	lastRun = 0, -- F7: the previous run's play time (s; 0 = no rebirth yet)
	savedAt = 0,
	saveSeq = 0,
}

local function scaled(fns: any, h: any, k: number, min: number): number
	local ok, avg = pcall(fns.avg, h)
	return math.max(min, k * (if ok and type(avg) == "number" then avg else 0))
end

-- rev 3.3: Goals, Daily quests and the streak pay max(min, min(k x avg, CapFrac x the cheapest visible pad))
local function capped(fns: any, h: any, k: number, min: number): number
	local v = scaled(fns, h, k, min)
	local ok, cheapest = pcall(fns.cheapest, h)
	if ok and type(cheapest) == "number" and cheapest > 0 then
		v = math.max(min, math.min(v, Config.Goals.CapFrac * cheapest))
	end
	return v
end

local function tracks(fns: any): { any }
	local G = Config.Goals
	local function reward(k: number): (any, number, number) -> number
		return function(h: any): number
			return math.floor(capped(fns, h, k, G.Min))
		end
	end
	return {
		{ id = "pads", stat = "pads", steps = G.pads.steps, reward = reward(G.pads.k) },
		{ id = "rocks", stat = "rocks", steps = G.rocks.steps, reward = reward(G.rocks.k) },
		{ id = "drops", stat = "drops", steps = G.drops.steps, reward = reward(G.drops.k) },
		{ id = "areas", steps = G.areas.steps, reward = reward(G.areas.k), value = fns.areas },
		{
			id = "bestdrop",
			value = fns.best,
			step = function(i: number): number?
				return if i <= G.bestdrop.max then G.bestdrop.from * 10 ^ (i - 1) else nil
			end,
			reward = reward(G.bestdrop.k),
		},
		{ id = "jackpots", stat = "jackpots", steps = G.jackpots.steps, reward = reward(G.jackpots.k) },
		{ id = "rebirths", info = true, steps = G.rebirths.steps, value = fns.rebirths },
	}
end

local function robux(fns: any): any
	local R = Config.Robux
	local products = {}
	for key, p in R.products do
		local e: any = { id = p.id, robux = p.robux, name = key }
		if p.k then
			e.amount = function(h: any): number
				return math.floor(scaled(fns, h, p.k, p.min))
			end
			if key == "StarterBundle" then
				e.mult = false -- the Daily Deal never stacks on the bundle
			end
		elseif key == "RichRocks" then
			e.grant = fns.richRocks
		end
		products[key] = e
	end
	local passes = {}
	for key, p in R.passes do
		passes[key] = { id = p.id, robux = p.robux, name = key, mult = p.mult, items = p.items, onGrant = function(h: any)
			fns.passGranted(h, key)
		end }
	end
	return { products = products, passes = passes, receiptStore = R.receiptStore, ledger = R.ledger,
		passRetry = R.passRetry, quoteTtl = R.quoteTtl }
end

function KitConfig.build(hooks: { [string]: any }, fns: { [string]: any }): { [string]: any }
	local D = Config.Daily
	local O = Config.Offers
	local afford = table.clone(O.afford)
	afford.costOf = function(_h: any, item: string): number?
		local id = string.match(item, "^pad:(.+)$")
		return if id then fns.padPrice(id) else nil
	end
	-- F6: no can't-afford offer at all until real ids exist (read at call time, so tests can flip the flag)
	afford.busy = function(h: any): boolean
		return not Config.Monetization.Enabled or fns.busy(h)
	end
	local P = Config.Prestige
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
			ClientError = { kind = "event", args = { { t = "str", len = Config.Beacon.Len } }, perSec = 1, burst = 5, needsLoaded = false },
			GameEvent = { kind = "event", dir = "out" },
			Balls = { kind = "event", dir = "out" },
		},
		currency = { name = "Cash", perPoint = 0, minimum = 0, winBonus = 0 },
		score = { leaderstats = {}, top = { store = "RT_BestDrop_v1", size = 10 } },
		podium = false,
		shop = { items = Config.Shop.items, onAbility = fns.ability, onEquip = fns.onEquip, abilityNeedsRound = false },
		prestige = { base = P.base, growth = P.growth, spendAll = P.spendAll, cap = P.cap, curve = P.curve,
			factor = P.factor, reset = fns.rebirthReset, busy = fns.rebirthBusy },
		milestones = { tracks = tracks(fns) },
		daily = {
			streak = D.streak,
			perDay = D.perDay,
			pool = D.pool,
			scale = function(h: any, base: number, kind: string): number?
				if kind == "streak" then
					return capped(fns, h, base / D.StreakDiv, base)
				end
				return capped(fns, h, D.Scale, base)
			end,
		},
		events = Config.Events,
		boards = {
			size = Config.Boards.size,
			refresh = Config.Boards.refresh,
			writeEvery = Config.Boards.writeEvery,
			boards = {
				{ id = "Total", store = "RT_Total_v1", mode = "max", value = fns.total },
				{ id = "Rebirths", store = "RT_Rebirths_v1", mode = "max", value = fns.rebirths },
			},
		},
		robux = robux(fns),
		offers = { starter = O.starter, deal = O.deal, afford = afford },
		hooks = hooks,
	}
end

return KitConfig
