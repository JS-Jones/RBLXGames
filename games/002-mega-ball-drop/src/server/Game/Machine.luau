--!strict
--[[
	Game/Machine rev 4: the shared machine clock (owner: gameplay-engineer; contract §1.2, §1.3, §1.5, §4.1).
	Rings and the cup are pure functions of server time and these workspace attributes (Shared/Motion):
		MachineT0, WarpLost, SlowFrom, SlowUntil, SlowFactor, GoldenFrom, GoldenUntil,
		CupX0, CupDir, CupSpeed, CupDashT0, CupDashT1, CupDashX, CupDashHold, CupDashBack; LiveBalls (set by Balls)
	Machine.attrs                 the server's copy (the sim reads it); mirrored to workspace on every change
	Machine.start(now)            MachineT0 = now, the cup somewhere on its drift
	Machine.step(dt)              (4B-1 step 3: nothing moves by schedule yet; the warp and Golden Hour arrive later)
	Machine.set(k, v)             one attribute (tests, later systems)
	Machine.ringX(k, t) / Machine.cupX(t)   convenience wrappers over Motion
	Machine.seed(s)
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Motion = require(Shared.Motion)

local Machine = {}

Machine.attrs = {} :: { [string]: any }
local rng = Random.new()

function Machine.set(k: string, v: any)
	Machine.attrs[k] = v
	workspace:SetAttribute(k, v)
end

function Machine.start(now: number)
	for k in Machine.attrs do
		workspace:SetAttribute(k, nil)
	end
	table.clear(Machine.attrs)
	local C = Config.Cup
	Machine.set("MachineT0", now)
	Machine.set("WarpLost", 0)
	Machine.set("CupX0", C.XMin + rng:NextNumber() * (C.XMax - C.XMin))
	Machine.set("CupDir", if rng:NextNumber() < 0.5 then -1 else 1)
	Machine.set("CupSpeed", C.Speed)
end

function Machine.step(_dt: number) end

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
