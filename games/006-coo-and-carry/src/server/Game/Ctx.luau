--!strict
--[[
	Game/Ctx: shared server state for the Game modules (contract §3). No logic beyond small helpers.

	Ctx.now(): number                  Kit Clock time (fake in tests)
	Ctx.rng(stream): Random            a seeded Random per stream name (Ctx.seed + a hash of the name)
	Ctx.emit(h, kind, data?)           own GameEvent       Ctx.emitAll(kind, data?)   GameEvent to everyone
	Ctx.attr(h, key, value)            a public player attribute (Kit Handles; fakes keep them in h.attrs)
	Ctx.wattr(key, value)              a workspace attribute
	Ctx.stats                          { guard, snaps, errors, dashes, rejected, sploosh, dropped (crates popped loose) }
	Ctx.world                          workspace.World (or nil before the world-builder's World exists)
	Ctx.solidParams(): RaycastParams   World.Solid + World.Towns + World.Roost (ground and buildings)
	Ctx.handles(): { Handle }          Ctx.manual: boolean (tests)    Ctx.S: late-bound systems
	Ctx.flags = { npcs, hawks, stream, orders }   spontaneous Postbirds / hawk scheduling / the Actors stream / scheduled Big Orders (tests opt in)
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(ReplicatedStorage.Lib.Kit.Server) :: any

local Ctx = {}

Ctx.manual = false
Ctx.seed = 1
Ctx.world = nil :: Instance?
Ctx.flags = { npcs = true, hawks = true, stream = true, orders = true } -- tests boot with both off (Game.Test.enable turns them on)
Ctx.S = {} :: { [string]: any } -- late-bound systems (no require cycles): Loose, Hawks, Snatch, ...
Ctx.stats = { guard = 0, snaps = 0, errors = 0, dashes = 0, rejected = 0, sploosh = 0, dropped = 0 }

local rngs: { [string]: Random } = {}

function Ctx.resetStats()
	Ctx.stats = { guard = 0, snaps = 0, errors = 0, dashes = 0, rejected = 0, sploosh = 0, dropped = 0 }
end

function Ctx.setSeed(seed: number)
	Ctx.seed = seed
	table.clear(rngs)
end

function Ctx.rng(stream: string): Random
	local r = rngs[stream]
	if not r then
		local hash = 0
		for i = 1, #stream do
			hash = (hash * 31 + string.byte(stream, i)) % 2147483647
		end
		r = Random.new(Ctx.seed * 7919 + hash)
		rngs[stream] = r
	end
	return r :: Random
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
		local world = Ctx.world
		local list = {}
		for _, name in { "Solid", "Towns", "Roost" } do
			local f = world and world:FindFirstChild(name)
			if f then
				table.insert(list, f)
			end
		end
		rp.FilterDescendantsInstances = list
		solidParams = rp
	end
	return rp :: RaycastParams
end

function Ctx.resetParams()
	solidParams = nil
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
	if h.attrs[key] ~= value then
		Kit.Handles.setAttr(h, key, value)
	end
end

function Ctx.wattr(key: string, value: any)
	if workspace:GetAttribute(key) ~= value then
		workspace:SetAttribute(key, value)
	end
end

return Ctx
