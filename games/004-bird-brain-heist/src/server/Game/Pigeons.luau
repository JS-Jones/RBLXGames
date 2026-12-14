--!strict
--[[
	Game/Pigeons: pigeon state, DASH, hits/shields/poof, nests, crossing, Sweep and the pigeon abilities
	(contract §4.4, §5, §6.3, §7.3). Match drives the phases; everything here is server-authoritative.

	Player attrs (public): Role, PigeonState (free | nest | fly | crossed | out | spectate | turret), Shields,
	ShieldsMax, InvulnUntil, SecondChances, CrossedRound, DashCharges/DashNextAt/DashAt/DashMax/DashCooldown,
	SpeedMult, ClimbMult, Scale, PoopLeft, PoopMax, InvisLeft, InvisSecs, InvisUntil.

	Pigeons.setup(h)            free pigeon defaults            Pigeons.forget(h)   Pigeons.reset()
	Pigeons.state(h) / setState(h, s)                          Pigeons.rec(h): per-match record
	Pigeons.applyDerived(h, d)  Cards.derive("pigeon") values -> attrs (dash charges kept)
	Pigeons.beginMatch(h)       a fresh match record           Pigeons.refill(h)   per-round uses (Countdown)
	Pigeons.toNest(h, k)        state nest + teleport to Start spawn k
	Pigeons.toSpectate(h, s)    out / spectate: root anchored at World.Spectate
	Pigeons.dash(h, dir)        the Dash remote
	Pigeons.hittable(h, now): boolean
	Pigeons.hit(h, info { volley }): "shield" | "second" | "poof" | nil     (turret pay via Scoring)
	Pigeons.poof(h, cause)      cause "shot" | "sweep" | "fall" | "reset" | "left"
	Pigeons.ability(h, id)      the PigeonAbility remote (PoopBomb, Invisibility)
	Pigeons.step(now)           goal check, fall check, nest seal, poop landings
	Pigeons.flyers(): { h }     every handle in a living pigeon state (nest/fly/crossed)
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(ReplicatedStorage.Lib.Kit.Server) :: any
local Config = require(ReplicatedStorage.Shared.Config)
local Rules = require(ReplicatedStorage.Shared.Rules)

local Ctx = require(script.Parent.Ctx)
local Guard = require(script.Parent.Guard)
local Actors = require(script.Parent.Actors)

local Pigeons = {}

export type Rec = {
	shields: number,
	shieldsMax: number,
	invulnUntil: number,
	secondChances: number,
	crossedRound: number,
	crossings: number,
	closeCalls: number,
	poopLeft: number,
	poopMax: number,
	invisLeft: number,
	invisSecs: number,
	invisUntil: number,
	scale: number,
	outRound: number?,
	cause: string?,
	sealGraceUntil: number,
}

local dashes: { [number]: Rules.DashState } = {}
local recs: { [number]: Rec } = {}
local poops: { { h: any, at: number } } = {}

local DASH_STATES = { free = true, fly = true, crossed = true }
local ALIVE = { nest = true, fly = true, crossed = true }

local function award(h: any, key: string, n: number?, pos: Vector3?)
	local S = Ctx.S.Scoring
	if S then
		S.award(h, key, n, pos)
	end
end

function Pigeons.state(h: any): string
	local s = h.attrs.PigeonState
	return if type(s) == "string" then s else "free"
end

function Pigeons.setState(h: any, state: string)
	Ctx.attr(h, "PigeonState", state)
end

function Pigeons.alive(h: any): boolean
	return ALIVE[Pigeons.state(h)] == true
end

function Pigeons.rec(h: any): Rec
	local r = recs[h.id]
	if not r then
		r = {
			shields = 0,
			shieldsMax = 0,
			invulnUntil = 0,
			secondChances = 0,
			crossedRound = 0,
			crossings = 0,
			closeCalls = 0,
			poopLeft = 0,
			poopMax = 0,
			invisLeft = 0,
			invisSecs = 0,
			invisUntil = 0,
			scale = 1,
			outRound = nil,
			cause = nil,
			sealGraceUntil = 0,
		}
		recs[h.id] = r
	end
	return r :: Rec
end

local function publish(h: any)
	local r = Pigeons.rec(h)
	Ctx.attr(h, "Shields", r.shields)
	Ctx.attr(h, "ShieldsMax", r.shieldsMax)
	Ctx.attr(h, "InvulnUntil", r.invulnUntil)
	Ctx.attr(h, "SecondChances", r.secondChances)
	Ctx.attr(h, "CrossedRound", r.crossedRound)
	Ctx.attr(h, "PoopLeft", r.poopLeft)
	Ctx.attr(h, "PoopMax", r.poopMax)
	Ctx.attr(h, "InvisLeft", r.invisLeft)
	Ctx.attr(h, "InvisSecs", r.invisSecs)
	Ctx.attr(h, "InvisUntil", r.invisUntil)
end

function Pigeons.applyDerived(h: any, d: { [string]: number })
	Ctx.attr(h, "SpeedMult", d.speedMult or 1)
	Ctx.attr(h, "ClimbMult", d.climbMult or 1)
	Ctx.attr(h, "Scale", d.scale or 1)
	local max = d.dashMax or Config.Dash.Charges
	local cd = d.dashCooldown or Config.Dash.Cooldown
	local s = dashes[h.id] or { charges = max, max = max, cooldown = cd, nextAt = 0 }
	local c, n = Rules.dashState(s, Ctx.now())
	if max > s.max then
		c += max - s.max -- a new charge arrives ready
	end
	dashes[h.id] = { charges = math.min(c, max), max = max, cooldown = cd, nextAt = n }
	Ctx.attr(h, "DashMax", max)
	Ctx.attr(h, "DashCooldown", cd)
	Ctx.attr(h, "DashCharges", math.min(c, max))
	Ctx.attr(h, "DashNextAt", n)
	local r = Pigeons.rec(h)
	r.scale = d.scale or 1
	r.shieldsMax = d.shieldsPerRound or 0
	r.poopMax = d.poopUses or 0
	r.invisSecs = d.invisSecs or 0
	if d.secondChances then
		-- per match: total owned minus the ones used
		local used = (r :: any).secondUsed or 0
		r.secondChances = math.max(0, d.secondChances - used)
	end
	publish(h)
end

function Pigeons.setup(h: any)
	dashes[h.id] = nil
	recs[h.id] = nil
	Ctx.attr(h, "Role", "pigeon")
	Pigeons.setState(h, "free")
	Ctx.attr(h, "DashAt", 0)
	Pigeons.applyDerived(h, {})
end

function Pigeons.beginMatch(h: any)
	recs[h.id] = nil
	dashes[h.id] = nil
	Ctx.attr(h, "Role", "pigeon")
	Pigeons.applyDerived(h, { secondChances = 0 })
end

function Pigeons.refill(h: any)
	local r = Pigeons.rec(h)
	r.shields = r.shieldsMax
	r.poopLeft = r.poopMax
	r.invisLeft = if r.invisSecs > 0 then 1 else 0
	r.closeCalls = 0
	publish(h)
end

local function spawnPos(k: number): Vector3
	local sp = Ctx.anchors.spawns
	if #sp > 0 then
		return sp[((k - 1) % #sp) + 1]
	end
	local a = k * 2.4
	return Ctx.anchors.startCenter + Vector3.new(math.cos(a) * 10, 6, math.sin(a) * 10)
end

local function teleport(h: any, pos: Vector3)
	local root = Actors.root(h)
	if root then
		root.Anchored = false
	end
	Actors.setPos(h, pos, Vector3.zero, Ctx.anchors.goalCenter - Ctx.anchors.startCenter)
	if not h.fake then
		Ctx.emit(h, "snap", { pos = pos })
		Guard.teleported(h, pos)
		if root then
			pcall(root.SetNetworkOwner, root, h.player)
		end
	end
end

function Pigeons.toNest(h: any, k: number)
	Pigeons.setState(h, "nest")
	Pigeons.rec(h).sealGraceUntil = Ctx.now() + 1.5
	teleport(h, spawnPos(k))
end

function Pigeons.toSpectate(h: any, state: string)
	Pigeons.setState(h, state)
	local root = Actors.root(h)
	if root then
		Actors.setPos(h, Ctx.anchors.spectate)
		root.Anchored = true
	elseif h.fake then
		Actors.setPos(h, Ctx.anchors.spectate)
	end
end

function Pigeons.release(h: any, pos: Vector3)
	local root = Actors.root(h)
	if root then
		root.Anchored = false
	end
	teleport(h, pos)
end

function Pigeons.dashInfo(h: any): Rules.DashState
	local s = dashes[h.id]
	if not s then
		return { charges = Config.Dash.Charges, max = Config.Dash.Charges, cooldown = Config.Dash.Cooldown, nextAt = 0 }
	end
	local c, n = Rules.dashState(s, Ctx.now())
	return { charges = c, max = s.max, cooldown = s.cooldown, nextAt = n }
end

function Pigeons.dash(h: any, dir: Vector3): (boolean, string?)
	if dir.Magnitude > 1.5 then
		return false, "bad"
	end
	if not DASH_STATES[Pigeons.state(h)] then
		return false, "state"
	end
	if Ctx.M.phase == "Countdown" then
		return false, "phase"
	end
	local s = dashes[h.id]
	if not s then
		Pigeons.applyDerived(h, {})
		s = dashes[h.id]
	end
	local now = Ctx.now()
	local ok, s2 = Rules.dashUse(s :: Rules.DashState, now + Config.Dash.Tolerance)
	if not ok then
		return false, "cooldown"
	end
	if s2.charges + 1 >= s2.max then
		s2.nextAt = math.max(s2.nextAt - Config.Dash.Tolerance, now) -- the refill counts from the real time
	end
	dashes[h.id] = s2
	Ctx.attr(h, "DashCharges", s2.charges)
	Ctx.attr(h, "DashNextAt", s2.nextAt)
	Ctx.attr(h, "DashAt", now)
	Guard.dashed(h)
	Ctx.stats.dashes += 1
	if Kit.Store.isLoaded(h) then
		Kit.Store.update(h, function(d: any)
			local g = d.game
			if g and g.stats then
				g.stats.dashes = (g.stats.dashes or 0) + 1
			end
		end)
	end
	Kit.count(h, "dashes", 1)
	return true, nil
end

local function inStartDome(pos: Vector3): boolean
	return (pos - Ctx.anchors.startCenter).Magnitude < Ctx.anchors.nestRadius
end

function Pigeons.hittable(h: any, now: number): boolean
	if Pigeons.state(h) ~= "fly" then
		return false
	end
	local r = Pigeons.rec(h)
	if now < r.invulnUntil then
		return false
	end
	if now < Ctx.M.safeUntil then
		local p = Actors.pos(h)
		if p and inStartDome(p) then
			return false
		end
	end
	return true
end

function Pigeons.poof(h: any, cause: string)
	if not Pigeons.alive(h) then
		return
	end
	local r = Pigeons.rec(h)
	r.outRound = Ctx.M.round
	r.cause = cause
	local pos = Actors.pos(h) or Ctx.anchors.startCenter
	Pigeons.toSpectate(h, "out")
	Ctx.emitAll("poof", { id = h.id, pos = pos, cause = cause })
	local M = Ctx.S.Match
	if M then
		M.onPoof(h, cause)
	end
end

function Pigeons.hit(h: any, _info: { volley: number? }?): string?
	local now = Ctx.now()
	if not Pigeons.hittable(h, now) then
		return nil
	end
	local r = Pigeons.rec(h)
	local turret = Ctx.M.turret
	local pos = Actors.pos(h)
	if r.shields > 0 then
		r.shields -= 1
		r.invulnUntil = now + Config.Hit.Invuln
		publish(h)
		local away = if pos then Rules.flat(pos - Ctx.anchors.pivot) else Vector3.zero
		Ctx.emit(h, "knock", { dir = if away.Magnitude > 0.01 then away.Unit else Vector3.new(0, 0, -1) })
		Ctx.emitAll("pop", { id = h.id, pos = pos })
		if turret then
			award(turret, "pop", nil, pos)
		end
		return "shield"
	end
	if r.secondChances > 0 then
		r.secondChances -= 1;
		(r :: any).secondUsed = ((r :: any).secondUsed or 0) + 1
		r.invulnUntil = now + Config.Hit.SecondChanceBubble
		publish(h)
		Ctx.emitAll("pop", { id = h.id, pos = pos, second = true })
		Pigeons.release(h, spawnPos(Ctx.rng:NextInteger(1, 20)))
		Pigeons.setState(h, "fly")
		return "second"
	end
	if turret then
		award(turret, "poof", nil, pos)
		local tr = Ctx.S.Turret
		if tr then
			tr.stat("poofs")
		end
	end
	Pigeons.poof(h, "shot")
	return "poof"
end

function Pigeons.ability(h: any, id: string): (boolean, string?)
	if Pigeons.state(h) ~= "fly" or Ctx.M.phase ~= "Crossing" then
		return false, "state"
	end
	local r = Pigeons.rec(h)
	local now = Ctx.now()
	if id == "PoopBomb" then
		if r.poopLeft <= 0 then
			return false, "none"
		end
		local pos = Actors.pos(h)
		if not pos then
			return false, "none"
		end
		local to = Ctx.anchors.pivot - pos
		if to.Magnitude > Config.Poop.Range then
			return false, "range"
		end
		local hit = workspace:Raycast(pos, to, Ctx.solidParams())
		if hit and (hit.Position - Ctx.anchors.pivot).Magnitude > Config.Poop.TargetRadius then
			return false, "blocked"
		end
		r.poopLeft -= 1
		publish(h)
		local eta = to.Magnitude / Config.Poop.Speed
		table.insert(poops, { h = h, at = now + eta })
		Ctx.emitAll("poopDrop", { id = h.id, from = pos, t0 = now, eta = eta })
		return true, nil
	elseif id == "Invisibility" then
		if r.invisLeft <= 0 or r.invisSecs <= 0 then
			return false, "none"
		end
		r.invisLeft -= 1
		r.invisUntil = now + r.invisSecs
		publish(h)
		return true, nil
	end
	return false, "bad"
end

function Pigeons.flyers(): { any }
	local out = {}
	for _, h in Ctx.handles() do
		if Pigeons.alive(h) then
			table.insert(out, h)
		end
	end
	return out
end

function Pigeons.step(now: number)
	-- poop landings (splat the turret's view)
	for i = #poops, 1, -1 do
		local p = poops[i]
		if now >= p.at then
			table.remove(poops, i)
			if Ctx.M.phase == "Crossing" or Ctx.M.phase == "Recap" then
				local cur = workspace:GetAttribute("TurretSplatUntil")
				Ctx.wattr("TurretSplatUntil", math.max(if type(cur) == "number" then cur else 0, now + Config.Poop.Splat))
				Ctx.emitAll("splat", { by = p.h.id })
				if Ctx.M.turret then
					Ctx.emit(Ctx.M.turret, "splatYou")
				end
				award(p.h, "splat")
				if Kit.Store.isLoaded(p.h) then
					Kit.Store.update(p.h, function(d: any)
						d.game.stats.splats = (d.game.stats.splats or 0) + 1
					end)
				end
			end
		end
	end
	if not Ctx.M.active then
		return
	end
	local A = Ctx.anchors
	for _, h in Ctx.handles() do
		local s = Pigeons.state(h)
		if s ~= "nest" and s ~= "fly" and s ~= "crossed" then
			continue
		end
		local pos = Actors.pos(h)
		if not pos then
			continue
		end
		if pos.Y < Config.Field.FallY then
			Pigeons.poof(h, "fall")
		elseif s == "fly" and Ctx.M.phase == "Crossing" then
			if (pos - A.goalCenter).Magnitude <= A.nestRadius + 2 then
				Pigeons.setState(h, "crossed")
				local M = Ctx.S.Match
				if M then
					M.onCrossed(h)
				end
			end
		elseif s == "nest" and not h.fake and now >= Pigeons.rec(h).sealGraceUntil then
			if (pos - A.startCenter).Magnitude > A.nestRadius + 6 then
				Guard.snap(h, spawnPos(1), "seal")
			end
		end
	end
end

function Pigeons.forget(h: any)
	dashes[h.id] = nil
	recs[h.id] = nil
end

function Pigeons.reset()
	table.clear(dashes)
	table.clear(recs)
	table.clear(poops)
end

return Pigeons
