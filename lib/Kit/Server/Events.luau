--!strict
--[[
	Kit.Server.Events (Kit v2): rotating server-wide events and a co-op hype meter -> FEVER. Everything is replicated
	as workspace attributes, so late joiners see the same thing. Independent of Kit Rounds (a round game can run both).
	Generalised from game 002's Events (Golden Hour / Ball Rain / Ring Rush, Hype -> FEVER, Server FEVER).

	Events.Start({ order = { "Golden", "Rain" }, length = 60, gap = 240, lengths = { [kind] = s }?,
	               hype = { perPlayer = 12, min = 12, max = 120, fever = 30 }? })
		The schedule: gap s of quiet, then order[1] for length s, gap, order[2], ... forever (from Start).
	Events.kind(): string?          the running event (nil between events)
	Events.isOn(kind): boolean      Events.next(): { kind, from, untilT }  (the running one, else the next)
	Events.force(kind?, seconds?)   tests and admin: run `kind` now for `seconds` (nil = back to the schedule)
	Events.count(n?)                adds to the running event's counter (EventCount; e.g. jackpots this event)
	Hype:
	Events.addHype(n)               at the target (perPlayer x players, clamped min..max) FEVER starts for `fever` s
	Events.queueFever(name?, secs?): number   a paid / admin FEVER (stacks: extends it); KitEvent ServerFever { name, endsAt }
	Events.fever(): boolean         Events.feverMult(m = 2): number (m while FEVER runs, else 1)
	workspace attributes: KitEventKind, KitEventFrom, KitEventUntil (the current or NEXT window), KitEventActive,
	KitEventCount, KitHype, KitHypeTarget, KitFeverEndsAt
	Hooks "EventStart"(kind, untilT), "EventEnd"(kind, count), "FeverStart"(endsAt). KitEvent ServerEvent
	{ kind, on, untilT, count? } and Fever { endsAt } to everyone.
	Events.step(dt)   Events.reset()
]]
local Handles = require(script.Parent.Handles)
local Hooks = require(script.Parent.Hooks)
local Net = require(script.Parent.Net)
local Clock = require(script.Parent.Clock)

type Map = { [string]: any }

local Events = {}

local S: Map = { order = {}, length = 60, gap = 240 }
local enabled = false
local t0 = 0
local cur: string? = nil
local curUntil = 0
local curCount = 0
local forced: { kind: string, from: number, untilT: number }? = nil
local hype = 0
local feverEnds = 0

local function setW(k: string, v: any)
	workspace:SetAttribute(k, v)
end

local function lengthOf(kind: string): number
	local l = S.lengths and S.lengths[kind]
	return if type(l) == "number" then l else S.length or 60
end

-- the window (kind, from, until) that is running at t or comes next
local function windowAt(t: number): (string?, number, number)
	if forced then
		return forced.kind, forced.from, forced.untilT
	end
	local order = S.order or {}
	if #order == 0 then
		return nil, 0, 0
	end
	local cycle = 0
	for _, k in order do
		cycle += (S.gap or 240) + lengthOf(k)
	end
	local e = t - t0
	local base = t0 + math.floor(e / cycle) * cycle
	local pos = base
	for _ = 1, 2 do
		for _, k in order do
			local from = pos + (S.gap or 240)
			local untilT = from + lengthOf(k)
			if t < untilT then
				return k, from, untilT
			end
			pos = untilT
		end
	end
	return nil, 0, 0
end

function Events.next(): Map
	local k, from, untilT = windowAt(Clock.now())
	return { kind = k, from = from, untilT = untilT }
end

function Events.kind(): string?
	return cur
end

function Events.isOn(kind: string): boolean
	return cur == kind
end

function Events.count(n: number?)
	if cur then
		curCount += n or 1
		setW("KitEventCount", curCount)
	end
end

function Events.fever(): boolean
	return Clock.now() < feverEnds
end

function Events.feverMult(m: number?): number
	return if Events.fever() then m or 2 else 1
end

local function hypeTarget(): number
	local H = S.hype or {}
	local n = #Handles.all()
	return math.clamp((H.perPlayer or 12) * math.max(1, n), H.min or 12, H.max or 120)
end

local function startFever(secs: number): number
	local now = Clock.now()
	feverEnds = math.max(now, feverEnds) + secs
	setW("KitFeverEndsAt", feverEnds)
	Net.broadcast("Fever", { endsAt = feverEnds })
	Hooks.fire("FeverStart", feverEnds)
	return feverEnds
end

function Events.addHype(n: number)
	if not S.hype or type(n) ~= "number" or n ~= n or n <= 0 or Events.fever() then
		return
	end
	hype += n
	local target = hypeTarget()
	if hype >= target then
		hype = 0
		startFever(S.hype.fever or 30)
	end
	setW("KitHype", hype)
	setW("KitHypeTarget", target)
end

function Events.hype(): (number, number)
	return hype, hypeTarget()
end

function Events.queueFever(name: string?, secs: number?): number
	local e = startFever(secs or (S.hype and S.hype.fever) or 30)
	Net.broadcast("ServerFever", { name = name, endsAt = e })
	return e
end

local function publishWindow(now: number)
	local k, from, untilT = windowAt(now)
	setW("KitEventKind", k)
	setW("KitEventFrom", from)
	setW("KitEventUntil", untilT)
end

function Events.step(_dt: number)
	if not enabled then
		return
	end
	local now = Clock.now()
	if forced and now >= forced.untilT then
		forced = nil
	end
	local k, from, untilT = windowAt(now)
	local running = if k and now >= from and now < untilT then k else nil
	if cur and (running ~= cur or now >= curUntil) then
		local ended, n = cur, curCount
		cur = nil
		setW("KitEventActive", false)
		Net.broadcast("ServerEvent", { kind = ended, on = false, count = n })
		Hooks.fire("EventEnd", ended, n)
		publishWindow(now)
	end
	if running and not cur then
		cur = running
		curUntil = untilT
		curCount = 0
		setW("KitEventActive", true)
		setW("KitEventCount", 0)
		publishWindow(now)
		Net.broadcast("ServerEvent", { kind = running, on = true, untilT = untilT })
		Hooks.fire("EventStart", running, untilT)
	end
	if workspace:GetAttribute("KitEventUntil") ~= untilT then
		publishWindow(now)
	end
	if S.hype then
		local target = hypeTarget()
		if workspace:GetAttribute("KitHypeTarget") ~= target then
			setW("KitHypeTarget", target)
		end
	end
end

function Events.force(kind: string?, seconds: number?)
	local now = Clock.now()
	if kind then
		forced = { kind = kind, from = now, untilT = now + (seconds or lengthOf(kind)) }
	else
		forced = nil
	end
	Events.step(0)
end

function Events.reset()
	forced = nil
	cur = nil
	curCount = 0
	hype = 0
	feverEnds = 0
	t0 = Clock.now()
	setW("KitEventActive", false)
	setW("KitHype", 0)
	setW("KitFeverEndsAt", 0)
	publishWindow(t0)
end

function Events.Start(settings: Map)
	enabled = true
	for k, v in settings do
		S[k] = v
	end
	t0 = Clock.now()
	setW("KitEventActive", false)
	setW("KitEventCount", 0)
	setW("KitHype", 0)
	setW("KitFeverEndsAt", 0)
	setW("KitHypeTarget", hypeTarget())
	publishWindow(t0)
end

return Events
