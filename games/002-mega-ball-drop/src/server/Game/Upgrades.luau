--!strict
--[[
	Game/Upgrades rev 4: buying upgrades with Tickets (owner: gameplay-engineer; gdd §5.9, contract §3). The Upgrade remote.
	Upgrades.buy(P, id, count?): { ok, reason?, level, bought, balance }
		buys up to `count` levels in order (default 1; 1000 = BUY MAX) while affordable; at least one must fit.
		reasons: "loading" "unknown" "max" "funds"
	Upgrades.costs(h): { [id]: number? }   (nil = max level)
	Upgrades.maxBuy(h): { [id]: { levels, cost } }   the BUY MAX preview
	Sends GameEvent Upgraded { id, level, bought } and schedules a State push.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ctx = require(script.Parent.Ctx)
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Formula = require(Shared.Formula)

local Upgrades = {}

function Upgrades.costs(h: any): { [string]: number? }
	local d = Ctx.data(h)
	local out: { [string]: number? } = {}
	for _, id in Config.Upgrades.Order do
		out[id] = Formula.cost(id, if d then d.upgrades[id] or 1 else 1)
	end
	return out
end

function Upgrades.maxBuy(h: any): { [string]: { levels: number, cost: number } }
	local d = Ctx.data(h)
	local balance = Ctx.Kit.Currency.balance(h)
	local out = {}
	for _, id in Config.Upgrades.Order do
		local levels, cost = Formula.buyMax(id, if d then d.upgrades[id] or 1 else 1, balance)
		out[id] = { levels = levels, cost = cost }
	end
	return out
end

function Upgrades.buy(p: any, id: string, count: number?): { [string]: any }
	local K = Ctx.Kit
	local h = p.h
	local d = Ctx.data(h)
	local balance = K.Currency.balance(h)
	if not p.ready or not d then
		return { ok = false, reason = "loading", level = 0, bought = 0, balance = balance }
	end
	local u = (Config.Upgrades :: any)[id]
	if type(u) ~= "table" or u.Base == nil then
		return { ok = false, reason = "unknown", level = 0, bought = 0, balance = balance }
	end
	local lvl = d.upgrades[id] or 1
	if Formula.cost(id, lvl) == nil then
		return { ok = false, reason = "max", level = lvl, bought = 0, balance = balance }
	end
	local want = math.clamp(math.floor(count or 1), 1, 1000)
	local levels, cost = Formula.buyMax(id, lvl, balance, want)
	if levels <= 0 or not K.Currency.spend(h, cost) then
		return { ok = false, reason = "funds", level = lvl, bought = 0, balance = balance }
	end
	d.upgrades[id] = lvl + levels
	Ctx.event(h, "Upgraded", { id = id, level = lvl + levels, bought = levels })
	Ctx.dirty(p)
	return { ok = true, level = lvl + levels, bought = levels, balance = K.Currency.balance(h) }
end

return Upgrades
