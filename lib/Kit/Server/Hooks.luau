--!strict
--[[
	Kit.Server.Hooks: a tiny event bus so kit modules never require each other in a cycle.
	Hooks.on(name, fn): () -> ()      subscribe; returns a disconnect function
	Hooks.fire(name, ...)             calls every subscriber in a pcall (an error warns, never breaks the caller)
	Kit hook names (args):
		Join(h)                 a player's data loaded and the kit set them up
		Leave(h)                a player is leaving (before the final save)
		Character(h, model)     a real player's character spawned
		Phase(phase, old)       the round phase changed (Protocol.Phases)
		RoundStart(handles)     a round began with these participants
		Enter(h, late)          a handle entered the running round (late = joined after the start / rejoined)
		RoundTick(dt, elapsed)  every step while Playing
		RoundEnd(ranking, reason)
		LifeLost(h, lives)      Out(h)      Score(h, total, delta)      Dirty(h) (per-player State changed)
]]
local Hooks = {}

local map: { [string]: { (...any) -> () } } = {}

function Hooks.on(name: string, fn: (...any) -> ()): () -> ()
	local list = map[name]
	if not list then
		list = {}
		map[name] = list
	end
	table.insert(list, fn)
	return function()
		local i = table.find(list, fn)
		if i then
			table.remove(list, i)
		end
	end
end

function Hooks.fire(name: string, ...: any)
	local list = map[name]
	if not list then
		return
	end
	for _, fn in table.clone(list) do
		local ok, err = pcall(fn, ...)
		if not ok then
			warn("[Kit.Hooks] " .. name .. " handler error: " .. tostring(err))
		end
	end
end

return Hooks
