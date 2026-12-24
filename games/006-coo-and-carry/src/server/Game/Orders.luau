--!strict
--[[
	Game/Orders: the timed market beats (contract §5.3). G2 = the Market Flash; the Big Order joins in G5.
	Flash: own schedule (Flash.Gap seconds apart, Ctx.rng "flash"), one (town, wanted good) pair for Flash.Length s,
	never the same pair twice in a row, never the Big Order's town; its bubble refills to max at the start and pays
	x Flash.Mult on each player's first Flash.CapWeight weight. workspace attrs FlashTown, FlashGood, FlashUntil,
	FlashNextAt, FlashId; GameEvent "flash" { town, good, untilT, id } / "flashEnd" { town, good } to everyone;
	Kit Announce "FlashStart" { town, good } (display names).

	Orders.Start()   Orders.reset()   Orders.step(now)
	Orders.flash(): { id, town, good, untilT }?      the running flash
	Orders.forceFlash(town, good, seconds?): boolean   tests / admin
	Orders.bigTown(): string?                         the Big Order's town (G5; nil until then)
	Orders.onFlash: { (flash) -> () }                 late-bound listeners (Market refills the bubble)
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(ReplicatedStorage.Lib.Kit.Server) :: any
local Config = require(ReplicatedStorage.Shared.Config)
local Content = require(ReplicatedStorage.Shared.Content) :: any
local Market = require(ReplicatedStorage.Shared.Market)

local Ctx = require(script.Parent.Ctx)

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

function Orders.bigTown(): string?
	return nil
end

function Orders.flash(): Flash?
	return current
end

local function name(tbl: any, id: string): string
	local row = tbl and tbl[id]
	return if type(row) == "table" and type(row.Name) == "string" then row.Name else id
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
	pcall(Kit.Announce.all, "FlashStart", { town = name(Content.Towns, town), good = name(Content.Goods, g) }, { kind = "gold" })
end

function Orders.forceFlash(town: string, g: string, seconds: number?): boolean
	if not Market.wanted(town, g) then
		return false
	end
	begin(town, g, seconds or F.Length)
	return true
end

function Orders.reset()
	current = nil
	last = nil
	serial = 0
	nextAt = Ctx.now() + gap()
	publish()
end

function Orders.Start()
	Orders.reset()
end

function Orders.step(now: number)
	local c = current
	if c and now >= c.untilT then
		current = nil
		Ctx.emitAll("flashEnd", { town = c.town, good = c.good })
		publish()
	end
	if not current and now >= nextAt then
		local big = Orders.bigTown()
		local pool = {}
		for _, p in Market.pairs() do
			local same = last ~= nil and last.town == p.town and last.good == p.good
			if not same and p.town ~= big then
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
