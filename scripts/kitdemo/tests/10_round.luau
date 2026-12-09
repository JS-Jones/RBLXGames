--!strict
-- QA: a full round through the kit (Lobby -> Countdown -> Playing -> Results -> Lobby) with fake players.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")

local Demo = require(SSS.Server.Demo) :: any
Demo.Start({ manual = true })
local Kit = require(RS.Lib.Kit.Server) :: any
local Config = require(RS.Shared.Config) :: any
local T = Kit.Test

local function fresh()
	T.reset()
	Demo.Test.clear()
end

-- one step, then every listed fake taps all of its live targets (a perfect player)
local function botStep(list: { any }, dt: number?)
	T.step(dt or 0.1)
	for _, h in list do
		for _, id in Demo.Test.targets(h) do
			Demo.Test.hit(h, id)
		end
	end
end

local function wattr(k: string): any
	return workspace:GetAttribute(k)
end

test("0 players: the lobby waits and never starts a round", function()
	fresh()
	local r0 = Kit.Rounds.number()
	T.run(60, 0.25)
	expect(Kit.Rounds.phase() == "Lobby", "phase " .. Kit.Rounds.phase())
	expect(wattr("KitPhase") == "Lobby", "KitPhase " .. tostring(wattr("KitPhase")))
	expect(wattr("KitWaiting") == true, "KitWaiting should be true")
	expect(wattr("KitTimeLeft") == 0, "KitTimeLeft while waiting " .. tostring(wattr("KitTimeLeft")))
	expect(Kit.Rounds.number() == r0, "a round started with nobody")
end)

