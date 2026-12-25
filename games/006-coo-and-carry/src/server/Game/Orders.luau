--!strict
--[[
	Game/Orders: the timed market beats (contract §5.3). G2 = the Market Flash; the Big Order joins in G5.
	Flash: own schedule (Flash.Gap seconds apart, Ctx.rng "flash"), one (town, wanted good) pair for Flash.Length s,
	never the same pair twice in a row, never the Big Order's town; its bubble refills to max at the start and pays
	x Flash.Mult on each player's first Flash.CapWeight weight. workspace attrs FlashTown, FlashGood, FlashUntil,
	FlashNextAt, FlashId; GameEvent "flash" { town, good, untilT, id } / "flashEnd" { town, good } to everyone;
	Kit Announce "FlashStart" { town, good } (display names). A Flash or a Big Order start rings the town's bell
	(World.Dress.ringBell, pcall: a town without its mesh bell does nothing).

	Orders.Start()   Orders.reset()   Orders.step(now)
	Orders.flash(): { id, town, good, untilT }?      the running flash
	Orders.forceFlash(town, good, seconds?): boolean   tests / admin
	Orders.bigTown(): string?                         the running Big Order's town (nil = none)
	Orders.onFlash: { (flash) -> () }                 late-bound listeners (Market refills the bubble)

	Big Order (gdd 12, G5): driven by Kit Events kind "BigOrder" (KitConfig events: gap = BigOrder.Gap - Length).
	EventStart -> pick (town, good it wants) != the Flash pair; need = NeedBase + NeedPer x humans (1..NeedCapPlayers),
	fixed at the start. workspace attrs OrderTown, OrderGood, OrderNeed, OrderGot, OrderUntil, OrderTally (JSON top 5
	{ { id = Who key, name, n } } of entries with n > 0, <= 1 Hz; kept after the end until the next start).
	Delivery: Market's chute hands order-good units here first (Orders.takeUnit) at the order town: each unit pays
	Mult x the town's sell base (NPC-tagged x Loose.NpcSellMult; the Dovecote x (1 + orderPay)), the first load of the
	order x First. Units are credited one by one (reason "order", silent) and batched into one own GameEvent
	order { what = "delivered", qty, coins, first } when the chute pauses (BatchIdle s). Filled -> GameEvent order
	{ what = "filled" } to all and the order closes at once; else it closes at EventEnd (fizzled).
	Close: Kit Podium (World.PodiumAnchor moved to Layout.Towns[T].podium) shows the top 3 (Postbirds included);
	present humans on it get Podium[rank] x their order pay (reason "orderPodium", order { what = "podium", rank,
	coins }), if filled everyone present who delivered gets Fill x their order pay (reason "orderFill"). Leavers keep
	their units on the tally but forfeit both bonuses. GameEvent order { what = "start" | "end", ... } to all.
	Postbirds: Npcs asks Orders.job(npc) for { town, good, units, earliest } and delivers with Orders.npcDeliver.
	Orders.big(): BigOrder?   Orders.forceOrder(town?, good?, seconds?): boolean   Orders.takeUnit(h, town, cargo)
	Orders.npcDeliver(npc, n): (accepted, coins)   Orders.forget(h)   Orders.endOrder(reason?)
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HttpService = game:GetService("HttpService")

local Kit = require(ReplicatedStorage.Lib.Kit.Server) :: any
local Config = require(ReplicatedStorage.Shared.Config)
local Content = require(ReplicatedStorage.Shared.Content) :: any
local Market = require(ReplicatedStorage.Shared.Market)

local Ctx = require(script.Parent.Ctx)
local Pay = require(script.Parent.Pay)
local Birds = require(script.Parent.Birds)
local Sky = require(ReplicatedStorage.Shared.Sky)

local F = Config.Flash

export type Flash = { id: number, town: string, good: string, untilT: number }

local Orders = {}

Orders.onFlash = {} :: { (Flash) -> () }

local current: Flash? = nil
local last: { town: string, good: string }? = nil
local nextAt = 0
local serial = 0

local function gap(): number
	return Ctx.rng("flash"):NextNumber(F.Gap[1], F.Gap[2])
end

local function publish()
	local c = current
	Ctx.wattr("FlashTown", if c then c.town else "")
	Ctx.wattr("FlashGood", if c then c.good else "")
	Ctx.wattr("FlashUntil", if c then c.untilT else 0)
	Ctx.wattr("FlashId", if c then c.id else 0)
	Ctx.wattr("FlashNextAt", nextAt)
end

local BO = Config.BigOrder

export type Entry = { key: string, name: string, n: number, pay: number, human: boolean, present: boolean, h: any }
export type BigOrder = {
	id: number,
	town: string,
	good: string,
	need: number,
	got: number,
	untilT: number,
	startT: number,
	entries: { [string]: Entry },
	firstKey: string?, -- the first load's deliverer (x First while their batch is open)
	firstOpen: boolean,
	filled: boolean,
	closed: boolean,
	jobs: { [string]: { town: string, good: string, units: number, earliest: number, done: boolean } },
}

local big: BigOrder? = nil
local bigSerial = 0
local tallyAt = -math.huge
local tallyDirty = false
local batches: { [string]: { qty: number, coins: number, acc: number, first: boolean, lastT: number, h: any } } = {}

function Orders.bigTown(): string?
	local b = big
	return if b and not b.closed then b.town else nil
end

function Orders.big(): BigOrder?
	return big
end

function Orders.flash(): Flash?
	return current
end

local function name(tbl: any, id: string): string
	local row = tbl and tbl[id]
	return if type(row) == "table" and type(row.Name) == "string" then row.Name else id
end

-- swings the town's bell (World.Dress); a town without its mesh bell yet (or no World) does nothing
local function ringBell(town: string)
	pcall(function()
		local world = script.Parent.Parent:FindFirstChild("World")
		local dress = world and world:FindFirstChild("Dress")
		if dress and dress:IsA("ModuleScript") then
			(require(dress) :: any).ringBell(town)
		end
	end)
end

local function begin(town: string, g: string, seconds: number)
	serial += 1
	local f = { id = serial, town = town, good = g, untilT = Ctx.now() + seconds }
	current = f
	last = { town = town, good = g }
	for _, fn in Orders.onFlash do
		pcall(fn, f)
	end
	publish()
	Ctx.emitAll("flash", { town = town, good = g, untilT = f.untilT, id = f.id })
	ringBell(town)
	pcall(Kit.Announce.all, "FlashStart", { town = name(Content.Towns, town), good = name(Content.Goods, g) }, { kind = "gold" })
end

function Orders.forceFlash(town: string, g: string, seconds: number?): boolean
	if not Market.wanted(town, g) then
		return false
	end
	begin(town, g, seconds or F.Length)
	return true
end

local function keyOf(x: any): string
	return if x.npc then x.key else "p" .. tostring(x.id)
end

local function nameOf(x: any): string
	if x.player then
		return x.player.DisplayName
	end
	return tostring(x.name or "?")
end

local function humans(): number
	local n = 0
	for _, h in Ctx.handles() do
		if not h.npc then
			n += 1
		end
	end
	return n
end

local function publishTally(force: boolean?)
	local b = big
	if not b then
		return
	end
	local now = Ctx.now()
	if not force and (not tallyDirty or now - tallyAt < 1) then
		return
	end
	tallyAt = now
	tallyDirty = false
	local list = {}
	for _, e in b.entries do
		if e.n > 0 then
			table.insert(list, e)
		end
	end
	table.sort(list, function(a, c)
		if a.n ~= c.n then
			return a.n > c.n
		end
		return a.key < c.key
	end)
	local out = {}
	for i = 1, math.min(5, #list) do
		table.insert(out, { id = list[i].key, name = list[i].name, n = list[i].n })
	end
	Ctx.wattr("OrderTally", HttpService:JSONEncode(out))
end

local function publishBig()
	local b = big
	local live = b ~= nil and not b.closed
	Ctx.wattr("OrderTown", if live and b then b.town else "")
	Ctx.wattr("OrderGood", if live and b then b.good else "")
	Ctx.wattr("OrderNeed", if b then b.need else 0)
	Ctx.wattr("OrderGot", if b then b.got else 0)
	Ctx.wattr("OrderUntil", if live and b then b.untilT else 0)
end

local function entry(b: BigOrder, x: any): Entry
	local k = keyOf(x)
	local e = b.entries[k]
	if not e then
		e = { key = k, name = nameOf(x), n = 0, pay = 0, human = not x.npc, present = true, h = x }
		b.entries[k] = e
	end
	return e :: Entry
end

-- the coins one order unit pays (before the first-load x First)
local function unitPay(b: BigOrder, npcTagged: boolean, x: any): number
	local v = Market.sellBase(b.town, b.good) or 0
	local pay = v * BO.Mult
	if npcTagged then
		pay *= Config.Loose.NpcSellMult
	end
	if not x.npc then
		local perk = 0
		for n = 2, Birds.tier(x, "roost") do
			perk += tonumber((Config.Roost[n] :: any).orderPay) or 0
		end
		pay *= 1 + perk
	end
	return pay
end

local function flushBatch(k: string, emit: boolean)
	local bt = batches[k]
	if not bt then
		return
	end
	batches[k] = nil
	local b = big
	if b and b.firstKey == k then
		b.firstOpen = false
	end
	if emit and bt.qty > 0 and bt.h and not bt.h.npc then
		Ctx.emit(bt.h, "order", { what = "delivered", qty = bt.qty, coins = bt.coins, first = bt.first })
	end
end

local function nameOfTown(t: string): string
	return name(Content.Towns, t)
end

local function anchorTo(town: string)
	local L = Sky.layout()
	local cf = L and L.Towns and L.Towns[town] and L.Towns[town].podium
	local world = Ctx.world
	local a = world and world:FindFirstChild("PodiumAnchor", true)
	if typeof(cf) == "CFrame" and a and a:IsA("BasePart") then
		a.CFrame = cf
	end
end

function Orders.endOrder(reason: string?)
	local b = big
	if not b or b.closed then
		return
	end
	for k in batches do
		flushBatch(k, true)
	end
	b.closed = true
	local filled = b.filled
	local list = {}
	for _, e in b.entries do
		if e.n > 0 then
			table.insert(list, e)
		end
	end
	table.sort(list, function(a, c)
		if a.n ~= c.n then
			return a.n > c.n
		end
		return a.key < c.key
	end)
	local top = {}
	for i = 1, math.min(3, #list) do
		local e = list[i]
		local id = if e.human then e.h.id else -200000 - i
		table.insert(top, { id = id, name = e.name, score = e.n })
	end
	publishTally(true)
	publishBig()
	Ctx.emitAll("order", { what = "end", town = b.town, good = b.good, filled = filled, got = b.got, need = b.need, reason = reason or (if filled then "filled" else "time") })
	pcall(Kit.Announce.all, if filled then "BigOrderFilled" else "BigOrderFizzled", { town = nameOfTown(b.town) }, { kind = "gold" })
	if #top > 0 then
		anchorTo(b.town)
		pcall(Kit.Podium.show, top)
	end
	for i, e in list do
		if not (e.human and e.present) then
			continue
		end
		local h = e.h
		local lines = {}
		local rank = if i <= 3 then i else nil
		if rank then
			local c = math.floor(e.pay * BO.Podium[rank])
			if c > 0 then
				table.insert(lines, { key = "Podium" .. rank, amount = c })
			end
		end
		if filled then
			local c = math.floor(e.pay * BO.Fill)
			if c > 0 then
				table.insert(lines, { key = "Filled", amount = c })
			end
		end
		if rank then
			Pay.stat(h, "bigOrderPodiums", 1)
		end
		local total = 0
		if #lines > 0 then
			total = Pay.credit(h, if rank then "orderPodium" else "orderFill", lines)
		end
		if rank then
			Ctx.emit(h, "order", { what = "podium", rank = rank, coins = total })
		end
	end
end

local function pickPair(): (string?, string?)
	local f = current
	local pool = {}
	for _, p in Market.pairs() do
		if not (f and f.town == p.town and f.good == p.good) then
			table.insert(pool, p)
		end
	end
	if #pool == 0 then
		return nil, nil
	end
	local p = pool[Ctx.rng("bigorder"):NextInteger(1, #pool)]
	return p.town, p.good
end

local function beginBig(town: string, g: string, untilT: number)
	if big and not (big :: BigOrder).closed then
		Orders.endOrder("replaced")
	end
	pcall(Kit.Podium.clear)
	table.clear(batches)
	bigSerial += 1
	ringBell(town)
	local now = Ctx.now()
	local need = BO.NeedBase + BO.NeedPer * math.clamp(humans(), 1, BO.NeedCapPlayers)
	local b: BigOrder = {
		id = bigSerial,
		town = town,
		good = g,
		need = need,
		got = 0,
		untilT = untilT,
		startT = now,
		entries = {},
		firstKey = nil,
		firstOpen = false,
		filled = false,
		closed = false,
		jobs = {},
	}
	big = b
	for _, h in Ctx.handles() do
		entry(b, h)
	end
	local npcs = Ctx.S.Npcs
	if npcs then
		local r = Ctx.rng("bigorder")
		for _, n in npcs.list() do
			b.jobs[n.key] = { town = town, good = g, units = Config.Npc.BigOrderUnits, earliest = now + r:NextNumber(Config.Npc.BigOrderArrive[1], Config.Npc.BigOrderArrive[2]), done = false }
		end
	end
	tallyDirty = true
	publishTally(true)
	publishBig()
	Ctx.emitAll("order", { what = "start", town = town, good = g, need = need, untilT = untilT, id = b.id })
	pcall(Kit.Announce.all, "BigOrderStart", { town = nameOfTown(town), good = name(Content.Goods, g), need = need }, { kind = "gold" })
end

-- tests / admin: start a Big Order now (town and good default to a seeded pick)
function Orders.forceOrder(town: string?, g: string?, seconds: number?): boolean
	local t, gg = town, g
	if not t or not gg then
		t, gg = pickPair()
	end
	if not t or not gg or not Market.wanted(t, gg) then
		return false
	end
	beginBig(t, gg, Ctx.now() + (seconds or BO.Length))
	return true
end

-- the chute at `town`: the index of the topmost stack of the order good (nil = no order unit to hand in here)
function Orders.orderStack(town: string, cargo: { any }): number?
	local b = big
	if not b or b.closed or b.town ~= town then
		return nil
	end
	for i = #cargo, 1, -1 do
		if cargo[i].g == b.good and cargo[i].n > 0 then
			return i
		end
	end
	return nil
end

local function accept(x: any, n: number, npcTagged: boolean): (number, number)
	local b = big
	if not b or b.closed or n <= 0 then
		return 0, 0
	end
	local k = keyOf(x)
	local take = math.min(n, b.need - b.got)
	if take <= 0 then
		return 0, 0
	end
	local now = Ctx.now()
	local bt = batches[k]
	if not bt then
		local first = b.firstKey == nil
		if first then
			b.firstKey = k
			b.firstOpen = true
		end
		bt = { qty = 0, coins = 0, acc = 0, first = first, lastT = now, h = x }
		batches[k] = bt
	end
	local batch = bt :: any
	local e = entry(b, x)
	e.present = true
	local per = unitPay(b, npcTagged, x) * (if batch.first then BO.First else 1)
	local before = math.floor(batch.acc)
	batch.acc += per * take
	local coins = math.floor(batch.acc) - before
	batch.coins += coins
	batch.qty += take
	batch.lastT = now
	e.n += take
	e.pay += coins
	b.got += take
	tallyDirty = true
	publishBig()
	if b.got >= b.need and not b.filled then
		b.filled = true
		Ctx.emitAll("order", { what = "filled", town = b.town })
		Orders.endOrder("filled")
	end
	return take, coins
end

-- a player's chute hands in ONE order unit (Market): pays it, returns the coins (nil = the order didn't take it)
function Orders.takeUnit(h: any, npcTagged: boolean): number?
	local took, coins = accept(h, 1, npcTagged)
	if took <= 0 then
		return nil
	end
	if coins > 0 then
		Pay.credit(h, "order", { { key = "Order", amount = coins } }, { silent = true })
	end
	return coins
end

-- a Postbird's job for the running order (nil = none or done)
function Orders.job(npc: any): any
	local b = big
	if not b or b.closed then
		return nil
	end
	local j = b.jobs[npc.key]
	if j and not j.done then
		return j
	end
	return nil
end

-- a Postbird hands in n units at the order town; its purse gets the pay
function Orders.npcDeliver(npc: any, n: number): (number, number)
	local b = big
	local j = b and b.jobs[npc.key]
	if j then
		j.done = true
	end
	local took, coins = accept(npc, n, false)
	flushBatch(keyOf(npc), false)
	npc.coins = (tonumber(npc.coins) or 0) + coins
	return took, coins
end

-- a leaver keeps their units on the tally but forfeits the end bonuses (gdd 12)
function Orders.forget(h: any)
	local k = keyOf(h)
	batches[k] = nil
	local b = big
	if b and b.entries[k] then
		b.entries[k].present = false
	end
end

local function stepBig(now: number)
	local b = big
	if not b then
		return
	end
	if not b.closed then
		for _, h in Ctx.handles() do
			local k = keyOf(h)
			local e = b.entries[k]
			if not e then
				entry(b, h) -- joining mid-order: on the tally at 0
			elseif not e.present then
				e.present = true -- a rejoin counts again
				e.h = h
			end
		end
		if now >= b.untilT then
			Orders.endOrder("time")
			return
		end
	end
	for k, bt in batches do
		if now - bt.lastT >= 0.4 then
			flushBatch(k, true)
		end
	end
	publishTally(false)
end

local function onEventStart(kind: any, untilT: any)
	if kind ~= "BigOrder" or not Ctx.flags.orders then
		return
	end
	local t, g = pickPair()
	if t and g then
		beginBig(t, g, tonumber(untilT) or (Ctx.now() + BO.Length))
	end
end

local function onEventEnd(kind: any)
	if kind ~= "BigOrder" then
		return
	end
	local b = big
	if b and not b.closed and Ctx.now() >= b.untilT - 0.5 then
		Orders.endOrder("time")
	end
end

function Orders.resetBig()
	big = nil
	table.clear(batches)
	tallyDirty = false
	tallyAt = -math.huge
	pcall(Kit.Podium.clear)
	Ctx.wattr("OrderTally", "[]")
	publishBig()
end

function Orders.reset()
	Orders.resetBig()
	current = nil
	last = nil
	serial = 0
	nextAt = Ctx.now() + gap()
	publish()
end

local hooked = false
function Orders.Start()
	Ctx.S.Orders = Orders
	Orders.reset()
	if not hooked then
		hooked = true
		Kit.Hooks.on("EventStart", onEventStart)
		Kit.Hooks.on("EventEnd", onEventEnd)
	end
end

function Orders.step(now: number)
	stepBig(now)
	local c = current
	if c and now >= c.untilT then
		current = nil
		Ctx.emitAll("flashEnd", { town = c.town, good = c.good })
		publish()
	end
	if not current and now >= nextAt then
		local bigT = Orders.bigTown()
		local pool = {}
		for _, p in Market.pairs() do
			local same = last ~= nil and last.town == p.town and last.good == p.good
			if not same and p.town ~= bigT then
				table.insert(pool, p)
			end
		end
		nextAt = now + gap() -- 90-120 s from one flash start to the next
		if #pool > 0 then
			local p = pool[Ctx.rng("flash"):NextInteger(1, #pool)]
			begin(p.town, p.good, F.Length)
		end
		publish()
	end
end

return Orders
