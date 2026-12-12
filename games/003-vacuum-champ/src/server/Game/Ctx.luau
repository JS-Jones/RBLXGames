--!strict
--[[
	Game/Ctx: shared server state and helpers for the Game systems (contract 2). Systems reach each other through
	Ctx.S (set once by Game.Start) so no module requires another in a cycle.

	Ctx.S: { Actors, Bells, Sizes, Ragdoll, Nozzle, Nav, Attacks, Bin, Gloves, Popcorn, Sniff, Shove, Doors, Scoring,
	         Bots, Monetization }
	Ctx.now(): number                 the Kit Clock (fake in headless tests)
	Ctx.emit(h, kind, data?)          GameEvent to one player (fakes: outbox)
	Ctx.emitAll(kind, data?)          GameEvent to everyone
	Ctx.attr(inst, key, value)        SetAttribute only when the value changes (adv. 7)
	Ctx.solidParams(): RaycastParams  Include = the den's Solid folder (steering, LOS)
	Ctx.anchor(name): Instance?       a direct child of the Den
	Ctx.stats                         round counters for tests and analytics: { stuck, hops, errors, captures }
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
Ctx.lobby = nil :: Instance?
Ctx.root = nil :: BasePart?
Ctx.floorY = 0
Ctx.denSpawn = CFrame.new()
Ctx.nozzleStart = CFrame.new()
Ctx.lobbySpawn = CFrame.new(0, 5, 0)
Ctx.stats = { stuck = 0, hops = 0, errors = 0, captures = 0, snaps = 0 }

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
	Ctx.stats = { stuck = 0, hops = 0, errors = 0, captures = 0, snaps = 0 }
end

return Ctx
