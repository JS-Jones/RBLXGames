--!strict
--[[
	Kit.Server.Store: ONE saved blob per player for the whole kit plus the game's own keys.
	Real players go through Lib.Data (pcall, retries, no-DataStore fallback). Fakes (id < 0) NEVER touch a DataStore:
	they use an injectable backend (default: an in-memory table keyed by id, so remove + re-add proves persistence).

	Blob = { coins, best, rounds, wins, shop = { owned = { [id]: true }, equipped = { [kind]: id } },
	         coll = { found = { [id]: count }, equipped = { string } }, daily = {...}, game = cfg.saveDefaults }
	Store.Start(name, saveDefaults?)           creates the Lib.Data store and hooks players (once)
	Store.onLoaded(fn(h, data)) / Store.onLeaving(fn(h, data))   leaving runs BEFORE the final save
	Store.loadFake(h)                          loads a fake from the backend (synchronous), then fires onLoaded
	Store.releaseFake(h)                       fires onLeaving, saves to the backend, forgets it
	Store.isLoaded(h): boolean                 false until the load finished AND the kit set the player up;
	                                           every remote/action is rejected until then (Lib.Data puts defaults
	                                           in its cache before the load completes)
	Store.get(h): Blob?    Store.update(h, fn(data)): boolean    Store.save(h) (async for real players)
	Store.canSave(h): boolean
	Store.setBackend(b?) where b = { load: (id) -> table?, save: (id, table) -> () }; nil = the memory backend
	Store.resetMemory()                        clears the memory backend and every fake's data (tests)
	Store.fill(data)                           fills missing nested keys from the defaults (safe schema growth)
	Kit v2:
	Store.saveNow(h): boolean                  a SYNCHRONOUS durable save (yields on real players; fakes: the backend).
	                                           Gated on isLoaded + canSave. Use it before granting Robux receipts.
	Store.isNew(h): boolean                    this load found no saved blob (a brand-new account). Invites and
	                                           offers' first-session rules use it. Fakes: true until their first save.
	Store.failSaves(n)                         tests: the next n saveNow calls fail
	Session lock (opt-in, Lib.Data opts; Kit.Start cfg.saveOptions = { sessionLock = true, loadFail = "kick" }):
	Store.Start(name, saveDefaults?, saveOptions?)   saveOptions go to Lib.Data.new (nil = the old behaviour)
	Store.sessionBackend(ds: Lib.Data store): Backend   fakes load / save / release through ds:Open / ds:Write, so
	                                           tests run the real lock code (two Data instances on one
	                                           Data.memoryStore() = two servers). A failed load = defaults, never
	                                           saved; a lost lock stops the fake's saves (Store.canSave false).
	Store.shutdown(limit?)                     what BindToClose does: onLeaving for everyone, then every final save
	                                           (real players via Lib.Data:Close, fakes via the backend) in parallel,
	                                           waiting until all are done or the limit (25 s). Tests call it.
	Store.crashFake(h)                         tests: the server dies; the fake is forgotten with no leave callbacks
	                                           and no save (its lock stays in the store)
	Kit v2 blob keys (all filled for old saves): receipts { purchaseId }, offers { firstJoin, starter, boostLeft },
	miles { [track]: claimed step }, counters { [stat]: number }, prestige (level), invite { by, t0, secs, acts,
	paid, count }, robux { tools = { [key]: boolean } }
]]
local Players = game:GetService("Players")

local Data = require(script.Parent.Parent.Parent.Data)
local Handles = require(script.Parent.Handles)

type Handle = Handles.Handle

local Store = {}

-- load may return (nil, "failed"): play with defaults, never saved. save gets release = true on the final save
-- and may return (false, "lost" | reason); nil counts as written.
export type Backend = {
	load: (number) -> ({ [string]: any }?, string?),
	save: (number, { [string]: any }, boolean?) -> (boolean?, string?),
}

