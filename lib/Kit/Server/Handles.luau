--!strict
--[[
	Kit.Server.Handles: one player handle for real Players and headless fakes, so every kit module (and the game)
	works on a test server with no players.

	export type Handle = { id, name, player: Player?, fake: boolean, attrs, stats, outbox, present, joinOrder }
		id      = UserId for real players; fakes get ids <= -1000 and never reach a DataStore
		attrs   = every attribute the kit set (real players also get player:SetAttribute)
		outbox  = fakes only: every KitEvent / game remote sent to them, { name, payload }
	Handles.fromPlayer(player): Handle           idempotent (creates leaderstats in Handles.setStatOrder order)
	Handles.fake(name?, id?): Handle             id must be < 0 (default -1000, -1001, ...); idempotent per id
	Handles.get(id): Handle?    Handles.of(player): Handle?
	Handles.all(): { Handle }                    present handles in join order
	Handles.remove(h)                            marks it gone (present = false) and forgets it
	Handles.setAttr(h, key, value) / Handles.getAttr(h, key)
	Handles.setStatOrder({ "Score", "Lives", ... }, labels?)   which leaderstats exist, in display order (others
	                                             ignored); labels (K2) = { key = display name }: the IntValue is named
	                                             by its label, setStat still takes the key
	Handles.statName(key): string                the leaderstat IntValue name for a key (its label, else the key)
	Handles.setStat(h, name, value)              updates the leaderstat (fakes: h.stats only)
	Handles.character(h): Model?                 a real player's character (always nil for fakes)
	Handles.removeFakes()                        drops every fake (tests)
]]
local Handles = {}

export type Handle = {
	id: number,
	name: string,
	player: Player?,
	fake: boolean,
	attrs: { [string]: any },
	stats: { [string]: number },
	outbox: { { name: string, payload: any } },
	present: boolean,
	joinOrder: number,
}

local byId: { [number]: Handle } = {}
local byPlayer: { [Player]: Handle } = {}
local statOrder: { string } = {}
local statLabels: { [string]: string } = {}
local nextFake = -1000
local order = 0

local function newHandle(id: number, name: string, player: Player?): Handle
	order += 1
	return {
		id = id,
		name = name,
		player = player,
		fake = player == nil,
		attrs = {},
		stats = {},
		outbox = {},
		present = true,
		joinOrder = order,
	}
end

local function ensureStats(player: Player)
	local folder = player:FindFirstChild("leaderstats")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "leaderstats"
		folder.Parent = player
	end
	for _, key in statOrder do
		local name = Handles.statName(key)
		if not folder:FindFirstChild(name) then
			local v = Instance.new("IntValue")
			v.Name = name
			v.Parent = folder
		end
	end
end

function Handles.statName(key: string): string
	return statLabels[key] or key
end

function Handles.setStatOrder(list: { string }, labels: { [string]: string }?)
	statOrder = table.clone(list)
	statLabels = if labels then table.clone(labels) else {}
	for p in byPlayer do
		ensureStats(p)
	end
end

function Handles.fromPlayer(player: Player): Handle
	local h = byPlayer[player]
	if h then
		return h
	end
	h = newHandle(player.UserId, player.Name, player)
	byPlayer[player] = h
	byId[player.UserId] = h
	ensureStats(player)
	return h
end

function Handles.fake(name: string?, id: number?): Handle
	local fid = id
	if fid == nil then
		fid = nextFake
		nextFake -= 1
	end
	assert(fid < 0, "fake handle ids must be < 0")
	local existing = byId[fid]
	if existing then
		return existing
	end
	local h = newHandle(fid, name or ("Fake" .. tostring(-fid)), nil)
	byId[fid] = h
	return h
end

function Handles.get(id: number): Handle?
	return byId[id]
end

function Handles.of(player: Player): Handle?
	return byPlayer[player]
end

function Handles.all(): { Handle }
	local list = {}
	for _, h in byId do
		if h.present then
			table.insert(list, h)
		end
	end
	table.sort(list, function(a, b)
		return a.joinOrder < b.joinOrder
	end)
	return list
end

function Handles.remove(h: Handle)
	h.present = false
	if byId[h.id] == h then
		byId[h.id] = nil
	end
	local p = h.player
	if p and byPlayer[p] == h then
		byPlayer[p] = nil
	end
end

function Handles.removeFakes()
	for id, h in byId do
		if h.fake then
			h.present = false
			byId[id] = nil
		end
	end
	nextFake = -1000
end

function Handles.setAttr(h: Handle, key: string, value: any)
	if h.attrs[key] == value then
		return
	end
	h.attrs[key] = value
	local p = h.player
	if p then
		pcall(p.SetAttribute, p, key, value)
	end
end

function Handles.getAttr(h: Handle, key: string): any
	return h.attrs[key]
end

function Handles.setStat(h: Handle, name: string, value: number)
	if not table.find(statOrder, name) then
		return
	end
	h.stats[name] = value
	local p = h.player
	if p then
		local folder = p:FindFirstChild("leaderstats")
		local v = folder and folder:FindFirstChild(Handles.statName(name))
		if v and v:IsA("IntValue") then
			v.Value = math.floor(value)
		end
	end
end

function Handles.character(h: Handle): Model?
	local p = h.player
	return if p then p.Character else nil
end

return Handles
