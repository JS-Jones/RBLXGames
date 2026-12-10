--!strict
--[[
	Game/Invites rev 7: invite rewards (owner: gameplay-engineer; contract-monetization §5.11, gdd §18).
	The client prompts SocialService:PromptGameInvite with LaunchData JSON { inviter = UserId }.

	Invites.onJoin(P)       (after P.ready) reads the join data in a task: ReferredByPlayerId is trusted; LaunchData
	                        `inviter` only if the joiner IsFriendsWith it. Registers when P.wasNew (a never-saved blob),
	                        inviter ~= self and data.game.invite is unset: invite = { by, t0, secs = 0, paid = false }.
	                        Also claims the joiner's own pending rewards (as an inviter).
	Invites.fromJoinData(P, jd, isFriend)   the shared path (tests pass a fake jd and friend check)
	Invites.step(dt)        the invitee's stay accrues while present, within Invite.Window s of t0 (cumulative over
	                        sessions); at Invite.Stay s (rev 9: 600) AND Invite.MinDrops drops since registering (d0):
	                        the 5K gift (raw), paid = true, then the inviter's pending += 1
	                        (UpdateAsync on MBD_Invites_v1/<inviter>, last Names names) and a claim: here -> now; else
	                        MessagingService Invite.Topic { inviter } -> the inviter's server claims; offline -> next join
	Invites.claim(P)        UpdateAsync takes up to DailyCap - today's count; the inviter's server pays
	                        min(RewardCap, max(Base, AvgMult x last-10 average)) per friend (raw; rev 9: 10 x avg, cap 1M),
	                        game.invites += n, Toast Invite.Joined
	Invites.percent(P): number   min(Cap, PerFriend x game.invites)   (also attribute InviteBonus)
	Invites.start()         subscribes to the topic (real servers)    Invites.resetTest()   Invites.memory (fakes' store)
]]
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local MessagingService = game:GetService("MessagingService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ctx = require(script.Parent.Ctx)
local Config = require(ReplicatedStorage.Shared.Config)

local Invites = {}

local I = Config.Invite
local memory: { [string]: any } = {}
local store: DataStore? = nil
local claiming: { [any]: boolean } = {}

local function go(fn: (...any) -> (), ...: any)
	if Ctx.manual then
		fn(...)
	else
		task.spawn(fn, ...)
	end
end

local function update(inviterId: number, fn: (any) -> any): (boolean, any)
	local key = tostring(inviterId)
	if inviterId < 0 or Ctx.manual then
		local after = fn(memory[key])
		if after ~= nil then
			memory[key] = after
		end
		return true, after
	end
	if not store then
		local ok, ds = pcall(DataStoreService.GetDataStore, DataStoreService, I.Store)
		if not ok then
			return false, nil
		end
		store = ds
	end
	local ds = store :: DataStore
	for attempt = 1, 3 do
		local ok, res = pcall(ds.UpdateAsync, ds, key, fn)
		if ok then
			return true, res
		end
		task.wait(attempt)
	end
	return false, nil
end

function Invites.percent(p: any): number
	local gd = p and Ctx.data(p.h)
	local n = if gd then tonumber(gd.invites) or 0 else 0
	return math.min(I.Cap, I.PerFriend * n)
end

local function publishBonus(p: any)
	Ctx.Kit.Handles.setAttr(p.h, "InviteBonus", Invites.percent(p))
	Ctx.dirty(p)
end

local function avgDrop(gd: { [string]: any }): number
	local sum, n = 0, 0
	for _, v in gd.last10 or {} do
		if type(v) == "number" and v == v and v < math.huge then
			sum += v
			n += 1
		end
	end
	return if n > 0 then sum / n else 0
end

function Invites.claim(p: any)
	if claiming[p] or not p.ready then
		return
	end
	local gd = Ctx.data(p.h)
	if not gd then
		return
	end
	claiming[p] = true
	local day = math.floor(Ctx.now() / 86400)
	if type(gd.inviteDay) ~= "table" or gd.inviteDay.day ~= day then
		gd.inviteDay = { day = day, n = 0 }
	end
	local room = math.max(0, I.DailyCap - (gd.inviteDay.n or 0))
	local took, names = 0, {}
	if room > 0 then
		local ok = update(p.h.id, function(cur)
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
	claiming[p] = nil
	if took <= 0 or Ctx.players[p.h] ~= p then
		return
	end
	gd.inviteDay.n += took
	gd.invites = (tonumber(gd.invites) or 0) + took
	local each = math.floor(math.min(I.RewardCap, math.max(I.Base, I.AvgMult * avgDrop(gd)))) -- rev 9 (QA-33): capped
	Ctx.credit(p.h, each * took, "invite")
	for i = 1, took do
		Ctx.toast(p.h, "Invite.Joined", { names[i] or "A friend", each })
	end
	Ctx.event(p.h, "Invited", { count = took, amount = each * took })
	publishBonus(p)
end

local function addPending(inviterId: number, name: string)
	local ok = update(inviterId, function(cur)
		local c = if type(cur) == "table" then cur else { pending = 0, names = {} }
		c.pending = (tonumber(c.pending) or 0) + 1
		c.names = c.names or {}
		table.insert(c.names, name)
		while #c.names > I.Names do
			table.remove(c.names, 1)
		end
		return c
	end)
	if not ok then
		Ctx.err("invite pending write failed for " .. tostring(inviterId))
		return
	end
	local h = Ctx.Kit.Handles.get(inviterId)
	local ip = h and Ctx.players[h]
	if ip then
		Invites.claim(ip)
	elseif inviterId > 0 then
		pcall(MessagingService.PublishAsync, MessagingService, I.Topic, { inviter = inviterId })
	end
end

local function pay(p: any, inv: { [string]: any })
	inv.paid = true
	Ctx.credit(p.h, I.Gift, "inviteGift")
	Ctx.toast(p.h, "Invite.Welcome", { I.Gift })
	Ctx.dirty(p)
	go(addPending, inv.by, p.h.name)
end

function Invites.register(p: any, inviterId: number): boolean
	local gd = Ctx.data(p.h)
	if not gd or not p.wasNew or type(inviterId) ~= "number" or inviterId == 0 or inviterId ~= inviterId
		or inviterId % 1 ~= 0 or inviterId == p.h.id or gd.invite ~= nil then
		return false
	end
	local drops = if type(gd.stats) == "table" then tonumber(gd.stats.drops) or 0 else 0
	gd.invite = { by = inviterId, t0 = Ctx.now(), secs = 0, paid = false, d0 = drops }
	return true
end

function Invites.fromJoinData(p: any, jd: any, isFriend: (number) -> boolean): boolean
	if type(jd) ~= "table" then
		return false
	end
	local ref = tonumber(jd.ReferredByPlayerId)
	if ref and ref ~= 0 then
		return Invites.register(p, ref)
	end
	local ld = jd.LaunchData
	if type(ld) == "string" and #ld > 0 and #ld <= 200 then
		local ok, t = pcall(HttpService.JSONDecode, HttpService, ld)
		local id = ok and type(t) == "table" and tonumber(t.inviter) or nil
		if id and id ~= p.h.id and isFriend(id) then
			return Invites.register(p, id)
		end
	end
	return false
end

local function readJoin(p: any)
	local player = p.h.player
	if not player then
		return
	end
	local ok, jd = pcall(player.GetJoinData, player)
	if ok then
		Invites.fromJoinData(p, jd, function(id: number): boolean
			local okF, f = pcall(player.IsFriendsWith, player, id)
			return okF and f == true
		end)
	end
	Invites.claim(p)
end

function Invites.onJoin(p: any)
	publishBonus(p)
	if p.h.fake then
		Invites.claim(p) -- fakes have no join data; tests call Invites.fromJoinData
	else
		task.spawn(readJoin, p)
	end
end

function Invites.onLeave(p: any)
	claiming[p] = nil
end

function Invites.step(dt: number)
	local now = Ctx.now()
	for _, p in Ctx.order do
		if not p.ready then
			continue
		end
		local gd = Ctx.data(p.h)
		local inv = gd and gd.invite
		if type(inv) == "table" and not inv.paid and now - (inv.t0 or 0) <= I.Window then
			inv.secs = (inv.secs or 0) + dt
			local drops = if type(gd.stats) == "table" then tonumber(gd.stats.drops) or 0 else 0
			if inv.secs >= I.Stay and drops - (tonumber(inv.d0) or 0) >= I.MinDrops then
				pay(p, inv)
			end
		end
	end
end

local started = false
function Invites.start()
	if started then
		return
	end
	started = true
	task.spawn(function()
		pcall(MessagingService.SubscribeAsync, MessagingService, I.Topic, function(msg: any)
			local data = type(msg) == "table" and msg.Data
			local id = type(data) == "table" and tonumber(data.inviter) or nil
			local h = id and Ctx.Kit.Handles.get(id)
			local p = h and Ctx.players[h]
			if p then
				Invites.claim(p)
			end
		end)
	end)
end

function Invites.resetTest()
	table.clear(memory)
	table.clear(claiming)
end

Invites.memory = memory

return Invites