local KIT_DEFAULTS: { [string]: any } = {
	coins = 0,
	best = 0,
	rounds = 0,
	wins = 0,
	shop = { owned = {}, equipped = {} },
	coll = { found = {}, equipped = {} },
	daily = { streak = 0, lastClaim = -1, day = -1, picks = {}, progress = {}, done = {} },
	game = {},
	-- Kit v2
	receipts = {},
	offers = { firstJoin = 0, starter = false, boostLeft = 0 },
	miles = {},
	counters = {},
	prestige = 0,
	invite = { by = 0, t0 = 0, secs = 0, acts = 0, paid = false, count = 0 },
	robux = { tools = {} },
}

local function deepCopy(t: any): any
	if type(t) ~= "table" then
		return t
	end
	local c = {}
	for k, v in t do
		c[k] = deepCopy(v)
	end
	return c
end

local defaults: { [string]: any } = deepCopy(KIT_DEFAULTS)
local dataStore: Data.Store? = nil
local started = false
local fakeData: { [number]: { [string]: any } } = {}
local ready: { [number]: boolean } = {}
local memory: { [number]: { [string]: any } } = {}
local fresh: { [number]: boolean } = {}
local failSaveCount = 0
local noSave: { [number]: boolean } = {} -- fakes whose load failed or whose lock was lost
local loadedFns: { (Handle, { [string]: any }) -> () } = {}
local leavingFns: { (Handle, { [string]: any }) -> () } = {}

local memoryBackend: Backend = {
	load = function(id: number)
		local m = memory[id]
		return if m then deepCopy(m) else nil
	end,
	save = function(id: number, d: { [string]: any })
		memory[id] = deepCopy(d)
	end,
}
local backend: Backend = memoryBackend

-- Fills missing keys (recursively for non-empty dictionary defaults) and fixes wrong types.
local function fill(d: { [string]: any }, defs: { [string]: any })
	for k, v in defs do
		local cur = d[k]
		if cur == nil or type(cur) ~= type(v) then
			d[k] = deepCopy(v)
		elseif type(v) == "table" and next(v) ~= nil and #v == 0 then
			fill(cur, v)
		end
	end
end

function Store.fill(d: { [string]: any })
	fill(d, defaults)
end

local function runAll(list: { (Handle, { [string]: any }) -> () }, h: Handle, d: { [string]: any }, what: string)
	for _, fn in list do
		local ok, err = pcall(fn, h, d)
		if not ok then
			warn("[Kit.Store] " .. what .. " error: " .. tostring(err))
		end
	end
end

function Store.Start(name: string, saveDefaults: { [string]: any }?, saveOptions: Data.Options?)
	if started then
		return
	end
	started = true
	defaults = deepCopy(KIT_DEFAULTS)
	defaults.game = deepCopy(saveDefaults or {})
	local ds = Data.new(name, defaults, saveOptions)
	dataStore = ds
	ds:OnLoaded(function(player: Player, d: { [string]: any })
		if player.Parent ~= Players then
			return
		end
		fill(d, defaults)
		local h = Handles.fromPlayer(player)
		fresh[h.id] = ds:WasNew(player)
		runAll(loadedFns, h, d, "onLoaded")
		ready[h.id] = true
	end)
	ds:OnLeaving(function(player: Player, d: { [string]: any })
		local h = Handles.of(player)
		if h then
			runAll(leavingFns, h, d, "onLeaving")
			ready[h.id] = nil
		end
	end)
	ds:Start()
end

function Store.onLoaded(fn: (Handle, { [string]: any }) -> ())
	table.insert(loadedFns, fn)
end

function Store.onLeaving(fn: (Handle, { [string]: any }) -> ())
	table.insert(leavingFns, fn)
end

function Store.loadFake(h: Handle)
	assert(h.fake and h.id < 0, "Store.loadFake: fakes only")
	local saved, status = backend.load(h.id)
	noSave[h.id] = if status == "failed" then true else nil
	fresh[h.id] = saved == nil
	local d = saved or {}
	fill(d, defaults)
	fakeData[h.id] = d
	runAll(loadedFns, h, d, "onLoaded")
	ready[h.id] = true
end

