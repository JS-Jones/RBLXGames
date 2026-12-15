--!strict
--[[
	Game/Guard: the movement check for client-owned pigeons (contract §4.4, advice #1 fix 2). A burst-tolerant
	distance budget, checked at Config.Guard.Hz: budget += guardSpeed(mods) x Slack x dt (capped at CapSeconds of
	travel), minus the displacement seen. Budget < 0 on Strikes consecutive checks = a violation: stats.guard += 1,
	plus a snap back only when Config.Guard.Enforce (M1: log-only). Bounds: outside the state's box + BoundsSlack, or
	below FallY, always snaps (to `Guard.home(h)`).

	Guard.step(dt)                     live: every Heartbeat (real players only; fakes are fed by tests/bots)
	Guard.feed(h, dist, dt): number    one check with a known displacement; returns the budget after it
	Guard.dashed(h)                    a valid Dash adds 105 x speedMult x Config.Dash.GuardTime
	Guard.snap(h, pos, why)            PivotTo + own GameEvent snap {pos} + a teleport grace
	Guard.teleported(h, pos)           a server teleport happened: skip until near pos or TeleportGrace passed
	Guard.budget(h): number            Guard.forget(h)     Guard.reset()
	Guard.home: (h) -> Vector3         where a bounds/fall snap sends a pigeon (Game sets it per state)
	Guard.boxOf: (h) -> (min, max)     the bounds for this pigeon's state (Game sets it)
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Flight = require(ReplicatedStorage.Shared.Flight)
local Rules = require(ReplicatedStorage.Shared.Rules)

local Ctx = require(script.Parent.Ctx)
local Actors = require(script.Parent.Actors)

local G = Config.Guard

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
}

local Guard = {}

local recs: { [number]: Rec } = {}

Guard.home = function(_h: any): Vector3
	return Ctx.anchors.lobbySpawn
end

Guard.boxOf = function(_h: any): (Vector3, Vector3)
	return Config.Field.FreeMin, Config.Field.FreeMax
end

-- card-aware (Head Start, Flock Up, Jammer, slows) from the same attributes the client flies with
local function mods(h: any): Flight.Mods
	return Flight.live(function(k: string): any
		return h.attrs[k]
	end, function(k: string): any
		return workspace:GetAttribute(k)
	end, Ctx.now(), Actors.pos(h))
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

-- a server-caused shove (knock, Boing!, Wind Cannon): budget for it so the Guard never snaps it back
function Guard.allow(h: any, dist: number)
	local r = rec(h)
	r.bonus += dist * G.Slack
end

-- flagged in the last few seconds: the Goal does not count (QA-06)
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
	r.bonus += m.maxH * Config.Dash.Mult * Config.Dash.GuardTime -- may go above the cap (spent by the next check)
end

function Guard.feed(h: any, dist: number, dt: number): number
	local r = rec(h)
	local speed = Flight.guardSpeed(mods(h))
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
		-- bounds / fall: always
		local lo, hi = Guard.boxOf(h)
		if pos.Y < Config.Field.FallY or not Rules.inBox(pos, lo, hi, Config.Field.BoundsSlack) then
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
