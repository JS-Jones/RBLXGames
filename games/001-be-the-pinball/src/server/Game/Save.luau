--!strict
-- Save: the saved data (GDD 22 + version), migration and the global best board (design/contract.md 5.3).
--   Save.Defaults, Save.Version, Save.migrate(data) -> data (pure: fills nested defaults, fixes types, upgrades)
--   Save.Start()          a Lib.Data store; OnLoaded -> Registry/attributes; OnLeaving -> pays the game before the save
--   Save.submitBest(ps, force?)   OrderedDataStore, at most once per Data.BestWriteInterval, only on improvement
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")

local Config = require(ReplicatedStorage.Shared.Config)
local Data = require(ReplicatedStorage.Lib.Data)
local Clock = require(script.Parent.Clock)
local Registry = require(script.Parent.Registry)
local Sys = require(script.Parent.Sys)

type PState = Registry.PState

local Save = {}

Save.Version = Config.Data.Version

local function defaultStats(): { [string]: any }
	return { catches = 0, assists = 0, rexBonks = 0, medals = { 0, 0, 0 }, podiums = { 0, 0, 0 }, crownSteals = 0 }
end

Save.Defaults = {
	version = Config.Data.Version,
	gamesPlayed = 0,
	tutorialEchoDone = false,
	bestScore = 0,
	fossils = 0,
	fossilsLifetime = 0,
	index = {},
	stars = {},
	companions = {},
	owned = { [Config.Shop.DefaultOrb] = true, [Config.Shop.DefaultTrail] = true },
	equippedOrb = Config.Shop.DefaultOrb,
	equippedTrail = Config.Shop.DefaultTrail,
	lanterns = 0,
	streakDay = 0,
	streakLastDay = 0,
	streakTotal = 0,
	challengeDay = 0,
	challenges = {},
	challengesAllPaid = false,
	pityEpic = 0,
	pityLegendary = 0,
	everEpic = false,
	lurePending = "Rare", -- rev 4: a new account's first catch is Rare+ (the private Rare Lure after its first launch)
	equippedAbility = "", -- rev 4: one ability, locked in at round entry
	stats = defaultStats(),
	recentGames = {},
} :: { [string]: any }

local function deepCopy(v: any): any
	if type(v) ~= "table" then
		return v
	end
	local c = {}
	for k, x in v do
		c[k] = deepCopy(x)
	end
	return c
end
Save.deepCopy = deepCopy

local function numberOr(v: any, d: number, lo: number?, hi: number?): number
	if type(v) ~= "number" or v ~= v then
		return d
	end
	local r = v
	if lo then
		r = math.max(lo, r)
	end
	if hi then
		r = math.min(hi, r)
	end
	return r
end

local function countMap(v: any): { [string]: number }
	local out = {}
	if type(v) == "table" then
		for k, n in v do
			if type(k) == "string" and type(n) == "number" and n == n then
				out[k] = math.max(0, math.floor(n))
			end
		end
	end
	return out
end

-- Pure: returns `data` (mutated in place) with every key present and well-typed. migrate({}) equals the Defaults.
function Save.migrate(data: { [string]: any }): { [string]: any }
	local d = if type(data) == "table" then data else {}
	for k, v in Save.Defaults do
		if d[k] == nil or type(d[k]) ~= type(v) then
			d[k] = deepCopy(v)
		end
	end
	d.gamesPlayed = numberOr(d.gamesPlayed, 0, 0)
	d.bestScore = numberOr(d.bestScore, 0, 0)
	d.fossils = numberOr(d.fossils, 0, 0)
	d.fossilsLifetime = numberOr(d.fossilsLifetime, 0, 0)
	d.lanterns = numberOr(d.lanterns, 0, 0, Config.Lantern.MaxCharges)
	d.streakDay = numberOr(d.streakDay, 0, 0, 7)
	d.index = countMap(d.index)
	d.stars = countMap(d.stars)
	-- owned: the defaults are always owned
	local owned = {}
	for k, v in d.owned do
		if type(k) == "string" and v == true then
			owned[k] = true
		end
	end
	owned[Config.Shop.DefaultOrb] = true
	owned[Config.Shop.DefaultTrail] = true
	d.owned = owned
	if not owned[d.equippedOrb] then
		d.equippedOrb = Config.Shop.DefaultOrb
	end
	if not owned[d.equippedTrail] then
		d.equippedTrail = Config.Shop.DefaultTrail
	end
	-- companions: <= 3 distinct strings
	local comps, seen = {}, {}
	for _, c in d.companions do
		if type(c) == "string" and not seen[c] and #comps < Config.Index.MaxCompanions then
			seen[c] = true
			table.insert(comps, c)
		end
	end
	d.companions = comps
	-- challenges: a list of { id, progress, done }
	local ch = {}
	for _, c in d.challenges do
		if type(c) == "table" and type(c.id) == "string" then
			table.insert(ch, { id = c.id, progress = numberOr(c.progress, 0, 0), done = c.done == true })
		end
	end
	d.challenges = ch
	if d.lurePending ~= "" and d.lurePending ~= "Rare" and d.lurePending ~= "Epic" and d.lurePending ~= "Legendary" then
		d.lurePending = ""
	end
	if type(d.equippedAbility) ~= "string" or (d.equippedAbility ~= "" and not (d.owned and d.owned[d.equippedAbility])) then
		d.equippedAbility = ""
	end
	-- stats: nested defaults
	local st = d.stats
	for k, v in defaultStats() do
		if st[k] == nil or type(st[k]) ~= type(v) then
			st[k] = v
		end
	end
	for _, key in { "medals", "podiums" } do
		local arr = st[key]
		for i = 1, 3 do
			arr[i] = numberOr(arr[i], 0, 0)
		end
	end
	-- recentGames: <= 5 entries of { fossils, score, catches }
	local rg = {}
	for _, g in d.recentGames do
		if type(g) == "table" then
			table.insert(rg, { fossils = numberOr(g.fossils, 0), score = numberOr(g.score, 0), catches = numberOr(g.catches, 0) })
		end
	end
	while #rg > 5 do
		table.remove(rg, 1)
	end
	d.recentGames = rg
	-- version upgrades go here (v1 is the first schema)
	d.version = Config.Data.Version
	return d
