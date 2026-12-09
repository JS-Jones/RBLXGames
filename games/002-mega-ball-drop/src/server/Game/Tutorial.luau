--!strict
--[[
	Game/Tutorial: scripted trips 1-4 (owner: gameplay-engineer; gdd §14 rev 1, contract §6). Saved d.tutorial:
	0 = trip 1 next, 1-2 = jackpot tries, 3 = the guaranteed trip, 4 = done.

	On deck entry with tutorial < 4 a tutorial trip starts: the pour GATE is closed ("WAIT...") and Pour(true) is held
	as intent. The gate opens ("NOW!") for Config.Tutorial.Grace s when:
	  step 0: railX within GateLane of the ring lane (or after Trip1Cap s)
	  steps 1-2: over the lane AND LINED UP (rev 3); after WaitCap s, over the lane anyway
	  step 3: over the lane AND LINED UP; after Trip4Cap (24 s) over the lane alone, steering with full reach
	The first ball of the trip is STEERED (a seed / gain search of at most MaxSearch sims, spread over frames):
	  step 0 -> gold and a x6 bin (pays >= 75, a "Tutorial bonus" tops it up); reachable -> gold into the cup.
	GameEvent Tutorial { step, gate, wait = not gate ("WAIT..." vs "NOW!"), left (s before the cap, or nil) }; toasts after the slam.

	Tutorial.onEnterDeck(P)   Tutorial.step(dt)   Tutorial.gateOpen(P): boolean   Tutorial.allowAfk(P): boolean
	Tutorial.onRelease(P, job)   Tutorial.searchStep(job): BallPath?   Tutorial.bonus(drop, total): number
	Tutorial.onSlam(P, drop)
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ctx = require(script.Parent.Ctx)
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Layout = require(Shared.Layout)
local Sim = require(Shared.Sim)

local Tutorial = {}

local T = Config.Tutorial

local function stepOf(p: any): number
	local d = Ctx.data(p.h)
	return if d then d.tutorial or 0 else T.Done
end

local function capFor(step: number): number?
	if step == 0 then
		return T.Trip1Cap
	elseif step < T.Done - 1 then
		return T.WaitCap
	end
	return nil
end

local function send(p: any)
	local tut = p.tut
	if not tut then
		return
	end
	local cap = capFor(tut.step)
	local left = if cap then math.max(0, cap - (Ctx.now() - tut.enteredAt)) else nil
	Ctx.event(p.h, "Tutorial", { step = tut.step, gate = tut.gate, wait = not tut.gate, left = left })
end

function Tutorial.onEnterDeck(p: any)
	local s = stepOf(p)
	if s >= T.Done then
		p.tut = nil
		return
	end
	p.tut = { step = s, enteredAt = Ctx.now(), gate = false, openUntil = 0, released = false, reach = false }
	send(p)
end

function Tutorial.gateOpen(p: any): boolean
	local tut = p.tut
	return tut == nil or tut.released or tut.gate
end

function Tutorial.allowAfk(p: any): boolean
	local tut = p.tut
	return tut == nil or tut.released or tut.step == 0
end

function Tutorial.step(_dt: number)
	local now = Ctx.now()
	for _, p in Ctx.order do
		local tut = p.tut
		if not tut or tut.released or p.deck <= 0 then
			continue
		end
		local laneX = Ctx.sys.Machine.laneX(now)
		local near = laneX ~= nil and math.abs(Ctx.sys.Trips.railX(p, now) - laneX) <= T.GateLane
		-- rev 3: the reachable window = LINED UP (the cup parked under the ring) and over the lane
		local reach = near and Ctx.sys.Machine.linedUp(now)
		local waited = now - tut.enteredAt
		local s = tut.step
		local cond
		if s == 0 then
			cond = near or waited >= T.Trip1Cap
		elseif s < T.Done - 1 then
			cond = reach or (near and waited >= T.WaitCap) or waited >= T.WaitCap + 20
		else
			-- trip 4 (rev 3): after Trip4Cap s, over the lane alone; the steer then gets full reach
			tut.full = waited >= T.Trip4Cap
			cond = reach or (near and tut.full) or waited >= T.Trip4Cap + 20
		end
		local was = tut.gate
		if cond then
			tut.gate = true
			tut.reach = reach
			tut.openUntil = now + T.Grace
		elseif tut.gate and now > tut.openUntil then
			tut.gate = false
		end
		if tut.gate ~= was then
			send(p)
		end
	end
end

function Tutorial.onRelease(p: any, job: any)
	local tut = p.tut
	if not tut or tut.released then
		return
	end
	tut.released = true
	local goal = "gold"
	if tut.step == 0 then
		goal = "bin"
	elseif tut.reach or tut.step == T.Done - 1 then
		goal = "jackpot"
	end
	job.search = { i = 0, goal = goal, best = nil, bestScore = -math.huge, full = tut.full == true and not tut.reach }
end

local function ringXFor(job: any): number
	local M = Ctx.sys.Machine
	local lx = M.laneX(job.t0 + 0.5) or M.laneX(job.t0)
	if lx then
		return lx
	end
	return Layout.laneX(M.attrs.RingNextLane or 6)
end

local function score(goal: string, path: any, targetBin: number): (number, boolean)
	local s = if path.gold then 5 else 0
	if goal == "bin" then
		-- trip 1 teaches gold, not the jackpot: never touch the cup
		if path.nearMiss or path.kicked or path.jackpot then
			return s - 10, false
		end
		if path.gold and (path.bin == 5 or path.bin == 7) then
			return 100, true
		end
		return s + 5 - math.abs(path.bin - targetBin), false
	elseif goal == "jackpot" then
		if path.jackpot then
			return 100, true
		end
		return s + (if path.nearMiss then 1 else 0), false
	end
	return s, path.gold
end

-- One steered attempt per call; returns the chosen path when done (success or MaxSearch reached).
function Tutorial.searchStep(job: any): any?
	local st = job.search
	st.i += 1
	local i = st.i
	local ringX = ringXFor(job)
	local targetBin = if ringX <= 0 then T.Trip1Bins[1] else T.Trip1Bins[2]
	local gains = if st.full then T.FullGains else T.Gains
	local gain = gains[((i - 1) % #gains) + 1]
	local steer = { ringX = ringX, accel = gain, targetX = nil :: number?, targetCup = false }
	if st.goal == "bin" then
		steer.targetX = Layout.Bins[targetBin].x
	elseif st.goal == "jackpot" then
		steer.targetCup = true
	end
	local path = Sim.drop(Layout, Config, {
		deck = job.deck,
		x = job.x,
		t0 = job.t0,
		seed = job.seed + i * 7919,
		goldEligible = not job.drop.gold,
		ring = Ctx.sys.Machine.attrs,
		cup = Ctx.sys.Machine.attrs,
		steer = steer,
		jackpotChance = if st.goal == "bin" then 0 else 1, -- tutorial jackpot tries always open the cup; trip 1 never
	})
	local sc, ok = score(st.goal, path, targetBin)
	if sc > st.bestScore then
		st.bestScore = sc
		st.best = path
	end
	if ok or i >= T.MaxSearch then
		return st.best
	end
	return nil
end

function Tutorial.bonus(drop: any, total: number): number
	if drop.tutorialStep == 0 and total < T.Trip1MinPay then
		return T.Trip1MinPay - total
	end
	return 0
end

function Tutorial.onSlam(p: any, drop: any)
	local d = Ctx.data(p.h)
	if not d then
		return
	end
	local t = d.tutorial or 0
	if t >= T.Done then
		return
	end
	if drop.jackpot then
		d.tutorial = T.Done
		p.tipNext = true
		Ctx.toast(p.h, "Onboarding.SpendJackpot")
	elseif drop.tutorialStep ~= nil and drop.tutorialStep == t then
		if t == 0 then
			d.tutorial = 1
			Ctx.toast(p.h, "Onboarding.BuyFirst")
		elseif t < T.Done - 1 then
			d.tutorial = t + 1
			Ctx.toast(p.h, "Onboarding.NextTimeLinedUp")
		end
	end
	Ctx.dirty(p)
end

return Tutorial
