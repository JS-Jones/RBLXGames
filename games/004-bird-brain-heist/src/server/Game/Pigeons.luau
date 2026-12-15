--!strict
--[[
	Game/Pigeons: pigeon state, DASH, hits/shields/poof, nests, crossing, Sweep and the pigeon abilities
	(contract §4.4, §5, §6.3, §7.3). Match drives the phases; everything here is server-authoritative.

	Player attrs (public): Role, PigeonState (free | nest | fly | crossed | out | spectate | turret), Shields,
	ShieldsMax, InvulnUntil, SecondChances, CrossedRound, DashCharges/DashNextAt/DashAt/DashMax/DashCooldown,
	SpeedMult, ClimbMult, Scale, PoopLeft, PoopMax, InvisLeft, InvisSecs, InvisUntil.
	B2 (contract §7.4): HeadStart, Sink, Hover, QuietWings, FlockUp, FlockBoost, Luck, Mirror, ShowOffLeft,
	BlinkLeft, MindSwapLeft, DiscoLeft, FlockShieldLeft, DanceUntil, SlowUntil, NetUntil, EmpUntil, PaintedUntil.

	Pigeons.setup(h)            free pigeon defaults            Pigeons.forget(h)   Pigeons.reset()
	Pigeons.state(h) / setState(h, s)                          Pigeons.rec(h): per-match record
	Pigeons.applyDerived(h, d)  Cards.derive("pigeon") values -> attrs (dash charges kept)
	Pigeons.beginMatch(h)       a fresh match record           Pigeons.refill(h)   per-round uses (Countdown)
	Pigeons.toNest(h, k)        state nest + teleport to Start spawn k
	Pigeons.toSpectate(h, s)    out / spectate: root anchored at World.Spectate
	Pigeons.dash(h, dir)        the Dash remote
	Pigeons.hittable(h, now): boolean
	Pigeons.hit(h, info { volley }): "mirror" | "lucky" | "shield" | "guard" | "second" | "poof" | nil
	                            order: Mirror Feathers -> Lucky Feather -> own shield -> Bodyguard -> Second Chance
	Pigeons.poof(h, cause)      cause "shot" | "sweep" | "fall" | "reset" | "left"
	Pigeons.ability(h, id, dir?) the PigeonAbility remote (Pigeons.ABILITIES)
	Pigeons.net(h, secs) / Pigeons.push(h, dir, dist, kind) / Pigeons.paint(h, secs) / Pigeons.closeCall(h)
	Pigeons.emp(center, range, secs): number   turret effects on pigeons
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
	d: { [string]: number },
	used: { [string]: number }, -- per-match ability uses
	left: { [string]: number }, -- per-round ability uses left
	eggBonus: number, -- Nest Egg shields for the next round
	catchUp: number, -- survivor catch-up shields per round (set at each Draft by the alive count)
	mirrorUsed: number,
	showOffPayAt: number, -- 0 = no Show Off running
}

-- the pigeon ability buttons (PigeonAbility enum): per "round" (refill at the Countdown) or per "match"
Pigeons.ABILITIES = { "PoopBomb", "Invisibility", "ShowOff", "Blink", "MindSwap", "DiscoPigeon", "FlockShield" }
local ABIL: { [string]: { per: string, uses: (d: { [string]: number }) -> number, attr: string } } = {
	PoopBomb = { per = "round", attr = "PoopLeft", uses = function(d)
		return d.poopUses or 0
	end },
	Invisibility = { per = "round", attr = "InvisLeft", uses = function(d)
		return if (d.invisSecs or 0) > 0 then 1 else 0
	end },
	ShowOff = { per = "round", attr = "ShowOffLeft", uses = function(d)
		return d.showOffUses or 0
	end },
	Blink = { per = "round", attr = "BlinkLeft", uses = function(d)
		return d.blinkUses or 0
	end },
	MindSwap = { per = "match", attr = "MindSwapLeft", uses = function(d)
		return if (d.mindSwapSecs or 0) > 0 then 1 else 0
	end },
	DiscoPigeon = { per = "match", attr = "DiscoLeft", uses = function(d)
		return if (d.discoSecs or 0) > 0 then 1 else 0
	end },
	FlockShield = { per = "match", attr = "FlockShieldLeft", uses = function(d)
		return d.flockShieldUses or 0
	end },
}

local dashes: { [number]: Rules.DashState } = {}
local recs: { [number]: Rec } = {}
local poops: { { h: any, at: number } } = {}

local flockAcc = 0
local DASH_STATES = { free = true, fly = true, crossed = true }
local CP = Config.Cards.Pigeon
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
			d = {},
			used = {},
			left = {},
			eggBonus = 0,
			catchUp = 0,
			mirrorUsed = 0,
			showOffPayAt = 0,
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
	-- the generic ability-button attrs the UI reads: Abilities = "Id,Id", AbLeft_/AbMax_/AbUntil_<Id>
	local ids = {}
	for _, id in Pigeons.ABILITIES do
		local a = ABIL[id]
		local max = a.uses(r.d)
		if id ~= "PoopBomb" and id ~= "Invisibility" then
			Ctx.attr(h, a.attr, Pigeons.usesLeft(h, id))
			if max > 0 then
				table.insert(ids, id)
				Ctx.attr(h, "AbLeft_" .. id, Pigeons.usesLeft(h, id))
				Ctx.attr(h, "AbMax_" .. id, max)
			end
		end
	end
	if h.attrs.Role ~= "turret" then
		local list = table.concat(ids, ",")
		if h.attrs.Abilities ~= list then
			Ctx.attr(h, "Abilities", list)
		end
	end
	Ctx.attr(h, "Mirror", math.max(0, (r.d.mirror or 0) - r.mirrorUsed))
end

-- uses left of an ability button (round: refilled at the Countdown; match: owned - used)
function Pigeons.usesLeft(h: any, id: string): number
	local a = ABIL[id]
	local r = Pigeons.rec(h)
	if not a then
		return 0
	end
	if a.per == "match" then
		return math.max(0, a.uses(r.d) - (r.used[id] or 0))
	end
	if id == "PoopBomb" then
		return r.poopLeft
	elseif id == "Invisibility" then
		return r.invisLeft
	end
	return r.left[id] or 0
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
	r.d = d
	Ctx.attr(h, "HeadStart", d.headStart or 0)
	Ctx.attr(h, "Sink", d.sink or Config.Flight.Sink)
	Ctx.attr(h, "Hover", (d.hover or 0) > 0)
	Ctx.attr(h, "QuietWings", d.quiet or 0)
	Ctx.attr(h, "FlockUp", d.flockUp or 0)
	Ctx.attr(h, "Luck", d.luck or 0)
	r.scale = d.scale or 1
	r.shieldsMax = (d.shieldsPerRound or 0) + r.catchUp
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
	Ctx.attr(h, "FlockBoost", 1)
	for _, k in { "DanceUntil", "SlowUntil", "NetUntil", "EmpUntil", "PaintedUntil" } do
		Ctx.attr(h, k, 0)
	end
	Pigeons.setState(h, "free")
	Ctx.attr(h, "DashAt", 0)
	Pigeons.applyDerived(h, {})
end

local TIMED = { "DanceUntil", "SlowUntil", "NetUntil", "EmpUntil", "PaintedUntil", "InvisUntil" }

function Pigeons.beginMatch(h: any)
	recs[h.id] = nil
	dashes[h.id] = nil
	Ctx.attr(h, "Role", "pigeon")
	Ctx.attr(h, "FlockBoost", 1)
	for _, k in TIMED do
		Ctx.attr(h, k, 0)
	end
	Pigeons.applyDerived(h, { secondChances = 0 })
end

function Pigeons.refill(h: any)
	local r = Pigeons.rec(h)
	r.shields = r.shieldsMax + r.eggBonus
	if r.eggBonus > 0 then
		Ctx.emit(h, "nestEgg", { n = r.eggBonus })
	end
	r.eggBonus = 0
	r.poopLeft = r.poopMax
	r.invisLeft = if r.invisSecs > 0 then 1 else 0
	for id, a in ABIL do
		if a.per == "round" then
			r.left[id] = a.uses(r.d)
		end
	end
	r.closeCalls = 0
	r.showOffPayAt = 0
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
	if Ctx.now() < (tonumber(h.attrs.EmpUntil) or 0) then
		return false, "emp"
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
	if now < (tonumber(h.attrs.NetUntil) or 0) then
		Ctx.attr(h, "NetUntil", 0) -- a Dash tears the net
	end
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

local function turretD(): { [string]: number }
	local tr = Ctx.S.Turret
	return if tr then tr.derived() else {}
end

-- move a pigeon (a knock-style shove): the client owns real roots (it applies the impulse); fakes move at once
function Pigeons.push(h: any, dir: Vector3, dist: number, kind: string)
	local flat = Rules.flat(dir)
	if flat.Magnitude < 0.01 or dist <= 0 then
		return
	end
	local u = flat.Unit
	Guard.allow(h, dist)
	Ctx.emit(h, "knock", { dir = u, dist = dist, kind = kind })
	if h.fake then
		local p = Actors.pos(h)
		if p then
			Actors.setPos(h, p + u * dist, Actors.vel(h))
		end
	end
end

local function splatTurret(secs: number, by: any)
	local cur = workspace:GetAttribute("TurretSplatUntil")
	Ctx.wattr("TurretSplatUntil", math.max(if type(cur) == "number" then cur else 0, Ctx.now() + secs))
	if Ctx.M.turret then
		Ctx.emit(Ctx.M.turret, "splatYou")
	end
	Ctx.emitAll("splat", { by = by.id })
end

-- after any shield pop: Shield Breaker slows the bird, Boing! flings it toward the Goal
local function afterPop(h: any, pos: Vector3?, now: number)
	local td = turretD()
	if (td.slowSecs or 0) > 0 then
		Ctx.attr(h, "SlowUntil", now + td.slowSecs)
		Ctx.emit(h, "slowed", { untilT = now + td.slowSecs })
	end
	local r = Pigeons.rec(h)
	local boing = r.d.boing or 0
	if boing > 0 and pos then
		Pigeons.push(h, Ctx.anchors.goalCenter - pos, boing, "boing")
		Ctx.emitAll("boing", { id = h.id, pos = pos })
	else
		local away = if pos then Rules.flat(pos - Ctx.anchors.pivot) else Vector3.zero
		Guard.allow(h, Config.Hit.Knock)
		Ctx.emit(h, "knock", { dir = if away.Magnitude > 0.01 then away.Unit else Vector3.new(0, 0, -1) })
	end
end

-- Bodyguard: the nearest flying pigeon (not h) with the card, a shield and h within its reach
local function bodyguardFor(h: any, pos: Vector3?): any?
	if not pos then
		return nil
	end
	local best, bestD = nil, math.huge
	for _, g in Ctx.handles() do
		if g ~= h and Pigeons.state(g) == "fly" then
			local gr = Pigeons.rec(g)
			local reach = gr.d.bodyguard or 0
			local gp = Actors.pos(g)
			if reach > 0 and gr.shields > 0 and gp then
				local dd = (gp - pos).Magnitude
				if dd <= reach and dd < bestD then
					best, bestD = g, dd
				end
			end
		end
	end
	return best
end

function Pigeons.hit(h: any, _info: { volley: number? }?): string?
	local now = Ctx.now()
	if not Pigeons.hittable(h, now) then
		return nil
	end
	local r = Pigeons.rec(h)
	local turret = Ctx.M.turret
	local pos = Actors.pos(h)
	r.showOffPayAt = 0 -- any hit spoils a Show Off
	-- Mirror Feathers: the first hit(s) of the match bounce back and splat the turret, no damage
	if (r.d.mirror or 0) > r.mirrorUsed then
		r.mirrorUsed += 1
		r.invulnUntil = now + Config.Hit.Invuln
		publish(h)
		splatTurret(CP.MirrorSplat, h)
		Ctx.emitAll("mirror", { id = h.id, pos = pos })
		return "mirror"
	end
	-- Lucky Feather
	if (r.d.luck or 0) > 0 and Ctx.rng:NextNumber() < r.d.luck then
		r.invulnUntil = now + Config.Hit.Invuln
		publish(h)
		Ctx.emitAll("lucky", { id = h.id, pos = pos })
		return "lucky"
	end
	if r.shields > 0 then
		r.shields -= 1
		r.invulnUntil = now + Config.Hit.Invuln
		publish(h)
		Ctx.emitAll("pop", { id = h.id, pos = pos })
		if turret then
			award(turret, "pop", nil, pos)
		end
		afterPop(h, pos, now)
		return "shield"
	end
	-- Bodyguard: a nearby pigeon's shield takes it
	local g = bodyguardFor(h, pos)
	if g then
		local gr = Pigeons.rec(g)
		gr.shields -= 1
		publish(g)
		r.invulnUntil = now + Config.Hit.Invuln
		publish(h)
		Ctx.emitAll("pop", { id = h.id, pos = pos, guard = g.id })
		Ctx.emitAll("bodyguard", { id = g.id, saved = h.id, pos = pos })
		if turret then
			award(turret, "pop", nil, pos)
		end
		afterPop(h, pos, now)
		return "guard"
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
			tr.onPoof(h, now)
		end
		local bounty = turretD().bounty or 0
		if bounty > 0 and workspace:GetAttribute("BountyId") == h.id then
			award(turret, "bounty", bounty, pos)
			Ctx.emitAll("bounty", { id = h.id, by = turret.id, n = bounty })
		end
	end
	Pigeons.poof(h, "shot")
	return "poof"
end

-- turret effects on pigeons (from Shells / Turret) -----------------------------------------------------------
function Pigeons.net(h: any, secs: number)
	local untilT = Ctx.now() + secs
	Ctx.attr(h, "NetUntil", untilT)
	Ctx.emit(h, "netted", { untilT = untilT })
	Ctx.emitAll("net", { id = h.id, untilT = untilT })
end

function Pigeons.paint(h: any, secs: number)
	local untilT = Ctx.now() + secs
	if (tonumber(h.attrs.PaintedUntil) or 0) < untilT then
		Ctx.attr(h, "PaintedUntil", untilT)
	end
end

function Pigeons.emp(center: Vector3, range: number, secs: number): number
	local n = 0
	local untilT = Ctx.now() + secs
	for _, h in Ctx.handles() do
		local p = Actors.pos(h)
		if Pigeons.state(h) == "fly" and p and (p - center).Magnitude <= range then
			Ctx.attr(h, "EmpUntil", untilT)
			Ctx.emit(h, "emped", { untilT = untilT })
			n += 1
		end
	end
	return n
end

-- a close call (Shells): Adrenaline refunds Dash cooldown
function Pigeons.closeCall(h: any)
	local r = Pigeons.rec(h)
	local refund = r.d.adrenaline or 0
	local s = dashes[h.id]
	if refund <= 0 or not s then
		return
	end
	local now = Ctx.now()
	local c, n = Rules.dashState(s, now)
	if c >= s.max then
		return
	end
	n -= refund
	local s2 = { charges = c, max = s.max, cooldown = s.cooldown, nextAt = n }
	local c2, n2 = Rules.dashState(s2, now)
	dashes[h.id] = { charges = c2, max = s.max, cooldown = s.cooldown, nextAt = n2 }
	Ctx.attr(h, "DashCharges", c2)
	Ctx.attr(h, "DashNextAt", n2)
	Ctx.emit(h, "dashRefund", { n = refund })
end

local function blink(h: any, dir: Vector3?): (boolean, string?)
	local pos = Actors.pos(h)
	if not pos then
		return false, "none"
	end
	local want = if dir and Rules.flat(dir).Magnitude > 0.1 then Rules.flat(dir) else Rules.flat(Actors.vel(h))
	if want.Magnitude < 0.5 then
		want = Rules.flat(Ctx.anchors.goalCenter - pos)
	end
	if want.Magnitude < 0.01 then
		return false, "bad"
	end
	local u = want.Unit
	local dist = CP.BlinkDist
	local hit = workspace:Raycast(pos, u * (dist + CP.BlinkWallGap), Ctx.solidParams())
	if hit then
		dist = math.max(0, (hit.Position - pos).Magnitude - CP.BlinkWallGap)
	end
	local lo, hi = Config.Field.Min, Config.Field.Max
	local to = pos + u * dist
	to = Vector3.new(math.clamp(to.X, lo.X + 2, hi.X - 2), math.clamp(to.Y, lo.Y + 2, hi.Y - 2), math.clamp(to.Z, lo.Z + 2, hi.Z - 2))
	local vel = Actors.vel(h)
	teleport(h, to)
	if h.fake then
		Actors.setPos(h, to, vel)
	end
	Ctx.emitAll("blink", { id = h.id, from = pos, to = to })
	return true, nil
end

function Pigeons.ability(h: any, id: string, dir: Vector3?): (boolean, string?)
	if Pigeons.state(h) ~= "fly" or Ctx.M.phase ~= "Crossing" then
		return false, "state"
	end
	local r = Pigeons.rec(h)
	local now = Ctx.now()
	local a = ABIL[id]
	if not a then
		return false, "bad"
	end
	if Pigeons.usesLeft(h, id) <= 0 then
		return false, "none"
	end
	if id == "PoopBomb" then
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
		if r.invisSecs <= 0 then
			return false, "none"
		end
		r.invisLeft -= 1
		r.invisUntil = now + r.invisSecs
		publish(h)
		return true, nil
	elseif id == "Blink" then
		local ok, why = blink(h, dir)
		if not ok then
			return false, why
		end
	elseif id == "ShowOff" then
		r.showOffPayAt = now + CP.ShowOffPose + CP.ShowOffWindow
		Ctx.attr(h, "DanceUntil", now + CP.ShowOffPose)
		Ctx.attr(h, "AbUntil_ShowOff", now + CP.ShowOffPose)
		Ctx.emitAll("dance", { id = h.id, untilT = now + CP.ShowOffPose })
	elseif id == "MindSwap" then
		local secs = r.d.mindSwapSecs or 0
		local cur = tonumber(workspace:GetAttribute("WobbleUntil")) or 0
		Ctx.wattr("WobbleUntil", math.max(cur, now + secs))
		Ctx.attr(h, "AbUntil_MindSwap", now + secs)
		Ctx.emitAll("mindSwap", { by = h.id, untilT = now + secs })
	elseif id == "DiscoPigeon" then
		local secs = r.d.discoSecs or 0
		local cur = tonumber(workspace:GetAttribute("DiscoUntil")) or 0
		Ctx.wattr("DiscoUntil", math.max(cur, now + secs))
		Ctx.attr(h, "AbUntil_DiscoPigeon", now + secs)
		Ctx.emitAll("disco", { by = h.id, untilT = now + secs })
	elseif id == "FlockShield" then
		for _, x in Pigeons.flyers() do
			local xr = Pigeons.rec(x)
			xr.shields += 1
			publish(x)
		end
		Ctx.emitAll("flockShield", { by = h.id })
	end
	if a.per == "match" then
		r.used[id] = (r.used[id] or 0) + 1
	else
		r.left[id] = math.max(0, (r.left[id] or 0) - 1)
	end
	publish(h)
	return true, nil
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
	local crossing = Ctx.M.phase == "Crossing"
	-- Show Off: survived the window un-hit = Crumbs
	for _, h in Ctx.handles() do
		local r = recs[h.id]
		if r and r.showOffPayAt > 0 and now >= r.showOffPayAt then
			r.showOffPayAt = 0
			if Pigeons.state(h) == "fly" or Pigeons.state(h) == "crossed" then
				local n = r.d.showOffCrumbs or CP.ShowOffBase
				award(h, "showOff", n, Actors.pos(h))
				Ctx.emitAll("showOff", { id = h.id, n = n })
			end
		end
	end
	-- Flock Up: pigeons near a holder fly faster (5 Hz, server positions)
	flockAcc += 1
	if flockAcc >= 3 then
		flockAcc = 0
		local holders = {}
		for _, g in Ctx.handles() do
			local r = recs[g.id]
			if crossing and r and (r.d.flockUp or 0) > 0 and Pigeons.state(g) == "fly" then
				table.insert(holders, g)
			end
		end
		for _, h in Ctx.handles() do
			local boost = 1
			local p = Actors.pos(h)
			if #holders > 0 and p and Pigeons.state(h) == "fly" then
				for _, g in holders do
					local gp = Actors.pos(g)
					if g ~= h and gp and (gp - p).Magnitude <= recs[g.id].d.flockUp then
						boost = CP.FlockUpMult
						break
					end
				end
			end
			if h.attrs.FlockBoost ~= boost then
				Ctx.attr(h, "FlockBoost", boost)
			end
		end
	end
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
		elseif s == "fly" and crossing then
			local locked = now < (tonumber(workspace:GetAttribute("LockdownUntil")) or 0)
			if not locked and (pos - A.goalCenter).Magnitude <= A.nestRadius + 2 and not Guard.suspect(h, now) then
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

-- survivor catch-up: free per-round shields (Draft, by the alive count); refilled at the Countdown
function Pigeons.setCatchUp(h: any, n: number)
	local r = Pigeons.rec(h)
	r.shieldsMax += n - r.catchUp
	r.catchUp = n
	Ctx.attr(h, "CatchUp", n)
	publish(h)
end

-- Nest Egg: the first pigeon across this round banks shields for the next one
function Pigeons.firstAcross(h: any)
	local r = Pigeons.rec(h)
	local n = r.d.nestEgg or 0
	if n > 0 then
		r.eggBonus = n
	end
end

function Pigeons.reset()
	flockAcc = 0
	table.clear(dashes)
	table.clear(recs)
	table.clear(poops)
end

return Pigeons
