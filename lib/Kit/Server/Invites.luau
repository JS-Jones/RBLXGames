--!strict
--[[
	Kit.Server.Invites (Kit v2): invite rewards with an anti-alt rule. Generalised from game 002's Invites (rev 9).
	The client prompts SocialService:PromptGameInvite with LaunchData JSON { inviter = UserId } (Lib.Kit.UI.Invite).

	Invites.Start({ gift = 500, reward = number | fn(inviterH) -> number, rewardCap = 1e6?, stay = 600, acts = 10,
	                actStat = "rounds", window = 86400, dailyCap = 10, perFriend = 5, cap = 25,
	                store = "Game_Invites_v1", topic = "Game_Invite", names = 5 })
	- A BRAND-NEW account (Store.isNew) that joined through an invite registers once: ReferredByPlayerId is trusted;
	  LaunchData `inviter` only if the joiner is friends with them. data.invite = { by, t0, secs, acts, paid }.
	- Anti-alt: the invitee must stay `stay` s (cumulative, within `window` s of joining) AND do `acts` more of
	  counters[actStat] (Kit.count). Then the invitee gets `gift` and the inviter's pending count goes up (UpdateAsync
	  on store/<inviterId>; claimed here, via MessagingService `topic` on their server, or at their next join).
	- The inviter claims at most dailyCap per UTC day; each pays reward (capped at rewardCap). data.invite.count
	  grows; Invites.percent(h) = min(cap, perFriend x count) is a permanent bonus (Social.bonusPercent adds it).
	Invites.fromJoinData(h, jd, isFriend(id) -> boolean): boolean   the shared path (tests pass a fake jd)
	Invites.register(h, inviterId): boolean     Invites.claim(h)     Invites.step(dt)
	Invites.percent(h): number (attribute KitInviteBonus)     Invites.reset()   Invites.memory (the fakes' store)
	KitEvent Invited { count, amount, names } (inviter) and InviteGift { amount } (invitee).
]]
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local MessagingService = game:GetService("MessagingService")

local Handles = require(script.Parent.Handles)
local Store = require(script.Parent.Store)
local Hooks = require(script.Parent.Hooks)
local Net = require(script.Parent.Net)
local Clock = require(script.Parent.Clock)
local Currency = require(script.Parent.Currency)
local Social = require(script.Parent.Social)

type Handle = Handles.Handle
type Map = { [string]: any }

local Invites = {}

local S: Map = {
	gift = 500,
	reward = 2500,
	rewardCap = 1e6,
	stay = 600,
	acts = 10,
	actStat = "rounds",
	window = 86400,
	dailyCap = 10,
	perFriend = 5,
	cap = 25,
	store = "Kit_Invites_v1",
	topic = "Kit_Invite",
	names = 5,
}
local enabled = false
local live = false
local memory: { [string]: any } = {}
local store: DataStore? = nil
local claiming: { [number]: boolean } = {}

Invites.memory = memory

local function go(fn: (...any) -> (), ...: any)
	if live then
		task.spawn(fn, ...)
	else
		fn(...)
	end
end

local function update(inviterId: number, fn: (any) -> any): boolean
	local key = tostring(inviterId)
	if inviterId < 0 or not live then
		local after = fn(memory[key])
		if after ~= nil then
			memory[key] = after
		end
		return true
	end
	if not store then
		local ok, ds = pcall(DataStoreService.GetDataStore, DataStoreService, S.store)
		if not ok then
			return false
		end
		store = ds
	end
	local ds = store :: DataStore
	for attempt = 1, 3 do
		local ok = pcall(ds.UpdateAsync, ds, key, fn)
		if ok then
			return true
		end
		task.wait(attempt)
	end
	return false
end

local function inv(h: Handle): Map?
	local d = Store.get(h)
	return d and d.invite
end

local function counter(h: Handle): number
	local d = Store.get(h)
	local v = d and d.counters and d.counters[S.actStat]
	return if type(v) == "number" then v else 0
end

function Invites.percent(h: Handle): number
	if not enabled then
		return 0
	end
	local i = inv(h)
	local n = if i then tonumber(i.count) or 0 else 0
	return math.min(S.cap, S.perFriend * n)
end

local function publish(h: Handle)
	Handles.setAttr(h, "KitInviteBonus", Invites.percent(h))
	Hooks.fire("Dirty", h)
end

local function rewardFor(h: Handle): number
	local r = S.reward
	if type(r) == "function" then
		local ok, v = pcall(r, h)
		r = if ok then v else 0
	end
	if type(r) ~= "number" or r ~= r then
		return 0
	end
	return math.floor(math.clamp(r, 0, S.rewardCap or 1e6))
end

