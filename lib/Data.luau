--!strict
--[[
	Lib.Data: safe per-player saved data (server only).

	local store = Data.new("MyGame_v1", { coins = 0, wins = 0 })
	store:Start()                       -- hooks PlayerAdded/PlayerRemoving/BindToClose and autosaves every 60 s
	local d = store:Get(player)         -- the live table (a copy of defaults until loaded), or nil if the player left
	store:Update(player, function(d) d.coins += 5 end)
	store:OnLoaded(function(player, data) ... end)   -- e.g. to set up leaderstats
	store:OnLeaving(function(player, data) ... end)  -- runs synchronously (each fn pcall-wrapped) in PlayerRemoving
	                                                 -- and in BindToClose, BEFORE the final save and before the
	                                                 -- cache is cleared (pay out a running game here). Once per player.
	store:IsLoaded(player): boolean     -- the load attempt finished (successfully or not)
	store:CanSave(player): boolean      -- false if the load failed or there's no DataStore (progress won't save)
	store:Save(player): boolean         -- a synchronous SetAsync (yields; up to 3 tries); true = written
	store:WasNew(player): boolean       -- the load found no saved blob (a brand-new player, or no DataStore)

	- Every DataStore call is wrapped in pcall, with up to 3 retries and backoff.
	- If loading fails, the player plays with defaults and is NOT saved, so real data is never overwritten.
	- Missing keys are filled from the defaults (safe schema growth).
	- Works in Studio or a headless test with no DataStore access: it just doesn't persist.
]]

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")

local Data = {}
Data.__index = Data

export type Store = typeof(setmetatable(
	{} :: {
		name: string,
		defaults: { [string]: any },
		store: DataStore?,
		cache: { [Player]: { [string]: any } },
		canSave: { [Player]: boolean },
		loaded: { [Player]: boolean },
		left: { [Player]: boolean },
		loadedCallbacks: { (Player, { [string]: any }) -> () },
		leavingCallbacks: { (Player, { [string]: any }) -> () },
		fresh: { [Player]: boolean },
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

function Data.new(name: string, defaults: { [string]: any }): Store
	local self = setmetatable({
		name = name,
		defaults = defaults,
		store = nil,
		cache = {},
		canSave = {},
		loaded = {},
		left = {},
		loadedCallbacks = {},
		leavingCallbacks = {},
		fresh = {},
	}, Data)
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

function Data.Load(self: Store, player: Player)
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
	if player.Parent == Players then
		for _, fn in self.loadedCallbacks do
			task.spawn(fn, player, data)
		end
	end
end

function Data.Save(self: Store, player: Player): boolean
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

function Data.Start(self: Store)
	Players.PlayerAdded:Connect(function(p)
		self:Load(p)
	end)
	for _, p in Players:GetPlayers() do
		task.spawn(self.Load, self, p)
	end
	Players.PlayerRemoving:Connect(function(p)
		runLeaving(self, p)
		self:Save(p)
		self.cache[p] = nil
		self.canSave[p] = nil
		self.loaded[p] = nil
		self.left[p] = nil
		self.fresh[p] = nil
	end)
	game:BindToClose(function()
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
			task.wait(60)
			for p in self.cache do
				task.spawn(self.Save, self, p)
			end
		end
	end)
end

return Data
