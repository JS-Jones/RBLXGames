--!strict
--[[
	Game/Tutorial rev 4 (owner: gameplay-engineer; contract §8, gdd §15). Trips 1-2 (saved `tutorial` 0 and 1) hold the
	trip's FIRST ball until the drop line will meet the Golden Ring (|railX - ringX(1) at arrival| <= GateLane); trip 2
	also waits for a free cup (no dash planned, running or being searched) within Tutorial.CupReach of Golden, so the
	dash fits a short Low fall. Trip 2 first tries a PRE-DASH: the release moment is predicted (the line meets Golden)
	and the cup is sent there at once (Balls then searches a catch with it). GateCap s after the first DROP press it
	opens anyway. Auto-pour is off until the first ball is out. The steering (Golden into a x6 bin on trip 1; Golden
	near the cup + the forced roll on trip 2) and the tutorial advance live in Balls (search + slam).

	Tutorial.active(P): boolean    the trip's first ball is still a tutorial ball (P.tutTrip, set by Trips.pickUp)
	Tutorial.gateOpen(P): boolean  Trips asks this each step while the player wants to pour
	Tutorial.allowAfk(P): boolean  Tutorial.reset(P) (a new trip)   Tutorial.step(dt)
	GameEvent Tutorial { step, gate = true, wait, left } while gating (wait = true, left = s to the cap), then
	{ step, gate = true, wait = false, left = 0 } when it opens.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ctx = require(script.Parent.Ctx)
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Motion = require(Shared.Motion)

local Tutorial = {}

function Tutorial.active(p: any): boolean
	local d = Ctx.data(p.h)
	return d ~= nil and p.tutTrip == true and (d.tutorial or 0) < Config.Tutorial.Done
end

function Tutorial.reset(p: any)
	p.gateT0 = nil
	p.gateIsOpen = false
	p.gateLeft = -1
	p.gateWaited = nil
	p.preDash = nil
end

-- Trip 2 (and its carry-over): predict when the moving drop line will meet Golden within the cap, and send the cup
-- there NOW (a committed dash), so the forced jackpot can't miss on time or distance. Deterministic: rail, rings and
-- cup are pure functions of time.
local function tryPreDash(p: any, now: number)
	local M = Ctx.sys.Machine
	if p.preDash or p.stopped or not M.cupFree(now) then
		return
	end
	local T, C = Config.Tutorial, Config.Cup
	local arriveDt = Motion.arrive(p.deck, 1)
	local left = T.GateCap - (now - (p.gateT0 or now))
	local t0 = now + C.DashDelay
	local cupStart = M.cupX(t0)
	local dt = 0
	while dt <= left do
		local t = now + dt
		local x = Motion.railX(p.railX0, p.railDir, t - p.railT0)
		local rx = Motion.ringX(1, Motion.tau(M.attrs, t + arriveDt))
		if math.abs(x - rx) <= T.GateLane * 0.5 then
			local cx = math.clamp(x, C.XMin, C.XMax)
			local t1 = t0 + math.max(0.25, math.abs(cx - cupStart) / C.DashSpeed)
			if t + T.RimEst - t1 >= C.DashLeadMin then
				local hold = t + T.PreHold
				M.commitDash({ CupDashT0 = t0, CupDashT1 = t1, CupDashX = cx, CupDashHold = hold, CupDashBack = hold + C.DashBack })
				p.preDash = { tr = t, x = cx }
				return
			end
		end
		dt += 0.05
	end
end

local function send(p: any, wait: boolean, left: number)
	local d = Ctx.data(p.h)
	Ctx.event(p.h, "Tutorial", { step = if d then d.tutorial or 0 else 0, gate = true, wait = wait, left = left })
end

function Tutorial.gateOpen(p: any): boolean
	if p.gateIsOpen or not Tutorial.active(p) or p.deck <= 0 then
		return true
	end
	local T = Config.Tutorial
	local now = Ctx.now()
	if p.gateT0 == nil then
		p.gateT0 = now
	end
	local d = Ctx.data(p.h)
	local tut = if d then d.tutorial or 0 else 0
	local M = Ctx.sys.Machine
	local x = Ctx.sys.Trips.railX(p, now)
	local arrive = now + Motion.arrive(p.deck, 1)
	local ringX = Motion.ringX(1, Motion.tau(M.attrs, arrive))
	if tut == 1 then
		tryPreDash(p, now)
	end
	local laneOk = math.abs(x - ringX) <= T.GateLane
	local open
	if tut == 0 then
		open = laneOk
	elseif p.preDash then
		open = laneOk and now >= p.preDash.tr - 0.051
	else
		open = laneOk and M.cupFree(now) and math.abs(M.cupX(arrive) - ringX) <= T.CupReach
	end
	local left = math.max(0, T.GateCap - (now - p.gateT0))
	if open or left <= 0 then
		p.gateIsOpen = true
		p.gateWaited = now - p.gateT0
		send(p, false, 0)
		return true
	end
	local whole = math.ceil(left)
	if whole ~= p.gateLeft then
		p.gateLeft = whole
		send(p, true, whole)
	end
	return false
end

function Tutorial.allowAfk(p: any): boolean
	return not Tutorial.active(p)
end

function Tutorial.step(_dt: number) end

return Tutorial
