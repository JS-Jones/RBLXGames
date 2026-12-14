--!strict
-- QA: kit fixes K1 (currency.won / qualifies; the default path unchanged) and K2 (leaderstat labels, "Wins" key).
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")

local Demo = require(SSS.Server.Demo) :: any
Demo.Start({ manual = true })
local Kit = require(RS.Lib.Kit.Server) :: any
local Config = require(RS.Shared.Config) :: any
local T = Kit.Test
local C = Config.Currency

local function fresh()
	C.won = nil
	C.qualifies = nil
	T.reset()
	Demo.Test.clear()
end

local function keys(lines: { any }): string
	local k = {}
	for _, l in lines do
		table.insert(k, l.key .. "=" .. l.amount)
	end
	return table.concat(k, ",")
end

test("K1 payout (pure): won = nil is byte-identical to the rank-1 rule", function()
	local cases = {
		{ score = 100, rank = 1 },
		{ score = 100, rank = 2 },
		{ score = 0, rank = 1 },
		{ score = 30, rank = 2, friendPct = 10 },
		{ score = 5000, rank = 1 },
	}
	for i, c in cases do
		local l1, t1 = Kit.Currency.payout(c)
		local c2 = table.clone(c) :: any
		c2.won = nil
		c2.qualifies = nil
		local l2, t2 = Kit.Currency.payout(c2)
		expect(t1 == t2 and keys(l1) == keys(l2), "case " .. i .. " differs: " .. keys(l1) .. " vs " .. keys(l2))
	end
end)

test("K1 payout (pure): won overrides rank, qualifies=false skips Minimum", function()
	local l, t = Kit.Currency.payout({ score = 100, rank = 3, won = true })
	expect(keys(l) == "Score=20,Winner=" .. C.winBonus, "won=true rank 3: " .. keys(l))
	expect(t == 20 + C.winBonus, "total " .. t)
	l = Kit.Currency.payout({ score = 100, rank = 1, won = false })
	expect(keys(l) == "Score=20", "won=false rank 1: " .. keys(l))
	l, t = Kit.Currency.payout({ score = 0, rank = 2, qualifies = false })
	expect(keys(l) == "Score=0" and t == 0, "qualifies=false: " .. keys(l))
	l = Kit.Currency.payout({ score = 0, rank = 2, qualifies = true })
	expect(keys(l) == "Score=0,Minimum=" .. C.minimum, "qualifies=true: " .. keys(l))
end)

test("K1 round: default path still makes rank 1 the winner", function()
	fresh()
	local a = T.addFake("Top", -7501)
	local b = T.addFake("Low", -7502)
	expect(T.toPhase("Playing", 30), "not playing")
	Kit.Score.add(a, 100)
	T.endRound()
	expect(T.results(a).you.won == true and T.results(b).you.won == false, "you.won default")
	expect(Kit.Store.get(a).wins == 1 and Kit.Store.get(b).wins == 0, "wins default")
	expect(T.results(a).coins.total == 45, "default winner pay " .. T.results(a).coins.total)
end)

test("K1 round: a game-decided team win (won runs before onRoundEnd, sees the reason)", function()
	fresh()
	local seen = {}
	local a = T.addFake("Turret", -7511)
	local b = T.addFake("Pigeon", -7512)
	C.won = function(h, reason, entry)
		seen[h.id] = reason
		expect(entry ~= nil and entry.id == h.id, "entry passed")
		return h.id == b.id
	end
	C.qualifies = function(h)
		return h.id ~= a.id
	end
	expect(T.toPhase("Playing", 30), "not playing")
	Kit.Score.add(a, 100)
	T.endRound("teamwin")
	expect(seen[a.id] == "teamwin" and seen[b.id] == "teamwin", "won got the reason")
	local ra, rb = T.results(a), T.results(b)
	expect(ra.you.won == false and rb.you.won == true, "you.won from the hook")
	expect(keys(ra.coins.lines) == "Score=20", "a lines " .. keys(ra.coins.lines))
	expect(keys(rb.coins.lines) == "Score=0,Minimum=" .. C.minimum .. ",Winner=" .. C.winBonus, "b lines " .. keys(rb.coins.lines))
	expect(Kit.Store.get(a).wins == 0 and Kit.Store.get(b).wins == 1, "wins from the hook")
	expect(b.stats.Wins == nil or b.stats.Wins == 1, "Wins stat")
	C.won = nil
	C.qualifies = nil
end)

test("K2: labels name the IntValue, setStat still takes the key; no labels = unchanged", function()
	Kit.Handles.setStatOrder({ "Coins", "Wins" }, { Coins = "Crumbs" })
	expect(Kit.Handles.statName("Coins") == "Crumbs" and Kit.Handles.statName("Wins") == "Wins", "label map")
	local h = Kit.Handles.fake("LabelFake", -7521)
	Kit.Handles.setStat(h, "Coins", 42)
	Kit.Handles.setStat(h, "Wins", 3)
	Kit.Handles.setStat(h, "Score", 9) -- not listed: ignored
	expect(h.stats.Coins == 42 and h.stats.Wins == 3 and h.stats.Score == nil, "stats by key")
	Kit.Handles.setStatOrder({ "Coins", "Score" })
	expect(Kit.Handles.statName("Coins") == "Coins", "no labels = key names (003 unchanged)")
	Kit.Handles.setStat(h, "Score", 7)
	expect(h.stats.Score == 7, "Score listed without labels")
	Kit.Handles.setStatOrder(Config.Score.leaderstats or { "Score", "Lives", "Best" })
end)