function Invites.claim(h: Handle)
	if claiming[h.id] or not Store.isLoaded(h) then
		return
	end
	local i = inv(h)
	if not i then
		return
	end
	claiming[h.id] = true
	local day = math.floor(Clock.now() / 86400)
	if i.day ~= day then
		i.day = day
		i.dayN = 0
	end
	local room = math.max(0, S.dailyCap - (tonumber(i.dayN) or 0))
	local took, names = 0, {}
	if room > 0 then
		local ok = update(h.id, function(cur)
			took, names = 0, {}
			if type(cur) ~= "table" or (tonumber(cur.pending) or 0) <= 0 then
				return nil
			end
			took = math.min(room, math.floor(cur.pending))
			names = cur.names or {}
			cur.pending -= took
			cur.names = {}
			return cur
		end)
		if not ok then
			took = 0
		end
	end
	claiming[h.id] = nil
	if took <= 0 or not h.present then
		return
	end
	i.dayN = (tonumber(i.dayN) or 0) + took
	i.count = (tonumber(i.count) or 0) + took
	local each = rewardFor(h)
	Currency.credit(h, each * took, "Invite")
	Net.send(h, "Invited", { count = took, amount = each * took, names = names })
	publish(h)
end

local function addPending(inviterId: number, name: string)
	local ok = update(inviterId, function(cur)
		local c = if type(cur) == "table" then cur else { pending = 0, names = {} }
		c.pending = (tonumber(c.pending) or 0) + 1
		c.names = c.names or {}
		table.insert(c.names, name)
		while #c.names > (S.names or 5) do
			table.remove(c.names, 1)
		end
		return c
	end)
	if not ok then
		warn("[Kit.Invites] pending write failed for " .. tostring(inviterId))
		return
	end
	local ih = Handles.get(inviterId)
	if ih and ih.present then
		Invites.claim(ih)
	elseif inviterId > 0 and live then
		pcall(MessagingService.PublishAsync, MessagingService, S.topic, { inviter = inviterId })
	end
end

function Invites.register(h: Handle, inviterId: number): boolean
	local i = inv(h)
	if not i or not Store.isNew(h) or type(inviterId) ~= "number" or inviterId ~= inviterId or inviterId % 1 ~= 0
		or inviterId == 0 or inviterId == h.id or (tonumber(i.by) or 0) ~= 0 then
		return false
	end
	i.by = inviterId
	i.t0 = Clock.now()
	i.secs = 0
	i.acts = counter(h)
	i.paid = false
	return true
end

function Invites.fromJoinData(h: Handle, jd: any, isFriend: (number) -> boolean): boolean
	if type(jd) ~= "table" then
		return false
	end
	local ref = tonumber(jd.ReferredByPlayerId)
	if ref and ref ~= 0 then
		return Invites.register(h, ref)
	end
	local ld = jd.LaunchData
	if type(ld) == "string" and #ld > 0 and #ld <= 200 then
		local ok, t = pcall(HttpService.JSONDecode, HttpService, ld)
		local id = ok and type(t) == "table" and tonumber(t.inviter) or nil
		if id and id ~= h.id and isFriend(id) then
			return Invites.register(h, id)
		end
	end
	return false
end

local function readJoin(h: Handle)
	local player = h.player
	if player then
		local ok, jd = pcall(player.GetJoinData, player)
		if ok then
			Invites.fromJoinData(h, jd, function(id: number): boolean
				local okF, f = pcall(player.IsFriendsWith, player, id)
				return okF and f == true
			end)
		end
	end
	Invites.claim(h)
end

function Invites.step(dt: number)
	if not enabled then
		return
	end
	local now = Clock.now()
	for _, h in Handles.all() do
		local i = Store.isLoaded(h) and inv(h)
		if i and (tonumber(i.by) or 0) ~= 0 and not i.paid and now - (tonumber(i.t0) or 0) <= S.window then
			i.secs = (tonumber(i.secs) or 0) + dt
			if i.secs >= S.stay and counter(h) - (tonumber(i.acts) or 0) >= S.acts then
				i.paid = true
				Currency.credit(h, S.gift, "InviteGift")
				Net.send(h, "InviteGift", { amount = S.gift })
				Hooks.fire("Dirty", h)
				go(addPending, i.by, h.name)
			end
		end
	end
end

function Invites.reset()
	table.clear(memory)
	table.clear(claiming)
end

function Invites.Start(settings: Map, opts: Map?)
	enabled = true
	live = not (opts and opts.manual)
	for k, v in settings do
		S[k] = v
	end
	Social.setInvitePercent(Invites.percent)
	Hooks.on("Join", function(h: Handle)
		publish(h)
		if h.fake or not live then
			Invites.claim(h)
		else
			task.spawn(readJoin, h)
		end
	end)
	Hooks.on("Leave", function(h: Handle)
		claiming[h.id] = nil
	end)
	if live then
		task.spawn(function()
			pcall(MessagingService.SubscribeAsync, MessagingService, S.topic, function(msg: any)
				local data = type(msg) == "table" and msg.Data
				local id = type(data) == "table" and tonumber(data.inviter) or nil
				local h = id and Handles.get(id)
				if h and h.present then
					Invites.claim(h)
				end
			end)
		end)
	end
end

return Invites
