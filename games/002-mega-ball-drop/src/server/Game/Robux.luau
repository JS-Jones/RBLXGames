--!strict
--[[
	Game/Robux rev 7: developer products, game passes, the receipt ledger and the durable save (owner: gameplay-engineer;
	contract-monetization §2-§5, gdd §17). Real money: nothing here trusts the client.

	Robux.process(info): Enum.ProductPurchaseDecision   MarketplaceService.ProcessReceipt (bound in Robux.start)
	Robux.processCore(h, key, purchaseId): string       "PurchaseGranted" | "NotProcessedYet" (the real core; tests)
	  not present / not loaded / can't save / unknown product -> NotProcessedYet. A per-PurchaseId in-flight lock.
	  Ledger (data.game.receipts, the last Monetization.Ledger ids) hit -> saveNow -> mark done -> Granted.
	  Else claim MBD_Receipts_v1/<PurchaseId> (UpdateAsync; failure -> NotProcessedYet; "done" -> Granted), grant in
	  memory + ledger entry, saveNow (failure -> NotProcessedYet, NO revert: the retry hits the ledger), mark "done"
	  (failure -> NotProcessedYet) -> Granted.
	Robux.saveNow(h): boolean   a synchronous SetAsync of the whole Kit blob (same store and key as Lib.Data); fakes:
	                            Kit Store.save (memory backend). Gated on Store.isLoaded and Store.canSave.
	Robux.packAmount(P, key): number   the quote snapshot (< QuoteTtl) or max(base, avg x mean(last10)); RAW
	Robux.quote(P, key): { amount, expires }   the StoreQuote remote
	Robux.owns(P, key): boolean   Robux.toolOn(P, key): boolean (owned and its toggle not off)
	Robux.setTool(P, key, on): boolean   the Tool remote (SpeedCoil / JumpCoil), saved in data.game.tools
	Robux.grantPass(P, key)     attributes Pass_<Key> (+ VIP), effects (walk, VIP skin/trail), GameEvent Purchase
	Robux.boost(P): number      (DoubleTickets 2) x (Vip 1 + VipBonus) x (1 + invite percent / 100)
	Robux.carry(P, n, base): (carry, baseCarry)   n (after Ball Burst) x Ball Rain = baseCarry; x DoubleBalls;
	                            capped at CarryMax x base
	Robux.onJoin(P) / Robux.onLeave(P) / Robux.step(dt)   pass checks in a task (never block); failed -> retry PassRetry s
	Robux.start()               binds ProcessReceipt, PromptGamePassPurchaseFinished (-> onPassPurchased) and
	                            PromptProductPurchaseFinished (-> Offers.finished: can't-afford declines); real servers only
	Robux.onPassPurchased(h, passId, purchased): boolean   grants at once      Robux.setOwnership(fn?) (tests: stub)
	rev 10: StarterBundle -> Offers.grantStarter; packs x Offers.dealMult; boost x Offers.boostMult; AllFloors ->
	Floors.grantAll (at join too); Auto-Pour removed.
	Tests: Robux.failSaves(n), Robux.failReceiptStore(n), Robux.resetTest() (clears the memory receipt store)
]]
local DataStoreService = game:GetService("DataStoreService")
local MarketplaceService = game:GetService("MarketplaceService")
local PlayersService = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ctx = require(script.Parent.Ctx)
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Motion = require(Shared.Motion)
local Formula = require(Shared.Formula)

local Robux = {}

local M = Config.Monetization
local STORE_NAME = "MegaBallDrop_v5" -- KitConfig.storeName (Lib.Data key = tostring(UserId))
local TOOL_KEYS = { SpeedCoil = true, JumpCoil = true } -- rev 10: Auto-Pour removed
local PACKS = { TicketHandful = true, TicketBucket = true, TicketCrate = true, TicketVault = true }

local inflight: { [string]: boolean } = {}
local memReceipts: { [string]: { [string]: any } } = {}
local failSaves = 0
local failReceipts = 0
local blobStore: DataStore? = nil
local receiptStore: DataStore? = nil

local function retry<T>(fn: () -> T): (boolean, any)
	local ok, res
	for attempt = 1, 3 do
		ok, res = pcall(fn)
		if ok then
			return true, res
		end
		if Ctx.manual then
			break
		end
		task.wait(attempt)
	end
	return false, res
end

-- Durable save ------------------------------------------------------------------------------------------------------
function Robux.saveNow(h: any): boolean
	local K = Ctx.Kit.Store
	if not (K.isLoaded(h) and K.canSave(h)) then
		return false
	end
	if failSaves > 0 then
		failSaves -= 1
		return false
	end
	if h.fake then
		K.save(h) -- the fake backend is synchronous
		return true
	end
	local d = K.get(h)
	if not d then
		return false
	end
	if not blobStore then
		local ok, ds = pcall(DataStoreService.GetDataStore, DataStoreService, STORE_NAME)
		if not ok then
			return false
		end
		blobStore = ds
	end
	local ds = blobStore :: DataStore
	local ok = retry(function()
		ds:SetAsync(tostring(h.id), d)
		return true
	end)
	if not ok then
		Ctx.err("saveNow failed for " .. tostring(h.id))
	end
	return ok
end

-- The receipt store: MBD_Receipts_v1/<PurchaseId> = { s = "granting" | "done", u = userId, t }
-- claim: returns (ok, state before); mark: (ok)
local function receiptUpdate(purchaseId: string, fake: boolean, fn: (any) -> any): (boolean, any)
	if failReceipts > 0 then
		failReceipts -= 1
		return false, nil
	end
	if fake then
		local before = memReceipts[purchaseId]
		local after = fn(before)
		if after ~= nil then
			memReceipts[purchaseId] = after
		end
		return true, before
	end
	if not receiptStore then
		local ok, ds = pcall(DataStoreService.GetDataStore, DataStoreService, M.ReceiptStore)
		if not ok then
			return false, nil
		end
		receiptStore = ds
	end
	local ds = receiptStore :: DataStore
	local before = nil
	local ok = retry(function()
		ds:UpdateAsync(purchaseId, function(cur)
			before = cur
			return fn(cur)
		end)
		return true
	end)
	return ok, before
end

-- Ledger --------------------------------------------------------------------------------------------------------------
local function ledger(gd: { [string]: any }): { string }
	if type(gd.receipts) ~= "table" then
		gd.receipts = {}
	end
	return gd.receipts
end

local function inLedger(gd: { [string]: any }, id: string): boolean
	return table.find(ledger(gd), id) ~= nil
end

local function addLedger(gd: { [string]: any }, id: string)
	local l = ledger(gd)
	table.insert(l, id)
	while #l > M.Ledger do
		table.remove(l, 1)
	end
end

-- Packs -----------------------------------------------------------------------------------------------------------------
local function avgDrop(gd: { [string]: any }?): number
	local sum, n = 0, 0
	for _, v in (if gd then gd.last10 else nil) or {} do
		if type(v) == "number" and v == v and v < math.huge then
			sum += v
			n += 1
		end
	end
	return if n > 0 then sum / n else 0
end

local function computePack(gd: { [string]: any }?, key: string): number
	local def = M.Products[key]
	if not def or not PACKS[key] then
		return 0
	end
	-- rev 10 Daily Deal: today's pack pays +50% (Offers.deal; a quote snapshots it for QuoteTtl)
	return math.floor(math.max(def.base, def.avg * avgDrop(gd)) * Ctx.sys.Offers.dealMult(key))
end

function Robux.packAmount(p: any, key: string): number
	if key == "StarterBundle" then
		return Ctx.sys.Offers.starterAmount(p)
	end
	local q = p.quotes and p.quotes[key]
	if q and Ctx.now() - q.t <= M.QuoteTtl then
		return q.amount
	end
	return computePack(Ctx.data(p.h), key)
end

function Robux.quote(p: any, key: string): { [string]: any }
	local now = Ctx.now()
	if key == "StarterBundle" then
		-- rev 10: the Starter Bundle's Tickets (snapshotted like a pack, so the grant pays what the card shows)
		if p.quotes then
			p.quotes.StarterBundle = nil
		end
		local amt = Ctx.sys.Offers.starterAmount(p)
		p.quotes = p.quotes or {}
		p.quotes.StarterBundle = { amount = amt, t = now }
		return { amount = amt, expires = now + M.QuoteTtl }
	end
	if not PACKS[key] then
		return { amount = 0, expires = 0 }
	end
	local amount = computePack(Ctx.data(p.h), key)
	p.quotes = p.quotes or {}
	p.quotes[key] = { amount = amount, t = now }
	return { amount = amount, expires = now + M.QuoteTtl }
end

-- Passes ----------------------------------------------------------------------------------------------------------------
function Robux.owns(p: any, key: string): boolean
	return p ~= nil and p.passes ~= nil and p.passes[key] == true
end

function Robux.toolOn(p: any, key: string): boolean
	if not Robux.owns(p, key) then
		return false
	end
	local gd = Ctx.data(p.h)
	local t = gd and gd.tools
	return not (type(t) == "table" and t[key] == false)
end

local function applyEffects(p: any)
	Ctx.sys.Players.applyWalk(p)
	Ctx.dirty(p)
end

function Robux.setTool(p: any, key: string, on: boolean): boolean
	if not TOOL_KEYS[key] or not Robux.owns(p, key) then
		return false
	end
	local gd = Ctx.data(p.h)
	if not gd then
		return false
	end
	if type(gd.tools) ~= "table" then
		gd.tools = {}
	end
	gd.tools[key] = on == true
	Ctx.Kit.Handles.setAttr(p.h, "Tool_" .. key, on == true)
	applyEffects(p)
	return true
end

local VIP_ITEMS = { "skin_vipgold", "trail_golddust" }

function Robux.grantPass(p: any, key: string)
	if not M.Passes[key] or Robux.owns(p, key) then
		return
	end
	p.passes = p.passes or {}
	p.passes[key] = true
	local h = p.h
	Ctx.Kit.Handles.setAttr(h, "Pass_" .. key, true)
	if TOOL_KEYS[key] then
		Ctx.Kit.Handles.setAttr(h, "Tool_" .. key, Robux.toolOn(p, key))
	end
	if key == "Vip" then
		Ctx.Kit.Handles.setAttr(h, "VIP", true)
		Ctx.Kit.Store.update(h, function(d)
			for _, id in VIP_ITEMS do
				d.shop.owned[id] = true
			end
		end)
	elseif key == "AllFloors" then
		Ctx.sys.Floors.grantAll(p) -- every join re-applies it (grantPass runs on each ownership check)
	end
	applyEffects(p)
	if p.ready then
		Ctx.event(h, "Purchase", { key = key })
	end
end

function Robux.revokePass(p: any, key: string)
	-- tests only (Test.setPass(h, key, false)); real passes are never revoked mid-session
	if p.passes then
		p.passes[key] = nil
	end
	Ctx.Kit.Handles.setAttr(p.h, "Pass_" .. key, false)
	if TOOL_KEYS[key] then
		Ctx.Kit.Handles.setAttr(p.h, "Tool_" .. key, false)
	end
	if key == "Vip" then
		Ctx.Kit.Handles.setAttr(p.h, "VIP", false)
	end
	applyEffects(p)
end

-- ownership lookup (tests swap it: Robux.setOwnership(fn(userId, passId) -> owned | error))
local ownership: ((number, number) -> boolean)? = nil
function Robux.setOwnership(fn: ((number, number) -> boolean)?)
	ownership = fn
end

local function checkPasses(p: any)
	local h = p.h
	if (h.fake and not ownership) or (not h.fake and not h.player) then
		p.passChecking = false
		return
	end
	local failed = false
	for key, def in M.Passes do
		if def.id > 0 and not Robux.owns(p, key) then
			local ok, owned
			if ownership then
				ok, owned = pcall(ownership :: any, h.id, def.id)
			else
				ok, owned = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, h.id, def.id)
			end
			if not ok then
				failed = true
			elseif owned and Ctx.players[h] == p then
				Robux.grantPass(p, key)
			end
		end
	end
	p.passRetryAt = if failed then Ctx.now() + M.PassRetry else nil
	p.passChecking = false
