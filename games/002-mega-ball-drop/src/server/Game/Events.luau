--!strict
--[[
	Game/Events: the co-op Hype Meter -> FEVER (owner: gameplay-engineer; contract §1.10, gdd §10). Golden Hour (Kit
	Rounds) arrives in 4B-3.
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

local lastTarget = -1
function Events.step(_dt: number)
	local t = target()
	if t ~= lastTarget then
		lastTarget = t
		publish()
	end
end

function Events.reset()
	hype = 0
	feverEnds = 0
	lastTarget = -1
	publish()
end

return Events
