--!strict
--[[
	Game/Cash: Damage = Cash (GDD §7, contract v2 §8). Every accepted hit pays damage x Kit.boost(h), live; the money
	is accumulated per player (fractions kept) and flushed 4x a second: Currency.credit + Score.add + saved stats.

	Cash.add(a, dmg, crit: boolean)   Cash.flush()   Cash.step(dt)   (flushes every Config.Cash.FlushEvery)
	Cash.credit(a, amount, reason)    a one-off payout (KO pool), x boost applied by the caller
	Cash.stat(h, key, n)              data.game[key] += n (saved) and Kit.count for Daily / Milestones
	Cash.reset()
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(ReplicatedStorage.Lib.Kit.Server)
local Config = require(ReplicatedStorage.Shared.Config)
local Ctx = require(script.Parent.Ctx)

local Cash = {}

local acc = 0
local crits: { [number]: number } = {}

function Cash.boost(a: any): number
	local ok, b = pcall(Kit.boost, a.h)
	return if ok and type(b) == "number" and b > 0 then b else 1
end

function Cash.add(a: any, dmg: number, crit: boolean)
	if dmg <= 0 then
		return
	end
	a.cashFrac += dmg * Cash.boost(a)
	a.dmgPending += dmg
	if crit then
		crits[a.h.id] = (crits[a.h.id] or 0) + 1
	end
end

function Cash.stat(h: any, key: string, n: number)
	if n == 0 then
		return
	end
	Kit.Store.update(h, function(d: any)
		d.game[key] = (d.game[key] or 0) + n
	end)
	pcall(Kit.count, h, key, n)
end

function Cash.credit(a: any, amount: number, reason: string): number
	local n = math.floor(amount)
	if n <= 0 or not a.h.present then
		return 0
	end
	Kit.Currency.credit(a.h, n, reason)
	a.earned += n
	return n
end

function Cash.flush()
	for _, a in Ctx.S.Actors.all() do
		local whole = math.floor(a.cashFrac)
		if whole > 0 then
			a.cashFrac -= whole
			Cash.credit(a, whole, "Hit")
		end
		local dmg = math.floor(a.dmgPending)
		if dmg > 0 then
			a.dmgPending -= dmg
			if Kit.Rounds.inRound(a.h) then
				Kit.Score.add(a.h, dmg, "Hit")
			end
			Cash.stat(a.h, "dmgTotal", dmg)
		end
		local c = crits[a.h.id]
		if c and c > 0 then
			crits[a.h.id] = nil
			Cash.stat(a.h, "crits", c)
		end
	end
end

function Cash.step(dt: number)
	acc += dt
	if acc >= Config.Cash.FlushEvery then
		acc = 0
		Cash.flush()
	end
end

function Cash.reset()
	acc = 0
	table.clear(crits)
end

return Cash
