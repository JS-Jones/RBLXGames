--!strict
--[[
	Kit.Server.Daily: a 7-day login streak and N daily challenges. Days are UTC day numbers on Kit.Server.Clock.
	Saved in the Store blob: daily = { streak, lastClaim, day, picks, progress, done }.

	Daily.Start({ streak = { 7 rewards }, perDay = 3, pool = { { id, stat, target, reward } } })
		stat: a counter name. The kit counts "rounds", "wins", "score" (max in one round) and "coins"; the game
		counts its own (e.g. "hits") with Daily.count.
	Daily.enabled()   Daily.rewards(): { number }   Daily.today(): number   Daily.resetAt(): number (server time of the next UTC midnight)
	Daily.onJoin(h)                       refreshes the day (new picks + progress) if it changed
	Daily.claim(h): (boolean, reason?, reward?)   once per day; a missed day restarts the streak at day 1;
	                                      after day 7 it wraps to day 1. reasons "claimed" | "off"
	Daily.count(h, stat, amount, mode?)   mode "add" (default) or "max"; a finished challenge pays its reward
	                                      at once and sends KitEvent Challenge { id, reward }
	Daily.view(h): { streakDay, claimable, nextReward, rewards, resetAt, challenges = { { id, stat, progress,
	               target, reward, done } } }
	Daily.pick(userId, day): { id }       PURE and deterministic per player and day
	Kit v2: settings.scale = fn(h, base, kind) -> number?   rewards that grow with progress (kind "streak" |
	        "challenge"); the player gets max(base, scale(...)). view(h).nextReward is the scaled value.
]]
local Handles = require(script.Parent.Handles)
local Store = require(script.Parent.Store)
local Hooks = require(script.Parent.Hooks)
local Net = require(script.Parent.Net)
local Clock = require(script.Parent.Clock)
local Currency = require(script.Parent.Currency)
local Protocol = require(script.Parent.Parent.Shared.Protocol)

type Handle = Handles.Handle

local Daily = {}

export type Challenge = { id: string, stat: string, target: number, reward: number }
type Settings = { streak: { number }?, perDay: number?, pool: { Challenge }?, scale: ((Handle, number, string) -> number)? }

local S: Settings? = nil
local byId: { [string]: Challenge } = {}
local DEFAULT_STREAK = { 10, 15, 20, 25, 30, 40, 75 }

local function scaled(h: Handle, base: number, kind: string): number
	local s = S
	local fn = s and s.scale
	if not fn then
		return base
	end
	local ok, v = pcall(fn, h, base, kind)
	if ok and type(v) == "number" and v == v and v < math.huge then
		return math.max(base, math.floor(v))
	end
	return base
end

function Daily.Start(settings: Settings)
	S = settings
	table.clear(byId)
	for _, c in settings.pool or {} do
		byId[c.id] = c
	end
end

function Daily.enabled(): boolean
	return S ~= nil
end

function Daily.today(): number
	return math.floor(Clock.now() / 86400)
end

function Daily.resetAt(): number
	return (Daily.today() + 1) * 86400
end

function Daily.rewards(): { number }
	local s = S
	return if s and s.streak and #s.streak > 0 then s.streak else DEFAULT_STREAK
end

function Daily.pick(userId: number, day: number): { string }
	local s = S
	local pool = if s and s.pool then s.pool else {}
	local n = math.min(if s then s.perDay or 3 else 3, #pool)
	local rng = Random.new((math.abs(userId) * 7919 + day * 104729) % 2147483647)
	local ids = {}
	for _, c in pool do
		table.insert(ids, c.id)
	end
	local out = {}
	for _ = 1, n do
		local i = rng:NextInteger(1, #ids)
		table.insert(out, ids[i])
		table.remove(ids, i)
	end
	return out
end

local function refresh(h: Handle)
	local today = Daily.today()
	Store.update(h, function(d)
		local dd = d.daily
		if dd.day ~= today then
			dd.day = today
			dd.picks = Daily.pick(h.id, today)
			dd.progress = {}
			dd.done = {}
		end
	end)
end

function Daily.onJoin(h: Handle)
	if S then
		refresh(h)
	end
end

local function nextDay(dd: { [string]: any }, today: number): number
	if dd.lastClaim == today - 1 then
		return (dd.streak % #Daily.rewards()) + 1
	end
	return 1
end

function Daily.claim(h: Handle): (boolean, string?, number?)
	if not S then
		return false, "off", nil
	end
	local today = Daily.today()
	local d = Store.get(h)
	if not d then
		return false, "loading", nil
	end
	local dd = d.daily
	if dd.lastClaim == today then
		return false, "claimed", nil
	end
	local day = nextDay(dd, today)
	dd.streak = day
	dd.lastClaim = today
	local reward = scaled(h, Daily.rewards()[day], "streak")
	Currency.credit(h, reward, "Daily")
	Hooks.fire("Dirty", h)
	return true, nil, reward
end

function Daily.count(h: Handle, stat: string, amount: number, mode: string?)
	if not S or type(amount) ~= "number" or amount ~= amount then
		return
	end
	refresh(h)
	local d = Store.get(h)
	if not d then
		return
	end
	local dd = d.daily
	local changed = false
	for _, id in dd.picks do
		local c = byId[id]
		if c and c.stat == stat and not dd.done[id] then
			local cur = dd.progress[id] or 0
			local nv = if mode == "max" then math.max(cur, amount) else cur + amount
			nv = math.min(nv, c.target)
			if nv ~= cur then
				dd.progress[id] = nv
				changed = true
			end
			if nv >= c.target then
				dd.done[id] = true
				local reward = scaled(h, c.reward, "challenge")
				Currency.credit(h, reward, "Challenge")
				Net.send(h, Protocol.Events.Challenge, { id = id, reward = reward })
			end
		end
	end
	if changed then
		Hooks.fire("Dirty", h)
	end
end

function Daily.view(h: Handle): { [string]: any }
	local d = Store.get(h)
	local today = Daily.today()
	local list = {}
	local streakDay, claimable = 1, true
	if d then
		local dd = d.daily
		claimable = dd.lastClaim ~= today
		streakDay = if claimable then nextDay(dd, today) else dd.streak
		if dd.day == today then
			for _, id in dd.picks do
				local c = byId[id]
				if c then
					table.insert(list, {
						id = id,
						stat = c.stat,
						progress = dd.progress[id] or 0,
						target = c.target,
						reward = c.reward,
						done = dd.done[id] == true,
					})
				end
			end
		end
	end
	return {
		streakDay = streakDay,
		claimable = claimable,
		nextReward = scaled(h, Daily.rewards()[streakDay], "streak"),
		rewards = Daily.rewards(),
		resetAt = Daily.resetAt(),
		challenges = list,
	}
end

return Daily
