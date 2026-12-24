--!strict
--[[
	Game/Pay: every coin the game pays (contract §5.11). One Currency.credit per payout with itemised lines.
	Pay.credit(h, reason, lines, opts?): number   lines = { { key, amount } } (amounts floored; the sum is credited);
	                                    opts = { silent = true } skips the own GameEvent "pay" (the chute sends "sold")
	Pay.spend(h, amount): boolean       Currency.spend
	Pay.stat(h, key, n)                 adds n to data.game.stats[key] and Kit.count(h, key, n)
	Pay.balance(h): number
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(ReplicatedStorage.Lib.Kit.Server) :: any

local Ctx = require(script.Parent.Ctx)

local Pay = {}

export type Line = { key: string, amount: number }

function Pay.credit(h: any, reason: string, lines: { Line }, opts: { silent: boolean? }?): number
	local total = 0
	local clean = {}
	for _, l in lines do
		local a = math.floor(tonumber(l.amount) or 0)
		total += a
		table.insert(clean, { key = l.key, amount = a })
	end
	total = math.max(0, total)
	if total > 0 then
		Kit.Currency.credit(h, total, reason)
		pcall(Kit.count, h, "coins", total)
	end
	if not (opts and opts.silent) then
		Ctx.emit(h, "pay", { reason = reason, lines = clean, total = total })
	end
	return total
end

function Pay.spend(h: any, amount: number): boolean
	return Kit.Currency.spend(h, math.floor(amount))
end

function Pay.balance(h: any): number
	return Kit.Currency.balance(h)
end

function Pay.stat(h: any, key: string, n: number)
	Kit.Store.update(h, function(d: any)
		local st = d.game.stats
		st[key] = (tonumber(st[key]) or 0) + n
	end)
	pcall(Kit.count, h, key, n)
end

return Pay
