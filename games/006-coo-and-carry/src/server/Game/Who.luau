--!strict
--[[
	Game/Who: one view of every bird that can carry crates: players (Kit handles, real or fake) and NPC Postbirds
	(Npcs records: { npc = true, fake = true, id (negative number), key "n1".., attrs, cargo, coins }). Loose, Hawks and
	Snatch only talk to birds through here. NPC records are Actors entries too (a virtual Flight body), so positions,
	rings and lag work the same.

	Who.key(x): string            "p<UserId>" | "n<k>"        Who.find(key): x?
	Who.all(): { x }              loaded players + live Postbirds
	Who.pos(x) / Who.vel(x) / Who.at(x, t) / Who.lag(x)
	Who.heading(x): Vector3       flat unit (velocity, else the body heading, else -Z)
	Who.cargo(x) / Who.setCargo(x, c) / Who.cap(x) / Who.load(x) / Who.room(x): number (weight)
	Who.get(x, attr) / Who.set(x, attr, value)   public attributes (NPCs: workspace.Npcs.<key> attrs)
	Who.zone(x): "safe" | "low" | "high"
	Who.fledgling(x): boolean     Who.freshFledge(x): boolean (inside Hawks.FledgeSafe seconds of play)
	Who.snap(x, now): table       the Rules.canSnatch view { key, npc, fledgling, zone, load, ruffledUntil, dizzyUntil, letters }
	Who.letters(x): number        letters in the tube (players; Postbirds 0)
	Who.inLane(x): boolean        inside a running Big Order's approach lane (the Snatch works there, decision 47)
	Who.popTop(x, n, cause, opts?): { { g, n, npc } }   crates thrown loose (Ctx.S.Loose)
	Who.knock(x, dir, dist)       players: GameEvent knock + Guard.allow (fakes: the body moves); NPCs: the body moves
	Who.cancelHoming(x)           Who.stat(x, key, n)   (players only)
	Who.emit(x, kind, data)       own GameEvent (players only)
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(ReplicatedStorage.Lib.Kit.Server) :: any
local Config = require(ReplicatedStorage.Shared.Config)
local Cargo = require(ReplicatedStorage.Shared.Cargo)
local Sky = require(ReplicatedStorage.Shared.Sky)

local Ctx = require(script.Parent.Ctx)
local Actors = require(script.Parent.Actors)
local Guard = require(script.Parent.Guard)
local Birds = require(script.Parent.Birds)
local Pay = require(script.Parent.Pay)

local Who = {}

function Who.key(x: any): string
	if x.npc then
		return x.key
	end
	return "p" .. tostring(x.id)
end

function Who.find(key: any): any
	if type(key) ~= "string" then
		return nil
	end
	local p = string.match(key, "^p(%-?%d+)$")
	if p then
		local h = Kit.Handles.get(tonumber(p) :: number)
		if h and Kit.Store.isLoaded(h) then
			return h
		end
		return nil
	end
	if string.match(key, "^n%d+$") then
		local npcs = Ctx.S.Npcs
		return npcs and npcs.get(key)
	end
	return nil
end

function Who.all(): { any }
	local out = {}
	for _, h in Ctx.handles() do
		if Kit.Store.isLoaded(h) then
			table.insert(out, h)
		end
	end
	local npcs = Ctx.S.Npcs
	if npcs then
		for _, n in npcs.list() do
			table.insert(out, n)
		end
	end
	return out
end

function Who.pos(x: any): Vector3?
	return Actors.pos(x)
end

function Who.vel(x: any): Vector3
	return Actors.vel(x)
end

function Who.at(x: any, t: number): Vector3?
	return Actors.at(x, t)
end

function Who.lag(x: any): number
	return Actors.lag(x)
end

function Who.heading(x: any): Vector3
	local v = Actors.vel(x)
	local f = Vector3.new(v.X, 0, v.Z)
	if f.Magnitude > 1 then
		return f.Unit
	end
	local b = Actors.body(x)
	if b and b.heading.Magnitude > 0.5 then
		return b.heading
	end
	local r = Actors.root(x)
	if r then
		local l = Vector3.new(r.CFrame.LookVector.X, 0, r.CFrame.LookVector.Z)
		if l.Magnitude > 0.1 then
			return l.Unit
		end
	end
	return Vector3.new(0, 0, -1)
end

function Who.cargo(x: any): Cargo.Cargo
	if x.npc then
		return x.cargo
	end
	return Birds.cargo(x)
end

function Who.cap(x: any): number
	if x.npc then
		return x.cap
	end
	return Birds.cap(x)
end

function Who.load(x: any): number
	return Cargo.weight(Who.cargo(x))
end

function Who.room(x: any): number
	return Who.cap(x) - Who.load(x)
end

function Who.get(x: any, k: string): any
	return x.attrs[k]
end

function Who.set(x: any, k: string, v: any)
	if x.npc then
		x.attrs[k] = v
		local f = x.folder
		if f then
			f:SetAttribute(k, v)
		end
	else
		Ctx.attr(x, k, v)
	end
end

function Who.setCargo(x: any, c: Cargo.Cargo)
	if x.npc then
		x.cargo = Cargo.clamp(c, x.cap)
		Who.set(x, "Tower", Cargo.encode(x.cargo))
		Who.set(x, "Load", Cargo.weight(x.cargo))
		return
	end
	Birds.setCargo(x, c)
end

function Who.zone(x: any): string
	if x.npc then
		local p = Actors.pos(x)
		return if p then Sky.zone(p) else "low"
	end
	local z = x.attrs.Zone
	return if type(z) == "string" then z else "low"
end

function Who.fledgling(x: any): boolean
	if x.npc then
		return false
	end
	return x.attrs.Fledgling == true
end

function Who.freshFledge(x: any): boolean
	if x.npc then
		return false
	end
	local d = Kit.Store.get(x)
	local g = d and d.game
	if not g or g.fledged then
		return false
	end
	return (tonumber(g.playSeconds) or 0) < Config.Hawks.FledgeSafe
end

-- decision 47: during a Big Order, the bell town's approach lane (Snatch.LaneInner..LaneOuter studs from its centre,
-- any height, outside every Safe Roof) is open for the Snatch
function Who.inLane(x: any): boolean
	local orders = Ctx.S.Orders
	local town = orders and orders.bigTown()
	local c = town and Sky.center(town)
	local p = Who.pos(x)
	if not c or not p or Who.zone(x) == "safe" then
		return false
	end
	local d = Vector3.new(p.X - c.X, 0, p.Z - c.Z).Magnitude
	return d >= Config.Snatch.LaneInner and d <= Config.Snatch.LaneOuter
end

-- letters in a player's tube (Postbirds never carry letters)
function Who.letters(x: any): number
	local mail = Ctx.S.Mail
	if x.npc or not mail then
		return 0
	end
	return mail.letters(x)
end

function Who.snap(x: any, _now: number): { [string]: any }
	return {
		key = Who.key(x),
		npc = x.npc == true,
		fledgling = Who.fledgling(x),
		zone = Who.zone(x),
		load = Who.load(x),
		ruffledUntil = tonumber(x.attrs.RuffledUntil) or 0,
		dizzyUntil = tonumber(x.attrs.DizzyUntil) or 0,
		letters = if x.npc then 0 else Who.letters(x),
		lane = Who.inLane(x),
	}
end

function Who.popTop(x: any, n: number, cause: string, opts: { [string]: any }?): { any }
	if not x.npc then
		return Birds.popTop(x, n, cause, opts)
	end
	local c = x.cargo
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
		for _, o in out do
			x.lost = (x.lost or 0) + o.n
		end
		Who.setCargo(x, c)
		local loose = Ctx.S.Loose
		if loose then
			pcall(loose.spawnCrates, x, out, cause, opts)
		end
	end
	return out
end

local function moveBody(x: any, delta: Vector3)
	local b = Actors.body(x)
	if b then
		local nb = table.clone(b)
		nb.pos = b.pos + delta
		local gy = Sky.groundY(nb.pos.X, nb.pos.Z) + Config.Flight.RootSize / 2
		if nb.pos.Y < gy then
			nb.pos = Vector3.new(nb.pos.X, gy, nb.pos.Z)
		end
		nb.vel = Vector3.zero
		nb.dashT = 0
		Actors.setBody(x, nb)
	end
end

function Who.knock(x: any, dir: Vector3, dist: number)
	if dir.Magnitude < 1e-6 then
		return
	end
	local home = Ctx.S.Home
	if home and not x.npc then
		home.cancel(x) -- a hawk hit or a snatch cancels Homing (gdd 13)
	end
	if x.npc or x.fake then
		moveBody(x, dir.Unit * dist)
		if x.npc then
			return
		end
	end
	Guard.allow(x, dist * 1.5)
	Ctx.emit(x, "knock", { dir = dir.Unit, dist = dist })
end

function Who.cancelHoming(x: any)
	if not x.npc and (tonumber(x.attrs.HomingUntil) or 0) > 0 then
		Ctx.attr(x, "HomingUntil", 0)
	end
end

function Who.stat(x: any, key: string, n: number)
	if not x.npc then
		Pay.stat(x, key, n)
	end
end

function Who.emit(x: any, kind: string, data: any?)
	if not x.npc then
		Ctx.emit(x, kind, data)
	end
end

return Who
