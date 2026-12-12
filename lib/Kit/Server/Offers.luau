--!strict
--[[
	Kit.Server.Offers (Kit v2): honest Robux offers on top of Kit.Server.Robux. Every timer is real and server-tracked;
	nothing here prompts without the player's own click. Generalised from game 002's Game/Offers (rev 10).

	Offers.Start({
		starter = { product = "StarterBundle", window = 86400, boostSecs = 1800, boostMult = 2, items = { shopId } }?,
			An early-bird bundle: offered only for `window` s after the account's first join (saved server time),
			once per account. Its receipt (a Robux product, usually with `amount`) also gives a boost of boostMult for
			boostSecs s (counts down only while in game; saved) and the shop items.
		deal = { order = { productKey }, bonus = 0.5 }?,
			The Daily Deal: one currency pack per UTC day (day index mod #order) pays +bonus until the next UTC
			midnight, the same for everyone (Robux.amount includes it).
		afford = { packs = { productKey } (smallest first), delay = 0.5, every = 60, declineCooldown = 300,
		           firstSession = 120, costOf = fn(h, item) -> number?, busy = fn(h) -> boolean? }?,
			"Can't afford -> the smallest covering pack". Guardrails (reasons): "loading", "bad" (unknown item),
			"affordable", "new" (a brand-new account's first `firstSession` s), "busy" (busy(h)), "limited" (one
			offer per `every` s), "declined" (this item's offer was declined < declineCooldown s ago), "nopack"
			(nothing covers it: toast only). ok: the smallest pack whose amount covers the shortfall is quoted (the
			grant pays what was shown) and prompted after `delay` s.
			Items: "shop:<id>" is built in (the Kit Shop price); costOf handles the game's own ("upgrade:<id>" ...).
			The kit calls it itself when a Buy action fails for "funds" (that IS the player's own click) and sends
			KitEvent Offer { pack, amount, need }; games call Offers.cantAfford after their own failed buys.
	})
	Offers.starter(h): { available, endsAt, bought, amount }     Offers.deal(now?): { key, bonus, endsAt }
	Offers.dealMult(h, key): number      Offers.boostMult(h): number (boostMult while a boost runs, else 1)
	Offers.cantAfford(h, item): { ok, reason?, pack?, amount?, need?, delay? }   KitAction "CantAfford"(item)
	Offers.view(h): { starter, deal = { key, bonus, endsAt, amount }, boostLeft }   (State.offers)
	Attributes: KitBoostLeft (whole s), KitStarterEnds (server time; 0 = gone)
	Offers.step(dt)   Offers.reset()   Offers.prompts (tests: { user, key, item, at })
]]
local MarketplaceService = game:GetService("MarketplaceService")

local Handles = require(script.Parent.Handles)
local Store = require(script.Parent.Store)
local Hooks = require(script.Parent.Hooks)
local Net = require(script.Parent.Net)
local Clock = require(script.Parent.Clock)
local Currency = require(script.Parent.Currency)
local Shop = require(script.Parent.Shop)
local Robux = require(script.Parent.Robux)

type Handle = Handles.Handle
type Map = { [string]: any }

local Offers = {}

local S: Map = {}
local enabled = false
local live = false
local session: { [number]: { start: number, last: number, declines: { [string]: number }, offer: Map? } } = {}
local acc = 0

Offers.prompts = {} :: { { user: number, key: string, item: string, at: number } }

function Offers.enabled(): boolean
	return enabled
end

local function offersData(h: Handle): Map?
	local d = Store.get(h)
	return d and d.offers
end

function Offers.boostMult(h: Handle): number
	local o = offersData(h)
	local st = S.starter
	return if st and o and (tonumber(o.boostLeft) or 0) > 0 then st.boostMult or 2 else 1
end

function Offers.starter(h: Handle): Map
	local st = S.starter
	local o = offersData(h)
	if not st or not o then
		return { available = false, endsAt = 0, bought = false, amount = 0 }
	end
	local first = if (tonumber(o.firstJoin) or 0) > 0 then o.firstJoin else Clock.now()
	local endsAt = first + (st.window or 86400)
	local def = Robux.catalog()
	local id = 0
	for _, p in def.products do
		if p.key == st.product then
			id = p.id
		end
	end
	local bought = o.starter == true
	return {
		available = not bought and id > 0 and Clock.now() < endsAt,
		endsAt = endsAt,
		bought = bought,
		amount = Robux.amount(h, st.product),
	}
end

function Offers.deal(now: number?): Map
	local dl = S.deal
	local t = now or Clock.now()
	local day = math.floor(t / 86400)
	if not dl or #(dl.order or {}) == 0 then
		return { key = "", bonus = 0, endsAt = (day + 1) * 86400 }
	end
	return { key = dl.order[day % #dl.order + 1], bonus = dl.bonus or 0.5, endsAt = (day + 1) * 86400 }
end

function Offers.dealMult(_h: Handle?, key: string): number
	local d = Offers.deal()
	return if d.key ~= "" and d.key == key then 1 + d.bonus else 1
end

local function publish(h: Handle)
	local o = offersData(h)
	Handles.setAttr(h, "KitBoostLeft", if o then math.ceil(tonumber(o.boostLeft) or 0) else 0)
	local s = Offers.starter(h)
	Handles.setAttr(h, "KitStarterEnds", if s.available then s.endsAt else 0)
end

local function onJoin(h: Handle)
	local o = offersData(h)
	if o and (tonumber(o.firstJoin) or 0) <= 0 then
		o.firstJoin = Clock.now()
	end
	session[h.id] = { start = Clock.now(), last = -math.huge, declines = {}, offer = nil }
	publish(h)
end

local function onPurchase(h: Handle, key: string, _info: Map?)
	local st = S.starter
	if not st or key ~= st.product then
		return
	end
	local o = offersData(h)
	if not o then
		return
	end
	o.starter = true
	o.boostLeft = (tonumber(o.boostLeft) or 0) + (st.boostSecs or 0)
	if st.items then
		Store.update(h, function(d)
			for _, id in st.items do
				d.shop.owned[id] = true
			end
		end)
	end
	publish(h)
end

function Offers.step(dt: number)
	acc += dt
	local tick = acc >= 1
	if tick then
		acc = 0
	end
	for _, h in Handles.all() do
		local o = Store.isLoaded(h) and offersData(h)
		if o then
			local left = tonumber(o.boostLeft) or 0
			if left > 0 then
				o.boostLeft = math.max(0, left - dt)
				if o.boostLeft <= 0 then
					publish(h)
					Hooks.fire("Dirty", h)
				elseif tick then
					Handles.setAttr(h, "KitBoostLeft", math.ceil(o.boostLeft))
				end
			end
			if tick and h.attrs.KitStarterEnds ~= 0 and not Offers.starter(h).available then
				Handles.setAttr(h, "KitStarterEnds", 0)
			end
		end
	end
end

function Offers.view(h: Handle): Map
	local o = offersData(h)
	local d = Offers.deal()
	return {
		starter = Offers.starter(h),
		deal = { key = d.key, bonus = d.bonus, endsAt = d.endsAt, amount = if d.key ~= "" then Robux.amount(h, d.key) else 0 },
		boostLeft = if o then tonumber(o.boostLeft) or 0 else 0,
	}
end

local function costOf(h: Handle, item: string): number?
	if #item > 64 then
		return nil
	end
	local kind, id = string.match(item, "^(%a+):([%w_%-%.]+)$")
	if kind == "shop" and id then
		local it = Shop.enabled() and Shop.item(id)
		if not it or Shop.owns(h, id) then
			return nil
		end
		local price = (it :: any).price
		return if type(price) == "number" and price == price and price < math.huge then price else nil
	end
	local A = S.afford or {}
	if A.costOf then
		local ok, c = pcall(A.costOf, h, item)
		if ok and type(c) == "number" and c == c and c < math.huge then
			return c
		end
	end
	return nil
end

function Offers.cantAfford(h: Handle, item: string): Map
	local A = S.afford
	if not A then
		return { ok = false, reason = "off" }
	end
	if not Store.isLoaded(h) then
		return { ok = false, reason = "loading" }
	end
	if type(item) ~= "string" then
		return { ok = false, reason = "bad" }
	end
	local cost = costOf(h, item)
	if not cost then
		return { ok = false, reason = "bad" }
	end
	local need = math.ceil(cost - Currency.balance(h))
	if need <= 0 then
		return { ok = false, reason = "affordable" }
	end
	local s = session[h.id]
	if not s then
		return { ok = false, reason = "loading" }
	end
	local now = Clock.now()
	if Store.isNew(h) and now - s.start < (A.firstSession or 120) then
		return { ok = false, reason = "new", need = need }
	end
	if A.busy then
		local ok, busy = pcall(A.busy, h)
		if ok and busy then
			return { ok = false, reason = "busy", need = need }
		end
	end
	if now - s.last < (A.every or 60) then
		return { ok = false, reason = "limited", need = need }
	end
	local dec = s.declines[item]
	if dec and now - dec < (A.declineCooldown or 300) then
		return { ok = false, reason = "declined", need = need }
	end
	local cat = Robux.catalog()
	local ids: { [string]: number } = {}
	for _, p in cat.products do
		ids[p.key] = p.id
	end
	for _, key in A.packs or {} do
		local id = ids[key] or 0
		if id > 0 then
			local q = Robux.quote(h, key)
			if q.amount >= need then
				local delay = A.delay or 0.5
				s.last = now
				s.offer = { item = item, key = key, id = id }
				table.insert(Offers.prompts, { user = h.id, key = key, item = item, at = now + delay })
				if #Offers.prompts > 50 then
					table.remove(Offers.prompts, 1)
				end
				local player = h.player
				if player and live then
					task.delay(delay, function()
						if h.present then
							pcall(MarketplaceService.PromptProductPurchase, MarketplaceService, player, id)
						end
					end)
				end
				return { ok = true, pack = key, amount = q.amount, need = need, delay = delay }
			end
		end
	end
	return { ok = false, reason = "nopack", need = need }
end

function Offers.finished(h: Handle, productId: number, purchased: boolean)
	local s = session[h.id]
	local o = s and s.offer
	if not s or not o or o.id ~= productId then
		return
	end
	s.offer = nil
	if not purchased then
		s.declines[o.item] = Clock.now()
	end
end

function Offers.reset()
	table.clear(session)
	table.clear(Offers.prompts)
	acc = 0
end

function Offers.Start(settings: Map, opts: Map?)
	S = settings
	enabled = true
	live = not (opts and opts.manual)
	if settings.deal then
		Robux.setAmountMult(Offers.dealMult)
	end
	Net.action("CantAfford", { args = { { t = "str", len = 64 } }, perSec = 1, burst = 3 }, function(h, item)
		return true, Offers.cantAfford(h, item)
	end)
	Hooks.on("Join", onJoin)
	Hooks.on("Leave", function(h: Handle)
		session[h.id] = nil
	end)
	Hooks.on("Purchase", onPurchase)
	Hooks.on("ProductPromptFinished", Offers.finished)
end

return Offers
