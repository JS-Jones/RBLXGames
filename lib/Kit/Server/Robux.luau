--!strict
--[[
	Kit.Server.Robux (Kit v2): game passes, developer products, an idempotent receipt ledger and mid-session pass
	grants. Real money: nothing here trusts the client. Generalised from game 002's Game/Robux.

	Robux.Start({
		products = { [key] = { id, robux?, name?, amount = number | fn(h) -> number ?, grant = fn(h, key) -> boolean ?,
		                       mult = boolean? (default true: amount x Robux.amountMult) } },
		passes   = { [key] = { id, robux?, name?, items = { shopId }?, mult = number?, onGrant = fn(h)? } },
		receiptStore = "Game_Receipts_v1",   -- DataStore of PurchaseId -> { s = "granting" | "done", u, t }
		ledger = 100,                        -- the last N PurchaseIds kept in the player's blob (data.receipts)
		passRetry = 60, quoteTtl = 300,
		reason = "Robux",                    -- the Coins event reason for currency products
	})
	id 0 = not created yet ("Soon"): never prompted, never looked up. Products with `amount` credit the kit currency
	(a quote snapshot keeps what the card showed for quoteTtl s); `grant` runs your own code (return true = granted).

	Receipts (MarketplaceService.ProcessReceipt, bound on real servers):
	Robux.processCore(h, key, purchaseId): "PurchaseGranted" | "NotProcessedYet"   the whole rule (tests call it):
		not loaded / can't save / unknown key -> NotProcessedYet. One in-flight lock per PurchaseId.
		In the ledger already -> durable save -> mark "done" -> Granted (a retry after a failed save never double-grants).
		Else claim receiptStore/<PurchaseId> (UpdateAsync; "done" -> Granted at once), grant + ledger entry,
		Store.saveNow (failure -> NotProcessedYet, NO revert: the retry hits the ledger), mark "done" -> Granted.
		Fires Hooks "Purchase"(h, key, info) and KitEvent Purchase { key, amount? } once per PurchaseId.
	Robux.process(info): Enum.ProductPurchaseDecision

	Passes:
	Robux.owns(h, key): boolean     attribute KitPass_<Key> (true / false) on every player
	Robux.grantPass(h, key)         idempotent: items into shop.owned, onGrant(h), KitEvent Purchase { key }
	Robux.passMult(h): number       the product of `mult` over owned passes (e.g. a x2 coins pass)
	On join each pass is checked in a task (never blocks); a failed check retries every passRetry s. A purchase in
	this session (PromptGamePassPurchaseFinished) grants at once.

	Prompts (a click only, never by walking past):
	Robux.prompt(h, key): (boolean, reason?)   PromptGamePassPurchase / PromptProductPurchase; "soon" for id 0,
	                                "owned", "bad". Logged in Robux.prompts (tests).
	KitAction "RobuxBuy"(key) runs Robux.prompt; KitAction "Quote"(key) -> { amount, expires }.
	World signs and booths: a ProximityPrompt with attribute KitPass = key or KitProduct = key prompts that item
	(Lib.Kit.World.Booth builds them).
	Robux.quote(h, key) / Robux.amount(h, key) / Robux.setAmountMult(fn(h, key) -> number) (Offers: the Daily Deal)
	Robux.catalog(): { passes = { { key, id, robux, name } }, products = { ... } }   (Kit.catalog().robux)
	Robux.view(h): { passes = { key } }   owned passes (State.robux)
	Tests: Robux.setOwnership(fn(userId, passId) -> boolean), Robux.failReceipts(n), Robux.reset(); Store.failSaves(n)
	Product ids: scripts/create_products.py creates passes and products from a game's Config and prints the ids.
]]
local DataStoreService = game:GetService("DataStoreService")
local MarketplaceService = game:GetService("MarketplaceService")
local PlayersService = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")

local Handles = require(script.Parent.Handles)
local Store = require(script.Parent.Store)
local Hooks = require(script.Parent.Hooks)
local Net = require(script.Parent.Net)
local Clock = require(script.Parent.Clock)
local Currency = require(script.Parent.Currency)

type Handle = Handles.Handle
type Map = { [string]: any }

local Robux = {}

