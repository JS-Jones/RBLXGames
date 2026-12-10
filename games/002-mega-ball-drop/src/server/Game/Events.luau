--!strict
--[[
	Game/Events rev 7: the co-op Hype Meter -> FEVER, Server FEVER, and the rotating server events (owner:
	gameplay-engineer; contract §1.10, contract-monetization §4-§5, gdd §7, §10, §16).
	Each Kit round (lobby 240 incl. countdown 5, round 60, results 5) is ONE event, in Config.Events.Order:
	GoldenHour -> BallRain -> RingRush -> repeat (kind = Order[Rounds.finished() % 3 + 1]). No score, payout or winner.
	While the kit is between rounds the NEXT window is published (Machine.setEvent: EventKind/EventFrom/EventUntil =
	now + Rounds.timeLeft()), so every sim and client knows it ahead (Motion.event / golden / rain / rush).
	Events.onRoundStart: EventActive = true, EventCount = 0, Fx EventStart { kind, untilT }.
	Events.onRoundEnd: Machine.endEvent, Fx EventEnd { kind, count } (+ GoldenEnd { jackpots } for Golden Hour).
	Counts: Golden Hour = jackpots (onJackpot), Ball Rain = balls dropped, Ring Rush = rings threaded (onSlam).
	FEVER start counts Daily "fever" for everyone present.
	workspace attributes: Hype, HypeTarget (= Hype.PerPlayer x players, 12..120), FeverEndsAt, EventActive, EventCount,
	GoldenHour / ServerJackpots (legacy, Golden Hour only).
	Events.onSlam(M, N?, rings?)  each slam adds Formula.hypeGain(M) (nothing accrues during FEVER); at the target:
	                              FeverEndsAt = now + Hype.Fever, Hype = 0, Fx Fever { endsAt }
	Events.spark(P): (ok, reason?) Hype Spark: += Hype.Spark x target; "fever" while FEVER runs
	Events.queueFever(name): number   Server FEVER (Robux): FeverEndsAt = max(now, FeverEndsAt) + Hype.Fever;
	                              Fx ServerFever { name, endsAt } + Fx Fever { endsAt }; returns the new end
	Events.fever(t?): number      2 while FEVER runs (balls RELEASED during FEVER pay x2), else 1
	Events.kind(): string?        the running event (nil between rounds)
	Events.force(kind?, seconds?) tests: a fixed window from now (no automatic scheduling); nil clears it
	Events.step(dt)   Events.reset()   Events.setHype(n) (tests)
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ctx = require(script.Parent.Ctx)
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Formula = require(Shared.Formula)

local Events = {}

local hype = 0
local feverEnds = 0
local eventSlam: (number?, number?) -> () = function() end

local function target(): number
	return Config.Hype.PerPlayer * math.max(1, #Ctx.order)
end

local function publish()
	workspace:SetAttribute("Hype", hype)
	workspace:SetAttribute("HypeTarget", target())
	workspace:SetAttribute("FeverEndsAt", feverEnds)
end

function Events.fever(t: number?): number
	return if (t or Ctx.now()) < feverEnds then Config.Pay.Fever else 1
end

local function add(n: number)
	if Events.fever() > 1 then
		return
	end
	hype += n
	if hype >= target() then
		hype = 0
		feverEnds = Ctx.now() + Config.Hype.Fever
		Ctx.fxAll("Fever", { endsAt = feverEnds })
		for _, p in Ctx.order do
			Ctx.sys.Goals.count(p, "fever", 1)
		end
	end
	publish()
end

function Events.onSlam(M: number, N: number?, rings: number?)
	add(Formula.hypeGain(M))
	eventSlam(N, rings)
end

function Events.spark(_p: any): (boolean, string?)
	if Events.fever() > 1 then
		return false, "fever"
	end
	add(Config.Hype.Spark * target())
	return true, nil
end

function Events.setHype(n: number)
	hype = n
	publish()
end

-- Server FEVER (Robux) ----------------------------------------------------------------------------------------------
function Events.queueFever(name: string): number
	local now = Ctx.now()
	local fresh = now >= feverEnds
	feverEnds = math.max(now, feverEnds) + Config.Hype.Fever
	if fresh then
		hype = 0
		for _, p in Ctx.order do
			Ctx.sys.Goals.count(p, "fever", 1)
		end
	end
	publish()
	Ctx.fxAll("ServerFever", { name = name, endsAt = feverEnds })
	Ctx.fxAll("Fever", { endsAt = feverEnds })
	return feverEnds
end

-- Rotating server events ----------------------------------------------------------------------------------------------
local active: string? = nil
local count = 0
local override = false -- tests (Events.force): a fixed window, no automatic scheduling

local function kindAt(finished: number): string
	local O = Config.Events.Order
	return O[(finished % #O) + 1]
end

local function setCount(n: number)
	count = n
	workspace:SetAttribute("EventCount", n)
	if active == "GoldenHour" then
		workspace:SetAttribute("ServerJackpots", n)
	end
end

local function setActive(kind: string?)
	active = kind
	workspace:SetAttribute("EventActive", kind ~= nil)
	workspace:SetAttribute("GoldenHour", kind == "GoldenHour")
	setCount(0)
end

local function publishWindow(kind: string, from: number, untilT: number): boolean
	local M = Ctx.sys.Machine
	local a = M.attrs
	if a.EventKind ~= kind or type(a.EventFrom) ~= "number" or math.abs(a.EventFrom - from) > 0.25 then
		M.setEvent(kind, from, untilT, Ctx.now())
		return true
	end
	return false
end

function Events.override(on: boolean)
	-- legacy (Test.golden): a Golden Hour window that never ends
	if on then
		Events.force("GoldenHour", 1e6)
	else
		Events.force(nil)
	end
end

function Events.force(kind: string?, seconds: number?)
	local now = Ctx.now()
	local M = Ctx.sys.Machine
	override = kind ~= nil
	if kind then
		M.setEvent(kind, now - 1e-3, now + (seconds or Config.Golden.Round), now)
	else
		M.setEvent(nil, nil, nil, now)
	end
	setActive(kind)
	Ctx.sys.Balls.rescoreLive(now)
end

function Events.onRoundStart(_handles: any?)
	if override then
		return
	end
	local now = Ctx.now()
	local kind = kindAt(Ctx.Kit.Rounds.finished())
	local a = Ctx.sys.Machine.attrs
	local untilT = now + Config.Golden.Round
	if not (a.EventKind == kind and type(a.EventFrom) == "number" and a.EventFrom <= now + 0.5 and (a.EventUntil or 0) > now) then
		Ctx.sys.Machine.setEvent(kind, now, untilT, now)
		Ctx.sys.Balls.rescoreLive(now)
	else
		untilT = a.EventUntil
	end
	setActive(kind)
	Ctx.fxAll("EventStart", { kind = kind, untilT = untilT })
end

function Events.onRoundEnd(_ranking: any?, _reason: string?)
	if override or not active then
		return
	end
	local kind = active
	local n = count
	local now = Ctx.now()
	Ctx.sys.Machine.endEvent(now)
	setActive(nil)
	-- publish the NEXT window at once (the HUD countdown never shows a stale window during Results)
	local O = Config.Events.Order
	local nextKind = O[((table.find(O, kind) or 0) % #O) + 1]
	local from = now + Config.Golden.Results + Config.Golden.Lobby
	Ctx.sys.Machine.setEvent(nextKind, from, from + Config.Golden.Round, now)
	Ctx.fxAll("EventEnd", { kind = kind, count = n })
	if kind == "GoldenHour" then
		Ctx.fxAll("GoldenEnd", { jackpots = n })
	end
end

function Events.onJackpot()
	if active == "GoldenHour" then
		setCount(count + 1)
	end
end

eventSlam = function(N: number?, rings: number?)
	if active == "BallRain" and N then
		setCount(count + N)
	elseif active == "RingRush" and rings then
		setCount(count + rings)
	end
end

function Events.golden(): boolean
	return active == "GoldenHour"
end

function Events.kind(): string?
	return active
end

local lastTarget = -1
function Events.step(_dt: number)
	local t = target()
	if t ~= lastTarget then
		lastTarget = t
		publish()
	end
	local R = Ctx.Kit.Rounds
	local phase = R.phase()
	if not override and (phase == "Lobby" or phase == "Countdown") and workspace:GetAttribute("KitWaiting") ~= true then
		local from = Ctx.now() + R.timeLeft()
		publishWindow(kindAt(R.finished()), from, from + Config.Golden.Round)
	end
end

function Events.reset()
	override = false
	setActive(nil)
	hype = 0
	feverEnds = 0
	lastTarget = -1
	publish()
end

return Events
