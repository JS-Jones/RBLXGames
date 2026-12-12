--!strict
--[[
	Kit.Server.Milestones (Kit v2): the quest / milestone board. Each track shows ONE next step with progress, a reward
	and a CLAIM; claims are server-side, one step at a time, idempotent. Generalised from game 002's GOALS board.

	Milestones.Start({ tracks = { Track } })
		Track = { id, stat = "counter" | value = fn(h) -> number, steps = { 10, 50, 100 } | step = fn(i) -> target,
		          reward = number | fn(h, i, target) -> number, info = boolean? }
		stat: a lifetime counter (saved in data.counters). The kit counts "rounds", "wins" and "coins" (earned);
		      the game counts its own with Milestones.count (or Kit.count, which also feeds Daily).
		value: read live instead (e.g. a level or the owned floor); it never goes in counters.
		steps: a finite list; step(i): unlimited (i = 1, 2, ...; return nil to stop). info rows never pay (CLAIM hidden).
	Milestones.count(h, stat, amount, mode?)   mode "add" (default) or "max"
	Milestones.counter(h, stat): number
	Milestones.rows(h): { Row }   Row = { id, index, target, progress, reward, claimable, info, done }
	Milestones.claim(h, id): (boolean, reason?, reward?)   pays Currency (reason "Milestone"), saves the claimed index.
	                              reasons "bad" "info" "notyet" "done". KitAction "ClaimMilestone"(id) -> { reward }
	Milestones.claimable(h): number    (also attribute KitMilestones = the badge count)
	Milestones.view(h): { rows, claimable }   (State.miles)
	Rewards can scale with progress: reward = function(h, i, target) return 3 * avg(h) end
]]
local Handles = require(script.Parent.Handles)
local Store = require(script.Parent.Store)
local Hooks = require(script.Parent.Hooks)
local Net = require(script.Parent.Net)
local Currency = require(script.Parent.Currency)

type Handle = Handles.Handle
type Map = { [string]: any }

local Milestones = {}

local tracks: { Map } = {}
local byId: { [string]: Map } = {}
local enabled = false

function Milestones.enabled(): boolean
	return enabled
end

function Milestones.counter(h: Handle, stat: string): number
	local d = Store.get(h)
	local v = d and d.counters and d.counters[stat]
	return if type(v) == "number" then v else 0
end

local function target(t: Map, i: number): number?
	if t.steps then
		return t.steps[i]
	end
	if t.step then
		local ok, v = pcall(t.step, i)
		if ok and type(v) == "number" and v == v and v < math.huge then
			return v
		end
	end
	return nil
end

local function claimed(h: Handle, id: string): number
	local d = Store.get(h)
	local v = d and d.miles and d.miles[id]
	return if type(v) == "number" then v else 0
end

local function progress(h: Handle, t: Map): number
	if t.value then
		local ok, v = pcall(t.value, h)
		return if ok and type(v) == "number" and v == v then v else 0
	end
	return Milestones.counter(h, t.stat or t.id)
end

local function rewardOf(h: Handle, t: Map, i: number, tgt: number): number
	if t.info then
		return 0
	end
	local r = t.reward
	if type(r) == "function" then
		local ok, v = pcall(r, h, i, tgt)
		r = if ok then v else 0
	end
	return if type(r) == "number" and r == r and r < math.huge then math.max(0, math.floor(r)) else 0
end

local function row(h: Handle, t: Map): Map
	local i = claimed(h, t.id) + 1
	local tgt = target(t, i)
	local p = progress(h, t)
	if not tgt then
		return { id = t.id, index = i, target = 0, progress = p, reward = 0, claimable = false, info = t.info == true, done = true }
	end
	return {
		id = t.id,
		index = i,
		target = tgt,
		progress = p,
		reward = rewardOf(h, t, i, tgt),
		claimable = not t.info and p >= tgt,
		info = t.info == true,
		done = false,
	}
end

function Milestones.rows(h: Handle): { Map }
	local out = {}
	for _, t in tracks do
		table.insert(out, row(h, t))
	end
	return out
end

function Milestones.claimable(h: Handle): number
	local n = 0
	for _, t in tracks do
		if row(h, t).claimable then
			n += 1
		end
	end
	return n
end

local function publish(h: Handle)
	Handles.setAttr(h, "KitMilestones", Milestones.claimable(h))
	Hooks.fire("Dirty", h)
end

function Milestones.count(h: Handle, stat: string, amount: number, mode: string?)
	if type(amount) ~= "number" or amount ~= amount or amount == math.huge or amount == -math.huge then
		return
	end
	local changed = Store.update(h, function(d)
		local c = d.counters
		local cur = if type(c[stat]) == "number" then c[stat] else 0
		c[stat] = if mode == "max" then math.max(cur, amount) else cur + amount
	end)
	if changed and enabled then
		publish(h)
	end
end

function Milestones.claim(h: Handle, id: string): (boolean, string?, number?)
	local t = byId[id]
	if not t then
		return false, "bad", nil
	end
	if t.info then
		return false, "info", nil
	end
	local r = row(h, t)
	if r.done then
		return false, "done", nil
	end
	if not r.claimable then
		return false, "notyet", nil
	end
	Store.update(h, function(d)
		d.miles[id] = r.index
	end)
	if r.reward > 0 then
		Currency.credit(h, r.reward, "Milestone")
	end
	Net.send(h, "Milestone", { id = id, index = r.index, reward = r.reward })
	Hooks.fire("MilestoneClaimed", h, id, r.index, r.reward)
	publish(h)
	return true, nil, r.reward
end

function Milestones.view(h: Handle): Map
	local rows = Milestones.rows(h)
	local n = 0
	for _, r in rows do
		if r.claimable then
			n += 1
		end
	end
	return { rows = rows, claimable = n }
end

function Milestones.Start(settings: Map)
	enabled = true
	tracks = settings.tracks or {}
	table.clear(byId)
	for _, t in tracks do
		byId[t.id] = t
	end
	Net.action("ClaimMilestone", { args = { "id" }, perSec = 3, burst = 6 }, function(h, id)
		local ok, reason, reward = Milestones.claim(h, id)
		if ok then
			return true, { reward = reward }
		end
		return false, reason
	end)
	Hooks.on("Join", publish)
end

return Milestones
