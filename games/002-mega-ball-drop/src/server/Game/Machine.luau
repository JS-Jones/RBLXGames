--!strict
--[[
	Game/Machine: the shared Gold Ring lane schedule and the drifting Jackpot cup (owner: gameplay-engineer;
	contract §1.3, §4.1, §6). Everything is a pure function of server time + these workspace attributes
	(clients and the sim evaluate them with Shared/Motion):
		RingLane, RingNextLane, RingMoveAt, RingWidth; CupT0, CupX0, CupDir, CupSpeed, CupNextAt, CupNextSpeed;
		LiveBalls (set by Balls)
	Machine.attrs                 the server's copy (the sim reads it; mirrored to workspace on every change)
	Machine.start(now)            random lane, cup at x 0 heading east
	Machine.step(dt)              decides the next lane DecideLead s before each 60 s move (the tutorial guarantee:
	                              while any player has a pending trip 4, the lane nearest cupX(moveAt + 10)); at the
	                              end of the slide window, RingLane = RingNextLane and the next move is scheduled
	Machine.laneX(t): number?     Machine.cupX(t): number     Machine.linedUp(t): boolean
	Machine.setRing(lane, now)    Machine.setCup(x, dir, now)  (tests)
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ctx = require(script.Parent.Ctx)
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Layout = require(Shared.Layout)
local Motion = require(Shared.Motion)

local Machine = {}

Machine.attrs = {} :: { [string]: any }
local decided = false
local rng = Random.new()

local function set(k: string, v: any)
	Machine.attrs[k] = v
	workspace:SetAttribute(k, v)
end

local function pickRandom(exclude: number): number
	local pool = {}
	for _, l in Config.Ring.Lanes do
		if l ~= exclude then
			table.insert(pool, l)
		end
	end
	if #pool == 0 then
		return exclude
	end
	return pool[rng:NextInteger(1, #pool)]
end

local function nearestLane(x: number): number
	local best, bestD = Config.Ring.Lanes[1], math.huge
	for _, l in Config.Ring.Lanes do
		local d = math.abs(Layout.laneX(l) - x)
		if d < bestD then
			best, bestD = l, d
		end
	end
	return best
end

function Machine.start(now: number)
	table.clear(Machine.attrs)
	decided = false
	local lane = pickRandom(-1)
	set("RingLane", lane)
	set("RingNextLane", lane)
	set("RingMoveAt", now + Config.Ring.MoveEvery)
	set("RingWidth", Config.Ring.Width)
	set("CupT0", now)
	set("CupX0", 0)
	set("CupDir", 1)
	set("CupSpeed", Config.Cup.Speed)
	set("CupNextAt", 0)
	set("CupNextSpeed", Config.Cup.Speed)
	set("LiveBalls", 0)
end

local function guaranteePending(): boolean
	for _, p in Ctx.order do
		if p.ready then
			local d = Ctx.data(p.h)
			if d and d.tutorial == Config.Tutorial.Done - 1 then
				return true
			end
		end
	end
	return false
end

function Machine.step(_dt: number)
	local now = Ctx.now()
	local a = Machine.attrs
	local moveAt = a.RingMoveAt
	if type(moveAt) ~= "number" then
		return
	end
	if not decided and now >= moveAt - Config.Ring.DecideLead then
		decided = true
		local lane
		if guaranteePending() then
			lane = nearestLane(Motion.cupAt(a, moveAt + Config.Tutorial.GuaranteeLead))
			if lane == a.RingLane then
				-- the cup is already under the ring: keep it there (a move to the same lane)
				lane = a.RingLane
			end
		else
			lane = pickRandom(a.RingLane)
		end
		set("RingNextLane", lane)
	end
	if now >= moveAt + Config.Ring.SlideTime then
		set("RingLane", a.RingNextLane)
		set("RingMoveAt", moveAt + Config.Ring.MoveEvery)
		decided = false
	end
end

function Machine.laneX(t: number): number?
	local lx = Motion.ringAt(Machine.attrs, t)
	return lx
end

function Machine.cupX(t: number): number
	return Motion.cupAt(Machine.attrs, t)
end

function Machine.linedUp(t: number): boolean
	return Motion.linedUp(t, Machine.attrs)
end

function Machine.setRing(lane: number, now: number)
	set("RingLane", lane)
	set("RingNextLane", lane)
	set("RingMoveAt", now + Config.Ring.MoveEvery)
	decided = false
end

function Machine.setCup(x: number, dir: number, now: number)
	set("CupT0", now)
	set("CupX0", math.clamp(x, Config.Cup.XMin, Config.Cup.XMax))
	set("CupDir", if dir < 0 then -1 else 1)
	set("CupNextAt", 0)
end

function Machine.seed(s: number)
	rng = Random.new(s)
end

return Machine
