--!strict
--[[
	Game/Guard: the movement check for client-owned birds (contract §4.3; copied from game 004 and retuned). A
	burst-tolerant distance budget, checked at Config.Guard.Hz: budget += guardSpeed(mods) x Slack x dt (capped at
	CapSeconds of travel), minus the displacement seen. guardSpeed always includes the x RibbonMult headroom, so a
	Wings V bird riding a ribbon (~145 studs/s) never trips it. Budget < 0 on Strikes consecutive checks = a flag:
	stats.guard += 1, plus a snap back only when Config.Guard.Enforce. Outside the world box + BoundsSlack, above the
	ceiling + CeilingSlack, or below FallY: always snaps (to `Guard.home(h)`).

	Guard.step(dt)                     live: every tick (real players only; tests feed fakes with Guard.feed)
	Guard.feed(h, dist, dt): number    one check with a known displacement; returns the budget after it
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
		r = { budget = cap, strikes = 0, last = nil, good = nil, bonus = 0, acc = 0, accDt = 0, skipUntil = 0, target = nil }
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
end

function Guard.feed(h: any, dist: number, dt: number): number
	local r = rec(h)
	local speed = Flight.guardSpeed(mods(h), diving(h))
	local cap = speed * G.CapSeconds
	r.budget = math.min(cap, r.budget + speed * G.Slack * dt) + r.bonus - dist
	r.bonus = 0
	if r.budget < 0 then
		r.strikes += 1
		if r.strikes >= G.Strikes then
			Ctx.stats.guard += 1
			r.flagAt = Ctx.now()
			r.strikes = 0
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
		r.acc += (pos - (r.last :: Vector3)).Magnitude
		r.accDt += dt
		r.last = pos
		if r.accDt >= 1 / G.Hz then
			if Guard.feed(h, r.acc, r.accDt) >= 0 then
				r.good = pos
			end
			r.acc = 0
			r.accDt = 0
		end
	end
end

return Guard
