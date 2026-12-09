--!strict
-- QA: round payout (score-based + minimum + winner + friends), coin lines vs total, KitCoins and the saved blob.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")

local Demo = require(SSS.Server.Demo) :: any
Demo.Start({ manual = true })
local Kit = require(RS.Lib.Kit.Server) :: any
local Config = require(RS.Shared.Config) :: any
local T = Kit.Test
local C = Config.Currency

local function fresh()
	T.reset()
	Demo.Test.clear()
end

local function sum(lines: { any }): number
	local s = 0
	for _, l in lines do
		s += l.amount
	end
	return s
end

local function keys(lines: { any }): string
	local k = {}
	for _, l in lines do
		table.insert(k, l.key .. "=" .. l.amount)
	end
	return table.concat(k, ",")
end

test("payout (pure): score 0 pays exactly the minimum", function()
	local lines, total = Kit.Currency.payout({ score = 0, rank = 1, players = 1 })
	expect(total == C.minimum, "total " .. total)
	expect(keys(lines) == "Score=0,Minimum=" .. C.minimum, "lines " .. keys(lines))
	expect(sum(lines) == total, "lines don't sum")
end)

test("payout (pure): score-based, winner bonus, friend bonus; lines always sum to the total", function()
	local cases = {
		{ ctx = { score = 30, rank = 2 }, want = 10, keys = "Score=6,Minimum=4" },
		{ ctx = { score = 100, rank = 2 }, want = 20, keys = "Score=20" },
		{ ctx = { score = 100, rank = 1 }, want = 45, keys = "Score=20,Winner=25" },
		{ ctx = { score = 100, rank = 1, friendPct = 10 }, want = 49, keys = "Score=20,Winner=25,Friends=4" },
		{ ctx = { score = 0, rank = 1, friendPct = 30 }, want = 13, keys = "Score=0,Minimum=10,Friends=3" },
		{ ctx = { score = 57, rank = 3 }, want = 11, keys = "Score=11" },
	}
	for i, c in cases do
		local lines, total = Kit.Currency.payout(c.ctx)
		expect(total == c.want, "case " .. i .. " total " .. total .. " want " .. c.want)
		expect(keys(lines) == c.keys, "case " .. i .. " lines " .. keys(lines))
		expect(sum(lines) == total, "case " .. i .. " lines sum " .. sum(lines) .. " ~= total " .. total)
	end
end)

test("payout (pure): the maxPerRound cap keeps lines summing to the total", function()
	local lines, total = Kit.Currency.payout({ score = 5000, rank = 1, players = 4 })
	expect(total == C.maxPerRound, "total " .. total .. " should be capped at " .. C.maxPerRound)
	expect(sum(lines) == total, "capped payout: lines sum " .. sum(lines) .. " (" .. keys(lines) .. ") but total " .. total)
end)

test("round payout: KitCoins, Coins event, Results lines and the saved blob agree", function()
	fresh()
	local a = T.addFake("Rich", -7201)
	local b = T.addFake("Poor", -7202)
	expect(T.toPhase("Playing", 30), "not playing")
	Kit.Score.add(a, 100)
	T.clearOutbox(a)
	T.clearOutbox(b)
	T.endRound()
	expect(Kit.Rounds.phase() == "Results", "not results")
	for _, h in { a, b } do
		local p = T.results(h)
		expect(p and p.coins, h.name .. " no coins in Results")
		local _, want = Kit.Currency.payout({ score = Kit.Score.get(h), rank = p.you.rank, players = 2 })
		expect(p.coins.total == want, h.name .. " total " .. p.coins.total .. " want " .. want)
		expect(sum(p.coins.lines) == p.coins.total, h.name .. " lines don't sum")
		local coinEvents = T.outbox(h, "Coins")
		local round = nil
		local credited = 0
		for _, e in coinEvents do
			credited += e.amount
			if e.reason == "Round" then
				round = e
			end
		end
		expect(round and round.amount == p.coins.total, h.name .. " Round Coins event")
		expect(credited == p.coins.balance, h.name .. " credits " .. credited .. " vs balance " .. p.coins.balance)
		expect(h.attrs.KitCoins == p.coins.balance, h.name .. " KitCoins " .. tostring(h.attrs.KitCoins))
		local blob = Kit.Store.get(h)
		expect(blob.coins == p.coins.balance, h.name .. " blob coins " .. tostring(blob.coins))
		expect(blob.rounds == 1, h.name .. " rounds counter " .. tostring(blob.rounds))
	end
	expect(T.results(a).coins.total == 45, "winner with 100 pts should earn 45")
	expect(T.results(b).coins.total == C.minimum, "score 0 should earn the minimum")
	expect(Kit.Store.get(a).wins == 1 and Kit.Store.get(b).wins == 0, "wins counter")
	-- persists through leave + rejoin
	local bal = a.attrs.KitCoins
	T.removeFake(a)
	local a2 = T.addFake("Rich", -7201)
	expect(a2.attrs.KitCoins == bal and Kit.Currency.balance(a2) == bal, "coins lost on rejoin")
	expect(T.state(a2).coins == bal and T.state(a2).wins == 1, "State payload coins/wins")
end)

test("coins rise round after round", function()
	fresh()
	local a = T.addFake("Grind")
	local prev = 0
	for r = 1, 3 do
		local res = T.simulateRound(300, 0.25)
		expect(res ~= nil, "round " .. r .. " never ended")
		expect(a.attrs.KitCoins > prev, "coins didn't rise in round " .. r .. ": " .. tostring(a.attrs.KitCoins))
		prev = a.attrs.KitCoins
	end
end)

test("credit / spend reject bad amounts", function()
	fresh()
	local a = T.addFake("Bad")
	Kit.Currency.credit(a, 50, "Test")
	expect(Kit.Currency.balance(a) == 50, "credit")
	Kit.Currency.credit(a, 0 / 0, "Test")
	Kit.Currency.credit(a, -10, "Test")
	Kit.Currency.credit(a, math.huge, "Test")
	expect(Kit.Currency.balance(a) == 50, "bad credit changed balance " .. Kit.Currency.balance(a))
	expect(Kit.Currency.spend(a, 60) == false and Kit.Currency.balance(a) == 50, "overspend")
	expect(Kit.Currency.spend(a, 0 / 0) == false, "NaN spend")
	expect(Kit.Currency.spend(a, 20) == true and a.attrs.KitCoins == 30, "spend / KitCoins")
	T.reset()
end)
