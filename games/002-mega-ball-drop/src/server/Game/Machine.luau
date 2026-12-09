--!strict
--[[
	Game/Machine: the shared Gold Ring lane schedule and the drifting Jackpot cup (owner: gameplay-engineer;
	contract §1.3, §4.1, §6). Everything is a pure function of server time + these workspace attributes
	(clients and the sim evaluate them with Shared/Motion):
		RingLane, RingNextLane, RingMoveAt, RingWidth; CupT0, CupX0, CupDir, CupSpeed, CupPark, CupParkUntil,
		CupLastParkEnd (rev 3: the cup parks under the ring = LINED UP); LiveBalls (set by Balls)
	Machine.attrs                 the server's copy (the sim reads it; mirrored to workspace on every change)
	Machine.start(now)            random lane, cup at x 0 heading east
	Machine.step(dt)              decides the next (random) lane DecideLead s before each 60 s move; at the end of the
	                              slide window, RingLane = RingNextLane; rebases the cup attributes at every park end
	                              and ring move (records CupLastParkEnd for the gold grace)
	Machine.laneX(t): number?     Machine.cupX(t): number     Machine.linedUp(t): boolean   Machine.goldWindow(t)
	Machine.setRing(lane, now)    Machine.setCup(x, dir, now)  (tests)
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ctx = require(script.Parent.Ctx)
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Motion = require(Shared.Motion)

local Machine = {}

Machine.attrs = {} :: { [string]: any }
local decided = false
local parkedPrev = false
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
	set("CupPark", Config.Cup.Park)
	set("CupParkUntil", 0)
	set("CupLastParkEnd", 0)
	parkedPrev = false
	set("LiveBalls", 0)
end

-- Rebases the cup's attributes to its exact state now (pure maths, so nothing jumps).
local function rebase(now: number)
	local x, dir, parked, pe = Motion.cupState(Machine.attrs, now)
	set("CupT0", now)
	set("CupX0", x)
	set("CupDir", dir)
	set("CupParkUntil", if parked and pe then pe else 0)
end

function Machine.step(_dt: number)
	local now = Ctx.now()
	local a = Machine.attrs
	local moveAt = a.RingMoveAt
	if type(moveAt) ~= "number" then
		return
	end
	-- park length (Golden Hour: longer; M2 sets workspace GoldenHour)
	local park = if workspace:GetAttribute("GoldenHour") == true then Config.Cup.ParkGolden else Config.Cup.Park
	if a.CupPark ~= park then
		rebase(now)
		set("CupPark", park)
	end
	-- park transitions: remember when a window ended (the 0.25 s gold grace) and rebase
	local _, _, parked = Motion.cupState(a, now)
	if parkedPrev and not parked then
		set("CupLastParkEnd", now)
		rebase(now)
	end
	parkedPrev = parked
	if not decided and now >= moveAt - Config.Ring.DecideLead then
		decided = true
		set("RingNextLane", pickRandom(a.RingLane))
	end
	if now >= moveAt + Config.Ring.SlideTime then
		rebase(now) -- the cup's history used the old ring; freeze its state before the ring attributes change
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

function Machine.goldWindow(t: number): boolean
	return Motion.goldWindow(t, Machine.attrs)
end

function Machine.setRing(lane: number, now: number)
	rebase(now)
	set("RingLane", lane)
	set("RingNextLane", lane)
	set("RingMoveAt", now + Config.Ring.MoveEvery)
	decided = false
end

function Machine.setCup(x: number, dir: number, now: number)
	set("CupT0", now)
	set("CupX0", math.clamp(x, Config.Cup.XMin, Config.Cup.XMax))
	set("CupDir", if dir < 0 then -1 else 1)
	set("CupParkUntil", 0)
	parkedPrev = false
end

function Machine.seed(s: number)
	rng = Random.new(s)
end

return Machine