end

---------------------------------------------------------------------------------------------------------------------
-- Live store
---------------------------------------------------------------------------------------------------------------------
local store: Data.Store? = nil
local bestStore: OrderedDataStore? = nil
local lastBestWrite: { [number]: number } = {}
local lastBestValue: { [number]: number } = {}

function Save.store(): Data.Store?
	return store
end

-- Called once a player's data is ready (loaded, or the load timed out): attributes and the join systems.
function Save.ready(ps: PState)
	if ps.loaded then
		return
	end
	ps.loaded = true
	Registry.setAttr(ps, "DataReady", true)
	Registry.setAttr(ps, "DataSaves", ps.canSave)
	if Sys.Hub then
		Sys.Hub.refreshAttrs(ps)
	end
	for _, name in { "Daily", "Social" } do
		local sys = Sys[name]
		if sys then
			local ok, err = pcall(sys.onJoin, ps)
			if not ok then
				warn("[Save] onJoin failed:", name, err)
			end
		end
	end
end

function Save.submitBest(ps: PState, force: boolean?)
	local p = ps.player
	local bs = bestStore
	if not p or not bs or not ps.canSave then
		return
	end
	local best = ps.data.bestScore
	if type(best) ~= "number" or best <= (lastBestValue[ps.id] or 0) then
		return
	end
	local now = Clock.now()
	if not force and now - (lastBestWrite[ps.id] or -math.huge) < Config.Data.BestWriteInterval then
		return
	end
	lastBestWrite[ps.id] = now
	lastBestValue[ps.id] = best
	local key = tostring(ps.id)
	local value = math.floor(best)
	task.spawn(function()
		local ok, err = pcall(function()
			bs:SetAsync(key, value)
		end)
		if not ok then
			lastBestValue[ps.id] = nil
			warn("[Save] best score write failed:", err)
		end
	end)
end

-- Retry pending best-score writes (called from Game.Step at a low rate).
function Save.step()
	for _, ps in Registry.all() do
		if ps.player and ps.loaded and (ps.data.bestScore or 0) > (lastBestValue[ps.id] or 0) then
			Save.submitBest(ps)
		end
	end
end

function Save.bestStore(): OrderedDataStore?
	return bestStore
end

function Save.Start()
	if store then
		return
	end
	game:BindToClose(function()
		Sys.shuttingDown = true
	end)
	local okB, ods = pcall(function()
		return DataStoreService:GetOrderedDataStore(Config.Data.BestStore)
	end)
	if okB then
		bestStore = ods
	end
	local s = Data.new(Config.Data.Store, Save.Defaults)
	store = s
	s:OnLoaded(function(player, data)
		local ps = Registry.get(player) or Registry.add(player)
		Save.migrate(data)
		ps.data = data
		ps.canSave = s:CanSave(player)
		lastBestValue[ps.id] = data.bestScore
		Save.ready(ps)
		Registry.setAttr(ps, "DataSaves", ps.canSave)
		if Sys.Hub then
			Sys.Hub.refreshAttrs(ps)
		end
	end)
	s:OnLeaving(function(player)
		local ps = Registry.get(player)
		if ps then
			Registry.remove(ps, if Sys.shuttingDown then "Shutdown" else "Leave")
		end
	end)
	s:Start()
	-- The load timeout: play on (unsaved) defaults rather than block forever.
	Players.PlayerAdded:Connect(function(player)
		task.delay(Config.Data.LoadTimeout, function()
			local ps = Registry.get(player)
			if ps and not ps.loaded then
				local live = s:Get(player)
				if live then
					Save.migrate(live)
					ps.data = live
				end
				ps.canSave = false
				Save.ready(ps)
			end
		end)
	end)
end

function Save.reset()
	table.clear(lastBestWrite)
	table.clear(lastBestValue)
end

return Save