end

function Robux.onJoin(p: any)
	p.passes = {}
	p.quotes = {}
	for key in M.Passes do
		Ctx.Kit.Handles.setAttr(p.h, "Pass_" .. key, false)
	end
	for key in TOOL_KEYS do
		Ctx.Kit.Handles.setAttr(p.h, "Tool_" .. key, false)
	end
	Ctx.Kit.Handles.setAttr(p.h, "VIP", false)
	local gd = Ctx.data(p.h)
	if gd and type(gd.tools) == "table" then
		gd.tools.AutoPour = nil -- rev 10: Auto-Pour removed
	end
	if not p.h.fake or ownership then
		p.passChecking = true
		if Ctx.manual then
			checkPasses(p)
		else
			task.spawn(checkPasses, p)
		end
	end
end

function Robux.onLeave(p: any)
	p.passRetryAt = nil
end

function Robux.step(_dt: number)
	local now = Ctx.now()
	for _, p in Ctx.order do
		if p.passRetryAt and now >= p.passRetryAt and not p.passChecking then
			p.passChecking = true
			p.passRetryAt = nil
			if Ctx.manual then
				checkPasses(p)
			else
				task.spawn(checkPasses, p)
			end
		end
	end
end

-- Stacking ----------------------------------------------------------------------------------------------------------------
function Robux.boost(p: any): number
	local b = 1
	if Robux.owns(p, "DoubleTickets") then
		b *= 2
	end
	if Robux.owns(p, "Vip") then
		b *= 1 + M.VipBonus
	end
	local inv = Ctx.sys.Invites
	if inv then
		b *= 1 + inv.percent(p) / 100
	end
	b *= Ctx.sys.Offers.boostMult(p) -- rev 10: the Starter Bundle's 30-min x2
	-- owner 2026-12-13: the equipped skin x trail x shape multiplier (Config.CosmeticMult)
	local Shop = Ctx.Kit.Shop
	if Shop and Shop.enabled() then
		b *= Formula.cosmeticMult(Shop.equipped(p.h, "skin"), Shop.equipped(p.h, "trail"), Shop.equipped(p.h, "shape"))
	end
	return b
