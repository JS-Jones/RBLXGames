--!strict
--[[
	Kit.Server.Score: round score (by UserId), best score (saved), leaderstats, the live round board and the all-time
	top 10. Shared boards are JSON in ReplicatedStorage.KitState: StringValue "Board" and StringValue "Top".

	Score.Start({ leaderstats = { "Score", "Lives", "Best" }, top = { store = "KitTop_v1", size = 10,
	              refresh = 60, writeEvery = 30 } | false, live = true })
		leaderstats: which leaderstats exist, in order ("Score" | "Lives" | "Best" | "Coins" | "Wins")
		labels: { key = display name } (e.g. { Coins = "Crumbs" }); keys stay the API names
		top.store: an OrderedDataStore. Every call is task.spawn + pcall; fake ids (< 0) never reach it. If it's
		unavailable, the top 10 is built from this server's bests (memory), so a headless test still works.
	Score.beginRound()  Score.enter(h)  Score.add(h, n, reason?): number   (only for handles entered this round)
	Score.get(h): number   Score.best(h): number   Score.board(): { Entry }   (PRESENT players only, sorted, rank 1
	                                     first; a leaver's round score is kept by UserId and returns if they rejoin)
	Score.endRound(): { Entry }          the final ranking; commits each present player's best
	Score.commitBest(h, force?): boolean true when it's a new best (also on leave, forced)
	Score.top(): { Entry }   Score.refreshTop()   Score.flush() (writes KitState if dirty)
	Score.publish(h)                     KitScore / KitBest attributes and leaderstats
	Score.resetAll()                     tests: clears the round, the memory top and KitState
	Entry = { id, name, score, rank, lives?, out? }
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")

local Handles = require(script.Parent.Handles)
local Store = require(script.Parent.Store)
local Hooks = require(script.Parent.Hooks)
local Clock = require(script.Parent.Clock)
local Protocol = require(script.Parent.Parent.Shared.Protocol)

type Handle = Handles.Handle
export type Entry = { id: number, name: string, score: number, rank: number, lives: number?, out: boolean? }

local Score = {}

local A = Protocol.Attr
type TopSettings = { store: string?, size: number?, refresh: number?, writeEvery: number? }
local top: TopSettings? = { store = "KitTop_v1", size = 10, refresh = 60, writeEvery = 30 }
local ods: OrderedDataStore? = nil
local round: { [number]: { name: string, score: number, at: number, order: number } } = {}
local active = false
local orderN = 0
local memoryTop: { [number]: { name: string, score: number } } = {}
local odsTop: { { id: number, name: string, score: number } } = {}
local lastWrite: { [number]: number } = {}
local names: { [number]: string } = {}
local boardDirty = true
local topDirty = true
local folder: Folder? = nil
local boardValue: StringValue? = nil
local topValue: StringValue? = nil

local function ensureState()
	if folder then
		return
	end
	local f = ReplicatedStorage:FindFirstChild(Protocol.StateFolder)
	if not f then
		f = Instance.new("Folder")
		f.Name = Protocol.StateFolder
		f.Parent = ReplicatedStorage
	end
	local function sv(name: string): StringValue
		local v = (f :: Instance):FindFirstChild(name)
		if not v then
			v = Instance.new("StringValue")
			v.Name = name
			v.Value = "[]"
			v.Parent = f
		end
		return v :: StringValue
	end
	folder = f :: Folder
	boardValue = sv(Protocol.State.Board)
	topValue = sv(Protocol.State.Top)
end

function Score.Start(settings: { leaderstats: { string }?, labels: { [string]: string }?, top: any?, live: boolean? }?)
	local s = settings or {}
	Handles.setStatOrder(s.leaderstats or { "Score", "Lives", "Best" }, s.labels)
	if s.top == false then
		top = nil
	elseif type(s.top) == "table" then
		top = s.top
	end
	ensureState()
	local t = top
	if t and t.store then
		local ok, store = pcall(function()
			return DataStoreService:GetOrderedDataStore(t.store :: string)
		end)
		if ok then
			ods = store
		end
	end
	if s.live ~= false and t then
		task.spawn(function()
			while true do
				Score.refreshTop()
				task.wait(t.refresh or 60)
			end
		end)
	end
end

function Score.publish(h: Handle)
	local r = round[h.id]
	local sc = if r then r.score else 0
	Handles.setAttr(h, A.Score, sc)
	Handles.setStat(h, "Score", sc)
	local b = Score.best(h)
	Handles.setAttr(h, A.Best, b)
	Handles.setStat(h, "Best", b)
end

function Score.best(h: Handle): number
	local d = Store.get(h)
	return if d then d.best or 0 else 0
end

function Score.beginRound()
	table.clear(round)
	active = true
	orderN = 0
	boardDirty = true
	for _, h in Handles.all() do
		Score.publish(h)
	end
end

function Score.enter(h: Handle)
	if not round[h.id] then
		orderN += 1
		round[h.id] = { name = h.name, score = 0, at = Clock.now(), order = orderN }
		boardDirty = true
	end
	Score.publish(h)
end

function Score.add(h: Handle, n: number, reason: string?): number
	local r = round[h.id]
	if not active or not r or type(n) ~= "number" or n ~= n or n == math.huge or n == -math.huge then
		return if r then r.score else 0
	end
	local before = r.score
	r.score = math.max(0, math.floor(before + n))
	if r.score > before then
		r.at = Clock.now()
	end
	boardDirty = true
	Score.publish(h)
	Hooks.fire("Score", h, r.score, r.score - before, reason)
	return r.score
end

function Score.get(h: Handle): number
	local r = round[h.id]
	return if r then r.score else 0
end

function Score.board(): { Entry }
	local list: { Entry } = {}
	local meta: { [number]: { at: number, order: number } } = {}
	for id, r in round do
		local h = Handles.get(id)
		if not (h and h.present) then
			continue -- leavers drop off the board, ranking, podium and winner (their score is kept for a rejoin)
		end
		local e: Entry = { id = id, name = r.name, score = r.score, rank = 0 }
		do
			e.lives = h.attrs[A.Lives]
			e.out = h.attrs[A.Out]
		end
		meta[id] = { at = r.at, order = r.order }
		table.insert(list, e)
	end
	table.sort(list, function(a, b)
		if a.score ~= b.score then
			return a.score > b.score
		end
		local ma, mb = meta[a.id], meta[b.id]
		if ma.at ~= mb.at then
			return ma.at < mb.at
		end
		return ma.order < mb.order
	end)
	for i, e in list do
		e.rank = i
	end
	return list
end

local function writeTop(id: number, score: number)
	local store = ods
	if not store or id <= 0 then
		return
	end
	task.spawn(function()
		local ok, err = pcall(function()
			store:UpdateAsync(tostring(id), function(old: any)
				if type(old) == "number" and old >= score then
					return nil
				end
				return score
			end)
		end)
		if not ok then
			warn("[Kit.Score] top write failed: " .. tostring(err))
		end
	end)
end

function Score.commitBest(h: Handle, force: boolean?): boolean
	local sc = Score.get(h)
	local isNew = false
	Store.update(h, function(d)
		if sc > (d.best or 0) then
			d.best = sc
			isNew = true
		end
	end)
	local b = Score.best(h)
	if b > 0 then
		local m = memoryTop[h.id]
		if not m or m.score < b then
			memoryTop[h.id] = { name = h.name, score = b }
			topDirty = true
		end
	end
	Score.publish(h)
	local t = top
	if t and b > 0 and h.id > 0 and (isNew or force) then
		local now = Clock.now()
		if force or now - (lastWrite[h.id] or -math.huge) >= (t.writeEvery or 30) then
			lastWrite[h.id] = now
			writeTop(h.id, b)
		end
	end
	return isNew
end

function Score.endRound(): { Entry }
	active = false
	local ranking = Score.board()
	for _, e in ranking do
		local h = Handles.get(e.id)
		if h and h.present then
			Score.commitBest(h)
		end
	end
	boardDirty = true
	return ranking
end

function Score.top(): { Entry }
	local best: { [number]: { name: string, score: number } } = {}
	for _, e in odsTop do
		best[e.id] = { name = e.name, score = e.score }
	end
	for id, m in memoryTop do
		local cur = best[id]
		if not cur or cur.score < m.score then
			best[id] = { name = m.name, score = m.score }
		end
	end
	local list: { Entry } = {}
	for id, m in best do
		table.insert(list, { id = id, name = m.name, score = m.score, rank = 0 })
	end
	table.sort(list, function(a, b)
		if a.score ~= b.score then
			return a.score > b.score
		end
		return a.id < b.id
	end)
	local size = if top then (top :: TopSettings).size or 10 else 10
	while #list > size do
		table.remove(list)
	end
	for i, e in list do
		e.rank = i
	end
	return list
end

function Score.refreshTop()
	local store = ods
	local t = top
	if not store or not t then
		return
	end
	task.spawn(function()
		local ok, entries = pcall(function()
			local pages = store:GetSortedAsync(false, t.size or 10)
			return pages:GetCurrentPage()
		end)
		if not ok or type(entries) ~= "table" then
			return
		end
		local list = {}
		for _, item in entries :: { any } do
			local id = tonumber(item.key)
			if id and id > 0 and type(item.value) == "number" then
				local name = names[id]
				if not name then
					local nok, n = pcall(function()
						return Players:GetNameFromUserIdAsync(id)
					end)
					name = if nok and type(n) == "string" then n else ("Player" .. tostring(id))
					names[id] = name
				end
				table.insert(list, { id = id, name = name :: string, score = item.value })
			end
		end
		odsTop = list
		topDirty = true
	end)
end

function Score.flush()
	ensureState()
	if boardDirty and boardValue then
		boardDirty = false
		local ok, json = pcall(HttpService.JSONEncode, HttpService, Score.board())
		if ok then
			(boardValue :: StringValue).Value = json
		end
	end
	if topDirty and topValue then
		topDirty = false
		local ok, json = pcall(HttpService.JSONEncode, HttpService, Score.top())
		if ok then
			(topValue :: StringValue).Value = json
		end
	end
end

function Score.markBoardDirty()
	boardDirty = true
end

function Score.resetAll()
	table.clear(round)
	table.clear(memoryTop)
	table.clear(lastWrite)
	odsTop = {}
	active = false
	boardDirty = true
	topDirty = true
	Score.flush()
end

return Score
