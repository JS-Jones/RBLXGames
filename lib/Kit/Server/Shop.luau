--!strict
--[[
	Kit.Server.Shop: skins, trails and abilities bought with the kit currency. Server validated, cosmetic or
	ability only, no Robux. Saved in the Store blob: shop.owned[id] = true, shop.equipped[kind] = id.

	Shop.Start({ items = { Item }, starter = { id }?, onEquip = fn(h, item?, kind)?, onAbility = fn(h, item) -> boolean?,
	             abilityNeedsRound = true, canBuy = fn(h, item) -> (boolean, reason?)?, onBuy = fn(h, item)? })
		K8: canBuy runs before the spend (false + reason refuses; nil = today's path); onBuy runs (pcall) after the
		owned write (both nil = byte-identical to before).
		Item = { id, kind = "skin" | "trail" | "ability", price, name?, look = { color?, color2?, material? }?,
		         cooldown? (abilities, s, default 15), duration? (abilities, s), pass? }
		pass (K6): a Kit.Robux pass key: the item is Robux-only (buy -> "pass"); the pass's `items` grant it.
		starter: owned (free) and equipped from the first join. onEquip runs for REAL players with a character
		(fakes skip characters); without it the kit's default look runs (skin = body colours, trail = a Trail).
		onAbility: the game's effect; return false to refuse (no cooldown spent).
	Shop.enabled(): boolean   Shop.catalog(): { Item }   Shop.item(id): Item?
	Shop.owns(h, id): boolean   Shop.equipped(h, kind): string?
	Shop.buy(h, id): (boolean, reason?)        reasons "unknown" | "owned" | "funds" | "loading" | "pass" | canBuy's reason
	Shop.equip(h, id): (boolean, reason?)      one per kind; "unknown" | "notOwned"
	Shop.unequip(h, kind): (boolean, reason?)
	Shop.useAbility(h, inRound): (boolean, reason?, readyAt?)   "none" | "cooldown" | "phase" | "blocked"
	Shop.apply(h)                              re-applies every equipped look (on CharacterAdded)
	Shop.onJoin(h)                             grants and equips the starters
	Shop.view(h): { owned = { id }, equipped = { skin?, trail?, ability? }, abilityReadyAt }
	Shop.defaultLook(h, item?, kind)           the built-in look (exposed for games that extend it)
]]
local Handles = require(script.Parent.Handles)
local Store = require(script.Parent.Store)
local Hooks = require(script.Parent.Hooks)
local RateLimit = require(script.Parent.RateLimit)
local Clock = require(script.Parent.Clock)
local Currency = require(script.Parent.Currency)
local Protocol = require(script.Parent.Parent.Shared.Protocol)

type Handle = Handles.Handle

local Shop = {}

export type Item = {
	id: string,
	kind: string,
	price: number,
	name: string?,
	look: { [string]: any }?,
	cooldown: number?,
	duration: number?,
	pass: string?,
}
type Settings = {
	items: { Item },
	starter: { string }?,
	onEquip: ((Handle, Item?, string) -> ())?,
	onAbility: ((Handle, Item) -> boolean?)?,
	abilityNeedsRound: boolean?,
	kinds: { string }?, -- extra item kinds a game adds (e.g. 002's "shape"); equip / unequip work like skin and trail
	canBuy: ((Handle, Item) -> (boolean, string?))?, -- K8: runs before the spend; false + reason refuses (e.g. a tier ladder)
	onBuy: ((Handle, Item) -> ())?, -- K8: runs (pcall) after the owned write
}

local BASE_KINDS = { "skin", "trail", "ability" }
local KINDS: { [string]: boolean } = { skin = true, trail = true, ability = true }
local S: Settings? = nil
local byId: { [string]: Item } = {}

function Shop.Start(settings: Settings)
	S = settings
	table.clear(byId)
	table.clear(KINDS)
	for _, k in BASE_KINDS do
		KINDS[k] = true
	end
	for _, k in settings.kinds or {} do
		KINDS[k] = true
	end
	for _, item in settings.items do
		assert(KINDS[item.kind], "Kit.Shop: bad kind for " .. tostring(item.id))
		byId[item.id] = item
	end
end

function Shop.enabled(): boolean
	return S ~= nil
end

function Shop.catalog(): { Item }
	return if S then S.items else {}
end

function Shop.item(id: string): Item?
	return byId[id]
end

function Shop.owns(h: Handle, id: string): boolean
	local d = Store.get(h)
	return d ~= nil and d.shop.owned[id] == true
end

function Shop.equipped(h: Handle, kind: string): string?
	local d = Store.get(h)
	return if d then d.shop.equipped[kind] else nil
end

function Shop.defaultLook(h: Handle, item: Item?, kind: string)
	local char = Handles.character(h)
	if not char then
		return
	end
	local look = if item then item.look else nil
	if kind == "skin" then
		local color = look and look.color
		if typeof(color) == "Color3" then
			local bc = char:FindFirstChildOfClass("BodyColors")
			if not bc then
				bc = Instance.new("BodyColors")
				bc.Parent = char
			end
			local b = bc :: BodyColors
			b.HeadColor3 = color
			b.TorsoColor3 = look.color2 or color
			b.LeftArmColor3 = color
			b.RightArmColor3 = color
			b.LeftLegColor3 = look.color2 or color
			b.RightLegColor3 = look.color2 or color
		end
	elseif kind == "trail" then
		local root = char:FindFirstChild("HumanoidRootPart")
		local old = char:FindFirstChild("KitTrail", true)
		if old then
			old:Destroy()
		end
		if not (root and root:IsA("BasePart")) or not look then
			return
		end
		local a0 = root:FindFirstChild("KitTrailA0") or Instance.new("Attachment")
		a0.Name = "KitTrailA0";
		(a0 :: Attachment).Position = Vector3.new(0, 0.9, 0)
		a0.Parent = root
		local a1 = root:FindFirstChild("KitTrailA1") or Instance.new("Attachment")
		a1.Name = "KitTrailA1";
		(a1 :: Attachment).Position = Vector3.new(0, -0.9, 0)
		a1.Parent = root
		local tr = Instance.new("Trail")
		tr.Name = "KitTrail"
		local c1: Color3 = if typeof(look.color) == "Color3" then look.color else Color3.new(1, 1, 1)
		local c2: Color3 = if typeof(look.color2) == "Color3" then look.color2 else c1
		tr.Color = ColorSequence.new(c1, c2)
		tr.Transparency = NumberSequence.new(0.2, 1)
		tr.Lifetime = 0.45
		tr.LightEmission = 0.6
		tr.Attachment0 = a0 :: Attachment
		tr.Attachment1 = a1 :: Attachment
		tr.Parent = root
	end
end

local function applyKind(h: Handle, kind: string)
	if h.fake or not Handles.character(h) then
		return
	end
	local id = Shop.equipped(h, kind)
	local item = if id then byId[id] else nil
	local s = S
	local fn = if s and s.onEquip then s.onEquip else Shop.defaultLook
	local ok, err = pcall(fn, h, item, kind)
	if not ok then
		warn("[Kit.Shop] onEquip error: " .. tostring(err))
	end
end

function Shop.apply(h: Handle)
	applyKind(h, "skin")
	applyKind(h, "trail")
end

function Shop.onJoin(h: Handle)
	local s = S
	if not s then
		return
	end
	Store.update(h, function(d)
		for _, id in s.starter or {} do
			local item = byId[id]
			if item and not d.shop.owned[id] then
				d.shop.owned[id] = true
				if d.shop.equipped[item.kind] == nil then
					d.shop.equipped[item.kind] = id
				end
			end
		end
		-- drop equips of items that no longer exist
		for kind, id in d.shop.equipped do
			if not byId[id] then
				d.shop.equipped[kind] = nil
			end
		end
	end)
	Handles.setAttr(h, Protocol.Attr.AbilityReadyAt, RateLimit.readyAt(h.id, "ability"))
end

function Shop.buy(h: Handle, id: string): (boolean, string?)
	local item = byId[id]
	if not item then
		return false, "unknown"
	end
	if not Store.isLoaded(h) then
		return false, "loading"
	end
	if Shop.owns(h, id) then
		return false, "owned"
	end
	if item.pass ~= nil then
		return false, "pass" -- Robux-only (K6): never for the soft currency
	end
	local st = S
	if st and st.canBuy then
		local ok, allowed, why = pcall(st.canBuy, h, item)
		if not ok then
			return false, "error"
		end
		if allowed ~= true then
			return false, if type(why) == "string" then why else "blocked"
		end
	end
	if not Currency.spend(h, item.price) then
		return false, "funds"
	end
	Store.update(h, function(d)
		d.shop.owned[id] = true
	end)
	Hooks.fire("Dirty", h)
	if st and st.onBuy then
		pcall(st.onBuy, h, item)
	end
	return true, nil
end

function Shop.equip(h: Handle, id: string): (boolean, string?)
	local item = byId[id]
	if not item then
		return false, "unknown"
	end
	if not Shop.owns(h, id) then
		return false, "notOwned"
	end
	Store.update(h, function(d)
		d.shop.equipped[item.kind] = id
	end)
	applyKind(h, item.kind)
	Hooks.fire("Dirty", h)
	return true, nil
end

function Shop.unequip(h: Handle, kind: string): (boolean, string?)
	if not KINDS[kind] then
		return false, "bad" -- an invalid argument, as the protocol reports for every bad arg
	end
	Store.update(h, function(d)
		d.shop.equipped[kind] = nil
	end)
	applyKind(h, kind)
	Hooks.fire("Dirty", h)
	return true, nil
end

function Shop.useAbility(h: Handle, inRound: boolean): (boolean, string?, number?)
	local s = S
	local id = Shop.equipped(h, "ability")
	local item = if id then byId[id] else nil
	if not s or not item then
		return false, "none", nil
	end
	if s.abilityNeedsRound ~= false and not inRound then
		return false, "phase", nil
	end
	local ready = RateLimit.readyAt(h.id, "ability")
	if Clock.now() < ready then
		return false, "cooldown", ready
	end
	local fn = s.onAbility
	if fn then
		local ok, res = pcall(fn, h, item)
		if not ok then
			warn("[Kit.Shop] onAbility error: " .. tostring(res))
			return false, "blocked", nil
		end
		if res == false then
			return false, "blocked", nil
		end
	end
	local _, at = RateLimit.cooldown(h.id, "ability", item.cooldown or 15)
	Handles.setAttr(h, Protocol.Attr.AbilityReadyAt, at)
	return true, nil, at
end

function Shop.view(h: Handle): { [string]: any }
	local d = Store.get(h)
	local owned = {}
	local equipped = {}
	if d then
		for id, v in d.shop.owned do
			if v == true and byId[id] then
				table.insert(owned, id)
			end
		end
		table.sort(owned)
		for kind, id in d.shop.equipped do
			equipped[kind] = id
		end
	end
	return { owned = owned, equipped = equipped, abilityReadyAt = RateLimit.readyAt(h.id, "ability") }
end

return Shop