end

function Robux.carry(p: any, n: number, base: number): (number, number)
	local c = n
	if Motion.rain(Ctx.sys.Machine.attrs, Ctx.now()) then
		c *= Config.Events.RainBalls
	end
	local baseCarry = c
	if Robux.owns(p, "DoubleBalls") then
		c *= 2
	end
	return math.min(c, M.CarryMax * math.max(1, base)), math.min(baseCarry, M.CarryMax * math.max(1, base))
end

-- Receipts ----------------------------------------------------------------------------------------------------------------
local function grant(p: any, key: string): boolean
	local h = p.h
	if PACKS[key] then
		local amount = Robux.packAmount(p, key)
		if p.quotes then
			p.quotes[key] = nil
		end
		Ctx.credit(h, amount, "robux")
		Ctx.event(h, "Purchase", { key = key, amount = amount })
		return true
	elseif key == "StarterBundle" then
		local amount = Ctx.sys.Offers.grantStarter(p)
		Ctx.event(h, "Purchase", { key = key, amount = amount })
		return true
	elseif key == "ServerFever" then
		Ctx.sys.Events.queueFever(h.name)
		Ctx.event(h, "Purchase", { key = key })
		return true
	end
	return false
end

local function finish(h: any, purchaseId: string): string
	if not Robux.saveNow(h) then
		return "NotProcessedYet"
	end
	local ok = receiptUpdate(purchaseId, h.fake, function(_cur)
		return { s = "done", u = h.id, t = os.time() }
	end)
	return if ok then "PurchaseGranted" else "NotProcessedYet"
