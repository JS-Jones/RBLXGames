--!strict
--[[
	Game/Boards: the all-time Highest Floor and Supersize top 10s (owner: gameplay-engineer; contract §1.12). Best Drop
	is the kit's Score top (KitState.Top). Each board: an OrderedDataStore (Config.Boards), every call task.spawn +
	pcall; fake ids (< 0) never reach it; unavailable store = this server's values (memory), so tests work.
	Published as JSON in ReplicatedStorage.GameBoards: StringValue "Floor" and "Supersize" = { { id, name, score, rank } }.
	Boards.update(P)      records the player's top floor and Supersize (memory now, ODS write throttled to WriteEvery)
	Boards.step(dt)       refreshes from the stores every Refresh s and publishes
	Boards.top(name): { Entry }   Boards.reset()
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local DataStoreService = game:GetService("DataStoreService")

local Ctx = require(script.Parent.Ctx)
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Formula = require(Shared.Formula)

local Boards = {}

local NAMES = { "Floor", "Supersize" }
local mem: { [string]: { [number]: { name: string, score: number } } } = { Floor = {}, Supersize = {} }
local remote: { [string]: { any } } = { Floor = {}, Supersize = {} }
local stores: { [string]: any } = {}
local lastWrite: { [string]: number } = {}
local refreshAcc = math.huge
local dirty = true

local function store(name: string): any
	if Ctx.manual then
		return nil
	end
	if stores[name] == nil then
		local ok, s = pcall(function()
			return DataStoreService:GetOrderedDataStore(Config.Boards[name])
		end)
		stores[name] = if ok then s else false
	end
	return stores[name] or nil
end

local function folder(): Folder
	local f = ReplicatedStorage:FindFirstChild("GameBoards")
	if not f then
		f = Instance.new("Folder")
		f.Name = "GameBoards"
		f.Parent = ReplicatedStorage
	end
	return f :: Folder
end

function Boards.top(name: string): { any }
	local byId: { [number]: any } = {}
	for _, e in remote[name] do
		byId[e.id] = { id = e.id, name = e.name, score = e.score }
	end
	for id, e in mem[name] do
		local cur = byId[id]
		if not cur or e.score > cur.score then
			byId[id] = { id = id, name = e.name, score = e.score }
		end
	end
	local list = {}
	for _, e in byId do
		if e.score > 0 then
			table.insert(list, e)
		end
	end
	table.sort(list, function(a, b)
		return if a.score == b.score then a.id < b.id else a.score > b.score
	end)
	while #list > Config.Boards.Size do
		table.remove(list)
	end
	for i, e in list do
		e.rank = i
	end
	return list
end

local function publish()
	local f = folder()
	for _, n in NAMES do
		local v = f:FindFirstChild(n)
		if not v then
			v = Instance.new("StringValue")
			v.Name = n
			v.Parent = f
		end
		(v :: StringValue).Value = HttpService:JSONEncode(Boards.top(n))
	end
	dirty = false
end

local function write(name: string, id: number, score: number)
	local s = store(name)
	if not s or id < 0 then
		return
	end
	task.spawn(function()
		pcall(function()
			s:UpdateAsync(tostring(id), function(old: number?)
				return math.max(old or 0, math.floor(Formula.sink(score)))
			end)
		end)
	end)
end

function Boards.update(p: any)
	local d = Ctx.data(p.h)
	if not d then
		return
	end
	local id = p.h.id
	local vals = { Floor = Formula.topFloor(d.speed.level), Supersize = d.supersize or 0 }
	local now = Ctx.now()
	for _, n in NAMES do
		local e = mem[n][id]
		if not e or vals[n] > e.score then
			mem[n][id] = { name = p.h.name, score = vals[n] }
			dirty = true
			local key = n .. id
			if now - (lastWrite[key] or -math.huge) >= Config.Boards.WriteEvery then
				lastWrite[key] = now
				write(n, id, vals[n])
			end
		end
	end
end

local function refresh()
	for _, n in NAMES do
		local s = store(n)
		if s then
			task.spawn(function()
				local ok, pages = pcall(function()
					return s:GetSortedAsync(false, Config.Boards.Size)
				end)
				if not ok or not pages then
					return
				end
				local list = {}
				for _, item in pages:GetCurrentPage() do
					local uid = tonumber(item.key) or 0
					local name = tostring(uid)
					pcall(function()
						name = game:GetService("Players"):GetNameFromUserIdAsync(uid)
					end)
					table.insert(list, { id = uid, name = name, score = item.value })
				end
				remote[n] = list
				dirty = true
			end)
		end
	end
end

function Boards.step(dt: number)
	refreshAcc += dt
	if refreshAcc >= Config.Boards.Refresh then
		refreshAcc = 0
		for _, p in Ctx.order do
			Boards.update(p)
		end
		refresh()
	end
	if dirty then
		publish()
	end
end

function Boards.reset()
	mem.Floor, mem.Supersize = {}, {}
	remote.Floor, remote.Supersize = {}, {}
	refreshAcc = math.huge
	dirty = true
end

return Boards
