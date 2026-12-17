--!strict
--[[
	Game/Guide: the first-time arrow guide, DERIVED from state each time (owner: gameplay-engineer; contract §2.9).
	Guide.of(P): string   grab -> drop -> pick1 -> tank -> furnace -> mine / load / wait / grab2 / drop2 -> gate1 ->
	                      fill (until the pack is full or the tank gets rocks; saved tutorial.filled) -> pack5 -> next
	                      (the cheapest visible pad, until the Rope Bridge shows) -> area1 -> mineIron -> done.
	                      tutorial.done (saved, set at the first Iron rock) = "done".
	Guide.pad(P): string? the pad the arrow targets (GameState.guidePad): pick1 tank furnace gate1 pack5 area1, or for
	                      "next" the next-goal pad
	Guide.step(dt)        2 Hz: a State push when the step changes; marks tutorial.done
	Guide.seen(P, what)   GuideSeen remote: "intro" sets tutorial.intro (the card never reshows)
]]

local Ctx = require(script.Parent.Ctx)

local Formula = Ctx.Formula

local Guide = {}

local acc = 0
local last: string? = nil

function Guide.of(P: any): string
	local g = Ctx.data(P.h)
	if not g then
		return "done"
	end
	if g.tutorial.done then
		return "done"
	end
	local pads = g.pads
	local drops = g.stats.drops
	local carry = Formula.runsCount(P.carry) + (if P.drop then 1 else 0)
	local platform = Formula.runsCount(g.platform)
	if drops == 0 then
		return if carry > 0 then "drop" else "grab"
	end
	if not pads.pick1 then
		return "pick1"
	end
	if not pads.tank then
		return "tank"
	end
	if not pads.furnace then
		return "furnace"
	end
	if drops < 2 then
		if carry > 0 then
			return "drop2"
		end
		if platform > 0 then
			return "grab2"
		end
		local S = Ctx.sys
		if #g.tank > 0 or S.Belt.count() > 0 or S.Factory.current() ~= nil or S.Factory.pending() > 0 then
			return "wait"
		end
		if #g.pack > 0 then
			return "load"
		end
		return "mine"
	end
	if not pads.gate1 then
		return "gate1"
	end
	-- QA M-1: "fill" ends when the pack is full or the tank gets rocks (saved, so it never comes back)
	if not g.tutorial.filled then
		if #g.pack >= P.d.pack or #g.tank > 0 then
			g.tutorial.filled = true
			Ctx.saveSoon(P)
		else
			return "fill"
		end
	end
	if not pads.pack5 then
		return "pack5"
	end
	if not pads.area1 then
		-- QA M-2: never point at a hidden pad; follow the next visible one until the bridge appears
		if Formula.visible(pads, "area1", drops) then
			return "area1"
		end
		return "next"
	end
	if (g.stats.iron or 0) < 1 then
		return "mineIron"
	end
	return "done"
end

-- the pad the arrow points at for a pad step (nil for the others)
function Guide.pad(P: any): string?
	local step = Guide.of(P)
	if step == "pick1" or step == "tank" or step == "furnace" or step == "gate1" or step == "pack5" or step == "area1" then
		return step
	end
	if step == "next" then
		local goal = Ctx.sys.Goals.next(P)
		return goal and goal.id
	end
	return nil
end

function Guide.seen(P: any, what: string)
	if what == "intro" then
		local g = Ctx.data(P.h)
		if g then
			g.tutorial.intro = true
			Ctx.saveSoon(P)
			Ctx.dirty(P)
		end
	end
end

function Guide.step(dt: number)
	acc += dt
	if acc < 0.5 then
		return
	end
	acc = 0
	local P = Ctx.owner
	if not P or not P.ready then
		return
	end
	local step = Guide.of(P)
	if step ~= last then
		last = step
		if step == "done" then
			local g = Ctx.data(P.h)
			if g and not g.tutorial.done then
				g.tutorial.done = true
				Ctx.saveSoon(P)
			end
		end
		Ctx.dirty(P)
	end
end

function Guide.reset()
	acc = 0
	last = nil
end

return Guide