end

local function core(h: any, key: string, purchaseId: string): string
	local K = Ctx.Kit.Store
	local p = Ctx.players[h]
	if not p or not p.ready or not K.isLoaded(h) or not K.canSave(h) then
		return "NotProcessedYet"
	end
	if not M.Products[key] then
		return "NotProcessedYet"
	end
	local gd = Ctx.data(h)
	if not gd then
		return "NotProcessedYet"
	end
	if inLedger(gd, purchaseId) then
		return finish(h, purchaseId)
	end
	local ok, before = receiptUpdate(purchaseId, h.fake, function(cur)
		if type(cur) == "table" and cur.s == "done" then
			return nil -- keep it
		end
		return { s = "granting", u = h.id, t = os.time() }
	end)
	if not ok then
		return "NotProcessedYet"
	end
	if type(before) == "table" and before.s == "done" then
		return "PurchaseGranted"
	end
	if Ctx.players[h] ~= p then
		return "NotProcessedYet"
	end
	if not grant(p, key) then
		return "NotProcessedYet"
	end
	addLedger(gd, purchaseId)
	Ctx.dirty(p)
	return finish(h, purchaseId)
end

function Robux.processCore(h: any, key: string, purchaseId: string): string
	if type(purchaseId) ~= "string" or purchaseId == "" or inflight[purchaseId] then
		return "NotProcessedYet"
	end
	inflight[purchaseId] = true
	local ok, res = pcall(core, h, key, purchaseId)
	inflight[purchaseId] = nil
	if not ok then
		Ctx.err("ProcessReceipt: " .. tostring(res))
		return "NotProcessedYet"
	end
	return res