local S: Map = {}
local enabled = false
local live = false
local inflight: { [string]: boolean } = {}
local memReceipts: { [string]: Map } = {}
local failReceiptCount = 0
local receiptStore: DataStore? = nil
local owned: { [number]: { [string]: boolean } } = {}
local retryAt: { [number]: number } = {}
local checking: { [number]: boolean } = {}
local quotes: { [number]: { [string]: { amount: number, t: number } } } = {}
local ownership: ((number, number) -> boolean)? = nil
local amountMult: ((Handle, string) -> number)? = nil

Robux.prompts = {} :: { { user: number, key: string, kind: string } }

function Robux.enabled(): boolean
	return enabled
end

local function products(): Map
	return S.products or {}
end

local function passes(): Map
	return S.passes or {}
end

-- Passes --------------------------------------------------------------------------------------------------------
function Robux.owns(h: Handle, key: string): boolean
	local o = owned[h.id]
	return o ~= nil and o[key] == true
end

function Robux.passMult(h: Handle): number
	local m = 1
	for key, def in passes() do
		if type(def.mult) == "number" and Robux.owns(h, key) then
			m *= def.mult
		end
	end
	return m
end

function Robux.grantPass(h: Handle, key: string)
	local def = passes()[key]
	if not def or Robux.owns(h, key) or not h.present then
		return
	end
	owned[h.id] = owned[h.id] or {}
	owned[h.id][key] = true
	Handles.setAttr(h, "KitPass_" .. key, true)
	if def.items then
		Store.update(h, function(d)
			for _, id in def.items do
				d.shop.owned[id] = true
			end
		end)
	end
	if def.onGrant then
		local ok, err = pcall(def.onGrant, h)
		if not ok then
			warn("[Kit.Robux] onGrant " .. key .. ": " .. tostring(err))
		end
	end
	Hooks.fire("Purchase", h, key, { pass = true })
	Hooks.fire("Dirty", h)
	Net.send(h, "Purchase", { key = key })
end

function Robux.setOwnership(fn: ((number, number) -> boolean)?)
	ownership = fn
end

local function checkPasses(h: Handle)
	local failed = false
	for key, def in passes() do
		if (def.id or 0) > 0 and not Robux.owns(h, key) then
			local ok, has
			if ownership then
				ok, has = pcall(ownership :: any, h.id, def.id)
			else
				ok, has = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, h.id, def.id)
			end
			if not ok then
				failed = true
			elseif has and h.present then
				Robux.grantPass(h, key)
			end
		end
	end
	retryAt[h.id] = if failed then Clock.now() + (S.passRetry or 60) else nil
	checking[h.id] = nil
end

local function startCheck(h: Handle)
	if (h.fake and not ownership) or checking[h.id] then
		return
	end
	checking[h.id] = true
	if live and not h.fake then
		task.spawn(checkPasses, h)
	else
		checkPasses(h)
	end
end

function Robux.onJoin(h: Handle)
	owned[h.id] = {}
	quotes[h.id] = {}
	for key in passes() do
		Handles.setAttr(h, "KitPass_" .. key, false)
	end
	startCheck(h)
end

function Robux.onLeave(h: Handle)
	owned[h.id] = nil
	quotes[h.id] = nil
	retryAt[h.id] = nil
	checking[h.id] = nil
end

function Robux.step(_dt: number)
	local now = Clock.now()
	for _, h in Handles.all() do
		local t = retryAt[h.id]
		if t and now >= t then
			retryAt[h.id] = nil
			startCheck(h)
		end
	end
end

-- Amounts and quotes ----------------------------------------------------------------------------------------------
function Robux.setAmountMult(fn: ((Handle, string) -> number)?)
	amountMult = fn
end

local function compute(h: Handle, key: string): number
	local def = products()[key]
	if not def or def.amount == nil then
		return 0
	end
	local base = if type(def.amount) == "function" then def.amount(h) else def.amount
	if type(base) ~= "number" or base ~= base or base == math.huge then
		return 0
	end
	local m = if def.mult ~= false and amountMult then amountMult(h, key) else 1
	return math.max(0, math.floor(base * m))
end

function Robux.amount(h: Handle, key: string): number
	local q = quotes[h.id] and quotes[h.id][key]
	if q and Clock.now() - q.t <= (S.quoteTtl or 300) then
		return q.amount
	end
	return compute(h, key)
end