function Store.releaseFake(h: Handle)
	local d = fakeData[h.id]
	if not d then
		return
	end
	runAll(leavingFns, h, d, "onLeaving")
	if not noSave[h.id] then
		backend.save(h.id, d, true)
	end
	fakeData[h.id] = nil
	ready[h.id] = nil
	noSave[h.id] = nil
end

function Store.crashFake(h: Handle)
	fakeData[h.id] = nil
	ready[h.id] = nil
	noSave[h.id] = nil
end

local function fakeSave(id: number, d: { [string]: any }, release: boolean?): boolean
	if noSave[id] then
		return false
	end
	local ok, why = backend.save(id, d, release)
	if why == "lost" then
		noSave[id] = true
	end
	return ok ~= false
end

function Store.isLoaded(h: Handle): boolean
	return ready[h.id] == true and h.present
end

function Store.get(h: Handle): { [string]: any }?
	if h.fake then
		return fakeData[h.id]
	end
	local p = h.player
	local ds = dataStore
	if p and ds then
		return ds:Get(p)
	end
	return nil
end

function Store.update(h: Handle, fn: ({ [string]: any }) -> ()): boolean
	local d = Store.get(h)
	if not d then
		return false
	end
	fn(d)
	return true
end

function Store.save(h: Handle)
	if h.fake then
		local d = fakeData[h.id]
		if d then
			fakeSave(h.id, d)
		end
		return
	end
	local p = h.player
	local ds = dataStore
	if p and ds then
		task.spawn(ds.Save, ds, p)
	end
end

function Store.canSave(h: Handle): boolean
	if h.fake then
		return fakeData[h.id] ~= nil and not noSave[h.id]
	end
	local p = h.player
	local ds = dataStore
	return p ~= nil and ds ~= nil and ds:CanSave(p)
end

function Store.isNew(h: Handle): boolean
	return fresh[h.id] == true
end

function Store.failSaves(n: number)
	failSaveCount = math.max(0, math.floor(n))
end

function Store.saveNow(h: Handle): boolean
	if not (Store.isLoaded(h) and Store.canSave(h)) then
		return false
	end
	if failSaveCount > 0 then
		failSaveCount -= 1
		return false
	end
	if h.fake then
		local d = fakeData[h.id]
		if not d then
			return false
		end
		return fakeSave(h.id, d)
	end
	local p = h.player
	local ds = dataStore
	if not (p and ds) then
		return false
	end
	return ds:Save(p)
end

function Store.setBackend(b: Backend?)
	backend = b or memoryBackend
end

function Store.sessionBackend(ds: Data.Store): Backend
	local open: { [number]: Data.Session } = {}
	return {
		load = function(id: number)
			local s, saved, status = ds:Open(tostring(id))
			if not s then
				return nil, "failed"
			end
			open[id] = s
			return saved, status
		end,
		save = function(id: number, d: { [string]: any }, release: boolean?)
			local s = open[id]
			if not s then
				return false, "closed"
			end
			local ok, why = ds:Write(s, d, release)
			if release then
				open[id] = nil
			end
			return ok, why
		end,
	}
end

function Store.shutdown(limit: number?)
	local lim = limit or 25
	local pending = 0
	local ds = dataStore
	if ds then
		pending += 1
		task.spawn(function()
			pcall(ds.Close, ds, lim)
			pending -= 1
		end)
	end
	local list = {}
	for id, d in fakeData do
		local h = Handles.get(id)
		if h then
			table.insert(list, { h = h, d = d })
		end
	end
	for _, it in list do
		runAll(leavingFns, it.h, it.d, "onLeaving")
	end
	for _, it in list do
		pending += 1
		task.spawn(function()
			pcall(fakeSave, it.h.id, it.d, true)
			noSave[it.h.id] = true -- released: no more saves this session
			pending -= 1
		end)
	end
	local t0 = os.clock()
	while pending > 0 and os.clock() - t0 < lim do
		task.wait(0.05)
	end
end

function Store.resetMemory()
	table.clear(memory)
	table.clear(fresh)
	table.clear(noSave)
	failSaveCount = 0
	for id in fakeData do
		ready[id] = nil
	end
	table.clear(fakeData)
end

return Store
