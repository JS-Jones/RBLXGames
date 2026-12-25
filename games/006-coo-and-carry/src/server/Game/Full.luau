--!strict
--[[
	Game/Full: FULL DELIVERY (decision 42). Deliver a letter in a town and sell goods that town wants on the same visit
	(either order, within Full.Window s, without leaving the town) and that letter's postage + tip pay x Full.Mult
	(the extra = (Mult - 1) x (postage + tip)). At least Full.MinWeight weight of wanted goods must sell in the window;
	parcel goods handed over with a letter count as goods, and a parcel letter delivered with ALL its goods is a Full
	Delivery by itself (decision 49). Each letter pays it at most once.
	A visit = the time a bird stays inside a town's area (its Safe Roof + Full.Margin, so the outlying sills belong to
	their town); leaving it (or entering another town) starts a new visit.
	Letter first: the extra pays when enough goods have sold (Pay reason "full", line "Full"). Goods first: Mail adds
	the "Full" line to the letter's own pay. Either way: own GameEvent fullDelivery { uid, to, town, coins }.

	Full.onLetter(h, letter, base, parcelWeight, parcelDone?): number   from Mail.deliver: the extra to add now (0 =
	                                                     pending / none); parcelDone = every parcel unit delivered
	Full.onSale(h, town, weight)                         from Market's chute (sales and Big Order units)
	Full.step(now)   Full.forget(h)   Full.reset()   Full.visit(h): Visit?   (tests)
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Sky = require(ReplicatedStorage.Shared.Sky)

local Ctx = require(script.Parent.Ctx)
local Actors = require(script.Parent.Actors)
local Pay = require(script.Parent.Pay)

local FC = Config.Full

type Pend = { uid: number, to: string, town: string, base: number, t: number, paid: boolean }
export type Visit = { town: string, sales: { { t: number, w: number } }, letters: { Pend } }

local Full = {}

local visits: { [number]: Visit } = {}
local acc = 0

-- the town whose area (Safe Roof + Margin) holds pos
local function area(pos: Vector3): string?
	for _, id in Config.World.TownOrder do
		local c = Sky.center(id)
		local t = (Config.World.Towns :: any)[id]
		if c and t then
			local r = t.safe + FC.Margin
			local dx, dz = pos.X - c.X, pos.Z - c.Z
			if dx * dx + dz * dz <= r * r then
				return id
			end
		end
	end
	return nil
end

-- the bird's current visit (a new one when it changed town or left)
local function refresh(h: any): Visit?
	local pos = Actors.pos(h)
	local town = if pos then area(pos) else nil
	local v = visits[h.id]
	if not town then
		visits[h.id] = nil
		return nil
	end
	if not v or v.town ~= town then
		v = { town = town, sales = {}, letters = {} }
		visits[h.id] = v
	end
	return v
end

local function weightNear(v: Visit, t: number): number
	local w = 0
	for _, s in v.sales do
		if math.abs(s.t - t) <= FC.Window then
			w += s.w
		end
	end
	return w
end

local function extra(base: number): number
	return math.floor(base * (FC.Mult - 1))
end

function Full.visit(h: any): Visit?
	return visits[h.id]
end

function Full.onLetter(h: any, l: any, base: number, parcelWeight: number, parcelDone: boolean?): number
	local now = Ctx.now()
	local v = refresh(h)
	if not v or v.town ~= l.town or base <= 0 then
		return 0
	end
	if parcelWeight > 0 then
		table.insert(v.sales, { t = now, w = parcelWeight })
	end
	local p: Pend = { uid = l.uid, to = l.to, town = l.town, base = base, t = now, paid = false }
	if parcelDone or weightNear(v, now) >= FC.MinWeight then
		p.paid = true
		table.insert(v.letters, p)
		local x = extra(base)
		if x > 0 then
			Ctx.emit(h, "fullDelivery", { uid = l.uid, to = l.to, town = l.town, coins = x })
		end
		return x
	end
	table.insert(v.letters, p)
	return 0
end

function Full.onSale(h: any, town: string, weight: number)
	local now = Ctx.now()
	local v = refresh(h)
	if not v or v.town ~= town then
		return
	end
	table.insert(v.sales, { t = now, w = weight })
	for _, p in v.letters do
		if not p.paid and now - p.t <= FC.Window and weightNear(v, p.t) >= FC.MinWeight then
			p.paid = true
			local x = extra(p.base)
			if x > 0 then
				Pay.credit(h, "full", { { key = "Full", amount = x } })
				Ctx.emit(h, "fullDelivery", { uid = p.uid, to = p.to, town = p.town, coins = x })
			end
		end
	end
end

function Full.step(_now: number, dt: number)
	acc += dt
	if acc < 0.25 then
		return
	end
	acc = 0
	local now = Ctx.now()
	for _, h in Ctx.handles() do
		local v = refresh(h)
		if v then
			-- drop what can no longer pair
			for i = #v.sales, 1, -1 do
				if now - v.sales[i].t > 2 * FC.Window then
					table.remove(v.sales, i)
				end
			end
			for i = #v.letters, 1, -1 do
				if now - v.letters[i].t > FC.Window then
					table.remove(v.letters, i)
				end
			end
		end
	end
end

function Full.forget(h: any)
	visits[h.id] = nil
end

function Full.reset()
	table.clear(visits)
	acc = 0
end

return Full
