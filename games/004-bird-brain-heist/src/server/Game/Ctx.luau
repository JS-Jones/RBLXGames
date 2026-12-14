--!strict
--[[
	Game/Ctx: shared server state for the Game modules (contract §2). No logic beyond small helpers.

	Ctx.now(): number                  Kit Clock time (fake in tests)
	Ctx.emit(h, kind, data?)           own GameEvent       Ctx.emitAll(kind, data?)   GameEvent to everyone
	Ctx.attr(h, key, value)            a public player attribute (Kit Handles attrs; fakes keep them in h.attrs)
	Ctx.wattr(key, value)              a workspace attribute
	Ctx.stats                          { guard, snaps, errors, dashes }   Ctx.resetStats()
	Ctx.anchors                        resolved world anchors (see Game.resolveAnchors)
	Ctx.M                              the running match { active, phase, round, turret, safeUntil, flock, ended }
	Ctx.S                              late-bound systems (Pigeons, Turret, Shells, Scoring, Match, Draft)
	Ctx.handles(): { Handle }          present handles      Ctx.solidParams(): RaycastParams (World.Solid only)
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(ReplicatedStorage.Lib.Kit.Server) :: any

local Ctx = {}

Ctx.manual = false
Ctx.rng = Random.new(1)
Ctx.world = nil :: Instance?
Ctx.anchors = {
	startCenter = Vector3.new(0, 0, 260),
	goalCenter = Vector3.new(0, 0, -260),
	nestRadius = 22,
	pivot = Vector3.new(0, 40, 0),
	lobbySpawn = Vector3.new(0, 34, 350),
	spectate = Vector3.new(0, -40, 0),
	spawns = {} :: { Vector3 },
	solid = nil :: Instance?,
}
Ctx.stats = { guard = 0, snaps = 0, errors = 0, dashes = 0 }
-- the running match (Match owns it; other systems only read): phase "" = no match
Ctx.M = {
	active = false,
	phase = "",
	round = 0,
	turret = nil :: any,
	safeUntil = 0,
	flock = 0,
	ended = nil :: string?,
}
Ctx.S = {} :: { [string]: any } -- late-bound systems (avoid require cycles): Pigeons, Turret, Shells, Scoring, Match

function Ctx.resetStats()
	Ctx.stats = { guard = 0, snaps = 0, errors = 0, dashes = 0 }
-- the running match (Match owns it; other systems only read): phase "" = no match
Ctx.M = {
	active = false,
	phase = "",
	round = 0,
	turret = nil :: any,
	safeUntil = 0,
	flock = 0,
	ended = nil :: string?,
}
Ctx.S = {} :: { [string]: any } -- late-bound systems (avoid require cycles): Pigeons, Turret, Shells, Scoring, Match
end

function Ctx.handles(): { any }
	return Kit.Handles.all()
end

local solidParams: RaycastParams? = nil
function Ctx.solidParams(): RaycastParams
	local rp = solidParams
	if not rp then
		rp = RaycastParams.new()
		rp.FilterType = Enum.RaycastFilterType.Include
		rp.FilterDescendantsInstances = if Ctx.anchors.solid then { Ctx.anchors.solid :: Instance } else {}
		solidParams = rp
	end
	return rp :: RaycastParams
end

function Ctx.now(): number
	return Kit.Clock.now()
end

function Ctx.emit(h: any, kind: string, data: any?)
	Kit.Net.fire(h, "GameEvent", kind, data)
end

function Ctx.emitAll(kind: string, data: any?)
	Kit.Net.fireAll("GameEvent", kind, data)
end

function Ctx.attr(h: any, key: string, value: any)
	Kit.Handles.setAttr(h, key, value)
end

function Ctx.wattr(key: string, value: any)
	workspace:SetAttribute(key, value)
end

return Ctx
