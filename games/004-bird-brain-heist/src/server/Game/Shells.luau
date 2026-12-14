--!strict
--[[
	Game/Shells: the turret's paint shells, server-owned and client-drawn (contract §6.3). The remote keeps its v3
	identifier `Snowballs`: payload { spawns = { { id, o, d, speed, r, t0 } }, ends = { { id, p, kind } } }, at most one
	batch per tick. kind = "pigeon" | "shield" | "wall" | "dome" | "expire".

	Shells.spawn(o, d, opts { speed, r, splash, volley }): id
	Shells.step(now)       segment p(tPrev) -> p(tNow); first contact of: hittable pigeons (sphere at
	                       Rules.lagPos(pos, vel, ownerLag), radius Rules.hitRadius), nest domes (Goal always, Start
	                       until NestSafeUntil), World.Solid (raycast), the field box / expiry. Splash on impact.
	                       Close calls (<= 6, no hit) +1, max 5 per pigeon per round; a volley hitting 2+ = MULTI +5.
	Shells.clear()         Shells.count(): number       Shells.assist: boolean (last TurretAim assist flag)
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(ReplicatedStorage.Lib.Kit.Server) :: any
local Config = require(ReplicatedStorage.Shared.Config)
local Rules = require(ReplicatedStorage.Shared.Rules)

local Ctx = require(script.Parent.Ctx)
local Actors = require(script.Parent.Actors)

local Shells = {}

Shells.assist = false

type Shell = {
	id: number,
	o: Vector3,
	d: Vector3,
	speed: number,
	r: number,
	splash: number,
	volley: number,
	t0: number,
	tPrev: number,
	life: number,
	near: { [number]: number },
}

local live: { Shell } = {}
local nextId = 0
local spawns: { any } = {}
local ends: { any } = {}
local volleyHits: { [number]: { [number]: boolean } } = {}
local volleyPaid: { [number]: boolean } = {}

function Shells.count(): number
	return #live
end

function Shells.spawn(o: Vector3, d: Vector3, opts: { speed: number, r: number, splash: number?, volley: number? }): number
	nextId += 1
	local s: Shell = {
		id = nextId,
		o = o,
		d = d.Unit,
		speed = opts.speed,
		r = opts.r,
		splash = opts.splash or 0,
		volley = opts.volley or nextId,
		t0 = Ctx.now(),
		tPrev = 0,
		life = Config.Shell.Range / opts.speed,
		near = {},
	}
	table.insert(live, s)
	table.insert(spawns, { id = s.id, o = o, d = s.d, speed = s.speed, r = s.r, t0 = s.t0 })
	return s.id
end

function Shells.clear()
	for _, s in live do
		table.insert(ends, { id = s.id, p = s.o + s.d * s.speed * s.tPrev, kind = "expire" })
	end
	table.clear(live)
	table.clear(volleyHits)
	table.clear(volleyPaid)
end

local function award(h: any, key: string, pos: Vector3?)
	local S = Ctx.S.Scoring
	if S then
		S.award(h, key, nil, pos)
	end
end

local function registerHit(s: Shell, h: any, res: string?)
	if res ~= "shield" and res ~= "poof" then
		return
	end
	local v = volleyHits[s.volley] or {}
	volleyHits[s.volley] = v
	v[h.id] = true
	local n = 0
	for _ in v do
		n += 1
	end
	local turret = Ctx.M.turret
	if n >= 2 and not volleyPaid[s.volley] and turret then
		volleyPaid[s.volley] = true
		award(turret, "multi")
	end
	local tr = Ctx.S.Turret
	if tr then
		tr.stat("hits")
	end
end

local function domeHit(a: Vector3, b: Vector3, c: Vector3, rad: number): number?
	if (a - c).Magnitude <= rad then
		return nil -- already inside (fired from within): domes only stop shells coming in
	end
	return Rules.segSphere(a, b, c, rad)
end

local function finish(s: Shell, p: Vector3, kind: string, direct: any?)
	table.insert(ends, { id = s.id, p = p, kind = kind })
	local P = Ctx.S.Pigeons
	local now = Ctx.now()
	-- splash
	if s.splash > 0 and kind ~= "expire" then
		for _, h in Ctx.handles() do
			if h ~= direct and P.hittable(h, now) then
				local pos = Actors.pos(h)
				if pos and (pos - p).Magnitude <= s.splash + Config.Flight.Hitbox * (tonumber(h.attrs.Scale) or 1) then
					registerHit(s, h, P.hit(h, { volley = s.volley }))
				end
			end
		end
	end
	-- close calls
	for id, dist in s.near do
		local h = Kit.Handles.get(id)
		if h and h ~= direct and dist <= Config.Hit.CloseCall and P.state(h) == "fly" then
			local r = P.rec(h)
			if r.closeCalls < Config.Hit.CloseCallMax then
				r.closeCalls += 1
				award(h, "closeCall", Actors.pos(h))
				Ctx.emit(h, "closeCall")
			end
		end
	end
end

function Shells.step(now: number)
	local P = Ctx.S.Pigeons
	local A = Ctx.anchors
	local fmin, fmax = Config.Field.Min, Config.Field.Max
	for i = #live, 1, -1 do
		local s = live[i]
		local tNow = math.min(now - s.t0, s.life)
		if tNow <= s.tPrev then
			continue
		end
		local a = s.o + s.d * s.speed * s.tPrev
		local b = s.o + s.d * s.speed * tNow
		local best, bestKind, bestH = math.huge, "", nil
		-- pigeons
		for _, h in Ctx.handles() do
			if P.state(h) ~= "fly" then
				continue
			end
			local pos = Actors.pos(h)
			if not pos then
				continue
			end
			local c = Rules.lagPos(pos, Actors.vel(h), Actors.lag(h))
			local dist = Rules.segDist(a, b, c)
			if not s.near[h.id] or dist < s.near[h.id] then
				s.near[h.id] = dist
			end
			if P.hittable(h, now) then
				local rad = Rules.hitRadius(tonumber(h.attrs.Scale) or 1, s.r, Shells.assist)
				local f = Rules.segSphere(a, b, c, rad)
				if f and f < best then
					best, bestKind, bestH = f, "pigeon", h
				end
			end
		end
		-- domes
		local fg = domeHit(a, b, A.goalCenter, A.nestRadius)
		if fg and fg < best then
			best, bestKind, bestH = fg, "dome", nil
		end
		if now < Ctx.M.safeUntil or Ctx.M.phase ~= "Crossing" then
			local fs = domeHit(a, b, A.startCenter, A.nestRadius)
			if fs and fs < best then
				best, bestKind, bestH = fs, "dome", nil
			end
		end
		-- world
		if A.solid then
			local hit = workspace:Raycast(a, b - a, Ctx.solidParams())
			if hit then
				local f = (hit.Position - a).Magnitude / math.max(1e-6, (b - a).Magnitude)
				if f < best then
					best, bestKind, bestH = f, "wall", nil
				end
			end
		end
		if best <= 1 then
			local p = a + (b - a) * best
			table.remove(live, i)
			if bestKind == "pigeon" then
				local res = P.hit(bestH, { volley = s.volley })
				registerHit(s, bestH, res)
				finish(s, p, if res == "shield" then "shield" else "pigeon", bestH)
			else
				finish(s, p, bestKind, nil)
			end
			continue
		end
		s.tPrev = tNow
		local out = b.X < fmin.X - 20 or b.X > fmax.X + 20 or b.Z < fmin.Z - 20 or b.Z > fmax.Z + 20 or b.Y > fmax.Y + 40 or b.Y < fmin.Y - 5
		if tNow >= s.life or out then
			table.remove(live, i)
			finish(s, b, "expire", nil)
		end
	end
	if #spawns > 0 or #ends > 0 then
		Kit.Net.fireAll("Snowballs", { spawns = spawns, ends = ends })
		spawns = {}
		ends = {}
	end
end

return Shells
