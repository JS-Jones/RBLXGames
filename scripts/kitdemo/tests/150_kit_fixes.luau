--!strict
-- QA: kit fixes K1 (currency.won / qualifies; the default path unchanged), K2 (leaderstat labels, "Wins" key),
-- K4 (Rounds.shorten), K5 (currency.boost line), K6 (Robux-only shop items), K7 (VIP chip spellings).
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
	C.boost = nil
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

test("K4: Rounds.shorten cuts the Lobby to the countdown, never lengthens, false outside the Lobby", function()
	fresh()
	T.addFake("ReadyA", -7531)
	T.addFake("ReadyB", -7532)
	T.step(0.1)
	expect(Kit.Rounds.phase() == "Lobby", "phase " .. Kit.Rounds.phase())
	expect(Kit.Rounds.shorten(Config.Rounds.countdown) == true, "shorten refused in the Lobby")
	T.step(0.1)
	expect(Kit.Rounds.phase() == "Countdown", "not in Countdown after shorten: " .. Kit.Rounds.phase())
	expect(Kit.Rounds.timeLeft() <= Config.Rounds.countdown, "time left " .. Kit.Rounds.timeLeft())
	expect(Kit.Rounds.shorten(Config.Rounds.lobby) == false, "shorten lengthened the lobby")
	expect(T.toPhase("Playing", Config.Rounds.countdown + 1), "round did not start after the countdown")
	expect(Kit.Rounds.shorten(1) == false, "shorten worked while Playing")
end)

test("K5: currency.boost adds a Boost line after the cap; nil = unchanged", function()
	local l, t = Kit.Currency.payout({ score = 100, rank = 2, boost = 2 })
	expect(keys(l) == "Score=20,Boost=20" and t == 40, "boost x2: " .. keys(l))
	l, t = Kit.Currency.payout({ score = 100, rank = 2, boost = 1 })
	expect(keys(l) == "Score=20" and t == 20, "boost 1: " .. keys(l))
	l, t = Kit.Currency.payout({ score = 100000, rank = 2, boost = 1.25 })
	expect(t == math.floor(C.maxPerRound * 1.25) and l[#l].key == "Boost", "boost after cap: " .. keys(l))
	fresh()
	local a = T.addFake("Booster", -7541)
	local b = T.addFake("Plain", -7542)
	C.boost = function(h)
		return if h.id == a.id then 2 else 1
	end
	expect(T.toPhase("Playing", 30), "not playing")
	Kit.Score.add(a, 100)
	Kit.Score.add(b, 50)
	T.endRound()
	C.boost = nil
	local ra, rb = T.results(a), T.results(b)
	expect(string.find(keys(ra.coins.lines), "Boost=") ~= nil, "a has no Boost line: " .. keys(ra.coins.lines))
	expect(string.find(keys(rb.coins.lines), "Boost") == nil, "b got a Boost line: " .. keys(rb.coins.lines))
end)

test("K6: a Shop item with pass is Robux-only (buy = pass), the pass grant owns it", function()
	fresh()
	local a = T.addFake("PassBuyer", -7551)
	Kit.Currency.credit(a, 100000, "test")
	local item = Kit.Shop.item("skin_sunset") :: any
	expect(item ~= nil, "demo item missing")
	item.pass = "Vip"
	local ok, why = Kit.Shop.buy(a, "skin_sunset")
	local bal = Kit.Currency.balance(a)
	item.pass = nil
	expect(not ok and why == "pass", "pass item sold for coins: " .. tostring(why))
	expect(bal == 100000, "coins spent on a pass item")
	Kit.Robux.grantPass(a, "Vip")
	expect(Kit.Shop.owns(a, "skin_sunset"), "pass grant did not own the item")
end)

test("K7: the default VIP tag chip reads KitPass_Vip AND KitPass_VIP (a pass keyed \"VIP\")", function()
	local Tags = require(RS.Lib.Kit.UI.Tags) :: any
	local seen = {}
	for _, c in Tags.defaults() do
		seen[c.attr] = c.text(true)
	end
	expect(seen.KitPass_Vip == "VIP" and seen.KitPass_VIP == "VIP", "VIP chips: " .. tostring(seen.KitPass_Vip) .. "/" .. tostring(seen.KitPass_VIP))
	local p = nil
	for _, c in Tags.defaults() do
		if c.attr == "KitPrestige" then
			p = c.text(3)
		end
	end
	expect(p == "P3", "prestige chip kept: " .. tostring(p))
end)

test("K8 prestige curve: linear default unchanged, pow = factor^level (game 005)", function()
	fresh()
	local P = Kit.Prestige
	local a = T.addFake("Ann")
	local v = P.preview(a)
	expect(v.bonus == 1 and v.nextBonus == 1.5 and P.multAt(2) == 2, "linear default " .. v.nextBonus)
	P.configure({ curve = "pow", factor = 2, cap = 1e300 })
	local ok, err = pcall(function()
		expect(P.preview(a).nextBonus == 2, "pow preview")
		local mults = {}
		for _ = 1, 3 do
			Kit.Currency.credit(a, P.cost(P.level(a)) :: number, "test")
			local r = T.action(a, "Prestige", true)
			expect(r.ok, "prestige " .. tostring(r.reason))
			table.insert(mults, P.mult(a))
			T.run(2, 1) -- the action's rate limit
		end
		expect(mults[1] == 2 and mults[2] == 4 and mults[3] == 8, "x2 x4 x8: " .. table.concat(mults, ","))
		expect(Kit.boost(a) == 8, "boost " .. Kit.boost(a))
		expect(P.cost(40) ~= nil, "cap 1e300 runs past 2^53")
	end)
	P.configure({ curve = "linear", cap = 2 ^ 53 })
	if not ok then
		error(err)
	end
end)
