--!strict
--[[
	Game/Birds: per-bird state (contract §5.1): tiers, cargo and its public attributes, zone, perch, sea, Fledgling,
	DASH validation, crate pops. Works the same for real players and fakes (positions come from Actors).

	Birds.setup(h)                       on join: clamp the saved cargo, publish every attribute
	Birds.forget(h)
	Birds.tier(h, kind): number          "satchel" | "wings" | "roost": the highest owned Kit Shop item <kind><n> (1 if none)
	Birds.cap(h): number                 the satchel capacity (weight)
	Birds.cargo(h): Cargo                Birds.setCargo(h, cargo)   (clamped to capacity, saved, attrs republished,
	                                     the owner gets GameEvent "cargo" { cargo } with the exact stacks)
	Birds.publish(h)                     Tower, Load, Cap, Fill, SpeedMult, StaminaMax, DashCd, Satchel, Wings, Roost,
	                                     Tubes, Fledgling (contract §10)
	Birds.dash(h, dir): (boolean, string?)   the Dash remote: not dizzy; Rules.dashUse with Dash.Tolerance
	Birds.popTop(h, n, cause, opts?): { { g, n, npc } }   pops up to n top crates; Ctx.S.Loose.spawnCrates(h, out,
	                                     cause, opts) throws them (opts = { from: Vector3? attacker pos, head: key? })
	Birds.onDied(h)                      the only path that drops cargo (advice 1): every crate pops, in ONE update
	Birds.step(now, dt)                  zone, perch, sea, play time (Config.Birds.Hz)
	Birds.perchAt(pos, vel): string      the pad id the bird is perched on ("" = none)
	Birds.onDash                          late-bound listeners: { (h, now) -> () } (hawk dodge, snatch counter)
	Birds.counterOpen(h, now): boolean    late-bound (Snatch): lets a glint counter dash through on cooldown
	Birds.warnOpen(h, now): boolean       late-bound (Hawks): a press during a hawk's telegraph always dashes
	Birds.setDiving(h, on)                the Dive remote: public attr Diving + the Guard's dive headroom
	Birds.useDash(h): boolean             spends the dash for a SNATCH lunge (no onDash listeners)
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(ReplicatedStorage.Lib.Kit.Server) :: any
local Config = require(ReplicatedStorage.Shared.Config)
local Cargo = require(ReplicatedStorage.Shared.Cargo)
local Rules = require(ReplicatedStorage.Shared.Rules)
local Sky = require(ReplicatedStorage.Shared.Sky)
local Flight = require(ReplicatedStorage.Shared.Flight)

local Ctx = require(script.Parent.Ctx)
local Actors = require(script.Parent.Actors)
local Guard = require(script.Parent.Guard)

local Birds = {}

Birds.onDash = {} :: { (any, number) -> () }
Birds.counterOpen = nil :: ((any, number) -> boolean)? -- Snatch: a counter window is open for this bird
Birds.warnOpen = nil :: ((any, number) -> boolean)? -- Hawks: a dive is telegraphed on this bird (a press always dashes)

type Rec = { acc: number, playAcc: number, splooshAt: number, dash: Rules.DashState, missMult: number }

local recs: { [number]: Rec } = {}

local MAX_TIER = { satchel = #Config.Satchel, wings = #Config.Wings, roost = #Config.Roost }

local function rec(h: any): Rec
	local r = recs[h.id]
	if not r then
		r = { acc = 0, playAcc = 0, splooshAt = -math.huge, dash = { charges = 1, max = 1, cooldown = 3, nextAt = 0 }, missMult = 1 }
		recs[h.id] = r
	end
	return r :: Rec
end

local function gameData(h: any): any
	local d = Kit.Store.get(h)
	return d and d.game
end

function Birds.tier(h: any, kind: string): number
	local best = 1
	for n = 2, MAX_TIER[kind] or 1 do
		if Kit.Shop.owns(h, kind .. n) then
			best = n
		end
	end
	return best
end

function Birds.cap(h: any): number
	return Config.Satchel[Birds.tier(h, "satchel")].cap
end

function Birds.cargo(h: any): Cargo.Cargo
	local g = gameData(h)
	return if g and type(g.cargo) == "table" then g.cargo else {}
end

local function fledgling(h: any): boolean
	local g = gameData(h)
	if not g then
		return true
	end
	if g.fledged then
		return false
	end
	return not (Birds.tier(h, "satchel") >= 2 and (tonumber(g.playSeconds) or 0) >= Config.Snatch.FledgeSeconds)
end

function Birds.publish(h: any)
	local c = Birds.cargo(h)
	local cap = Birds.cap(h)
	local load = Cargo.weight(c)
	local wings = Birds.tier(h, "wings")
	local sat = Birds.tier(h, "satchel")
	local tubes = Config.Satchel[sat].tubes
	Ctx.attr(h, "Tower", Cargo.encode(c))
	Ctx.attr(h, "Load", load)
	Ctx.attr(h, "Cap", cap)
	Ctx.attr(h, "Fill", if cap > 0 then math.clamp(load / cap, 0, 1) else 0)
	Ctx.attr(h, "SpeedMult", Config.Wings[wings].speed)
	Ctx.attr(h, "StaminaMax", Flight.staminaMax(wings))
	Ctx.attr(h, "DashCd", Rules.dashCooldown(wings))
	Ctx.attr(h, "Satchel", sat)
	Ctx.attr(h, "Wings", wings)
	Ctx.attr(h, "Roost", Birds.tier(h, "roost"))
	local cur = h.attrs.Tubes
	local wasF = h.attrs.Fledgling
	local f = fledgling(h)
	Ctx.attr(h, "Fledgling", f)
	local relook = false
	if type(cur) ~= "string" or #cur ~= tubes then
		relook = type(cur) == "string"
		local mail = Ctx.S.Mail
		Ctx.attr(h, "Tubes", if mail then mail.tubes(h) else string.rep("0", tubes))
	end
	if wasF ~= nil and wasF ~= f then
		relook = true
	end
	if relook and Ctx.S.redress then
		pcall(Ctx.S.redress, h)
	end
end

function Birds.setCargo(h: any, c: Cargo.Cargo)
	local clamped = Cargo.clamp(c, Birds.cap(h))
	Kit.Store.update(h, function(d: any)
		d.game.cargo = clamped
	end)
	Birds.publish(h)
	Ctx.emit(h, "cargo", { cargo = clamped })
end

function Birds.setup(h: any)
	Actors.ensure(h)
	local g = gameData(h)
	if g then
		local clamped = Cargo.clamp(g.cargo, Birds.cap(h))
		Kit.Store.update(h, function(d: any)
			d.game.cargo = clamped
		end)
	end
	Ctx.attr(h, "Zone", "low")
	Ctx.attr(h, "PerchAt", "")
	Ctx.attr(h, "DashAt", 0)
	Ctx.attr(h, "DashNextAt", 0)
	Ctx.attr(h, "Diving", false)
	Birds.publish(h)
	Ctx.emit(h, "cargo", { cargo = Birds.cargo(h) })
end

function Birds.forget(h: any)
	recs[h.id] = nil
end

function Birds.reset()
	table.clear(recs)
end

function Birds.dash(h: any, dir: Vector3): (boolean, string?)
	local now = Ctx.now()
	if now < (tonumber(h.attrs.DizzyUntil) or 0) then
		return false, "dizzy"
	end
	local r = rec(h)
	local cd = Rules.dashCooldown(h.attrs.Wings) * r.missMult
	local s = { charges = r.dash.charges, max = 1, cooldown = cd, nextAt = r.dash.nextAt }
	-- the client predicts with the same rule; Tolerance absorbs clock and latency jitter
	local ok, s2 = Rules.dashUse(s, now + Config.Dash.Tolerance)
	if not ok then
		-- decision 18: a dash at a snatch glint counts even on cooldown (it still spends the dash)
		local counter, warned = Birds.counterOpen, Birds.warnOpen
		if (counter and counter(h, now)) or (warned and warned(h, now)) then
			ok, s2 = true, { charges = 0, max = 1, cooldown = cd, nextAt = now + cd }
		else
			return false, "cooldown"
		end
	end
	s2.nextAt = now + cd
	r.dash = s2
	r.missMult = 1
	Ctx.attr(h, "DashAt", now)
	Ctx.attr(h, "DashNextAt", s2.nextAt)
	Ctx.attr(h, "DashCd", Rules.dashCooldown(h.attrs.Wings))
	Ctx.stats.dashes += 1
	Guard.dashed(h)
	if h.fake then
		local b = Actors.body(h)
		if b then
			local m = Flight.live(function(k: string): any
				return h.attrs[k]
			end, now, b.pos, b.heading)
			local flatDir = Vector3.new(dir.X, 0, dir.Z)
			Actors.setBody(h, Flight.dash(b, { move = flatDir, flap = false, flapPressed = false }, m))
		end
	end
	for _, fn in Birds.onDash do
		pcall(fn, h, now)
	end
	return true, nil
end

function Birds.useDash(h: any): boolean
	local now = Ctx.now()
	local r = rec(h)
	local cd = Rules.dashCooldown(h.attrs.Wings) * r.missMult
	local ok, s2 = Rules.dashUse({ charges = r.dash.charges, max = 1, cooldown = cd, nextAt = r.dash.nextAt }, now + Config.Dash.Tolerance)
	if not ok then
		return false
	end
	s2.nextAt = now + cd
	r.dash = s2
	r.missMult = 1
	Ctx.attr(h, "DashAt", now)
	Ctx.attr(h, "DashNextAt", s2.nextAt)
	Guard.dashed(h)
	return true
end

-- the Dive remote (decision 38): public attr Diving (View poses the bird, bends the tower); the Guard's dive headroom
function Birds.setDiving(h: any, on: boolean): (boolean, string?)
	if type(on) ~= "boolean" then
		return false, "bad"
	end
	if h.attrs.Diving == on then
		return true, nil
	end
	Ctx.attr(h, "Diving", on)
	Guard.setDiving(h, on)
	return true, nil
end

-- the next dash's cooldown x mult (a snatch miss)
function Birds.penalise(h: any, mult: number)
	rec(h).missMult = mult
end

function Birds.popTop(h: any, n: number, cause: string, opts: { [string]: any }?): { { g: string, n: number, npc: boolean } }
	local home = Ctx.S.Home
	if home then
		home.cancel(h) -- a hawk hit or a snatch cancels Homing (gdd 13)
	end
	local c = Birds.cargo(h)
	local out = {}
	for _ = 1, n do
		local g, k, npc
		c, g, k, npc = Cargo.popCrate(c)
		if not g then
			break
		end
		table.insert(out, { g = g :: string, n = k, npc = npc })
	end
	if #out > 0 then
		Ctx.stats.dropped += #out
		Birds.setCargo(h, c)
		local loose = Ctx.S.Loose
		if loose and type(loose.spawnCrates) == "function" then
			pcall(loose.spawnCrates, h, out, cause, opts)
		end
	end
	return out
end

function Birds.onDied(h: any)
	local c = Birds.cargo(h)
	if #c == 0 then
		return
	end
	Birds.popTop(h, Cargo.crates(c), "reset")
end

function Birds.perchAt(pos: Vector3, vel: Vector3): string
	if vel.Magnitude > Config.Perch.Speed + Config.Perch.Slack then
		return ""
	end
	local best, bestD = "", Config.Perch.Radius + Config.Perch.Slack
	for id, p in Sky.pads() do
		local d = (pos - p).Magnitude
		if d <= bestD then
			best, bestD = id, d
		end
	end
	return best
end

local function sploosh(h: any, now: number)
	local r = rec(h)
	if now - r.splooshAt < Config.Sea.Cooldown then
		return
	end
	r.splooshAt = now
	Ctx.stats.sploosh += 1
	local c = Birds.cargo(h)
	if #c > 0 then
		local c2 = Cargo.popCrate(c) -- the top crate sinks (no loose item)
		Birds.setCargo(h, c2)
	end
	Guard.allow(h, Config.Sea.Bounce * 1.5)
	Ctx.emit(h, "sploosh", { bounce = Config.Sea.Bounce })
	Ctx.emit(h, "knock", { dir = Vector3.yAxis, dist = Config.Sea.Bounce })
	if h.fake then
		local b = Actors.body(h)
		if b then
			local nb = table.clone(b)
			nb.vel = Vector3.new(b.vel.X, Config.Flight.Climb * 2, b.vel.Z)
			nb.pos = b.pos + Vector3.new(0, 2, 0)
			Actors.setBody(h, nb)
		end
	end
end

function Birds.step(now: number, dt: number)
	for _, h in Ctx.handles() do
		if not Kit.Store.isLoaded(h) then
			continue
		end
		local r = rec(h)
		r.acc += dt
		r.playAcc += dt
		if r.playAcc >= 1 then
			local add = r.playAcc
			r.playAcc = 0
			local wasFledge = h.attrs.Fledgling
			Kit.Store.update(h, function(d: any)
				d.game.playSeconds = (tonumber(d.game.playSeconds) or 0) + add
			end)
			if wasFledge == true and not fledgling(h) then
				Kit.Store.update(h, function(d: any)
					d.game.fledged = true
				end)
				Birds.publish(h)
			end
		end
		if r.acc < 1 / Config.Birds.Hz then
			continue
		end
		r.acc = 0
		local pos = Actors.pos(h)
		if not pos then
			continue
		end
		Ctx.attr(h, "Zone", Sky.zone(pos))
		Ctx.attr(h, "PerchAt", Birds.perchAt(pos, Actors.vel(h)))
		if Sky.isSea(pos) then
			sploosh(h, now)
		end
	end
end

return Birds