end

local function productKey(id: number): string?
	if type(id) ~= "number" or id <= 0 then
		return nil
	end
	for key, def in M.Products do
		if def.id == id then
			return key
		end
	end
	return nil
end

function Robux.process(info: { [string]: any }): Enum.ProductPurchaseDecision
	local player = PlayersService:GetPlayerByUserId(info.PlayerId)
	local h = player and Ctx.Kit.Handles.of(player)
	local key = productKey(info.ProductId)
	if not h or not key then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local r = Robux.processCore(h, key, tostring(info.PurchaseId))
	return if r == "PurchaseGranted" then Enum.ProductPurchaseDecision.PurchaseGranted else Enum.ProductPurchaseDecision.NotProcessedYet
end

local started = false
function Robux.start()
	if started then
		return
	end
	started = true
	MarketplaceService.ProcessReceipt = Robux.process
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player: Player, passId: number, purchased: boolean)
		Robux.onPassPurchased(Ctx.Kit.Handles.of(player), passId, purchased)
	end)
	MarketplaceService.PromptProductPurchaseFinished:Connect(function(userId: number, productId: number, purchased: boolean)
		local h = Ctx.Kit.Handles.get(userId)
		if h then
			Ctx.sys.Offers.finished(h, productId, purchased)
		end
	end)
end

-- a mid-session pass purchase: granted at once (PromptGamePassPurchaseFinished; tests call it directly)
function Robux.onPassPurchased(h: any?, passId: number, purchased: boolean): boolean
	local p = h and Ctx.players[h]
	if not purchased or not p or type(passId) ~= "number" or passId <= 0 then
		return false
	end
	for key, def in M.Passes do
		if def.id == passId then
			Robux.grantPass(p, key)
			return true
		end
	end
	return false
end

-- Tests -----------------------------------------------------------------------------------------------------------------
function Robux.failSaves(n: number)
	failSaves = math.max(0, n)
end

function Robux.failReceiptStore(n: number)
	failReceipts = math.max(0, n)
end

function Robux.lock(purchaseId: string, on: boolean)
	inflight[purchaseId] = if on then true else nil
end

function Robux.resetTest()
	table.clear(inflight)
	table.clear(memReceipts)
	failSaves = 0
	failReceipts = 0
	ownership = nil
end

Robux.receipts = memReceipts

return Robux
