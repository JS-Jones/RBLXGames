--!strict
--[[
	Game/Upgrades: buying upgrades with Tickets (owner: gameplay-engineer; gdd §5.6). The Upgrade remote.
	Upgrades.buy(P, id): { ok, reason?, level, balance }
		reasons: "loading" "unknown" "off" (Gold Ring in M1) "max" "funds"
	Upgrades.costs(h): { [id]: number? }   (nil = max level)
	Sends GameEvent Upgraded { id, level } and schedules a State push.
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
		local lvl = if d then d.upgrades[id] or 1 else 1
		local u = (Config.Upgrades :: any)[id]
		out[id] = if u.Off then nil else Formula.cost(id, lvl)
	end
	return out
end

function Upgrades.buy(p: any, id: string): { [string]: any }
	local K = Ctx.Kit
	local h = p.h
	local d = Ctx.data(h)
	local balance = K.Currency.balance(h)
	if not p.ready or not d then
		return { ok = false, reason = "loading", level = 0, balance = balance }
	end
	local u = (Config.Upgrades :: any)[id]
	if type(u) ~= "table" or u.Base == nil then
		return { ok = false, reason = "unknown", level = 0, balance = balance }
	end
	local lvl = d.upgrades[id] or 1
	if u.Off then
		return { ok = false, reason = "off", level = lvl, balance = balance }
	end
	local cost = Formula.cost(id, lvl)
	if cost == nil then
		return { ok = false, reason = "max", level = lvl, balance = balance }
	end
	if not K.Currency.spend(h, cost) then
		return { ok = false, reason = "funds", level = lvl, balance = balance }
	end
	d.upgrades[id] = lvl + 1
	Ctx.event(h, "Upgraded", { id = id, level = lvl + 1 })
	Ctx.dirty(p)
	return { ok = true, level = lvl + 1, balance = K.Currency.balance(h) }
end

return Upgrades
