--!strict
--[[
	Game/Guard: the movement check for client-owned birds (contract §4.3; copied from game 004 and retuned). A
	burst-tolerant distance budget, checked at Config.Guard.Hz: budget += guardSpeed(mods) x Slack x dt (capped at
	CapSeconds of travel), minus the displacement seen. Headroom (advice core gate): the x RibbonMult horizontal headroom
	only while Sky.lane(pos, vel) says the bird is in a ribbon (plus Guard.LaneGrace s after; after that the ribbon
	speed seen in the lane fades at Guard.CarryFade studs/s^2, the slowest Flight fade, a dive's), the Dive's horizontal
	gain while diving (and Dive.GuardGrace after), the Dive's sink only for DOWNWARD movement. One check may never
	move more than speed x Slack x (dt + BurstSeconds) + bonus (a burst cap, so a banked budget can't hide a
	teleport). Budget < 0 on Strikes consecutive checks, or one check over the burst cap = a flag: stats.guard += 1, a line in
	the error log (Beacon: speed, distance, dt, lane, dive, ping), plus a snap back only when Config.Guard.Enforce. Outside the world box + BoundsSlack, above the
	ceiling + CeilingSlack, or below FallY: always snaps (to `Guard.home(h)`).

	Guard.step(dt)                     live: every tick (real players only; tests feed fakes with Guard.feed)
	Guard.feed(h, disp, dt, opts?): number   one check with a known displacement (Vector3, or a distance: direction
	                                   unknown = up and down both allowed); opts = { lane: boolean?, dive: boolean? }
	                                   override what the Guard would see (tests); returns the budget after it
	Guard.allowance(h, inLane, diving, down): number   the speed one check allows
	Guard.setDiving(h, on)             the Diving attr changed: dive headroom while on and Dive.GuardGrace s after
	Guard.dashed(h)                    a valid Dash adds maxH0 x RibbonMult x Dash.Mult x Dash.GuardTime
	Guard.allow(h, dist)               a server-caused shove (knock, sea bounce)
	Guard.snap(h, pos, why)            PivotTo + own GameEvent snap {pos} + a teleport grace
	Guard.teleported(h, pos)           a server teleport happened: skip until near pos or TeleportGrace passed
	Guard.suspect(h, now): boolean     flagged in the last SuspectSecs (voids catches, snatches, deliveries)
	Guard.outside(pos): boolean        outside the world box + slack, above the ceiling + slack, or below FallY
	Guard.budget(h): number            Guard.forget(h)     Guard.reset()
	Guard.home: (h) -> Vector3         where a bounds snap sends a bird (Game sets it)
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Flight = require(ReplicatedStorage.Shared.Flight)

local Sky = require(ReplicatedStorage.Shared.Sky)

local Ctx = require(script.Parent.Ctx)
local Actors = require(script.Parent.Actors)

local G = Config.Guard
local W = Config.World

type Rec = {
	budget: number,
	strikes: number,
	last: Vector3?,
	good: Vector3?,
	bonus: number,
	acc: number,
	accDt: number,
	skipUntil: number,
	target: Vector3?,
	flagAt: number?,
	diveUntil: number?,
	laneUntil: number?,
	disp: Vector3,
	carry: number, -- the ribbon speed last seen in a lane (studs/s), fading at CarryFade (the Dive keeps it)
	carryT: number,
}

local Guard = {}

local recs: { [number]: Rec } = {}

Guard.home = function(_h: any): Vector3
	return W.WindyHill + Vector3.new(0, Config.Birds.SpawnUp, 0)
end

local function mods(h: any): Flight.Mods
	return Flight.live(function(k: string): any
		return h.attrs[k]
	end, Ctx.now(), nil, nil)
end

local function diving(h: any): boolean
	local r = recs[h.id]
	return r ~= nil and Ctx.now() < (r.diveUntil or -math.huge)
end

local function rec(h: any): Rec
	local r = recs[h.id]
	if not r then
		local cap = Flight.guardSpeed(mods(h)) * G.CapSeconds
		r = { budget = cap, strikes = 0, last = nil, good = nil, bonus = 0, acc = 0, accDt = 0, skipUntil = 0, target = nil, disp = Vector3.zero, carry = 0, carryT = 0 }
		recs[h.id] = r
	end
	return r
end

-- the Dive (decision 38): while Diving (and Dive.GuardGrace s after) the cap allows the fullest dive sink
function Guard.setDiving(h: any, on: boolean)
	local r = rec(h)
	r.diveUntil = if on then math.huge else Ctx.now() + Config.Dive.GuardGrace
end

function Guard.budget(h: any): number
	return rec(h).budget
end

function Guard.forget(h: any)
	recs[h.id] = nil
end

function Guard.reset()
	table.clear(recs)
end

function Guard.teleported(h: any, pos: Vector3)
	local r = rec(h)
	r.skipUntil = Ctx.now() + G.TeleportGrace
	r.target = pos
	r.last = nil
	r.acc = 0
	r.accDt = 0
	r.disp = Vector3.zero
	r.strikes = 0
	r.budget = Flight.guardSpeed(mods(h)) * G.CapSeconds
end

function Guard.allow(h: any, dist: number)
	local r = rec(h)
	r.bonus += math.max(0, dist) * G.Slack
end

function Guard.suspect(h: any, now: number): boolean
	local r = recs[h.id]
	return r ~= nil and now - (r.flagAt or -math.huge) < G.SuspectSecs
end

function Guard.snap(h: any, pos: Vector3, _why: string?)
	Actors.setPos(h, pos)
	Ctx.stats.snaps += 1
	Ctx.emit(h, "snap", { pos = pos })
	Guard.teleported(h, pos)
end

function Guard.dashed(h: any)
	local r = rec(h)
	local m = mods(h)
	r.bonus += m.maxH0 * Config.Sky.RibbonMult * Config.Dash.Mult * Config.Dash.GuardTime
	-- a dash's extra speed can be carried into a dive (it fades as slowly as a ribbon's)
	local now = Ctx.now()
	local inLane = now < (r.laneUntil or -math.huge)
	local was = math.max(0, r.carry - G.CarryFade * (now - r.carryT))
	r.carry = math.max(was, m.maxH0 * (if inLane then Config.Sky.RibbonMult else 1) * Config.Dash.Mult)
	r.carryT = now
end

function Guard.allowance(h: any, inLane: boolean, dive: boolean, down: boolean, carried: number?): number
	local m = mods(h)
	local DV = Config.Dive
	local hm = if inLane then Config.Sky.RibbonMult else 1
	if dive then
		hm = math.max(hm, DV.Speed)
	end
	local hs = math.max(m.maxH0 * hm, carried or 0)
	local v = if dive and down then math.max(m.climb, DV.Sink * (1 + DV.FillSink)) else m.climb
	return math.sqrt(hs * hs + v * v)
end

local function logFlag(h: any, what: string)
	local beacon = Ctx.S.Beacon
	if beacon and type(beacon.report) == "function" then
		pcall(beacon.report, h, "[guard] " .. what)
	end
end

function Guard.feed(h: any, disp: any, dt: number, opts: { lane: boolean?, dive: boolean? }?): number
	local r = rec(h)
	local now = Ctx.now()
	local o = opts or {}
	local dist: number, dy: number?
	if typeof(disp) == "Vector3" then
		dist, dy = disp.Magnitude, disp.Y
	else
		dist, dy = tonumber(disp) or 0, nil
	end
	local inLane = o.lane
	if inLane == nil then
		local p = Actors.pos(h)
		if p and Sky.lane(p, Actors.vel(h)) then
			r.laneUntil = now + G.LaneGrace
		end
		inLane = now < (r.laneUntil or -math.huge)
	end
	local dive = if o.dive ~= nil then o.dive else diving(h)
	local down = dy == nil or dy < 0
	-- a ribbon's extra speed fades slowly after the lane (slowest in a dive / swoop): carry it, bounded
	if inLane and o.lane ~= false and (o.lane == true or r.laneUntil and r.laneUntil - now >= G.LaneGrace - 1e-6) then
		local was = math.max(0, r.carry - G.CarryFade * (now - r.carryT))
		r.carry = math.max(was, mods(h).maxH0 * Config.Sky.RibbonMult) -- never below a dash carried in the lane
		r.carryT = now
	end
	local carried = math.max(0, r.carry - G.CarryFade * (now - r.carryT))
	local speed = Guard.allowance(h, inLane == true, dive, down, carried)
	local cap = speed * G.CapSeconds
	local burst = speed * G.Slack * (dt + G.BurstSeconds) + r.bonus
	r.budget = math.min(cap, r.budget + speed * G.Slack * dt) + r.bonus - dist
	r.bonus = 0
	if r.budget < 0 or dist > burst then
		-- over the burst cap = a teleport-sized jump: flags at once; an empty budget needs Strikes checks in a row
		r.strikes = if dist > burst then G.Strikes else r.strikes + 1
		if r.strikes >= G.Strikes then
			Ctx.stats.guard += 1
			r.flagAt = now
			r.strikes = 0
			logFlag(
				h,
				string.format(
					"flag d=%.1f dt=%.2f allow=%.1f budget=%.1f lane=%s dive=%s ping=%.0fms",
					dist,
					dt,
					speed,
					r.budget,
					tostring(inLane),
					tostring(dive),
					Actors.lag(h) * 2000
				)
			)
			r.budget = 0
			if G.Enforce and r.good then
				Guard.snap(h, r.good :: Vector3, "guard")
			end
		end
	else
		r.strikes = 0
	end
	return r.budget
end

function Guard.outside(pos: Vector3): boolean
	local b = Config.Flight.Bounds + W.BoundsSlack
	return math.abs(pos.X) > b or math.abs(pos.Z) > b or pos.Y > Config.Flight.Ceiling + W.CeilingSlack or pos.Y < W.FallY
end

function Guard.step(dt: number)
	local now = Ctx.now()
	for _, a in Actors.all() do
		local h = a.h
		if h.fake or not h.present then
			continue
		end
		local root = Actors.root(h)
		if not root or root.Anchored then
			continue
		end
		local r = rec(h)
		local pos = root.Position
		if Guard.outside(pos) then
			Guard.snap(h, Guard.home(h), "bounds")
			continue
		end
		if r.target then
			if (pos - r.target).Magnitude <= G.TeleportNear or now >= r.skipUntil then
				r.target = nil
				r.last = pos
			end
			continue
		end
		if not r.last then
			r.last = pos
			continue
		end
		if Sky.lane(pos, root.AssemblyLinearVelocity) then
			r.laneUntil = now + G.LaneGrace
		end
		r.acc += (pos - (r.last :: Vector3)).Magnitude
		r.disp += pos - (r.last :: Vector3)
		r.accDt += dt
		r.last = pos
		if r.accDt >= 1 / G.Hz then
			-- the path length, signed by the net vertical direction (the Dive's sink only counts going down)
			local dy = r.disp.Y
			local probe = Vector3.new(0, if dy < 0 then -1 else 1, 0) * r.acc
			if Guard.feed(h, probe, r.accDt, { lane = now < (r.laneUntil or -math.huge) }) >= 0 then
				r.good = pos
			end
			r.acc = 0
			r.accDt = 0
			r.disp = Vector3.zero
		end
	end
end

return Guard
