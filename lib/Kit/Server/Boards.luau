--!strict
--[[
	Kit.Server.Boards (Kit v2): extra all-time top-N boards (richest, highest prestige, most rounds ...) beside the
	kit's Score top. Generalised from game 002's Boards. For leaderboard walls (Lib.Kit.UI.BoardWall).

	Boards.Start({ boards = { { id = "Coins", store = "Game_Coins_v1", value = fn(h) -> number, mode = "current" | "max" } },
	               size = 10, refresh = 60, writeEvery = 60 })
		mode "current": the value can go down (a balance); "max": only rises (a level).
		Every store call is task.spawn + pcall; fake ids (< 0) never reach a DataStore; an unavailable store means
		this server's values (memory), so headless tests work. Values are clamped to 0..2^53 (OrderedDataStore int64).
	Published as JSON in ReplicatedStorage.KitState: StringValue "Board_<id>" = [ { id, name, score, rank } ].
	Boards.update(h)   records the player's values (memory now; the store write is throttled to writeEvery per player)
	Boards.top(id): { Entry }   Boards.step(dt)   Boards.flush()   Boards.reset()
	The kit calls update on every "Dirty" hook (at most once a second per player) and a forced write on leave.
]]
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Handles = require(script.Parent.Handles)
local Hooks = require(script.Parent.Hooks)
local Clock = require(script.Parent.Clock)

type Handle = Handles.Handle
type Map = { [string]: any }
type Entry = { id: number, name: string, score: number, rank: number }

local Boards = {}

local S: Map = { boards = {}, size = 10, refresh = 60, writeEvery = 60 }
local enabled = false
local live = false
local mem: { [string]: { [number]: { name: string, score: number } } } = {}
local remote: { [string]: { Entry } } = {}
local lastWrite: { [string]: number } = {}
local lastUpdate: { [number]: number } = {}
local dirty = false
local refreshAcc = 0
local stores: { [string]: OrderedDataStore } = {}

local MAXV = 2 ^ 53

local function sink(v: number): number
	if type(v) ~= "number" or v ~= v then
		return 0
	end
	return math.floor(math.clamp(v, 0, MAXV))
end

local function value(b: Map, h: Handle): number?
	local ok, v = pcall(b.value, h)
	return if ok and type(v) == "number" and v == v then v else nil
end

local function storeOf(b: Map): OrderedDataStore?
	if stores[b.id] then
		return stores[b.id]
	end
	local ok, ds = pcall(DataStoreService.GetOrderedDataStore, DataStoreService, b.store)
	if ok then
		stores[b.id] = ds
		return ds
	end
	return nil
end

local function write(b: Map, h: Handle, v: number)
	if h.id < 0 or not live then
		return
	end
	task.spawn(function()
		local ds = storeOf(b)
		if not ds then
			return
		end
		pcall(function()
			if b.mode == "max" then
				ds:UpdateAsync(tostring(h.id), function(cur)
					return math.max(tonumber(cur) or 0, v)
				end)
			else
				ds:SetAsync(tostring(h.id), v)
			end
		end)
	end)
end

function Boards.update(h: Handle, force: boolean?)
	if not enabled then
		return
	end
	local now = Clock.now()
	for _, b in S.boards do
		local v = value(b, h)
		if v then
			local sv = sink(v)
			local m = mem[b.id]
			local cur = m[h.id]
			if b.mode == "max" and cur and cur.score > sv then
				sv = cur.score
			end
			if not cur or cur.score ~= sv or cur.name ~= h.name then
				m[h.id] = { name = h.name, score = sv }
				dirty = true
			end
			local key = b.id .. ":" .. h.id
			if force or now - (lastWrite[key] or -math.huge) >= (S.writeEvery or 60) then
				lastWrite[key] = now
				write(b, h, sv)
			end
		end
	end
end

local function names(): { [number]: string }
	local out = {}
	for _, m in mem do
		for id, e in m do
			out[id] = e.name
		end
	end
	return out
end

function Boards.top(id: string): { Entry }
	local merged: { [number]: { name: string, score: number } } = {}
	for _, e in remote[id] or {} do
		merged[e.id] = { name = e.name, score = e.score }
	end
	for uid, e in mem[id] or {} do
		merged[uid] = { name = e.name, score = e.score } -- this server's value is the freshest
	end
	local list: { Entry } = {}
	for uid, e in merged do
		if e.score > 0 then
			table.insert(list, { id = uid, name = e.name, score = e.score, rank = 0 })
		end
	end
	table.sort(list, function(a, b)
		return a.score > b.score or (a.score == b.score and a.id < b.id)
	end)
	local out = {}
	for i = 1, math.min(#list, S.size or 10) do
		list[i].rank = i
		table.insert(out, list[i])
	end
	return out
end

local function folder(): Folder
	local f = ReplicatedStorage:FindFirstChild("KitState")
	if not f then
		f = Instance.new("Folder")
		f.Name = "KitState"
		f.Parent = ReplicatedStorage
	end
	return f :: Folder
end

function Boards.flush()
	if not enabled then
		return
	end
	dirty = false
	local f = folder()
	for _, b in S.boards do
		local name = "Board_" .. b.id
		local sv = f:FindFirstChild(name)
		if not sv then
			sv = Instance.new("StringValue")
			sv.Name = name
			sv.Parent = f
		end
		local json = HttpService:JSONEncode(Boards.top(b.id))
		if (sv :: StringValue).Value ~= json then
			(sv :: StringValue).Value = json
		end
	end
end

local function refresh()
	if not live then
		return
	end
	local known = names()
	for _, b in S.boards do
		task.spawn(function()
			local ds = storeOf(b)
			if not ds then
				return
			end
			local ok, pages = pcall(ds.GetSortedAsync, ds, false, S.size or 10)
			if not ok then
				return
			end
			local list = {}
			for i, e in (pages :: any):GetCurrentPage() do
				local uid = tonumber(e.key) or 0
				local name = known[uid]
				if not name then
					local okN, n = pcall(game:GetService("Players").GetNameFromUserIdAsync, game:GetService("Players"), uid)
					name = if okN then n else "Player"
				end
				table.insert(list, { id = uid, name = name, score = tonumber(e.value) or 0, rank = i })
			end
			remote[b.id] = list
			dirty = true
		end)
	end
end

function Boards.step(dt: number)
	if not enabled then
		return
	end
	refreshAcc += dt
	if refreshAcc >= (S.refresh or 60) then
		refreshAcc = 0
		refresh()
	end
	if dirty then
		Boards.flush()
	end
end

function Boards.reset()
	for _, b in S.boards do
		mem[b.id] = {}
	end
	table.clear(remote)
	table.clear(lastWrite)
	table.clear(lastUpdate)
	dirty = true
	Boards.flush()
end

function Boards.Start(settings: Map, opts: Map?)
	enabled = true
	live = not (opts and opts.manual)
	for k, v in settings do
		S[k] = v
	end
	for _, b in S.boards do
		mem[b.id] = {}
	end
	Hooks.on("Join", function(h: Handle)
		Boards.update(h)
	end)
	Hooks.on("Dirty", function(h: Handle)
		local now = Clock.now()
		if now - (lastUpdate[h.id] or -math.huge) >= 1 then
			lastUpdate[h.id] = now
			Boards.update(h)
		end
	end)
	Hooks.on("Leave", function(h: Handle)
		Boards.update(h, true)
		lastUpdate[h.id] = nil
	end)
	refresh()
	Boards.flush()
end

return Boards