test("lobby and countdown: KitTimeLeft counts down whole seconds, Countdown starts at <= 5 s", function()
	fresh()
	local a = T.addFake("Ann")
	T.step(0.25)
	expect(wattr("KitWaiting") == false, "waiting with a player")
	expect(wattr("KitPhase") == "Lobby", "phase " .. tostring(wattr("KitPhase")))
	local first = wattr("KitTimeLeft")
	expect(first == Config.Rounds.lobby, "first lobby time " .. tostring(first))
	local seen: { [string]: { number } } = { Lobby = {}, Countdown = {} }
	local guard = 0
	while Kit.Rounds.phase() ~= "Playing" and guard < 400 do
		guard += 1
		local p = wattr("KitPhase")
		local list = seen[p]
		expect(list ~= nil, "unexpected phase " .. tostring(p))
		local tl = wattr("KitTimeLeft")
		if #list == 0 or list[#list] ~= tl then
			table.insert(list, tl)
		end
		local ends = wattr("KitPhaseEndsAt")
		expect(type(ends) == "number" and math.abs(ends - (Kit.Clock.now() + Kit.Rounds.timeLeft())) <= 0.6, "KitPhaseEndsAt off")
		T.step(0.25)
	end
	expect(Kit.Rounds.phase() == "Playing", "never reached Playing")
	-- strictly decreasing, one second at a time
	for _, p in { "Lobby", "Countdown" } do
		local l = seen[p]
		for i = 2, #l do
			expect(l[i] == l[i - 1] - 1, p .. " countdown jumped " .. l[i - 1] .. " -> " .. l[i])
		end
	end
	expect(#seen.Countdown == Config.Rounds.countdown, "countdown values " .. table.concat(seen.Countdown, ","))
	expect(seen.Countdown[1] == Config.Rounds.countdown and seen.Countdown[#seen.Countdown] == 1, "countdown 5..1: " .. table.concat(seen.Countdown, ","))
	expect(seen.Lobby[#seen.Lobby] == Config.Rounds.countdown + 1, "lobby should hand over after 6: " .. table.concat(seen.Lobby, ","))
	expect(a.attrs.KitInRound == true, "fake not in round")
	expect(#T.outbox(a, "RoundStart") == 1, "RoundStart not sent")
	local rs = T.outbox(a, "RoundStart")[1]
	expect(rs.lives == 3 and rs.roundTime == Config.Rounds.roundTime and rs.late == false, "RoundStart payload")
end)

test("full round to timeout with 2 perfect bots, a late joiner and a too-late joiner", function()
	fresh()
	local a = T.addFake("Ann")
	local b = T.addFake("Ben")
	expect(T.toPhase("Playing", 30), "not playing")
	local round = wattr("KitRound")
	expect(type(round) == "number" and round >= 1, "KitRound")
	expect(wattr("KitTimeLeft") == Config.Rounds.roundTime, "round time at start " .. tostring(wattr("KitTimeLeft")))
	local bots = { a, b }
	local late, tooLate = nil, nil
	local lastLeft = wattr("KitTimeLeft")
	local guard = 0
	while Kit.Rounds.phase() == "Playing" and guard < 1200 do
		guard += 1
		botStep(bots)
		if Kit.Rounds.phase() == "Playing" then
			local tl = wattr("KitTimeLeft")
			expect(tl <= lastLeft, "round timer went up " .. lastLeft .. " -> " .. tl)
			lastLeft = tl
		end
		if not late and Kit.Rounds.elapsed() >= 10 then
			late = T.addFake("Cal")
			expect(late.attrs.KitInRound == true, "late joiner (10 s) not entered")
			local rs = T.outbox(late, "RoundStart")
			expect(#rs == 1 and rs[1].late == true, "late RoundStart")
			table.insert(bots, late)
		end
		if not tooLate and Kit.Rounds.elapsed() >= Config.Rounds.lateJoinUntil + 2 then
			tooLate = T.addFake("Dot")
			expect(tooLate.attrs.KitInRound == false, "joined after lateJoinUntil but entered")
			local r = T.action(tooLate, "Enter")
			expect(r.ok and r.data and r.data.next == true, "Enter after cut-off should say next")
		end
	end
	expect(Kit.Rounds.phase() == "Results", "phase " .. Kit.Rounds.phase())
	expect(T.lastReason() == "timeout", "reason " .. tostring(T.lastReason()))
	expect(Kit.Score.get(a) > 0 and Kit.Score.get(b) > 0, "bots scored nothing")
	for _, h in { a, b, late } do
		expect(not Kit.Lives.isOut(h), h.name .. " went out despite perfect play")
		local res = T.outbox(h, "Results")
		expect(#res == 1, h.name .. " Results count " .. #res)
		local p = res[1]
		expect(p.round == round and p.reason == "timeout", "payload round/reason")
		expect(#p.ranking == 3, "ranking size " .. #p.ranking)
		for i = 2, #p.ranking do
			expect(p.ranking[i - 1].score >= p.ranking[i].score, "ranking not sorted")
			expect(p.ranking[i].rank == i, "rank numbers")
		end
		expect(p.winner and p.winner.id == p.ranking[1].id and p.winner.score == p.ranking[1].score, "winner = ranking[1]")
		expect(p.you and p.you.score == Kit.Score.get(h), "you.score")
		expect(p.ranking[p.you.rank].id == h.id, "you.rank points at yourself")
		expect(p.coins and p.coins.total >= Config.Currency.minimum and #p.coins.lines >= 1, "coins")
		expect(p.coins.balance == h.attrs.KitCoins, "coins balance vs KitCoins")
		expect(p.nextGoal and type(p.nextGoal.kind) == "string", "nextGoal")
		expect(h.attrs.KitInRound == false, "KitInRound still true in Results")
	end
	local pd = T.outbox(tooLate, "Results")
	expect(#pd == 1 and pd[1].you == nil and pd[1].coins == nil and pd[1].nextGoal ~= nil, "non-participant Results shape")
	expect(wattr("KitPhase") == "Results", "KitPhase Results")
	expect(T.toPhase("Lobby", Config.Rounds.results + 1), "Results never returned to Lobby")
	expect(T.toPhase("Playing", 30), "second round never started")
	expect(wattr("KitRound") == round + 1, "KitRound didn't advance")
	expect(tooLate.attrs.KitInRound == true, "queued-for-next player not in round 2")
	T.endRound("forced")
	expect(T.lastReason() == "forced", "forced reason")
end)

test("solo round where nobody scores: allOut, no winner, minimum coins", function()
	fresh()
	local a = T.addFake("Solo")
	expect(T.toPhase("Playing", 30), "not playing")
	local res, reason = T.simulateRound(200, 0.1)
	expect(res ~= nil, "round never ended")
	expect(reason == "allOut", "reason " .. tostring(reason))
	local p = res[a.id]
	expect(p and p.winner == nil, "winner should be nil at score 0")
	expect(p.coins.total == Config.Currency.minimum, "minimum payout " .. tostring(p.coins.total))
	expect(#T.outbox(a, "Results") == 1, "Results in outbox")
end)

test("4 fake players, idle: every one gets Results, the round ends allOut", function()
	fresh()
	local list = {}
	for i = 1, 4 do
		table.insert(list, T.addFake("Bot" .. i))
	end
	local res, reason = T.simulateRound(300, 0.1)
	expect(res ~= nil, "simulateRound timed out")
	expect(reason == "allOut", "reason " .. tostring(reason))
	for _, h in list do
		local p = res[h.id]
		expect(p and #p.ranking == 4, "ranking for " .. h.name)
		expect(h.attrs.KitOut == true and h.attrs.KitLives == 0, h.name .. " not out")
		expect(#T.outbox(h, "Results") == 1, "Results count")
	end
end)

test("everyone leaves mid-round: reason empty, back to the lobby", function()
	fresh()
	local list = {}
	for i = 1, 4 do
		table.insert(list, T.addFake("Gone" .. i))
	end
	expect(T.toPhase("Playing", 30), "not playing")
	T.run(2)
	for i = 1, 3 do
		T.removeFake(list[i])
		T.step(0.1)
		expect(Kit.Rounds.isPlaying(), "round ended with players still present")
	end
	T.removeFake(list[4])
	T.step(0.1)
	T.step(0.1)
	expect(Kit.Rounds.phase() == "Results" and T.lastReason() == "empty", "empty end: " .. Kit.Rounds.phase() .. " " .. tostring(T.lastReason()))
	expect(T.toPhase("Lobby", 15), "not back to lobby")
	T.run(30, 0.25)
	expect(Kit.Rounds.phase() == "Lobby" and wattr("KitWaiting") == true, "should wait with nobody")
end)

test("difficulty probe: how long an idle player survives (info)", function()
	fresh()
	local a = T.addFake("Idle")
	expect(T.toPhase("Playing", 30), "not playing")
	local guard = 0
	local t = 0
	while not Kit.Lives.isOut(a) and guard < 1000 do
		guard += 1
		t = Kit.Rounds.elapsed() + 0.1
		T.step(0.1)
	end
	print(string.format("      [info] idle survival %.1f s (3 lives, %d s round)", t, Config.Rounds.roundTime))
	expect(Kit.Lives.isOut(a), "idle player never went out: danger isn't real")
	expect(t > 4 and t < 30, "idle survival out of the sane band: " .. t)
	T.reset()
end)
