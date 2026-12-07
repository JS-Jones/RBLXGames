--!strict
-- Social: Friend Boost (GDD 14; design/contract.md 5.3). Friendships are checked once per pair in a pcall and cached.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Registry = require(script.Parent.Registry)
local Net = require(script.Parent.Net)

type PState = Registry.PState

local Social = {}

local check: ((PState, PState) -> boolean)? = nil
local cache: { [string]: boolean } = {}

local function key(a: number, b: number): string
	return if a < b then a .. ":" .. b else b .. ":" .. a
end

local function realCheck(a: PState, b: PState): boolean
	local pa = a.player
	if not pa or not b.player then
		return false
	end
	local ok, res = pcall(function()
		return pa:IsFriendsWith(b.id)
	end)
	return ok and res == true
end

local function areFriends(a: PState, b: PState): boolean
	local k = key(a.id, b.id)
	local c = cache[k]
	if c ~= nil then
		return c
	end
	local fn = check or realCheck
	local ok, res = pcall(fn, a, b)
	local v = ok and res == true
	if check == nil and not (a.player and b.player) then
		return false
	end
	cache[k] = v
	return v
end

function Social.friendCount(ps: PState): number
	local n = 0
	for id, yes in ps.friends do
		if yes and Registry.byId(id) then
			n += 1
		end
	end
	return n
end

local function pct(ps: PState): number
	return math.min(Config.Social.FriendBoostMaxFriends, Social.friendCount(ps)) * math.floor(Config.Social.FriendBoostPer * 100 + 0.5)
end
Social.pct = pct

local function update(ps: PState, announce: boolean)
	local p = pct(ps)
	local before = ps.attrs.FriendBoost or 0
	Registry.setAttr(ps, "FriendBoost", p)
	local run = ps.run
	if run then
		run.maxFriends = math.max(run.maxFriends, Social.friendCount(ps))
	end
	if announce and p > before then
		Net.send(ps, "FriendBoost", { pct = p })
	end
end

-- Recomputes the pair (a, b) and announces a new boost.
function Social.refreshPair(a: PState, b: PState)
	local f = areFriends(a, b)
	a.friends[b.id] = f or nil
	b.friends[a.id] = f or nil
	update(a, true)
	update(b, true)
end

function Social.onJoin(ps: PState)
	for _, other in table.clone(Registry.all()) do
		if other ~= ps and not other.removed then
			if check then
				Social.refreshPair(ps, other)
			else
				task.spawn(Social.refreshPair, ps, other)
			end
		end
	end
	update(ps, false)
end

function Social.onLeave(ps: PState)
	for _, other in Registry.all() do
		if other.friends[ps.id] then
			other.friends[ps.id] = nil
			update(other, false)
		end
	end
end

function Social.setFriendCheck(fn: ((PState, PState) -> boolean)?)
	check = fn
	table.clear(cache)
end

function Social.reset()
	table.clear(cache)
	check = nil
end

return Social
