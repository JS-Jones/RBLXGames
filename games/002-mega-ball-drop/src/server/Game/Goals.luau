--!strict
--[[
	Game/Goals: the NextGoal line and the Daily counters (owner: gameplay-engineer; contract §2, §4.2, gdd §10).
	Goals.count(P, stat, amount, mode?)   Kit Daily.count when the kit's daily is on (stats: drops, pegs, rings, deep
	                                      (mode "max": rings on one ball), fever, afk, topfloor); rev 8: a quest the kit
	                                      completes gets a top-up to Goals.Quest[stat] x avg (GameEvent QuestTopUp)
	Goals.onSlam(P, d)                    drops, pegs, rings, deep, topfloor from a slammed drop
	Goals.goal(h): Goal                   GameState.goal: an AFFORDABLE Supersize first (QA-15), then the gdd order: an affordable upgrade -> the next floor
	                                      (Speed) -> the next ability (Tickets) -> Supersize (Tickets) -> Best Drop.
	                                      Goal = { kind = "Upgrade" | "Floor" | "Ability" | "Supersize" | "Best", id?,
	                                      progress, target }
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ctx = require(script.Parent.Ctx)
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Formula = require(Shared.Formula)

local Goals = {}

local function doneSet(h: any): { [string]: boolean }
	local out = {}
	for _, c in Ctx.Kit.Daily.view(h).challenges or {} do
		if c.done then
			out[c.id] = true
		end
	end
	return out
end

function Goals.count(p: any, stat: string, amount: number, mode: string?)
	local D = Ctx.Kit.Daily
	if amount > 0 and D.enabled() and p.ready then
		local before = doneSet(p.h)
		D.count(p.h, stat, amount, mode)
		-- rev 8: a quest the kit just paid (its fixed reward) gets the game's top-up to Goals.Quest[stat] x avg
		for _, c in D.view(p.h).challenges or {} do
			if c.done and not before[c.id] then
				local k = Config.Goals.Quest[c.stat]
				local top = if k then math.floor(k * Ctx.sys.Milestones.avg(p.h)) - c.reward else 0
				if top > 0 then
					Ctx.credit(p.h, top, "quest")
					Ctx.event(p.h, "QuestTopUp", { id = c.id, amount = top, total = top + c.reward })
				end
			end
		end
	end
end

function Goals.onSlam(p: any, d: any)
	Goals.count(p, "drops", 1)
	Goals.count(p, "pegs", d.hits)
	Goals.count(p, "rings", d.rings)
	local deep = 0
	for _, m in d.msgs do
		deep = math.max(deep, m.rings)
	end
	Goals.count(p, "deep", deep, "max")
	if d.floor >= Ctx.sys.Training.topFloor(p) then
		Goals.count(p, "topfloor", 1)
	end
end

function Goals.goal(h: any): { [string]: any }
	local d = Ctx.data(h)
	local K = Ctx.Kit
	local balance = K.Currency.balance(h)
	if not d then
		return { kind = "Best", progress = 0, target = 1 }
	end
	-- QA-15: an affordable Supersize comes FIRST (cheap upgrades would hide it forever)
	local ssCost = Formula.supersizeCost(d.supersize or 0)
	if balance >= ssCost then
		return { kind = "Supersize", progress = balance, target = ssCost }
	end
	local best: { [string]: any }? = nil
	for _, id in Config.Upgrades.Order do
		local c = Formula.cost(id, d.upgrades[id] or 1)
		if c and c <= balance and (best == nil or c < best.target) then
			best = { kind = "Upgrade", id = id, progress = balance, target = c }
		end
	end
	if best then
		return best
	end
	local top = Ctx.sys.Floors.owned(h)
	if top < Config.FloorCount then
		return { kind = "Floor", id = tostring(top + 1), progress = balance, target = Config.Floors[top + 1].Cost }
	end
	local Shop = K.Shop
	if Shop.enabled() then
		local cheapest: any = nil
		for _, item in Shop.catalog() do
			if item.kind == "ability" and not Shop.owns(h, item.id) and (cheapest == nil or item.price < cheapest.price) then
				cheapest = item
			end
		end
		if cheapest then
			return { kind = "Ability", id = cheapest.id, progress = balance, target = cheapest.price }
		end
	end
	local S = d.supersize or 0
	local cost = Formula.supersizeCost(S)
	if balance < cost and not Formula.supersizeMaxed(S) then
		return { kind = "Supersize", progress = balance, target = cost }
	end
	return { kind = "Best", progress = 0, target = K.Score.best(h) + 1 }
end

return Goals
