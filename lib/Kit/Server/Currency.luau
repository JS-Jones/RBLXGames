--!strict
--[[
	Kit.Server.Currency: the saved soft currency (Store blob key `coins`). No Robux anywhere.
	Currency.Start({ name = "Coins", perPoint = 0.1, minimum = 10, winBonus = 20, maxPerRound = 2000 })
	Currency.payout(ctx): (lines, total)      PURE. ctx = { score, rank?, players?, friendPct?, won?, qualifies?, boost? }
		won (K1) overrides "rank 1 with score > 0" when not nil; qualifies = false skips the Minimum line.
		lines (in order, zero lines skipped except Score): { { key = "Score" | "Minimum" | "Winner" | "Friends" | "Cap",
		amount } }. Score = floor(score * perPoint); Minimum tops it up to `minimum`; Winner = winBonus when
		rank 1 with score > 0; Friends = floor(subtotal * friendPct / 100). Over maxPerRound, a NEGATIVE "Cap" line is
		appended so the lines always sum to total. boost (K5, cfg currency.boost(h), e.g. Kit.boost): > 1 appends a
		"Boost" line AFTER the cap (paid multipliers stay honest); nil or <= 1 = byte-identical to before.
	Currency.credit(h, amount, reason): number   adds (floored, >= 0), sends KitEvent Coins { amount, reason, balance }
	Currency.spend(h, amount): boolean           only if the balance covers it
	Currency.balance(h): number    Currency.publish(h) (attribute KitCoins + leaderstat "Coins" if listed)
	Currency.name(): string
]]
local Handles = require(script.Parent.Handles)
local Store = require(script.Parent.Store)
local Hooks = require(script.Parent.Hooks)
local Net = require(script.Parent.Net)
local Protocol = require(script.Parent.Parent.Shared.Protocol)

type Handle = Handles.Handle
export type Line = { key: string, amount: number }

local Currency = {}

local S = { name = "Coins", perPoint = 0.1, minimum = 10, winBonus = 20, maxPerRound = 2000 }

function Currency.Start(settings: { [string]: any }?)
	if settings then
		for k, v in settings do
			(S :: any)[k] = v
		end
	end
end

function Currency.name(): string
	return S.name
end

function Currency.payout(
	ctx: { score: number, rank: number?, players: number?, friendPct: number?, won: boolean?, qualifies: boolean?, boost: number? }
): ({ Line }, number)
	local lines: { Line } = {}
	local score = math.max(0, ctx.score or 0)
	local base = math.floor(score * S.perPoint)
	table.insert(lines, { key = "Score", amount = base })
	local sub = base
	if sub < S.minimum and ctx.qualifies ~= false then
		table.insert(lines, { key = "Minimum", amount = S.minimum - sub })
		sub = S.minimum
	end
	local isWinner = if ctx.won ~= nil then ctx.won else (ctx.rank == 1 and score > 0)
	if isWinner and S.winBonus > 0 then
		table.insert(lines, { key = "Winner", amount = S.winBonus })
		sub += S.winBonus
	end
	local pct = ctx.friendPct or 0
	if pct > 0 then
		local bonus = math.floor(sub * pct / 100)
		if bonus > 0 then
			table.insert(lines, { key = "Friends", amount = bonus })
			sub += bonus
		end
	end
	if S.maxPerRound and sub > S.maxPerRound then
		-- a negative "Cap" line keeps the lines summing to what is actually paid
		table.insert(lines, { key = "Cap", amount = S.maxPerRound - sub })
		sub = S.maxPerRound
	end
	local boost = ctx.boost
	if type(boost) == "number" and boost == boost and boost > 1 and boost < 100 then
		local extra = math.floor(sub * (boost - 1))
		if extra > 0 then
			table.insert(lines, { key = "Boost", amount = extra })
			sub += extra
		end
	end
	return lines, sub
end

function Currency.balance(h: Handle): number
	local d = Store.get(h)
	return if d then d.coins or 0 else 0
end

function Currency.publish(h: Handle)
	local b = Currency.balance(h)
	Handles.setAttr(h, Protocol.Attr.Coins, b)
	Handles.setStat(h, "Coins", b)
end

function Currency.credit(h: Handle, amount: number, reason: string): number
	if type(amount) ~= "number" or amount ~= amount or amount <= 0 or amount == math.huge then
		return Currency.balance(h)
	end
	local a = math.floor(amount)
	local ok = Store.update(h, function(d)
		d.coins = (d.coins or 0) + a
	end)
	if not ok then
		return 0
	end
	Currency.publish(h)
	local b = Currency.balance(h)
	Net.send(h, Protocol.Events.Coins, { amount = a, reason = reason, balance = b })
	Hooks.fire("Dirty", h)
	return b
end

function Currency.spend(h: Handle, amount: number): boolean
	if type(amount) ~= "number" or amount ~= amount or amount < 0 then
		return false
	end
	local ok = false
	Store.update(h, function(d)
		if (d.coins or 0) >= amount then
			d.coins -= amount
			ok = true
		end
	end)
	if ok then
		Currency.publish(h)
		Hooks.fire("Dirty", h)
	end
	return ok
end

return Currency
