--!strict
--[[
	Lib.Data: safe per-player saved data (server only).

	local store = Data.new("MyGame_v1", { coins = 0, wins = 0 }, opts?)
	store:Start()                       -- hooks PlayerAdded/PlayerRemoving/BindToClose and autosaves every 60 s
	local d = store:Get(player)         -- the live table (a copy of defaults until loaded), or nil if the player left
	store:Update(player, function(d) d.coins += 5 end)
	store:OnLoaded(function(player, data) ... end)   -- e.g. to set up leaderstats
	store:OnLeaving(function(player, data) ... end)  -- runs synchronously (each fn pcall-wrapped) in PlayerRemoving
	                                                 -- and in BindToClose, BEFORE the final save and before the
	                                                 -- cache is cleared (pay out a running game here). Once per player.
	store:IsLoaded(player): boolean     -- the load attempt finished (successfully or not)
	store:CanSave(player): boolean      -- false if the load failed, the lock was lost, or there's no DataStore
	store:Save(player): boolean         -- a synchronous save (yields; up to 3 tries); true = written
	store:WasNew(player): boolean       -- the load found no saved blob (a brand-new player, or no DataStore)

	- Every DataStore call is wrapped in pcall, with up to 3 retries and backoff.
	- If loading fails, the player plays with defaults and is NOT saved, so real data is never overwritten.
	- Missing keys are filled from the defaults (safe schema growth).
	- Works in Studio or a headless test with no DataStore access: it just doesn't persist.

	OPT-IN SESSION LOCK (opts.sessionLock = true; without opts nothing changes: GetAsync / SetAsync, 2 s close wait)
	Every read and write is an UpdateAsync. The blob carries `_lock = { j = JobId, s = session id, t = os.time() }`
	next to the normal keys, so a save stays readable by the old code (it ignores keys not in its defaults) and an
	old raw save is read by the new code (no lock = free).
	- Load: takes the lock. Held by another live server (heartbeat younger than staleAfter, default 150 s): retry every
	  retryEvery (2 s); after lockWait (15 s) take it over anyway (Roblox allows one session per account, so the old
	  session is ending; we load the newest DATA in the store). Older than staleAfter (a crashed server): take it now.
	  DataStore errors / throttling: retry with backoff until lockWait + errorWait (10 s), then the load FAILS:
	  defaults, never saved; opts.loadFail = "kick" kicks the player with a "please rejoin" message instead (not
	  in Studio). Worst-case loading time = 25 s: nobody waits forever.
	- Same server rejoin while the leave save is still running: the new load waits for it (up to lockWait).
	- Every save (autosave = the heartbeat, every opts.autosave = 60 s) writes only if the lock is still ours. Taken
	  over: the session is LOST, it never writes again, and the player is kicked (opts.onLost overrides).
	- The leave save releases the lock (no lock = the next server loads at once).
	OPT-IN SHUTDOWN (sessionLock or opts.closeWait = true): BindToClose saves every player in parallel and waits until
	all are done or closeLimit (25 s, inside Roblox's 30 s), instead of a fixed 2 s; a save already running (leave)
	isn't repeated.
	Key-level API (the kit's fake players and tests use it; real players go through it in lock mode):
	store:Open(key): (Session?, saved table?, status "ok" | "new" | "failed")
	store:Write(session, data?, release?): (boolean, reason?)   reason "lost" | "closed" | "error"; data nil = only
	                                                              release / heartbeat the lock
	store:Close(limit?)                 what BindToClose runs (leaving callbacks + parallel final saves); idempotent
	Data.memoryStore(latency?): a fake DataStore (UpdateAsync / GetAsync / SetAsync) for tests: shared by two
	  Data instances = two servers. :fail(n, msg?) makes the next n calls error; :raw(key) reads a deep copy.
	opts = { sessionLock, closeWait, loadFail = "play" | "kick", onLost = fn(player)?, store (a DataStore-like,
	  tests), jobId, now = fn() -> seconds, wait = fn(seconds), lockWait = 15, staleAfter = 150, retryEvery = 2,
	  errorWait = 10, autosave = 60, closeLimit = 25 }
]]

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Data = {}
Data.__index = Data

export type Session = { key: string, sid: string, state: string }

export type Options = {
	sessionLock: boolean?,
	closeWait: boolean?,
	loadFail: string?,
	onLost: ((Player) -> ())?,
	store: any?,
	jobId: string?,
	now: (() -> number)?,
	wait: ((number) -> ())?,
	lockWait: number?,
	staleAfter: number?,
	retryEvery: number?,
	errorWait: number?,
	autosave: number?,
	closeLimit: number?,
}

export type Store = typeof(setmetatable(
	{} :: {
		name: string,
		defaults: { [string]: any },
		store: any,
		cache: { [Player]: { [string]: any } },
		canSave: { [Player]: boolean },
		loaded: { [Player]: boolean },
		left: { [Player]: boolean },
		loadedCallbacks: { (Player, { [string]: any }) -> () },
		leavingCallbacks: { (Player, { [string]: any }) -> () },
		fresh: { [Player]: boolean },
		-- opt-in
		opts: Options,
		lock: boolean,
		closeMode: boolean,
		jobId: string,
		seq: number,
		sessions: { [string]: Session },
		sessionOf: { [Player]: Session },
		finals: { [Player]: boolean },
		closed: boolean,
	},
	Data
))

local function deepCopy(t: { [any]: any }): { [any]: any }
	local c = {}
	for k, v in t do
		c[k] = if type(v) == "table" then deepCopy(v) else v
	end
	return c
end

local function retry<T>(fn: () -> T): (boolean, T | string)
	local ok, result
	for attempt = 1, 3 do
		ok, result = pcall(fn)
		if ok then
			return true, result
		end
		task.wait(attempt)
	end
	return false, tostring(result)
end

function Data.new(name: string, defaults: { [string]: any }, opts: Options?): Store
	local o: Options = opts or {}
	local self = setmetatable({
		name = name,
		defaults = defaults,
		store = nil :: any,
		cache = {},
		canSave = {},
		loaded = {},
		left = {},
		loadedCallbacks = {},
		leavingCallbacks = {},
		fresh = {},
		opts = o,
		lock = o.sessionLock == true,
		closeMode = o.sessionLock == true or o.closeWait == true,
		jobId = o.jobId or (if game.JobId ~= "" then game.JobId else "studio-" .. tostring(math.random(1, 1e9))),
		seq = 0,
		sessions = {},
		sessionOf = {},
		finals = {},
		closed = false,
	}, Data)
	if o.store ~= nil then
		self.store = o.store
		return self
	end
	local ok, ds = pcall(function()
		return DataStoreService:GetDataStore(name)
	end)
	if ok then
		self.store = ds
	else
		warn("[Data] DataStore unavailable, progress will not save:", ds)
	end
	return self
end

function Data.Get(self: Store, player: Player): { [string]: any }?
	return self.cache[player]
end

function Data.Update(self: Store, player: Player, fn: ({ [string]: any }) -> ())
	local d = self.cache[player]
	if d then
		fn(d)
	end
end

function Data.OnLoaded(self: Store, fn: (Player, { [string]: any }) -> ())
	table.insert(self.loadedCallbacks, fn)
	for player, d in self.cache do
		task.spawn(fn, player, d)
	end
end

function Data.OnLeaving(self: Store, fn: (Player, { [string]: any }) -> ())
	table.insert(self.leavingCallbacks, fn)
end

function Data.IsLoaded(self: Store, player: Player): boolean
	return self.loaded[player] == true
end

function Data.CanSave(self: Store, player: Player): boolean
	if self.lock then
		local s = self.sessionOf[player]
		return self.canSave[player] == true and s ~= nil and s.state == "open"
	end
	return self.canSave[player] == true
end

local function runLeaving(self: Store, player: Player)
	if self.left[player] then
		return
	end
	self.left[player] = true
	local d = self.cache[player]
	if not d then
		return
	end
	for _, fn in self.leavingCallbacks do
		local ok, err = pcall(fn, player, d)
		if not ok then
			warn("[Data] OnLeaving error:", err)
		end
	end
end

function Data.WasNew(self: Store, player: Player): boolean
	return self.fresh[player] == true
end

-- ===== session lock (opt-in) =====

local function now(self: Store): number
	local f = self.opts.now
	return if f then f() else os.time()
end

local function pause(self: Store, s: number)
	local f = self.opts.wait
	if f then
		f(s)
	else
		task.wait(s)
	end
end

-- Real DataStores only: wait (up to 5 s) for UpdateAsync budget so a burst queues here instead of erroring.
local function budget(self: Store)
	if self.opts.store ~= nil then
		return
	end
	local t0 = os.clock()
	while os.clock() - t0 < 5 do
		local ok, b = pcall(function()
			return DataStoreService:GetRequestBudgetForRequestType(Enum.DataStoreRequestType.UpdateAsync)
		end)
		if not ok or b > 0 then
			return
		end
		task.wait(0.5)
	end
end

local function isOurs(self: Store, lock: any, sid: string): boolean
	return type(lock) == "table" and lock.s == sid and lock.j == self.jobId
end

function Data.Open(self: Store, key: string): (Session?, { [string]: any }?, string)
	local ds = self.store
	if not ds then
		return nil, nil, "failed"
	end
	local lockWait = self.opts.lockWait or 15
	local staleAfter = self.opts.staleAfter or 150
	local retryEvery = self.opts.retryEvery or 2
	local giveUp = lockWait + (self.opts.errorWait or 10)
	local t0 = now(self)
	-- the same server: an earlier session of this key is still saving (a quick leave + rejoin)
	local prev = self.sessions[key]
	while prev and prev.state == "closing" and now(self) - t0 < lockWait do
		pause(self, 0.25)
		prev = self.sessions[key]
	end
	self.seq += 1
	local sid = self.jobId .. "#" .. self.seq
	local attempt = 0
	local lastErr = "?"
	while true do
		attempt += 1
		local outcome: string? = nil
		local got: any = nil
		budget(self)
		local ok, err = pcall(function()
			ds:UpdateAsync(key, function(old: any)
				outcome, got = nil, nil
				local t = now(self)
				local lock = if type(old) == "table" then old._lock else nil
				if type(lock) == "table" and type(lock.s) == "string" then
					local held
					if lock.j == self.jobId then
						-- ours from an earlier session on this server: busy only while that session still runs
						local cur = self.sessions[key]
						held = cur ~= nil and cur.sid == lock.s and (cur.state == "open" or cur.state == "closing")
					else
						held = type(lock.t) == "number" and t - lock.t < staleAfter
					end
					if held and t - t0 < lockWait then
						outcome = "locked"
						return nil
					end
				end
				local new = {}
				if type(old) == "table" then
					for k, v in old do
						new[k] = v
					end
					got = old
				end
				new._lock = { j = self.jobId, s = sid, t = t }
				outcome = if got ~= nil then "ok" else "new"
				return new
			end)
		end)
		if ok and (outcome == "ok" or outcome == "new") then
			local s: Session = { key = key, sid = sid, state = "open" }
			self.sessions[key] = s
			local saved: { [string]: any }? = nil
			if got ~= nil then
				saved = deepCopy(got)
				;(saved :: any)._lock = nil
			end
			return s, saved, outcome :: string
		end
		if not ok then
			lastErr = tostring(err)
		end
		if now(self) - t0 >= giveUp then
			warn("[Data] Load gave up:", key, if ok then "locked" else lastErr)
			return nil, nil, "failed"
		end
		pause(self, if ok then retryEvery else math.min(attempt, retryEvery))
	end
end

-- Writes data (nil = only the lock) if the lock is still this session's; release clears the lock.
function Data.Write(self: Store, s: Session, data: { [string]: any }?, release: boolean?): (boolean, string?)
	local ds = self.store
	if not ds or s.state == "lost" or s.state == "closed" then
		return false, if s.state == "lost" then "lost" else "closed"
	end
	if s.state == "closing" and not release then
		return false, "closed" -- the final save is running
	end
	if release then
		s.state = "closing"
	end
	local verdict: string? = nil
	local lastErr = "?"
	for attempt = 1, 3 do
		budget(self)
		local ok, err = pcall(function()
			ds:UpdateAsync(s.key, function(old: any)
				verdict = nil
				if type(old) ~= "table" or not isOurs(self, old._lock, s.sid) then
					verdict = "lost"
					return nil
				end
				local new = table.clone(data or old)
				new._lock = if release then nil else { j = self.jobId, s = s.sid, t = now(self) }
				verdict = "ok"
				return new
			end)
		end)
		if ok then
			break
		end
		verdict = "error"
		lastErr = tostring(err)
		if attempt < 3 then
			pause(self, attempt)
		end
	end
	if verdict == "ok" then
		if release then
			s.state = "closed"
		end
		return true, nil
	end
	if verdict == "lost" then
		s.state = "lost"
		return false, "lost"
	end
	warn("[Data] Save failed:", s.key, lastErr)
	if release then
		s.state = "closed" -- the lock stays; the next server takes it after lockWait or staleAfter
	end
	return false, "error"
end

local function lostLock(self: Store, player: Player)
	self.canSave[player] = false
	warn("[Data] Save opened on another server, this session stops saving:", player.Name)
	local f = self.opts.onLost
	if f then
		pcall(f, player)
	elseif player.Parent == Players then
		pcall(function()
			player:Kick("Your save was opened on another server. Please rejoin.")
		end)
	end
end

-- ===== players =====

local function fireLoaded(self: Store, player: Player, data: { [string]: any })
	if player.Parent == Players then
		for _, fn in self.loadedCallbacks do
			task.spawn(fn, player, data)
		end
	end
end

local function loadLocked(self: Store, player: Player)
	local data = deepCopy(self.defaults)
	self.cache[player] = data
	self.fresh[player] = true
	local s, saved, status = self:Open(tostring(player.UserId))
	if self.cache[player] ~= data or player.Parent ~= Players then
		-- left while loading: hand the lock straight back, write nothing
		if s then
			self:Write(s, nil, true)
		end
		return
	end
	if s then
		self.sessionOf[player] = s
		self.canSave[player] = true
		self.fresh[player] = status == "new"
		if saved then
			for k, v in saved do
				if self.defaults[k] ~= nil then
					data[k] = v
				end
			end
		end
	elseif self.store then
		warn("[Data] Load failed, this session won't save:", player.Name)
		if self.opts.loadFail == "kick" and not RunService:IsStudio() then
			self.loaded[player] = true
			pcall(function()
				player:Kick("Couldn't reach your save just now. Your progress is safe: please rejoin.")
			end)
			return
		end
	end
	self.loaded[player] = true
	fireLoaded(self, player, data)
end

function Data.Load(self: Store, player: Player)
	if self.lock then
		loadLocked(self, player)
		return
	end
	local data = deepCopy(self.defaults)
	self.cache[player] = data
	local ds = self.store
	self.fresh[player] = true
	if ds then
		local ok, saved = retry(function()
			return ds:GetAsync(tostring(player.UserId))
		end)
		if ok then
			if type(saved) == "table" then
				self.fresh[player] = false
				for k, v in saved :: any do
					if self.defaults[k] ~= nil then
						data[k] = v
					end
				end
			end
			self.canSave[player] = true
		else
			warn("[Data] Load failed, this session won't save:", player.Name, saved)
		end
	end
	if self.cache[player] == data then
		self.loaded[player] = true
	end
	fireLoaded(self, player, data)
end

local function saveLocked(self: Store, player: Player, release: boolean): boolean
	local d = self.cache[player]
	local s = self.sessionOf[player]
	if not (d and s and self.canSave[player]) then
		return false
	end
	local ok, why = self:Write(s, d, release)
	if why == "lost" then
		lostLock(self, player)
	end
	return ok
end

function Data.Save(self: Store, player: Player): boolean
	if self.lock then
		return saveLocked(self, player, false)
	end
	local d = self.cache[player]
	local ds = self.store
	if not (d and ds and self.canSave[player]) then
		return false
	end
	local ok, err = retry(function()
		ds:SetAsync(tostring(player.UserId), d)
		return true
	end)
	if not ok then
		warn("[Data] Save failed:", player.Name, err)
	end
	return ok
end

-- The final save of a leave or a shutdown, at most once per player (a second caller returns at once).
local function finalSave(self: Store, player: Player): boolean
	if self.finals[player] then
		return false
	end
	self.finals[player] = true
	if self.lock then
		return saveLocked(self, player, true)
	end
	return self:Save(player)
end

local function forget(self: Store, p: Player)
	self.cache[p] = nil
	self.canSave[p] = nil
	self.loaded[p] = nil
	self.left[p] = nil
	self.fresh[p] = nil
	self.sessionOf[p] = nil
	self.finals[p] = nil
end

function Data.Close(self: Store, limit: number?)
	if self.closed then
		return
	end
	self.closed = true
	local players = {}
	for p in self.cache do
		table.insert(players, p)
	end
	for _, p in players do
		runLeaving(self, p)
	end
	local pending = 0
	for _, p in players do
		pending += 1
		task.spawn(function()
			pcall(finalSave, self, p)
			pending -= 1
		end)
	end
	local t0 = os.clock()
	local lim = limit or self.opts.closeLimit or 25
	while pending > 0 and os.clock() - t0 < lim do
		task.wait(0.1)
	end
	if pending > 0 then
		warn("[Data] Shutdown: " .. pending .. " save(s) still running at the limit")
	end
end

function Data.Start(self: Store)
	Players.PlayerAdded:Connect(function(p)
		self:Load(p)
	end)
	for _, p in Players:GetPlayers() do
		task.spawn(self.Load, self, p)
	end
	Players.PlayerRemoving:Connect(function(p)
		runLeaving(self, p)
		if self.closeMode then
			finalSave(self, p)
		else
			self:Save(p)
		end
		-- a shutdown save of this player may still be running: it holds its own reference to the data
		forget(self, p)
	end)
	game:BindToClose(function()
		if self.closeMode then
			self:Close()
			return
		end
		for _, p in Players:GetPlayers() do
			runLeaving(self, p)
		end
		for _, p in Players:GetPlayers() do
			task.spawn(self.Save, self, p)
		end
		task.wait(2)
	end)
	task.spawn(function()
		while true do
			task.wait(if self.lock then self.opts.autosave or 60 else 60)
			if self.closed then
				continue
			end
			for p in self.cache do
				task.spawn(self.Save, self, p)
			end
		end
	end)
end

-- ===== a fake DataStore for tests (two Data instances sharing one = two servers) =====

function Data.memoryStore(latency: number?): any
	local m = { data = {} :: { [string]: any }, failing = 0, failMsg = "502: API Services rejected request", calls = 0 }
	local function lag()
		if latency and latency > 0 then
			task.wait(latency)
		end
	end
	local function check()
		m.calls += 1
		if m.failing > 0 then
			m.failing -= 1
			error(m.failMsg)
		end
	end
	function m.fail(_self: any, n: number, msg: string?)
		m.failing = n
		m.failMsg = msg or "502: API Services rejected request"
	end
	function m.raw(_self: any, key: string): any
		local v = m.data[key]
		return if type(v) == "table" then deepCopy(v) else v
	end
	function m.put(_self: any, key: string, v: any)
		m.data[key] = if type(v) == "table" then deepCopy(v) else v
	end
	function m.GetAsync(_self: any, key: string): any
		lag()
		check()
		return m:raw(key)
	end
	function m.SetAsync(_self: any, key: string, v: any)
		lag()
		check()
		m:put(key, v)
	end
	function m.UpdateAsync(_self: any, key: string, fn: (any) -> any): any
		lag()
		check()
		local new = fn(m:raw(key))
		if new ~= nil then
			m:put(key, new)
		end
		return new
	end
	return m
end

return Data