function Robux.quote(h: Handle, key: string): Map
	local def = products()[key]
	if not def or def.amount == nil then
		return { amount = 0, expires = 0 }
	end
	local now = Clock.now()
	local amount = compute(h, key)
	quotes[h.id] = quotes[h.id] or {}
	quotes[h.id][key] = { amount = amount, t = now }
	return { amount = amount, expires = now + (S.quoteTtl or 300) }
end

-- Receipt store -----------------------------------------------------------------------------------------------------
function Robux.failReceipts(n: number)
	failReceiptCount = math.max(0, math.floor(n))
end

local function receiptUpdate(purchaseId: string, fake: boolean, fn: (any) -> any): (boolean, any)
	if failReceiptCount > 0 then
		failReceiptCount -= 1
		return false, nil
	end
	if fake or not live then
		local before = memReceipts[purchaseId]
		local after = fn(before)
		if after ~= nil then
			memReceipts[purchaseId] = after
		end
		return true, before
	end
	if not receiptStore then
		local ok, ds = pcall(DataStoreService.GetDataStore, DataStoreService, S.receiptStore or "Kit_Receipts_v1")
		if not ok then
			return false, nil
		end
		receiptStore = ds
	end
	local ds = receiptStore :: DataStore
	local before = nil
	for attempt = 1, 3 do
		local ok = pcall(function()
			ds:UpdateAsync(purchaseId, function(cur)
				before = cur
				return fn(cur)
			end)
		end)
		if ok then
			return true, before
		end
		task.wait(attempt)
	end
	return false, nil
end

local function ledger(d: Map): { string }
	if type(d.receipts) ~= "table" then
		d.receipts = {}
	end
	return d.receipts
end

local function grant(h: Handle, key: string): (boolean, Map)
	local def = products()[key]
	if def.grant then
		local ok, res = pcall(def.grant, h, key)
		if not ok then
			warn("[Kit.Robux] grant " .. key .. ": " .. tostring(res))
			return false, {}
		end
		return res == true, {}
	end
	if def.amount ~= nil then
		local amount = Robux.amount(h, key)
		if quotes[h.id] then
			quotes[h.id][key] = nil
		end
		Currency.credit(h, amount, S.reason or "Robux")
		return true, { amount = amount }
	end
	return false, {}
end

local function finish(h: Handle, purchaseId: string): string
	if not Store.saveNow(h) then
		return "NotProcessedYet"
	end
	local ok = receiptUpdate(purchaseId, h.fake, function(_cur)
		return { s = "done", u = h.id, t = os.time() }
	end)
	return if ok then "PurchaseGranted" else "NotProcessedYet"
end

local function core(h: Handle, key: string, purchaseId: string): string
	if not h.present or not Store.isLoaded(h) or not Store.canSave(h) or not products()[key] then
		return "NotProcessedYet"
	end
	local d = Store.get(h)
	if not d then
		return "NotProcessedYet"
	end
	if table.find(ledger(d), purchaseId) then
		return finish(h, purchaseId)
	end
	local ok, before = receiptUpdate(purchaseId, h.fake, function(cur)
		if type(cur) == "table" and cur.s == "done" then
			return nil
		end
		return { s = "granting", u = h.id, t = os.time() }
	end)
	if not ok then
		return "NotProcessedYet"
	end
	if type(before) == "table" and before.s == "done" then
		return "PurchaseGranted"
	end
	if not h.present then
		return "NotProcessedYet"
	end
	local granted, info = grant(h, key)
	if not granted then
		return "NotProcessedYet"
	end
	local l = ledger(d)
	table.insert(l, purchaseId)
	while #l > (S.ledger or 100) do
		table.remove(l, 1)
	end
	Hooks.fire("Purchase", h, key, info)
	Hooks.fire("Dirty", h)
	Net.send(h, "Purchase", { key = key, amount = info.amount })
	return finish(h, purchaseId)
end

function Robux.processCore(h: Handle, key: string, purchaseId: string): string
	if type(purchaseId) ~= "string" or purchaseId == "" or inflight[purchaseId] then
		return "NotProcessedYet"
	end
	inflight[purchaseId] = true
	local ok, res = pcall(core, h, key, purchaseId)
	inflight[purchaseId] = nil
	if not ok then
		warn("[Kit.Robux] ProcessReceipt: " .. tostring(res))
		return "NotProcessedYet"
	end
	return res
