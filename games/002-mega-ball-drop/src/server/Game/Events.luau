--!strict
--[[
	Game/Events: the co-op Hype Meter -> FEVER and Golden Hour (owner: gameplay-engineer; contract §1.10, gdd §7, §10).
	Golden Hour = a Kit round (lobby 240 incl. countdown 5, round 60, results 5): no score, no payout, no winner.
	While the kit is between rounds, GoldenFrom/GoldenUntil are set to the NEXT round (now + Rounds.timeLeft()), so every
	sim knows the window ahead (rings x1.5, jackpot x2: Motion.golden). Events.onRoundStart: GoldenHour = true,
	ServerJackpots = 0. Events.onRoundEnd: GoldenHour = false, Fx GoldenEnd { jackpots }. Events.onJackpot() counts.
	FEVER start counts Daily "fever" for everyone present.
	workspace attributes: Hype, HypeTarget (= Hype.PerPlayer x players, 12..120), FeverEndsAt.
	Events.onSlam(M)              each slam adds Formula.hypeGain(M) (nothing accrues during FEVER); at the target:
	                              FeverEndsAt = now + Hype.Fever, Hype = 0, Fx Fever { endsAt }
	Events.spark(P): (ok, reason?) Hype Spark: += Hype.Spark x target; "fever" while FEVER runs
	Events.fever(t?): number      2 while FEVER runs (balls RELEASED during FEVER pay x2), else 1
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

function Events.onSlam(M: number)
	add(Formula.hypeGain(M))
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

-- Golden Hour ------------------------------------------------------------------------------------------------------
local golden = false
local serverJackpots = 0
local override = false -- tests (Test.golden): a fixed window, no automatic scheduling

function Events.override(on: boolean)
	override = on
end

local function setWindow(from: number, untilT: number)
	local M = Ctx.sys.Machine
	local a = M.attrs
	if type(a.GoldenFrom) ~= "number" or math.abs(a.GoldenFrom - from) > 0.25 then
		M.set("GoldenFrom", from)
		M.set("GoldenUntil", untilT)
	end
end

function Events.onRoundStart(_handles: any?)
	local now = Ctx.now()
	golden = true
	serverJackpots = 0
	local a = Ctx.sys.Machine.attrs
	if not (type(a.GoldenFrom) == "number" and a.GoldenFrom <= now + 0.5 and (a.GoldenUntil or 0) > now) then
		setWindow(now, now + Config.Golden.Round)
	end
	workspace:SetAttribute("GoldenHour", true)
	workspace:SetAttribute("ServerJackpots", 0)
end

function Events.onRoundEnd(_ranking: any?, _reason: string?)
	if not golden then
		return
	end
	golden = false
	local now = Ctx.now()
	local M = Ctx.sys.Machine
	if (M.attrs.GoldenUntil or 0) > now then
		M.set("GoldenUntil", now)
	end
	workspace:SetAttribute("GoldenHour", false)
	Ctx.fxAll("GoldenEnd", { jackpots = serverJackpots })
end

function Events.onJackpot()
	if golden then
		serverJackpots += 1
		workspace:SetAttribute("ServerJackpots", serverJackpots)
	end
end

function Events.golden(): boolean
	return golden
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
		setWindow(from, from + Config.Golden.Round)
	end
end

function Events.reset()
	override = false
	golden = false
	serverJackpots = 0
	workspace:SetAttribute("GoldenHour", false)
	workspace:SetAttribute("ServerJackpots", 0)
	hype = 0
	feverEnds = 0
	lastTarget = -1
	publish()
end

return Events
