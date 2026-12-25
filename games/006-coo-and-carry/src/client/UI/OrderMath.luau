--!strict
--[[
	UI/OrderMath: PURE Big Order logic for the HUD (gdd §12; contract §5.3, §10). No services, no Instances.
	Replicated state: workspace attrs OrderTown, OrderGood, OrderNeed, OrderGot, OrderUntil, OrderTally (JSON top 5
	{ { id, name, n } }, decoded by the caller).

	OrderMath.state(get, now): State?     nil when no order runs; get(key) reads a workspace attr
		State = { town, good, need, got, left, frac (got / need, 0..1), filled, last (in the last 30 s), id (OrderUntil) }
	OrderMath.tally(raw, me): { top: { { name, n, me } } (<= 3), mine: { n, rank }? }   rank 1.. (nil = not on it)
		raw = the decoded OrderTally list; me = your id in any form ("p123", 123, "123")
	OrderMath.same(id, me): boolean       a tally id is you
	OrderMath.pay(town, good, units, sellBase): number   what `units` of the order good pay at T (Mult x sell base)
	OrderMath.rank(n): string             "#1", "#2" ... (the tally's compact place)
]]

local OrderMath = {}

export type State = {
	town: string,
	good: string,
	need: number,
	got: number,
	left: number,
	frac: number,
	filled: boolean,
	last: boolean,
	id: number,
}

local function num(v: any, d: number): number
	return if type(v) == "number" and v == v then v else d
end

function OrderMath.state(get: (string) -> any, now: number, lastSeconds: number?): State?
	local town, good = get("OrderTown"), get("OrderGood")
	if not (type(town) == "string" and town ~= "" and type(good) == "string" and good ~= "") then
		return nil
	end
	local untilAt = num(get("OrderUntil"), 0)
	local left = untilAt - now
	if left <= 0 then
		return nil
	end
	local need = math.max(1, num(get("OrderNeed"), 1))
	local got = math.max(0, num(get("OrderGot"), 0))
	return {
		town = town,
		good = good,
		need = need,
		got = got,
		left = left,
		frac = math.clamp(got / need, 0, 1),
		filled = got >= need,
		last = left <= (lastSeconds or 30),
		id = untilAt,
	}
end

function OrderMath.same(id: any, me: any): boolean
	local function norm(v: any): string
		local s = tostring(v or "")
		return if string.match(s, "^%d+$") then "p" .. s else s
	end
	local a = norm(id)
	return a ~= "" and a == norm(me)
end

function OrderMath.tally(raw: any, me: any): { top: { { name: string, n: number, me: boolean } }, mine: { n: number, rank: number }? }
	local list = {}
	if type(raw) == "table" then
		for _, e in raw do
			if type(e) == "table" then
				local n = tonumber(e.n)
				if n and n == n and n > 0 then
					table.insert(list, { id = e.id, name = tostring(e.name or "?"), n = math.floor(n) })
				end
			end
		end
	end
	table.sort(list, function(a, b)
		return a.n > b.n
	end)
	local top = {}
	local mine: { n: number, rank: number }? = nil
	for i, e in list do
		local isMe = OrderMath.same(e.id, me)
		if isMe then
			mine = { n = e.n, rank = i }
		end
		if i <= 3 then
			table.insert(top, { name = e.name, n = e.n, me = isMe })
		end
	end
	return { top = top, mine = mine }
end

function OrderMath.pay(town: string, good: string, units: number, sellBase: (string, string) -> number?, mult: number?): number
	local v = sellBase(town, good)
	if not v or units <= 0 then
		return 0
	end
	return math.floor(units * v * (mult or 2) + 0.5)
end

function OrderMath.rank(n: number): string
	return "#" .. tostring(n)
end

return OrderMath