end

local function keyOf(list: Map, id: number): string?
	if type(id) ~= "number" or id <= 0 then
		return nil
	end
	for key, def in list do
		if def.id == id then
			return key
		end
	end
	return nil
end

function Robux.productKey(id: number): string?
	return keyOf(products(), id)
end

function Robux.passKey(id: number): string?
	return keyOf(passes(), id)
end

function Robux.process(info: Map): Enum.ProductPurchaseDecision
	local player = PlayersService:GetPlayerByUserId(info.PlayerId)
	local h = player and Handles.of(player)
	local key = Robux.productKey(info.ProductId)
	if not h or not key then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local r = Robux.processCore(h, key, tostring(info.PurchaseId))
	return if r == "PurchaseGranted"
		then Enum.ProductPurchaseDecision.PurchaseGranted
		else Enum.ProductPurchaseDecision.NotProcessedYet
end

-- Prompts --------------------------------------------------------------------------------------------------------------
function Robux.prompt(h: Handle, key: string): (boolean, string?)
	local pass = passes()[key]
	local prod = products()[key]
	local def = pass or prod
	if not def then
		return false, "bad"
	end
	if (def.id or 0) <= 0 then
		return false, "soon"
	end
	if pass and Robux.owns(h, key) then
		return false, "owned"
	end
	local kind = if pass then "pass" else "product"
	table.insert(Robux.prompts, { user = h.id, key = key, kind = kind })
	if #Robux.prompts > 50 then
		table.remove(Robux.prompts, 1)
	end
	local player = h.player
	if player and live then
		if pass then
			pcall(MarketplaceService.PromptGamePassPurchase, MarketplaceService, player, def.id)
		else
			Robux.quote(h, key)
			pcall(MarketplaceService.PromptProductPurchase, MarketplaceService, player, def.id)
		end
	end
	return true, nil
end

function Robux.catalog(): Map
	local function list(src: Map): { Map }
		local out = {}
		for key, def in src do
			table.insert(out, { key = key, id = def.id or 0, robux = def.robux, name = def.name, mult = def.mult })
		end
		table.sort(out, function(a, b)
			return (a.robux or 0) < (b.robux or 0) or ((a.robux or 0) == (b.robux or 0) and a.key < b.key)
		end)
		return out
	end
	return { passes = list(passes()), products = list(products()) }
end

function Robux.view(h: Handle): Map
	local out = {}
	for key in owned[h.id] or {} do
		table.insert(out, key)
	end
	table.sort(out)
	return { passes = out }
end

function Robux.reset()
	table.clear(memReceipts)
	table.clear(inflight)
	table.clear(owned)
	table.clear(retryAt)
	table.clear(checking)
	table.clear(quotes)
	table.clear(Robux.prompts)
	failReceiptCount = 0
	ownership = nil
end

function Robux.Start(settings: Map, opts: Map?)
	S = settings
	enabled = true
	live = not (opts and opts.manual)
	Net.action("RobuxBuy", { args = { "id" }, perSec = 1, burst = 3 }, function(h, key)
		return Robux.prompt(h, key)
	end)
	Net.action("Quote", { args = { "id" }, perSec = 2, burst = 6 }, function(h, key)
		return true, Robux.quote(h, key)
	end)
	Hooks.on("Join", Robux.onJoin)
	Hooks.on("Leave", Robux.onLeave)
	if not live then
		return
	end
	MarketplaceService.ProcessReceipt = Robux.process
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player: Player, passId: number, bought: boolean)
		local h = Handles.of(player)
		local key = Robux.passKey(passId)
		if h and key and bought then
			Robux.grantPass(h, key)
		end
	end)
	MarketplaceService.PromptProductPurchaseFinished:Connect(function(userId: number, productId: number, bought: boolean)
		local h = Handles.get(userId)
		if h then
			Hooks.fire("ProductPromptFinished", h, productId, bought)
		end
	end)
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, player: Player)
		local key = prompt:GetAttribute("KitPass") or prompt:GetAttribute("KitProduct")
		local h = Handles.of(player)
		if h and type(key) == "string" and Store.isLoaded(h) then
			Net.runAction(h, "RobuxBuy", key, nil)
		end
	end)
end

return Robux
