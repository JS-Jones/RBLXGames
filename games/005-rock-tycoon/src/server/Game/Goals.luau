--!strict
--[[
	Game/Goals: the next-goal line (owner: gameplay-engineer; GDD §11). M2 adds Milestones / Daily counters here.
	Goals.next(P): { kind = "buy" | "save" | "area" | "none", id?, progress, target }
		the cheapest affordable visible pad ("BUY X!"), else the cheapest visible pad (progress = Cash / price);
		with the Elemental Altar owned and Cash >= the rebirth cost (or nothing left to buy):
		{ kind = "rebirth", progress = Cash, target = cost }.
]]

local Ctx = require(script.Parent.Ctx)

local Kit = Ctx.Kit
local Config = Ctx.Config

local Goals = {}

function Goals.next(P: any): any
	local bal = Kit.Currency.balance(P.h)
	local best: any = nil
	for _, id in Ctx.sys.Pads.visible(P) do
		local def = Config.PadById[id]
		if best == nil or def.price < best.price then
			best = def
		end
	end
	local g = Ctx.data(P.h)
	if g and g.pads.area5 then
		local cost = Kit.Prestige.cost(Kit.Prestige.level(P.h)) or 0
		-- QA m-2: Rebirth is the goal once it is affordable, even with pads left
		if not best or bal >= cost then
			return { kind = "rebirth", id = "rebirth", progress = math.min(bal, cost), target = cost }
		end
	end
	if not best then
		return { kind = "none", progress = 0, target = 0 }
	end
	local kind = if best.price <= bal then "buy" elseif best.area then "area" else "save"
	return { kind = kind, id = best.id, progress = math.min(bal, best.price), target = best.price }
end

return Goals
