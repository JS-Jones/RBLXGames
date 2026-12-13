--!strict
--[[
	Game/Offers rev 10: honest Robux offers (owner: gameplay-engineer; gdd rev 10 §18.2-18.4). Every timer is real and
	server-tracked; nothing here prompts without a player's click.

	Offers.onJoin(P)          data.game.firstJoin = now if unset (saved server time); P.sessionStart; first session =
	                          P.wasNew (a never-saved blob). Attributes BoostLeft (s) and StarterEnds (0 = gone).
	Offers.starter(P): { available, endsAt, bought, amount }   early bird: not bought, id > 0 and now < firstJoin + EarlyBird
	Offers.deal(now?): { key, bonus, endsAt }          today's pack (UTC day index mod #Deal.Order), +Bonus until the
	                          next UTC midnight (the same for everyone)
	Offers.dealMult(key, now?): number                 1 + Bonus for today's deal pack, else 1
	Offers.boostMult(P): number                        BoostMult while data.game.boostLeft > 0, else 1
	Offers.grantStarter(P): number                     the receipt grant: max(base, avg x last-10 average) Tickets (raw),
	                          boostLeft += BoostSecs, the Sunburst skin owned, starterBought = true; returns Tickets
	Offers.step(dt)           counts boostLeft down for present players only
	Offers.view(P): table     GameState.offers { starter, deal, boostLeft }
	Offers.cantAfford(P, item): { ok, reason?, pack?, amount?, need?, delay?, covers? }   the CantAfford remote (after a
	                          BUY click the client toasts "Not enough Tickets!"). Patch 4 (owner override): EVERY click
	                          on an unaffordable item prompts a pack; no time / decline / first-session throttles (the
	                          remote's rate limit, 2/s burst 3, stays). Items (the server prices them itself):
	                            "upgrade:<id>"  id in Config.Upgrades.Order, not maxed
	                            "floor:<k>"     1 <= k <= #Floors, not owned (cost Floors[k].Cost)
	                            "shop:<id>"     a Kit Shop skin / trail / ability, not owned, finite price
	                            "supersize"     (or "supersize:<any>") the next tier, not MAX
	                          Reasons: "loading", "bad" (unknown / owned / maxed / not for Tickets), "affordable"
	                          (balance >= cost: no prompt), "busy" (mid-fall: pouring or own balls still falling), "nopack"
	                          (no pack product exists). ok: the smallest pack (Offers.Packs order) whose current amount
	                          (Daily Deal included) covers the shortfall, else the BIGGEST pack (covers = false); its quote
	                          is snapshotted (so the grant matches) and the server prompts it after Afford.Delay s
	                          (Offers.prompts logs it in tests).
	Offers.finished(h, productId, purchased)           PromptProductPurchaseFinished: clears the pending offer
]]
local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ctx = require(script.Parent.Ctx)
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Formula = require(Shared.Formula)

local Offers = {}

local O = Config.Offers
local M = Config.Monetization

Offers.prompts = {} :: { { user: number, key: string, item: string, at: number } } -- tests

local function setAttr(p: any, k: string, v: any)
	Ctx.sys.Players.setAttr(p, k, v)
end

local function avgDrop(gd: any): number
	local sum, n = 0, 0
	for _, v in (if gd then gd.last10 else nil) or {} do
		if type(v) == "number" and v == v and v < math.huge then
			sum += v
			n += 1
		end
	end
	return if n > 0 then sum / n else 0
end

-- the Starter Bundle's Tickets: max(base, avg x last-10 average); a fresh StoreQuote snapshot wins (what the card showed)
function Offers.starterAmount(p: any): number
	local q = p.quotes and p.quotes.StarterBundle
	if q and Ctx.now() - q.t <= M.QuoteTtl then
		return q.amount
	end
	local def = M.Products.StarterBundle
	return math.floor(math.max(def.base, def.avg * avgDrop(Ctx.data(p.h))))
end

function Offers.starter(p: any): { [string]: any }
	local gd = Ctx.data(p.h)
	local first = gd and tonumber(gd.firstJoin) or Ctx.now()
	local endsAt = first + O.EarlyBird
	local bought = gd ~= nil and gd.starterBought == true
	local available = not bought and M.Products.StarterBundle.id > 0 and Ctx.now() < endsAt
	return { available = available, endsAt = endsAt, bought = bought, amount = Offers.starterAmount(p) }
end

function Offers.deal(now: number?): { [string]: any }
	local t = now or Ctx.now()
	local day = math.floor(t / 86400)
	return { key = O.Deal.Order[day % #O.Deal.Order + 1], bonus = O.Deal.Bonus, endsAt = (day + 1) * 86400 }
end

function Offers.dealMult(key: string, now: number?): number
	return if Offers.deal(now).key == key then 1 + O.Deal.Bonus else 1
end

function Offers.boostMult(p: any): number
	local gd = p and Ctx.data(p.h)
	return if gd and (tonumber(gd.boostLeft) or 0) > 0 then O.BoostMult else 1
end

local function publish(p: any)
	local gd = Ctx.data(p.h)
	setAttr(p, "BoostLeft", if gd then math.ceil(tonumber(gd.boostLeft) or 0) else 0)
	local s = Offers.starter(p)
	setAttr(p, "StarterEnds", if s.available then s.endsAt else 0)
end

function Offers.onJoin(p: any)
	local gd = Ctx.data(p.h)
	if gd and type(gd.firstJoin) ~= "number" then
		gd.firstJoin = Ctx.now() -- accounts from before rev 10 start their 24 h now, so the window is true for everyone
		Ctx.dirty(p)
	end
	p.sessionStart = Ctx.now()
	publish(p)
end

function Offers.grantStarter(p: any): number
	local gd = Ctx.data(p.h)
	if not gd then
		return 0
	end
	local amount = Offers.starterAmount(p)
	if p.quotes then
		p.quotes.StarterBundle = nil
	end
	Ctx.credit(p.h, amount, "robux")
	gd.boostLeft = (tonumber(gd.boostLeft) or 0) + O.BoostSecs
	gd.starterBought = true
	Ctx.Kit.Store.update(p.h, function(d)
		d.shop.owned[O.Skin] = true
	end)
	publish(p)
	return amount
end

local acc = 0
function Offers.step(dt: number)
	acc += dt
	for _, p in Ctx.order do
		local gd = p.ready and Ctx.data(p.h)
		if gd and (tonumber(gd.boostLeft) or 0) > 0 then
			gd.boostLeft = math.max(0, gd.boostLeft - dt)
			if gd.boostLeft <= 0 then
				publish(p)
				Ctx.dirty(p)
			end
		end
	end
	if acc >= 1 then
		acc = 0
		for _, p in Ctx.order do
			if p.ready then
				local gd = Ctx.data(p.h)
				if gd and (tonumber(gd.boostLeft) or 0) > 0 then
					setAttr(p, "BoostLeft", math.ceil(gd.boostLeft))
				end
				if not Offers.starter(p).available then
					setAttr(p, "StarterEnds", 0) -- expired (or bought): the kiosk and the card go for good
				end
			end
		end
	end
end

function Offers.view(p: any): { [string]: any }
	local gd = Ctx.data(p.h)
	local d = Offers.deal()
	return {
		starter = Offers.starter(p),
		deal = { key = d.key, bonus = d.bonus, endsAt = d.endsAt, amount = Ctx.sys.Robux.packAmount(p, d.key) },
		boostLeft = if gd then tonumber(gd.boostLeft) or 0 else 0,
	}
end

-- the server-side price of what the player clicked (nil = not an item Tickets can buy now)
function Offers.costOf(p: any, item: string): number?
	local gd = Ctx.data(p.h)
	if not gd or type(item) ~= "string" or #item > 64 then
		return nil
	end
	if item == "supersize" or string.match(item, "^supersize:") then
		local S = tonumber(gd.supersize) or 0
		return if Formula.supersizeMaxed(S) then nil else Formula.supersizeCost(S)
	end
	local kind, id = string.match(item, "^(%a+):([%w_]+)$")
	if kind == "upgrade" and id then
		local lvl = gd.upgrades and gd.upgrades[id]
		return if lvl then Formula.cost(id, lvl) else nil
	elseif kind == "floor" and id then
		local k = tonumber(id)
		if not k or k ~= math.floor(k) or k <= Ctx.sys.Floors.owned(p) or k > Config.FloorCount then
			return nil
		end
		return Formula.floorCost(k)
	elseif kind == "shop" and id then
		local Shop = Ctx.Kit.Shop
		local it = Shop and Shop.item(id)
		if not it or Shop.owns(p.h, id) or type(it.price) ~= "number" or it.price ~= it.price or it.price >= math.huge then
			return nil
		end
		return it.price
	end
	return nil
end

function Offers.cantAfford(p: any, item: string): { [string]: any }
	if not p.ready then
		return { ok = false, reason = "loading" }
	end
	local cost = Offers.costOf(p, item)
	if not cost then
		return { ok = false, reason = "bad" }
	end
	local need = cost - Ctx.Kit.Currency.balance(p.h)
	if need <= 0 then
		return { ok = false, reason = "affordable" }
	end
	-- the one guard left (owner override, decisions 2026-12-13): not mid-fall
	if p.drop ~= nil or (p.live or 0) > 0 or Ctx.sys.Balls.hasPending(p) then
		return { ok = false, reason = "busy", need = need }
	end
	local R = Ctx.sys.Robux
	local pick, pickDef, pickQ = nil, nil, nil
	for _, key in O.Packs do
		local def = M.Products[key]
		if def and def.id > 0 then
			local q = R.quote(p, key) -- snapshot: the grant pays exactly this (QuoteTtl)
			pick, pickDef, pickQ = key, def, q
			if q.amount >= need then
				break
			end
		end
	end
	if not pick or not pickDef or not pickQ then
		return { ok = false, reason = "nopack", need = need }
	end
	local now = Ctx.now()
	local A = O.Afford
	p.affordOffer = { item = item, key = pick, id = pickDef.id, t = now }
	table.insert(Offers.prompts, { user = p.h.id, key = pick, item = item, at = now + A.Delay })
	local player = p.h.player
	local id = pickDef.id
	if player and not Ctx.manual then
		task.delay(A.Delay, function()
			if Ctx.players[p.h] == p then
				pcall(MarketplaceService.PromptProductPurchase, MarketplaceService, player, id)
			end
		end)
	end
	return { ok = true, pack = pick, amount = pickQ.amount, need = need, delay = A.Delay, covers = pickQ.amount >= need }
end

function Offers.finished(h: any, productId: number, _purchased: boolean)
	local p = Ctx.players[h]
	local o = p and p.affordOffer
	if o and o.id == productId then
		p.affordOffer = nil
	end
end

function Offers.resetTest()
	table.clear(Offers.prompts)
end

return Offers
