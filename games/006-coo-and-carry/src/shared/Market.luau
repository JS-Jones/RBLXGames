--!strict
--[[
	Shared/Market: PURE price math (contract §5.2; gdd §5). The server charges and pays with it, the client quotes
	and points the gold compass with it, from the same replicated integer levels (workspace Pile_<Good>,
	Bubble_<Town>_<Good>), so a quote on screen is what the server charges.

	Market.makes(town): GoodId?            the town's own good (its pile)
	Market.wants(town): { GoodId }         the goods its chute buys        Market.wanted(town, g): boolean
	Market.pairs(): { { town, good } }     every (town, wanted good) pair (Market Flash candidates)
	Market.sellBase(town, g): number?      V, or V x FarPremium for a far buyer (> FarDistance from the maker); nil = unwanted
	Market.buyPrice(g, level): number      round(B x (1.5 - 0.7 x floor(level) / pileMax)), >= MinPrice
	Market.sellPrice(town, g, level): number   round(V' x (0.5 + 0.7 x floor(level) / bubbleMax)), >= MinPrice
	Market.unitPay(town, g, level, flash, npc): number   one unit down the chute: x Flash.Mult on flash units,
	                                       x Loose.NpcSellMult for NPC-tagged units (>= MinPrice)
	Market.quoteBuy(g, level, n, room, coins?): (k, cost, prices)   up to n units; the first `room` units move the
	                                       level (the shared cap), the rest trade at the level reached; stops at
	                                       level < 1 (SOLD OUT) or when `coins` runs out
	Market.quoteSell(town, cargo, level, room, flashW?): (units, pay)   what this chute pays for the cargo now, top
	                                       stack first (level/room = { [g]: n }; flashW = { [g]: weight left at x2 })
	Market.bestBuyer(cargo, bubbles, flash?): (town?, pay)   bubbles = { [town]: { [g]: level } },
	                                       flash = { town, good, weight } (weight left at x2): the gold compass target
]]
local Config = require(script.Parent.Config)
local Sky = require(script.Parent.Sky)

local G = Config.Goods :: any

local Market = {}

local function good(g: string): any
	local d = G[g]
	return if type(d) == "table" and d.B ~= nil then d else nil
end

function Market.makes(town: string): string?
	for _, g in G.Order do
		if G[g].town == town then
			return g
		end
	end
	return nil
end

function Market.wants(town: string): { string }
	local out = {}
	for _, g in G.Order do
		if table.find(G[g].wants, town) then
			table.insert(out, g)
		end
	end
	return out
end

function Market.wanted(town: string, g: string): boolean
	local d = good(g)
	return d ~= nil and table.find(d.wants, town) ~= nil
end

function Market.pairs(): { { town: string, good: string } }
	local out = {}
	for _, town in Config.World.TownOrder do
		for _, g in Market.wants(town) do
			table.insert(out, { town = town, good = g })
		end
	end
	return out
end

local baseCache: { [string]: number } = {}

function Market.sellBase(town: string, g: string): number?
	if not Market.wanted(town, g) then
		return nil
	end
	local key = town .. "/" .. g
	local cached = baseCache[key]
	if cached then
		return cached
	end
	local d = good(g)
	local a, b = Sky.center(d.town), Sky.center(town)
	local far = false
	if a and b then
		far = (Vector3.new(a.X, 0, a.Z) - Vector3.new(b.X, 0, b.Z)).Magnitude > G.FarDistance
	end
	local v = d.V * (if far then G.FarPremium else 1)
	baseCache[key] = v
	return v
end

local function lvl(x: number): number
	return math.max(0, math.floor(x + 1e-9))
end

function Market.buyPrice(g: string, level: number): number
	local d = good(g)
	return math.max(G.MinPrice, math.round(d.B * (G.BuyMult[1] - G.BuyMult[2] * lvl(level) / d.pileMax)))
end

function Market.unitPay(town: string, g: string, level: number, flash: boolean, npc: boolean): number
	local d = good(g)
	local v = Market.sellBase(town, g) or 0
	local p = v * (G.SellMult[1] + G.SellMult[2] * lvl(level) / d.bubbleMax)
	if flash then
		p *= Config.Flash.Mult
	end
	if npc then
		p *= Config.Loose.NpcSellMult
	end
	return math.max(G.MinPrice, math.round(p))
end

function Market.sellPrice(town: string, g: string, level: number): number
	return Market.unitPay(town, g, level, false, false)
end

function Market.quoteBuy(g: string, level: number, n: number, room: number, coins: number?): (number, number, { number })
	local prices = {}
	local cost, k = 0, 0
	local l = level
	local budget = coins or math.huge
	while k < n and l >= 1 do
		local p = Market.buyPrice(g, l)
		if cost + p > budget then
			break
		end
		cost += p
		k += 1
		table.insert(prices, p)
		if k <= room then
			l -= 1
		end
	end
	return k, cost, prices
end

function Market.quoteSell(town: string, cargo: { any }, level: { [string]: number }, room: { [string]: number }, flashW: { [string]: number }?): (number, number)
	local units, pay = 0, 0
	local l = table.clone(level)
	local r = table.clone(room)
	local fw = if flashW then table.clone(flashW) else {}
	for i = #cargo, 1, -1 do
		local s = cargo[i]
		if Market.wanted(town, s.g) then
			for _ = 1, s.n do
				if (l[s.g] or 0) < 1 then
					break
				end
				local w = G[s.g].weight
				local flash = (fw[s.g] or 0) >= w
				if flash then
					fw[s.g] -= w
				end
				pay += Market.unitPay(town, s.g, l[s.g], flash, s.npc == true)
				units += 1
				if (r[s.g] or 0) > 0 then
					r[s.g] -= 1
					l[s.g] -= 1
				end
			end
		end
	end
	return units, pay
end

function Market.bestBuyer(cargo: { any }, bubbles: { [string]: { [string]: number } }, flash: { town: string, good: string, weight: number }?): (string?, number)
	local best, bestPay = nil, 0
	for _, town in Config.World.TownOrder do
		local level = bubbles[town] or {}
		local room = {}
		for g in level do
			room[g] = G.ImpactCap
		end
		local fw = {}
		if flash and flash.town == town then
			fw[flash.good] = flash.weight
		end
		local _, pay = Market.quoteSell(town, cargo, level, room, fw)
		if pay > bestPay then
			best, bestPay = town, pay
		end
	end
	return best, bestPay
end

return Market
