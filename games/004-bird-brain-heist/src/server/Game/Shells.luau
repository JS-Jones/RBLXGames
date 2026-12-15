--!strict
--[[
	Game/Shells: the turret's paint shells, server-owned and client-drawn (contract §6.3). The remote keeps its v3
	identifier `Snowballs`: payload { spawns = { { id, o, d, speed, r, t0 } }, ends = { { id, p, kind } } }, at most one
	batch per tick. kind = "pigeon" | "shield" | "wall" | "dome" | "expire".

	Shells.spawn(o, d, opts { speed, r, splash, volley, pierce?, bounces?, homing?, flak?, wind?, paint?, net?,
	             confetti?, mega? }): id
	B2 (contract §7.4): pierce = pigeons it flies through; bounces = Ricochet off World.Solid (a continuation
	spawn with `from = oldId`, -20 % speed); homing = deg/s toward the nearest hittable pigeon in a 30° cone
	(re-segmented every 0.15 s as a `from` continuation, no end entry); flak = burst radius after 1.2 s (end kind
	"flak"); wind = sideways push of pigeons passed within 6 studs; paint = Sticky Paint secs within 8 of an
	impact; net = Net Shot secs (a net hit nets, no damage); confetti = Disco Pigeon (harmless, end kind
	"confetti"); mega = the Mega Shell (spawn flag). Spawn entries carry net/confetti/mega/from flags.
	Shells.step(now)       segment p(tPrev) -> p(tNow); first contact of: hittable pigeons (sphere at
	                       Rules.lagPos(pos, vel, ownerLag), radius Rules.hitRadius), nest domes (Goal always, Start
	                       until NestSafeUntil), World.Solid (raycast), the field box / expiry. Splash on impact.
	                       Close calls (<= 6, no hit) +1, max 5 per pigeon per round; a volley hitting 2+ = MULTI +5.
	Shells.clear()         Shells.count(): number    Shells.since(id): newer live shells (bots dodge)       Shells.assist: boolean (last TurretAim assist flag)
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
	pierce: number,
	bounces: number,
	homing: number,
	flak: number,
	wind: number,
	paint: number,
	net: number,
	confetti: boolean,
	mega: boolean,
	skip: { [number]: boolean }, -- pigeons this shell already went through (Piercing)
	age: number, -- s flown before this segment (homing / ricochet continuations)
	segAt: number, -- last homing re-segment time
}

local live: { Shell } = {}
local nextId = 0
local spawns: { any } = {}
local ends: { any } = {}
local volleyHits: { [number]: { [number]: boolean } } = {}
local volleyPaid: { [number]: boolean } = {}
local prevC: { [number]: Vector3 } = {}

function Shells.count(): number
	return #live
end

local function announce(s: Shell, from: number?)
	table.insert(spawns, {
		id = s.id,
		o = s.o,
		d = s.d,
		speed = s.speed,
		r = s.r,
		t0 = s.t0,
		from = from,
		net = if s.net > 0 then true else nil,
		confetti = if s.confetti then true else nil,
		mega = if s.mega then true else nil,
	})
end

function Shells.spawn(o: Vector3, d: Vector3, opts: { [string]: any }): number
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
		pierce = opts.pierce or 0,
		bounces = opts.bounces or 0,
		homing = opts.homing or 0,
		flak = opts.flak or 0,
		wind = opts.wind or 0,
		paint = opts.paint or 0,
		net = opts.net or 0,
		confetti = opts.confetti == true,
		mega = opts.mega == true,
		skip = {},
		age = 0,
		segAt = Ctx.now(),
	}
	-- gate #4: the shell starts advanced by the turret's one-way lag (it fired at what it saw)
	local adv = math.clamp(tonumber(opts.advance) or 0, 0, Config.Hit.TurretAdvanceMax)
	if adv > 0 then
		s.t0 -= adv
	end
	table.insert(live, s)
	announce(s, nil)
	return s.id
end

-- continue a shell from point p along dir (ricochet / homing): a new id, the client swaps `from`
local function continueShell(s: Shell, p: Vector3, dir: Vector3, tNow: number, speedMult: number?)
	local from = s.id
	nextId += 1
	s.id = nextId
	s.age += tNow
	s.life = math.max(0, s.life - tNow)
	s.o = p
	s.d = dir.Unit
	s.speed *= speedMult or 1
	s.life = s.life / (speedMult or 1)
	s.t0 = Ctx.now()
	s.tPrev = 0
	s.segAt = s.t0
	announce(s, from)
end

-- live shells spawned after `id` (bots dodge them): { { id, o, d } } (o/d of the current segment)
function Shells.since(id: number): { { id: number, o: Vector3, d: Vector3 } }
	local out = {}
	for _, sh in live do
		if sh.id > id then
			table.insert(out, { id = sh.id, o = sh.o, d = sh.d })
		end
	end
	return out
