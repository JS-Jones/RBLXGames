--!strict
--[[
	Kit.Server.Social: a friend bonus for playing with friends in the same server.
	Social.Start({ percentPerFriend = 10, cap = 30 })
	Social.onJoin(h) / Social.onLeave(h)   checks each new pair once (task.spawn + pcall around IsFriendsWith,
	                                       cached); fakes are never friends unless a test sets a check
	Social.friendCount(h): number          present friends right now
	Social.bonusPercent(h): number         min(cap, friends * percentPerFriend); also attribute KitFriendBonus
	Social.setFriendCheck(fn(a, b) -> boolean | nil)   tests: a synchronous check (nil restores the default)
	Social.reset()
	Kit v2: invites live in Kit.Server.Invites (rewards, anti-alt rule, a permanent +% per friend who joined);
	Social.bonusPercent adds Invites.percent(h) on top of the friend bonus (each has its own cap).
]]
local Handles = require(script.Parent.Handles)
local Protocol = require(script.Parent.Parent.Shared.Protocol)

type Handle = Handles.Handle

local Social = {}

local S = { percentPerFriend = 10, cap = 30 }
local enabled = false
local pairsCache: { [string]: boolean } = {}
local custom: ((Handle, Handle) -> boolean)? = nil

local function key(a: Handle, b: Handle): string
	local x, y = math.min(a.id, b.id), math.max(a.id, b.id)
	return tostring(x) .. ":" .. tostring(y)
end

local function defaultCheck(a: Handle, b: Handle): boolean
	local pa = a.player
	if not pa or b.fake then
		return false
	end
	return pa:IsFriendsWith(b.id)
end

function Social.Start(settings: { percentPerFriend: number?, cap: number? }?)
	enabled = true
	if settings then
		S.percentPerFriend = settings.percentPerFriend or S.percentPerFriend
		S.cap = settings.cap or S.cap
	end
end

function Social.enabled(): boolean
	return enabled
end

function Social.friendCount(h: Handle): number
	local n = 0
	for _, o in Handles.all() do
		if o ~= h and pairsCache[key(h, o)] == true then
			n += 1
		end
	end
	return n
end

local invitePercent: ((Handle) -> number)? = nil
function Social.setInvitePercent(fn: ((Handle) -> number)?)
	invitePercent = fn
end

function Social.bonusPercent(h: Handle): number
	local inv = if invitePercent then invitePercent(h) else 0
	if not enabled then
		return inv
	end
	return math.min(S.cap, Social.friendCount(h) * S.percentPerFriend) + inv
end

local function publish(h: Handle)
	if h.present then
		Handles.setAttr(h, Protocol.Attr.FriendBonus, Social.bonusPercent(h))
	end
end

function Social.onJoin(h: Handle)
	if not enabled then
		return
	end
	for _, o in Handles.all() do
		if o ~= h then
			local k = key(h, o)
			if pairsCache[k] == nil then
				local check = custom or defaultCheck
				task.spawn(function()
					local ok, res = pcall(check, h, o)
					pairsCache[k] = ok and res == true
					publish(h)
					publish(o)
				end)
			end
		end
	end
	publish(h)
end

function Social.onLeave(h: Handle)
	for _, o in Handles.all() do
		if o ~= h then
			publish(o)
		end
	end
end

function Social.setFriendCheck(fn: ((Handle, Handle) -> boolean)?)
	custom = fn
	table.clear(pairsCache)
end

function Social.reset()
	table.clear(pairsCache)
	custom = nil
end

return Social
