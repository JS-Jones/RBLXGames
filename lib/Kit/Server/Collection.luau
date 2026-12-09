--!strict
--[[
	Kit.Server.Collection: collectibles with rarity tiers and odds, a found/total count and N equip slots
	(companions, pets, badges...). Saved in the Store blob: coll.found[id] = times found, coll.equipped = { id | "" }.

	Collection.Start({ tiers = { { id, odds, dupeCoins? } }, items = { { id, tier, name?, look? } }, slots = 2,
	                   onEquip = fn(h, ids)? })
		tiers in rarity order (most common first); odds are relative weights. dupeCoins pays a duplicate.
	Collection.enabled(): boolean   Collection.catalog(): { tiers, items, slots }   Collection.slots(): number
	Collection.roll(rng: Random, minTier?): Item     a tier by odds, then a uniform item in it (empty tiers fall back)
	Collection.grant(h, id): (boolean, number)       isNew, dupe coins paid; sends KitEvent Found
	Collection.has(h, id): boolean   Collection.found(h): (found, total)
	Collection.equip(h, slot, id): (boolean, reason?)   id "" empties the slot; reasons "slot" (over the limit / not
	                                                    an integer), "unknown", "notFound", "dupe"
	Collection.equipped(h): { string }               always exactly `slots` entries ("" = empty)
	Collection.view(h): { found = { [id]: count }, equipped, foundCount, total, slots }
]]
local Handles = require(script.Parent.Handles)
local Store = require(script.Parent.Store)
local Hooks = require(script.Parent.Hooks)
local Net = require(script.Parent.Net)
local Rarity = require(script.Parent.Rarity)
local Currency = require(script.Parent.Currency)
local Protocol = require(script.Parent.Parent.Shared.Protocol)

type Handle = Handles.Handle

local Collection = {}

export type Tier = { id: string, odds: number, dupeCoins: number?, color: Color3? }
export type Item = { id: string, tier: string, name: string?, look: { [string]: any }? }
type Settings = { tiers: { Tier }, items: { Item }, slots: number?, onEquip: ((Handle, { string }) -> ())? }

local S: Settings? = nil
local byId: { [string]: Item } = {}
local tierIndex: { [string]: number } = {}
local byTier: { [number]: { Item } } = {}

function Collection.Start(settings: Settings)
	S = settings
	table.clear(byId)
	table.clear(tierIndex)
	table.clear(byTier)
	for i, t in settings.tiers do
		tierIndex[t.id] = i
		byTier[i] = {}
	end
	for _, item in settings.items do
		local ti = tierIndex[item.tier]
		assert(ti, "Kit.Collection: unknown tier for " .. tostring(item.id))
		byId[item.id] = item
		table.insert(byTier[ti], item)
	end
end

function Collection.enabled(): boolean
	return S ~= nil
end

function Collection.slots(): number
	local s = S
	return if s then s.slots or 2 else 0
end

function Collection.catalog(): { [string]: any }
	local s = S
	if not s then
		return { tiers = {}, items = {}, slots = 0 }
	end
	return { tiers = s.tiers, items = s.items, slots = Collection.slots() }
end

function Collection.roll(rng: Random, minTier: number?): Item
	local s = S
	assert(s and #s.items > 0, "Kit.Collection.roll: no items")
	local ti = Rarity.roll(rng, s.tiers, minTier)
	for i = ti, 1, -1 do
		local pick = Rarity.pick(rng, byTier[i])
		if pick then
			return pick
		end
	end
	return s.items[1]
end

function Collection.has(h: Handle, id: string): boolean
	local d = Store.get(h)
	return d ~= nil and (d.coll.found[id] or 0) > 0
end

function Collection.found(h: Handle): (number, number)
	local s = S
	local total = if s then #s.items else 0
	local d = Store.get(h)
	local n = 0
	if d then
		for id, c in d.coll.found do
			if byId[id] and type(c) == "number" and c > 0 then
				n += 1
			end
		end
	end
	return n, total
end

function Collection.grant(h: Handle, id: string): (boolean, number)
	local s = S
	local item = byId[id]
	if not s or not item then
		return false, 0
	end
	local isNew = false
	local ok = Store.update(h, function(d)
		local c = d.coll.found[id] or 0
		isNew = c == 0
		d.coll.found[id] = c + 1
	end)
	if not ok then
		return false, 0
	end
	local coins = 0
	if not isNew then
		local tier = s.tiers[tierIndex[item.tier]]
		coins = tier.dupeCoins or 0
		if coins > 0 then
			Currency.credit(h, coins, "Duplicate")
		end
	end
	local found, total = Collection.found(h)
	Handles.setAttr(h, Protocol.Attr.Found, found)
	Net.send(h, Protocol.Events.Found, {
		id = id,
		tier = item.tier,
		isNew = isNew,
		coins = coins,
		found = found,
		total = total,
	})
	Hooks.fire("Dirty", h)
	return isNew, coins
end

function Collection.equipped(h: Handle): { string }
	local out = {}
	local d = Store.get(h)
	for i = 1, Collection.slots() do
		local v = if d then d.coll.equipped[i] else nil
		out[i] = if type(v) == "string" and byId[v] then v else ""
	end
	return out
end

function Collection.equip(h: Handle, slot: number, id: string): (boolean, string?)
	local s = S
	if not s then
		return false, "unknown"
	end
	if type(slot) ~= "number" or slot % 1 ~= 0 or slot < 1 or slot > Collection.slots() then
		return false, "slot"
	end
	if type(id) ~= "string" then
		return false, "unknown"
	end
	local cur = Collection.equipped(h)
	if id ~= "" then
		if not byId[id] then
			return false, "unknown"
		end
		if not Collection.has(h, id) then
			return false, "notFound"
		end
		for i, v in cur do
			if v == id and i ~= slot then
				return false, "dupe"
			end
		end
	end
	cur[slot] = id
	Store.update(h, function(d)
		d.coll.equipped = cur
	end)
	if s.onEquip and not h.fake then
		local ok, err = pcall(s.onEquip, h, cur)
		if not ok then
			warn("[Kit.Collection] onEquip error: " .. tostring(err))
		end
	end
	Hooks.fire("Dirty", h)
	return true, nil
end

function Collection.view(h: Handle): { [string]: any }
	local d = Store.get(h)
	local found = {}
	if d then
		for id, c in d.coll.found do
			if byId[id] and type(c) == "number" and c > 0 then
				found[id] = c
			end
		end
	end
	local n, total = Collection.found(h)
	return { found = found, equipped = Collection.equipped(h), foundCount = n, total = total, slots = Collection.slots() }
end

function Collection.publish(h: Handle)
	local n = Collection.found(h)
	Handles.setAttr(h, Protocol.Attr.Found, n)
end

return Collection
