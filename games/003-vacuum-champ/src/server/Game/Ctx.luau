--!strict
--[[
	Game/Ctx: shared server state and helpers for the Game systems (contract 2). Systems reach each other through
	Ctx.S (set once by Game.Start) so no module requires another in a cycle.

	Ctx.S: { Actors, Ragdoll, Fight, Boss, Attacks, Shots, Guns, Cash, KOs, Bots, Assets }
	Ctx.now(): number                 the Kit Clock (fake in headless tests)
	Ctx.emit(h, kind, data?)          GameEvent to one player (fakes: outbox)
	Ctx.emitAll(kind, data?)          GameEvent to everyone
	Ctx.attr(inst, key, value)        SetAttribute only when the value changes (adv. 7)
	Ctx.solidParams(): RaycastParams  Include = the den's Solid folder (steering, LOS)
	Ctx.anchor(name): Instance?       a direct child of the Den
	Ctx.inCorner(p): number           signed depth into the Corner zone (> 0 = inside), flat
	Ctx.stats                         counters for tests and analytics: { errors, refused = { [reason]: n }, accepted, kos, bagged }
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(ReplicatedStorage.Lib.Kit.Server)

local Ctx = {}

Ctx.S = {} :: { [string]: any }
Ctx.rng = Random.new(3)
Ctx.manual = false
Ctx.elapsed = 0
Ctx.world = nil :: Instance?
Ctx.den = nil :: Instance?
Ctx.root = nil :: BasePart?
Ctx.floorY = 0
Ctx.bossStart = CFrame.new()
Ctx.cornerSpawn = CFrame.new(66, 3, 0)
Ctx.cornerZone = nil :: BasePart?
Ctx.respawnSpots = {} :: { CFrame }
Ctx.ring = { min = Vector3.new(-43, 0, -29), max = Vector3.new(43, 0, 29) } -- RingBounds (boss pivot area)
Ctx.denBox = { min = Vector3.new(-73, 0, -53), max = Vector3.new(73, 0, 53) } -- walkable den (bots)
Ctx.stats = { errors = 0, refused = {} :: { [string]: number }, accepted = 0, kos = 0, bagged = 0, oneShot = {} :: { [string]: any } }

local params: RaycastParams? = nil
local overlap: OverlapParams? = nil

function Ctx.now(): number
	return Kit.Clock.now()
end

function Ctx.emit(h: any, kind: string, data: any?)
	if h and h.present then
		Kit.Net.fire(h, "GameEvent", kind, data or {})
	end
end

function Ctx.emitAll(kind: string, data: any?)
	for _, h in Kit.Handles.all() do
		Ctx.emit(h, kind, data)
	end
end

function Ctx.attr(inst: Instance?, key: string, value: any)
	if inst and inst:GetAttribute(key) ~= value then
		inst:SetAttribute(key, value)
	end
end

function Ctx.anchor(name: string): Instance?
	local den = Ctx.den
	return if den then den:FindFirstChild(name) else nil
end

function Ctx.solidParams(): RaycastParams
	if params then
		return params
	end
	local p = RaycastParams.new()
	p.FilterType = Enum.RaycastFilterType.Include
	local solid = Ctx.anchor("Solid")
	p.FilterDescendantsInstances = if solid then { solid } else {}
	params = p
	return p
end

function Ctx.solidOverlap(): OverlapParams
	if overlap then
		return overlap
	end
	local o = OverlapParams.new()
	o.FilterType = Enum.RaycastFilterType.Include
	local solid = Ctx.anchor("Solid")
	o.FilterDescendantsInstances = if solid then { solid } else {}
	overlap = o
	return o
end

function Ctx.resetParams()
	params = nil
	overlap = nil
end

function Ctx.resetStats()
	Ctx.stats = { errors = 0, refused = {}, accepted = 0, kos = 0, bagged = 0, oneShot = {} }
end

function Ctx.refuse(reason: string): string
	Ctx.stats.refused[reason] = (Ctx.stats.refused[reason] or 0) + 1
	return reason
end

-- signed flat depth into the Corner zone: > 0 inside (distance to the nearest edge), < 0 outside
function Ctx.inCorner(p: Vector3): number
	local z = Ctx.cornerZone
	if not z then
		return -1e6
	end
	local l = z.CFrame:PointToObjectSpace(p)
	local hx, hz = z.Size.X / 2, z.Size.Z / 2
	local dx, dz = hx - math.abs(l.X), hz - math.abs(l.Z)
	if dx >= 0 and dz >= 0 then
		return math.min(dx, dz)
	end
	local ox, oz = math.max(0, -dx), math.max(0, -dz)
	return -math.sqrt(ox * ox + oz * oz)
end

return Ctx