end

function Shells.resetSwept()
	table.clear(prevC)
end

function Shells.clear()
	table.clear(prevC)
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
	if res ~= "shield" and res ~= "poof" and res ~= "guard" then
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
	local splash = if kind == "flak" then math.max(s.splash, s.flak) else s.splash
	-- Sticky Paint: pigeons near any impact glow orange
	if s.paint > 0 and kind ~= "expire" and not s.confetti then
		for _, h in Ctx.handles() do
			local pos = Actors.pos(h)
			if P.state(h) == "fly" and pos and (pos - p).Magnitude <= Config.Cards.Turret.PaintRange then
				P.paint(h, s.paint)
			end
		end
	end
	-- Wind Cannon: pigeons the shell passed close to (not hit) are pushed sideways
	if s.wind > 0 and not s.confetti then
		for id, dist in s.near do
			local h = Kit.Handles.get(id)
			if h and h ~= direct and not s.skip[id] and dist <= Config.Cards.Turret.WindRange and P.state(h) == "fly" then
				local pos = Actors.pos(h)
				local side = Vector3.new(-s.d.Z, 0, s.d.X)
				if pos and side.Magnitude > 0.01 then
					local rel = (pos - p):Dot(side)
					P.push(h, if rel >= 0 then side else -side, s.wind, "wind")
				end
			end
		end
	end
	-- splash
	if splash > 0 and kind ~= "expire" and not s.confetti and s.net <= 0 then
		for _, h in Ctx.handles() do
			if h ~= direct and P.hittable(h, now) then
				local pos = Actors.pos(h)
				if not s.skip[h.id] and pos and (pos - p).Magnitude <= splash + Config.Flight.Hitbox * (tonumber(h.attrs.Scale) or 1) then
					registerHit(s, h, P.hit(h, { volley = s.volley }))
				end
			end
		end
	end
	-- closest passes of shells that missed (gate #4: decide Hit.MaxLag at the playtest)
	if not s.confetti then
		local log = Ctx.stats.near
		for id, dist in s.near do
			if id ~= (if direct then direct.id else nil) and not s.skip[id] then
				local k = if dist < 2 then "lt2" elseif dist < 4 then "lt4" elseif dist < 6 then "lt6" elseif dist < 10 then "lt10" else nil
				if k and log then
					log[k] = (log[k] or 0) + 1
				end
			end
		end
	end
	-- close calls
	for id, dist in s.near do
		local h = Kit.Handles.get(id)
		if h and h ~= direct and not s.skip[id] and not s.confetti and dist <= Config.Hit.CloseCall and P.state(h) == "fly" then
			local r = P.rec(h)
			if r.closeCalls < Config.Hit.CloseCallMax then
				r.closeCalls += 1
				award(h, "closeCall", Actors.pos(h))
				Ctx.emit(h, "closeCall")
				P.closeCall(h)
			end
		end
	end
end

-- Homing: turn toward the nearest hittable pigeon inside the cone; re-segment (replicated) at most every 0.15 s
local function steer(s: Shell, now: number, tNow: number): boolean
	local P = Ctx.S.Pigeons
	local CT = Config.Cards.Turret
	local here = s.o + s.d * s.speed * tNow
	local best, bestA = nil, math.rad(CT.HomingCone)
	for _, h in Ctx.handles() do
		local pos = Actors.pos(h)
		if pos and not s.skip[h.id] and P.hittable(h, now) then
			local to = pos - here
			if to.Magnitude > 1 then
				local a = math.acos(math.clamp(to.Unit:Dot(s.d), -1, 1))
				if a < bestA then
					best, bestA = to.Unit, a
				end
			end
		end
	end
	if not best or now - s.segAt < CT.HomingResegment then
		return false
	end
	local maxTurn = math.rad(s.homing) * (now - s.segAt)
	local axis = s.d:Cross(best)
	if axis.Magnitude < 1e-4 then
		return false
	end
	local turn = math.min(bestA, maxTurn)
	local dir = CFrame.fromAxisAngle(axis.Unit, turn):VectorToWorldSpace(s.d)
	continueShell(s, here, dir, tNow)
	return true
end

function Shells.step(now: number)
	local P = Ctx.S.Pigeons
	local A = Ctx.anchors
	local fmin, fmax = Config.Field.Min, Config.Field.Max
	for i = #live, 1, -1 do
		local s = live[i]
		local tNow = math.min(now - s.t0, s.life)
		-- Flak Burst: the shell bursts after FlakAfter s of total flight
		local flakAt = if s.flak > 0 then Config.Cards.Turret.FlakAfter - s.age else math.huge
		local burst = false
		if tNow >= flakAt then
			tNow = math.max(s.tPrev, flakAt)
			burst = true
		end
		if tNow <= s.tPrev and not burst then
			continue
		end
		local a = s.o + s.d * s.speed * s.tPrev
		local b = s.o + s.d * s.speed * tNow
		local removed = false
		local guard = 0
		local k0 = 0 -- how far into this tick the segment start is (Piercing continues mid-tick)
		while not removed and guard < 6 do
			guard += 1
			local best, bestKind, bestH, bestNormal = math.huge, "", nil, nil
			-- pigeons
			for _, h in Ctx.handles() do
				if P.state(h) ~= "fly" or s.skip[h.id] then
					continue
				end
				local pos = Actors.pos(h)
				if not pos then
					continue
				end
				-- QA-05 / gate #2: swept test in the pigeon's frame (its move over this tick), not its end position
				local c1 = Rules.lagPos(pos, Actors.vel(h), Actors.lag(h))
				local c0 = prevC[h.id] or c1
				if (c1 - c0).Magnitude > Config.Hit.SweptMaxJump then
					c0 = c1 -- a teleport: no smear across the field
				end
				c0 = c0 + (c1 - c0) * k0
				local ra, rb = a - c0, b - c1
				local dist = Rules.segDist(ra, rb, Vector3.zero)
				if not s.near[h.id] or dist < s.near[h.id] then
					s.near[h.id] = dist
				end
				if P.hittable(h, now) and not s.confetti then
					local rad = Rules.hitRadius(tonumber(h.attrs.Scale) or 1, s.r, Shells.assist)
					local f = Rules.segSphere(ra, rb, Vector3.zero, rad)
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
			if A.solid and (b - a).Magnitude > 1e-4 then
				local hit = workspace:Raycast(a, b - a, Ctx.solidParams())
				if hit then
					local f = (hit.Position - a).Magnitude / math.max(1e-6, (b - a).Magnitude)
					if f < best then
						best, bestKind, bestH, bestNormal = f, "wall", nil, hit.Normal
					end
				end
			end
			if best > 1 then
				break
			end
			local p = a + (b - a) * best
			if bestKind == "pigeon" then
				local h = bestH
				if s.net > 0 then
					P.net(h, s.net)
					table.remove(live, i)
					removed = true
					finish(s, p, "net", h)
				else
					local res = P.hit(h, { volley = s.volley })
					registerHit(s, h, res)
					if s.pierce > 0 and (res == "poof" or res == "shield" or res == "guard" or res == "second") then
						-- Piercing: fly on through this pigeon
						s.pierce -= 1
						s.skip[h.id] = true
						k0 = k0 + (1 - k0) * best
						a = p
					else
						table.remove(live, i)
						removed = true
						finish(s, p, if res == "shield" or res == "guard" or res == "lucky" or res == "mirror" then "shield" else "pigeon", h)
					end
				end
			elseif bestKind == "wall" and s.bounces > 0 and bestNormal and not s.confetti then
				-- Ricochet: mirror off the cover, slower; the old segment ends at the wall
				s.bounces -= 1
				local n = bestNormal :: Vector3
				local dir = s.d - n * 2 * s.d:Dot(n)
				local tHit = s.tPrev + (tNow - s.tPrev) * best
				table.insert(ends, { id = s.id, p = p, kind = "wall" })
				continueShell(s, p + n * 0.1, dir, tHit, Config.Cards.Turret.RicochetSpeed)
				if Ctx.M.turret then
					Ctx.emit(Ctx.M.turret, "ricochet", { pos = p })
				end
				removed = true -- this step is done; the continuation steps next tick
			else
				table.remove(live, i)
				removed = true
				finish(s, p, if s.confetti then "confetti" else bestKind, nil)
			end
		end
		if removed then
			continue
		end
		s.tPrev = tNow
		if s.homing > 0 and not s.confetti and not burst and tNow < s.life and steer(s, now, tNow) then
			continue
		end
		if burst then
			table.remove(live, i)
			finish(s, b, if s.confetti then "confetti" else "flak", nil)
			continue
		end
		local out = b.X < fmin.X - 20 or b.X > fmax.X + 20 or b.Z < fmin.Z - 20 or b.Z > fmax.Z + 20 or b.Y > fmax.Y + 40 or b.Y < fmin.Y - 5
		if tNow >= s.life or out then
			table.remove(live, i)
			finish(s, b, if s.confetti then "confetti" else "expire", nil)
		end
	end
	-- every flying pigeon's (lag-forwarded) centre this tick: the start of next tick's swept test
	table.clear(prevC)
	for _, h in Ctx.handles() do
		local pos = if P.state(h) == "fly" then Actors.pos(h) else nil
		if pos then
			prevC[h.id] = Rules.lagPos(pos, Actors.vel(h), Actors.lag(h))
		end
	end
	if #spawns > 0 or #ends > 0 then
		Kit.Net.fireAll("Snowballs", { spawns = spawns, ends = ends })
		spawns = {}
		ends = {}
	end
end

return Shells
