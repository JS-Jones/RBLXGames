--!strict
--[[
	UI/TradeMath: PURE trading helpers for the HUD (no services, no Instances). Every quote uses Shared/Market, the
	same code the server charges with, over the replicated integer levels. Attribute reads are injected
	(`get(name)` = workspace:GetAttribute), so QA can test it headlessly with a table.

	TradeMath.levels(get): { piles: { [g]: n }, bubbles: { [town]: { [g]: n } } }   from Pile_<G> / Bubble_<T>_<G>
	TradeMath.cargo(tower, load): Cargo       the satchel rebuilt from the public Tower string + Load (the client has
	                                          no private cargo): crates -> units of each stack, trimmed to Load
	TradeMath.flash(get, now): { town, good, left, id }?   the running Market Flash (left = seconds)
	TradeMath.stall(town, get, coins, load, cap): Stall   the stall panel's numbers:
		{ good, each, fillN, fillCost, reason: "full" | "soldout" | "funds" | nil, pile: 0..1 }
	TradeMath.best(get, cargo, now, flashW?): (town?, pay)   the gold compass target (Market.bestBuyer)
	TradeMath.chute(town, get, cargo, now, flashW?): (units, pay, firstGood?)   what this chute takes now
	TradeMath.clock(secs): string             "0:42", "2:05"
	TradeMath.upgrades(tiers, coins): { Offer }   the next tier of each ladder:
		Offer = { kind, id ("satchel3"), tier, price, afford: boolean, maxed: boolean }
	TradeMath.town(pad): (town?, kind?)       "Crumbsby.Stall" -> ("Crumbsby", "Stall"); "Roost.Counter" -> ("Roost", "Counter")
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config") :: any) :: any
local Market = require(Shared:WaitForChild("Market") :: any) :: any

local G = Config.Goods

local TradeMath = {}

type Get = (string) -> any

local function int(v: any): number
	return if type(v) == "number" and v == v then math.max(0, math.floor(v)) else 0
end

function TradeMath.levels(get: Get): { piles: { [string]: number }, bubbles: { [string]: { [string]: number } } }
	local piles, bubbles = {}, {}
	for _, g in G.Order do
		piles[g] = int(get("Pile_" .. g))
	end
	for _, town in Config.World.TownOrder do
		local b = {}
		for _, g in Market.wants(town) do
			local v = get("Bubble_" .. town .. "_" .. g)
			b[g] = if v == nil then G[g].bubbleMax else int(v)
		end
		bubbles[town] = b
	end
	return { piles = piles, bubbles = bubbles }
end

function TradeMath.cargo(tower: any, load: number): { { g: string, n: number, npc: boolean } }
	local out: { { g: string, n: number, npc: boolean, w: number, crates: number } } = {}
	if type(tower) ~= "string" then
		return {}
	end
	local map: { [string]: string } = {}
	for _, g in G.Order do
		map[string.upper(G[g].code)] = g
	end
	local per = Config.Tower.WeightPerCrate
	for i = 1, #tower do
		local ch = string.sub(tower, i, i)
		local g = map[string.upper(ch)]
		if g then
			local npc = ch ~= string.upper(ch)
			local top = out[#out]
			if top and top.g == g and top.npc == npc then
				top.crates += 1
			else
				table.insert(out, { g = g, n = 0, npc = npc, w = 0, crates = 1 })
			end
		end
	end
	-- a stack of k crates weighs more than (k - 1) x per and at most k x per (Cargo.encode: ceil(weight / per)),
	-- so its units lie in [nMin, nMax]; start at nMax and trim the excess over Load from the top down
	local res = {}
	local total = 0
	for _, s in out do
		local w = G[s.g].weight
		s.w = w
		s.n = math.max(1, math.floor(s.crates * per / w))
		total += s.n * w
	end
	local excess = total - math.max(0, load)
	for i = #out, 1, -1 do
		if excess <= 0 then
			break
		end
		local s = out[i]
		local nMin = math.max(1, math.floor((s.crates - 1) * per / s.w) + 1)
		local cut = math.min(s.n - nMin, math.ceil(excess / s.w))
		if cut > 0 then
			s.n -= cut
			excess -= cut * s.w
		end
	end
	if excess < 0 and #out > 0 then
		out[1].n += math.floor(-excess / out[1].w) -- crates above MaxCrates hide at the bottom
	end
	for _, s in out do
		table.insert(res, { g = s.g, n = s.n, npc = s.npc })
	end
	return res
end

function TradeMath.flash(get: Get, now: number): { town: string, good: string, left: number, id: number }?
	local town, good, untilT = get("FlashTown"), get("FlashGood"), get("FlashUntil")
	if type(town) == "string" and town ~= "" and type(good) == "string" and good ~= "" and type(untilT) == "number" and untilT > now then
		return { town = town, good = good, left = untilT - now, id = int(get("FlashId")) }
	end
	return nil
end

function TradeMath.stall(town: string, get: Get, coins: number, load: number, cap: number): { [string]: any }
	local g = Market.makes(town)
	if not g then
		return { reason = "none" }
	end
	local level = int(get("Pile_" .. g))
	local w = G[g].weight
	local roomUnits = math.max(0, math.floor((cap - load) / w))
	local each = Market.buyPrice(g, level)
	local k, cost = Market.quoteBuy(g, level, roomUnits, G.ImpactCap, coins)
	local reason: string? = nil
	if roomUnits <= 0 then
		reason = "full"
	elseif level < 1 then
		reason = "soldout"
	elseif k <= 0 then
		reason = "funds"
	end
	return { good = g, each = each, fillN = k, fillCost = cost, reason = reason, pile = math.clamp(level / G[g].pileMax, 0, 1) }
end

local function flashArg(get: Get, now: number, flashW: number?): { town: string, good: string, weight: number }?
	local f = TradeMath.flash(get, now)
	if not f then
		return nil
	end
	return { town = f.town, good = f.good, weight = flashW or Config.Flash.CapWeight }
end

function TradeMath.best(get: Get, cargo: { any }, now: number, flashW: number?): (string?, number)
	if #cargo == 0 then
		return nil, 0
	end
	return Market.bestBuyer(cargo, TradeMath.levels(get).bubbles, flashArg(get, now, flashW))
end

function TradeMath.chute(town: string, get: Get, cargo: { any }, now: number, flashW: number?): (number, number, string?)
	local lv = TradeMath.levels(get).bubbles[town] or {}
	local room = {}
	for g in lv do
		room[g] = G.ImpactCap
	end
	local fw = {}
	local f = flashArg(get, now, flashW)
	if f and f.town == town then
		fw[f.good] = f.weight
	end
	local units, pay = Market.quoteSell(town, cargo, lv, room, fw)
	local top = cargo[#cargo]
	return units, pay, if top then top.g else nil
end

function TradeMath.clock(secs: number): string
	local s = math.max(0, math.ceil(secs))
	return string.format("%d:%02d", s // 60, s % 60)
end

function TradeMath.upgrades(tiers: { [string]: number }, coins: number): { { [string]: any } }
	local out = {}
	for _, kind in { "satchel", "wings", "roost" } do
		local ladder = if kind == "satchel" then Config.Satchel elseif kind == "wings" then Config.Wings else Config.Roost
		local cur = math.clamp(tiers[kind] or 1, 1, #ladder)
		local nextT = cur + 1
		if nextT > #ladder then
			table.insert(out, { kind = kind, id = "", tier = cur, price = 0, afford = false, maxed = true })
		else
			local price = ladder[nextT].cost
			table.insert(out, { kind = kind, id = kind .. nextT, tier = nextT, price = price, afford = coins >= price, maxed = false })
		end
	end
	return out
end

function TradeMath.town(pad: any): (string?, string?)
	if type(pad) ~= "string" or pad == "" then
		return nil, nil
	end
	local t, k = string.match(pad, "^(%w+)%.(%w+)$")
	return t, k
end

return TradeMath
