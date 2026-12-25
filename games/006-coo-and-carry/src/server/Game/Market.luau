--!strict
--[[
	Game/Market: the live shared market (contract §5.2; gdd §5). Piles (one per good, at its maker town) and want
	bubbles (per town per wanted good) are floats that regrow linearly (Goods.PileRefill / BubbleRefill to max) and
	are priced at their integer level (Shared/Market), replicated as workspace attrs Pile_<Good> and
	Bubble_<Town>_<Good> (ints, at most Net.PriceHz, only on change). Shared cap: one player moves a pile or bubble by
	at most Goods.ImpactCap units per rolling ImpactWindow; over the cap units trade at the current level without
	moving it (M1; personal impact is 4B).

	BUY:  Market.buy(h, n): (ok, reason | { good, n, cost })   PerchAt "<Town>.Stall"; n = 0 = FILL. Reasons "perch",
	      "full", "soldout", "funds", "bad". Own GameEvent "bought" { good, n, cost, prices }.
	SELL: automatic while PerchAt is "<Town>.Chute": one unit per Goods.ChuteStep, top stack first, only wanted goods
	      whose bubble >= 1 (Flash x2 on the player's first Flash.CapWeight weight, NPC-tagged x NpcSellMult). Own
	      GameEvent "sold" { good, coins, total, left } per unit and "soldDone" { units, total } when it stops.
	      A running Big Order at that town takes its good first (Orders.takeUnit; G5).
	Market.Start()  Market.reset()  Market.step(now, dt)  Market.publish(force?)
	Market.levels(): { piles = { [g]: n }, bubbles = { [town]: { [g]: n } } }   (floats)
	Market.setPile(g, n)  Market.setBubble(town, g, n)   Market.room(h, key): number   Market.forget(h)
	Market.flashLeft(h): number   weight left at x2 in the running flash
	Market.npcBuy(npc, town, maxUnits?): number   a Postbird FILLs at town's stall from the REAL pile (its purse, the shared cap)
	Market.npcSell(npc, town): (units, coins)   a Postbird sells every wanted unit into the real bubbles
	Market.note(h, town, g, n)     parcel units delivered count toward the shared cap there (gdd 7.2: no pump)
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Cargo = require(ReplicatedStorage.Shared.Cargo)
local M = require(ReplicatedStorage.Shared.Market)

local Ctx = require(script.Parent.Ctx)
local Birds = require(script.Parent.Birds)
local Pay = require(script.Parent.Pay)
local Orders = require(script.Parent.Orders)
local Full = require(script.Parent.Full)

local G = Config.Goods :: any

local Market = {}

local pile: { [string]: number } = {}
local bubble: { [string]: { [string]: number } } = {}
local moved: { [number]: { [string]: { { t: number, n: number } } } } = {}
local chute: { [number]: { pad: string, acc: number, units: number, total: number } } = {}
local flashUsed: { [number]: { id: number, w: number } } = {}
local pubAcc = 0

function Market.reset()
	table.clear(pile)
	table.clear(bubble)
	table.clear(moved)
	table.clear(chute)
	table.clear(flashUsed)
	for _, g in G.Order do
		pile[g] = G[g].pileMax
	end
	for _, town in Config.World.TownOrder do
		bubble[town] = {}
		for _, g in M.wants(town) do
			bubble[town][g] = G[g].bubbleMax
		end
	end
	Market.publish(true)
end

function Market.publish(force: boolean?)
	for g, v in pile do
		local k = "Pile_" .. g
		local n = math.floor(v + 1e-9)
		if force or workspace:GetAttribute(k) ~= n then
			workspace:SetAttribute(k, n)
		end
	end
	for town, t in bubble do
		for g, v in t do
			local k = "Bubble_" .. town .. "_" .. g
			local n = math.floor(v + 1e-9)
			if force or workspace:GetAttribute(k) ~= n then
				workspace:SetAttribute(k, n)
			end
		end
	end
end

function Market.levels(): { piles: { [string]: number }, bubbles: { [string]: { [string]: number } } }
	local b = {}
	for town, t in bubble do
		b[town] = table.clone(t)
	end
	return { piles = table.clone(pile), bubbles = b }
end

function Market.setPile(g: string, n: number)
	pile[g] = math.clamp(n, 0, G[g].pileMax)
	Market.publish(true)
end

function Market.setBubble(town: string, g: string, n: number)
	if bubble[town] and bubble[town][g] then
		bubble[town][g] = math.clamp(n, 0, G[g].bubbleMax)
		Market.publish(true)
	end
end

function Market.forget(h: any)
	moved[h.id] = nil
	chute[h.id] = nil
	flashUsed[h.id] = nil
end

-- the shared-cap room left for this player on a pile or bubble key
function Market.room(h: any, key: string): number
	local now = Ctx.now()
	local per = moved[h.id]
	local list = per and per[key]
	if not list then
		return G.ImpactCap
	end
	local used = 0
	for i = #list, 1, -1 do
		if list[i].t <= now - G.ImpactWindow then
			table.remove(list, i)
		else
			used += list[i].n
		end
	end
	return math.max(0, G.ImpactCap - used)
end

local function record(h: any, key: string, n: number)
	if n <= 0 then
		return
	end
	local per = moved[h.id]
	if not per then
		per = {}
		moved[h.id] = per
	end
	per[key] = per[key] or {}
	table.insert(per[key], { t = Ctx.now(), n = n })
end

function Market.note(h: any, town: string, g: string, n: number)
	local b = bubble[town]
	if b and b[g] ~= nil then
		record(h, "b:" .. town .. ":" .. g, math.floor(n))
	end
end

local function padTown(pad: any, kind: string): string?
	if type(pad) ~= "string" then
		return nil
	end
	local town, k = string.match(pad, "^(%a+)%.(%a+)$")
	if k == kind and town and Config.World.Towns[town] then
		return town
	end
	return nil
end

function Market.buy(h: any, n: number): (boolean, any)
	if type(n) ~= "number" or n ~= n or n < 0 or n > G.MaxBuy then
		return false, "bad"
	end
	local town = padTown(h.attrs.PerchAt, "Stall")
	if not town then
		return false, "perch"
	end
	local g = M.makes(town)
	if not g then
		return false, "bad"
	end
	local w = G[g].weight
	local c = Birds.cargo(h)
	local roomUnits = math.floor((Birds.cap(h) - Cargo.weight(c)) / w)
	if roomUnits < 1 then
		return false, "full"
	end
	local want = if n == 0 then roomUnits else math.min(n, roomUnits)
	if pile[g] < 1 then
		return false, "soldout"
	end
	local key = "p:" .. g
	local share = Market.room(h, key)
	local k, cost, prices = M.quoteBuy(g, pile[g], want, share, Pay.balance(h))
	if k < 1 then
		return false, "funds"
	end
	if not Pay.spend(h, cost) then
		return false, "funds"
	end
	local shared = math.min(k, share)
	pile[g] = math.max(0, pile[g] - shared)
	record(h, key, shared)
	Birds.setCargo(h, Cargo.add(c, g, k, false))
	Market.publish()
	local res = { good = g, n = k, cost = cost, prices = prices }
	Ctx.emit(h, "bought", res)
	return true, res
end

function Market.npcBuy(npc: any, town: string, maxUnits: number?): number
	local g = M.makes(town)
	if not g or (pile[g] or 0) < 1 then
		return 0
	end
	local w = G[g].weight
	local roomUnits = math.floor((npc.cap - Cargo.weight(npc.cargo)) / w)
	if maxUnits then
		roomUnits = math.min(roomUnits, maxUnits)
	end
	if roomUnits < 1 then
		return 0
	end
	local key = "p:" .. g
	local share = Market.room(npc, key)
	local k, cost = M.quoteBuy(g, pile[g], roomUnits, share, npc.coins)
	if k < 1 then
		return 0
	end
	local shared = math.min(k, share)
	pile[g] = math.max(0, pile[g] - shared)
	record(npc, key, shared)
	npc.coins -= cost
	npc.cargo = Cargo.add(npc.cargo, g, k, true)
	Market.publish()
	return k
end

function Market.npcSell(npc: any, town: string): (number, number)
	local units, coins = 0, 0
	local c = npc.cargo
	local b = bubble[town]
	if not b then
		return 0, 0
	end
	for i = #c, 1, -1 do
		local s = c[i]
		while s.n > 0 and b[s.g] ~= nil and b[s.g] >= 1 do
			coins += M.unitPay(town, s.g, b[s.g], false, false)
			local key = "b:" .. town .. ":" .. s.g
			if Market.room(npc, key) > 0 then
				b[s.g] = math.max(0, b[s.g] - 1)
				record(npc, key, 1)
			end
			s.n -= 1
			units += 1
		end
		if s.n <= 0 then
			table.remove(c, i)
		end
	end
	npc.coins += coins
	if units > 0 then
		Market.publish()
	end
	return units, coins
end

function Market.flashLeft(h: any): number
	local f = Orders.flash()
	if not f then
		return 0
	end
	local u = flashUsed[h.id]
	local used = if u and u.id == f.id then u.w else 0
	return math.max(0, Config.Flash.CapWeight - used)
end

-- sells one unit at this town's chute; nil when nothing more sells here
local function sellOne(h: any, town: string): (string?, number)
	local c = Birds.cargo(h)
	-- a running Big Order at this town takes its good first (2 x the sell base; the bubble isn't moved)
	local oi = Orders.orderStack(town, c)
	if oi then
		local s = c[oi]
		local coins = Orders.takeUnit(h, s.npc == true)
		if coins then
			s.n -= 1
			if s.n <= 0 then
				table.remove(c, oi)
			end
			Birds.setCargo(h, c)
			Pay.stat(h, "unitsSold", 1)
			Full.onSale(h, town, G[s.g].weight)
			return s.g, coins
		end
	end
	local f = Orders.flash()
	for i = #c, 1, -1 do
		local s = c[i]
		local b = bubble[town]
		if b and b[s.g] ~= nil and b[s.g] >= 1 then
			local w = G[s.g].weight
			local flash = f ~= nil and f.town == town and f.good == s.g and Market.flashLeft(h) >= w
			local coins = M.unitPay(town, s.g, b[s.g], flash, s.npc)
			local key = "b:" .. town .. ":" .. s.g
			if Market.room(h, key) > 0 then
				b[s.g] = math.max(0, b[s.g] - 1)
				record(h, key, 1)
			end
			if flash and f then
				local u = flashUsed[h.id]
				if not u or u.id ~= f.id then
					u = { id = f.id, w = 0 }
					flashUsed[h.id] = u
				end
				(u :: any).w += w
			end
			s.n -= 1
			if s.n <= 0 then
				table.remove(c, i)
			end
			Birds.setCargo(h, c)
			Pay.credit(h, "sale", { { key = if flash then "Flash" else "Sale", amount = coins } }, { silent = true })
			Pay.stat(h, "unitsSold", 1)
			Full.onSale(h, town, w)
			return s.g, coins
		end
	end
	return nil, 0
end

local function stepChutes(dt: number)
	for _, h in Ctx.handles() do
		local town = padTown(h.attrs.PerchAt, "Chute")
		local st = chute[h.id]
		if not town then
			if st then
				chute[h.id] = nil
				if st.units > 0 then
					Ctx.emit(h, "soldDone", { units = st.units, total = st.total })
				end
			end
			continue
		end
		if not st or st.pad ~= h.attrs.PerchAt then
			st = { pad = h.attrs.PerchAt, acc = G.ChuteStep, units = 0, total = 0 }
			chute[h.id] = st
		end
		local s = st :: any
		s.acc += dt
		while s.acc >= G.ChuteStep do
			s.acc -= G.ChuteStep
			local g, coins = sellOne(h, town)
			if not g then
				s.acc = 0
				if s.units > 0 then
					Ctx.emit(h, "soldDone", { units = s.units, total = s.total })
					s.units, s.total = 0, 0
				end
				break
			end
			s.units += 1
			s.total += coins
			Ctx.emit(h, "sold", { good = g, coins = coins, total = s.total, left = Cargo.units(Birds.cargo(h), g) })
		end
	end
end

function Market.step(_now: number, dt: number)
	for g, v in pile do
		local mx = G[g].pileMax
		if v < mx then
			pile[g] = math.min(mx, v + mx * dt / G.PileRefill)
		end
	end
	for _, t in bubble do
		for g, v in t do
			local mx = G[g].bubbleMax
			if v < mx then
				t[g] = math.min(mx, v + mx * dt / G.BubbleRefill)
			end
		end
	end
	stepChutes(dt)
	pubAcc += dt
	if pubAcc >= 1 / Config.Net.PriceHz then
		pubAcc = 0
		Market.publish()
	end
end

function Market.Start()
	Market.reset()
	table.insert(Orders.onFlash, function(f: any)
		if bubble[f.town] and bubble[f.town][f.good] then
			bubble[f.town][f.good] = G[f.good].bubbleMax
			Market.publish(true)
		end
	end)
end

return Market
