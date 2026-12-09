--!strict
--[[
	Game/Machine rev 4: the shared machine clock (owner: gameplay-engineer; contract §1.2, §1.3, §1.5, §4.1).
	Rings and the cup are pure functions of server time and these workspace attributes (Shared/Motion):
		MachineT0, WarpLost, SlowFrom, SlowUntil, SlowFactor, GoldenFrom, GoldenUntil,
		CupX0, CupDir, CupSpeed, CupDashT0, CupDashT1, CupDashX, CupDashHold, CupDashBack; LiveBalls (set by Balls)
	Machine.attrs                 the server's copy (the sim reads it); mirrored to workspace on every change
	Machine.start(now)            MachineT0 = now, the cup somewhere on its drift
	Machine.step(dt)              clears a finished dash (the cup is back on its base path)
	Machine.warp(now, lead?, duration?, factor?): (ok, reason?)   Ring Slow: SlowFrom = now + lead (Config.Warp);
	                              a finished slow is folded into WarpLost first; "active" when one is running or pending
	Machine.cupFree(now): boolean no dash planned/running and no jackpot search holding the cup
	Machine.reserve(on)           a jackpot search holds the cup (one dash at a time per server)
	Machine.commitDash(plan)      writes CupDashT0/T1/X/Hold/Back (wall time; Motion.cupX)
	Machine.set(k, v)             one attribute (tests, later systems)
	Machine.ringX(k, t) / Machine.cupX(t)   convenience wrappers over Motion
	Machine.seed(s)
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ctx = require(script.Parent.Ctx)
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Motion = require(Shared.Motion)

local Machine = {}

Machine.attrs = {} :: { [string]: any }
local rng = Random.new()
local reserved = false -- a jackpot search holds the cup

function Machine.set(k: string, v: any)
	Machine.attrs[k] = v
	workspace:SetAttribute(k, v)
end

function Machine.start(now: number)
	for k in Machine.attrs do
		workspace:SetAttribute(k, nil)
	end
	table.clear(Machine.attrs)
	reserved = false
	local C = Config.Cup
	Machine.set("MachineT0", now)
	Machine.set("WarpLost", 0)
	Machine.set("CupX0", C.XMin + rng:NextNumber() * (C.XMax - C.XMin))
	Machine.set("CupDir", if rng:NextNumber() < 0.5 then -1 else 1)
	Machine.set("CupSpeed", C.Speed)
end

function Machine.reserve(on: boolean)
	reserved = on
end

function Machine.cupFree(now: number): boolean
	return not reserved and not Motion.cupBusy(Machine.attrs, now)
end

function Machine.commitDash(plan: { [string]: number })
	for _, k in { "CupDashT0", "CupDashT1", "CupDashX", "CupDashHold", "CupDashBack" } do
		Machine.set(k, plan[k])
	end
end

function Machine.warp(now: number, lead: number?, duration: number?, factor: number?): (boolean, string?)
	local W = Config.Warp
	local a = Machine.attrs
	local from, untilT = a.SlowFrom, a.SlowUntil
	if type(untilT) == "number" and now < untilT then
		return false, "active"
	end
	if type(from) == "number" and type(untilT) == "number" and untilT > from then
		-- fold the finished slow into WarpLost so tau stays continuous
		Machine.set("WarpLost", (a.WarpLost or 0) + (1 - (a.SlowFactor or W.Factor)) * (untilT - from))
	end
	local f = math.clamp(factor or W.Factor, 0.05, 1)
	local s = now + math.max(0, lead or W.Lead)
	Machine.set("SlowFactor", f)
	Machine.set("SlowFrom", s)
	Machine.set("SlowUntil", s + math.max(0.1, duration or W.Duration))
	return true, nil
end

function Machine.step(_dt: number)
	local back = Machine.attrs.CupDashBack
	if type(back) == "number" and Ctx.now() >= back + 1 then
		for _, k in { "CupDashT0", "CupDashT1", "CupDashX", "CupDashHold", "CupDashBack" } do
			Machine.set(k, nil)
		end
	end
end

function Machine.ringX(k: number, t: number): number
	return Motion.ringX(k, Motion.tau(Machine.attrs, t))
end

function Machine.cupX(t: number): number
	return Motion.cupX(Machine.attrs, t)
end

function Machine.seed(s: number)
	rng = Random.new(s)
end

return Machine
