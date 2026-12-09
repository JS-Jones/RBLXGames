--!strict
--[[
	Kit.Server.NextGoal: always exactly ONE "next goal" for the results screen (never empty).
	NextGoal.Start({ sources = { fn(h, ctx) -> Goal? }? })   game sources run first, in order
	NextGoal.pick(h, ctx): Goal     ctx = { score = this round's score }
	Goal = { kind, id?, progress, target }  kinds, in default order:
		"BuyNow"    an unowned shop item you can afford now (the cheapest)     progress = coins, target = price
		"Challenge" today's unfinished challenge closest to done              progress/target of the challenge
		"Save"      the cheapest unowned shop item                            progress = coins, target = price
		"Collect"   find the rest of the collection                           progress = found, target = total
		"Best"      beat your best score                                      progress = round score, target = best + 1
		"Play"      the fallback: play another round                          progress 0, target 1
	The UI words each kind with Content.NextGoal[kind] (ids resolve to names through the catalog).
]]
local Handles = require(script.Parent.Handles)
local Shop = require(script.Parent.Shop)
local Collection = require(script.Parent.Collection)
local Currency = require(script.Parent.Currency)
local Daily = require(script.Parent.Daily)
local Score = require(script.Parent.Score)

type Handle = Handles.Handle

local NextGoal = {}

export type Goal = { kind: string, id: string?, progress: number, target: number }
type Source = (Handle, { [string]: any }) -> Goal?

local sources: { Source } = {}

function NextGoal.Start(settings: { sources: { Source }? }?)
	sources = if settings and settings.sources then settings.sources else {}
end

local function cheapestUnowned(h: Handle, maxPrice: number?): Shop.Item?
	local best: Shop.Item? = nil
	for _, item in Shop.catalog() do
		if not Shop.owns(h, item.id) and (maxPrice == nil or item.price <= maxPrice) then
			if best == nil or item.price < best.price then
				best = item
			end
		end
	end
	return best
end

local function valid(g: any): boolean
	return type(g) == "table" and type(g.kind) == "string" and type(g.progress) == "number" and type(g.target) == "number"
end

function NextGoal.pick(h: Handle, ctx: { [string]: any }?): Goal
	local c = ctx or {}
	for _, src in sources do
		local ok, g = pcall(src, h, c)
		if ok and valid(g) then
			return g :: Goal
		end
	end
	local coins = Currency.balance(h)
	if Shop.enabled() then
		local item = cheapestUnowned(h, coins)
		if item then
			return { kind = "BuyNow", id = item.id, progress = coins, target = item.price }
		end
	end
	if Daily.enabled() then
		local bestC, bestFrac = nil, -1
		for _, ch in Daily.view(h).challenges do
			if not ch.done then
				local frac = ch.progress / math.max(1, ch.target)
				if frac > bestFrac then
					bestC, bestFrac = ch, frac
				end
			end
		end
		if bestC then
			return { kind = "Challenge", id = bestC.id, progress = bestC.progress, target = bestC.target }
		end
	end
	if Shop.enabled() then
		local item = cheapestUnowned(h, nil)
		if item then
			return { kind = "Save", id = item.id, progress = coins, target = item.price }
		end
	end
	if Collection.enabled() then
		local found, total = Collection.found(h)
		if found < total then
			return { kind = "Collect", progress = found, target = total }
		end
	end
	local best = Score.best(h)
	if best > 0 then
		return { kind = "Best", progress = math.min(c.score or 0, best), target = best + 1 }
	end
	return { kind = "Play", progress = 0, target = 1 }
end

return NextGoal
