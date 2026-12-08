--!strict
-- 23_round: the rev-4 round loop (contract 16; redesign-plan "QA minimum", S1 items).
-- Balls 3->2->1->0 -> Out (attribute AND leaderstat), save keeps Balls, a second player keeps 3, late-join rules,
-- everyone Out -> early end -> Results -> Intermission, LOBBY while alive = Out, top-3 Fossils only with 2+ players.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local Config = require(RS.Shared.Config)
local Game = require(SSS.Server.Game)
local T = Game.Test
local Sys = T.Sys
-- The always-on Rex (S2) stalks and gulps; these tests cover other rules, so its step is off here (24_s2 covers it).
local rexStep = Sys.Rex.step
Sys.Rex.step = function(_dt: number) end

local SAVE = Config.Game.BallSave

local function count(ps: any, name: string): number
	return #T.Outbox(ps, name)
end

local function parkRex()
	T.PlaceRex(85, 300, false) -- out of every test position; paused, so it never reveals or lunges
end

local function noErrors()
	expect(#Sys.errors == 0, "Sys.errors: " .. table.concat(Sys.errors, " | "))
end

-- Launch (if in the plunger), wait, then drain.
local function launchAndDrain(ps: any, wait: number): (boolean, string?)
	if ps.run and ps.run.state == "Plunger" then
		local ok1, r1 = T.Play(ps, "Launch", 0.6, false)
		expect(ok1, "launch: " .. tostring(r1))
		table.clear(ps.track)
	end
	T.Report(ps, 0, 150, 0, 0, "Play")
	T.Advance(wait, 0.1)
	T.Play(ps, "Input")
	T.Report(ps, 0, 8, 0, -60, "Play")
	return T.Play(ps, "Drain", 0, 8)
end

local function fakes(n: number, seed: number?): { any }
	T.Init({ seed = seed or 1, ambient = false })
	local out = {}
	for i = 1, n do
		out[i] = T.AddFake({ name = "P" .. i, gamesPlayed = 5 })
	end
	return out
end

test("Balls 3->2->1->0 -> Out on attribute and leaderstat; save keeps Balls; a second player keeps 3", function()
	local ps = fakes(2)
	local a, b = ps[1], ps[2]
	expect(T.RoundState().state == "Intermission", "starts in Intermission: " .. T.RoundState().state)
	T.Advance(Config.Cycle.Intermission + 1, 0.1)
	parkRex()
	local rs = T.RoundState()
	expect(rs.state == "Playing", "round did not start by itself: " .. rs.state)
	expect(a.run ~= nil and b.run ~= nil and #rs.entered == 2, "both should be entered")
	expect(a.attrs.InRound == true and a.attrs.Out == false, "InRound/Out attributes at entry")
	local at, st = T.Balls(a)
	expect(at == 3 and st == 3, "start Balls " .. at .. "/" .. st)
	-- save
	local ok, why = launchAndDrain(a, 1)
	expect(ok, "save drain: " .. tostring(why))
	at, st = T.Balls(a)
	expect(at == 3 and st == 3, "a saved drain changed Balls: " .. at .. "/" .. st)
	expect(count(a, "BallSave") == 1 and count(a, "BallLost") == 0, "BallSave / no BallLost")
	-- three losses
	local seen = {}
	for i = 1, 3 do
		ok, why = launchAndDrain(a, SAVE + 1)
		expect(ok, "drain " .. i .. ": " .. tostring(why))
		at, st = T.Balls(a)
		table.insert(seen, at .. "/" .. st)
	end
	print("[round] Balls after each loss (attr/leaderstat): " .. table.concat(seen, " "))
	expect(table.concat(seen, " ") == "2/2 1/1 0/0", "sequence " .. table.concat(seen, " "))
	local lost = T.Outbox(a, "BallLost")
	expect(#lost == 3 and lost[3].payload.ballsLeft == 0 and lost[1].payload.cause == "Drain", "BallLost events")
	expect(a.run == nil and a.attrs.Out == true and a.attrs.InGame == false and a.attrs.InRound == true, "Out state")
	local go = T.Outbox(a, "GameOver")
	expect(#go == 1 and go[1].payload.reason == "Out", "GameOver{reason=Out}")
	expect(count(a, "PlayerOut") == 1, "PlayerOut missing")
	local bb, bs = T.Balls(b)
	expect(bb == 3 and bs == 3, "second player lost balls: " .. bb .. "/" .. bs)
	expect(T.RoundState().state == "Playing", "round ended while B still plays")
	-- a drain claim after Out
	expect(not (T.Play(a, "Drain", 0, 8)), "drain accepted after Out")
	noErrors()
end)

test("entry: late join with >= 90 s left; refused with < 90 s, after OUT, and after leave/rejoin", function()
	local ps = fakes(1, 4)
	local a = ps[1]
	T.EnterRound(a)
	parkRex()
	T.SetCycleTime(Config.Cycle.RoundLength - Config.Round.LateJoinMinRemaining - 10) -- 100 s left
	T.Advance(0.2, 0.1)
	local c = T.AddFake({ name = "Late", gamesPlayed = 5 })
	local res = T.Hub(c, "Play")
	expect(res.ok, "late join with 100 s left refused: " .. tostring(res.reason))
	expect(c.run ~= nil and T.Balls(c) == 3, "late joiner has no run / not 3 balls")
	-- c goes Out, then tries again
	c.run.ballsLeft = 1
	Sys.Registry.setBalls(c, 1)
	local ok = launchAndDrain(c, SAVE + 1)
	expect(ok and c.run == nil and c.attrs.Out == true, "c not Out")
	res = T.Hub(c, "Play")
	expect(not res.ok and res.reason == "Entered", "re-entry after OUT: " .. tostring(res.reason))
	-- leave and rejoin (same UserId): still refused
	local cid = c.id
	T.Remove(c, "Leave")
	local c2 = T.AddFake({ name = "Late", gamesPlayed = 5 })
	c2.id = cid -- a rejoin keeps the UserId; round.entered is keyed by it
	res = T.Hub(c2, "Play")
	expect(not res.ok and res.reason == "Entered", "re-entry after leave/rejoin: " .. tostring(res.reason))
	-- too late
	local d = T.AddFake({ name = "TooLate", gamesPlayed = 5 })
	T.SetCycleTime(Config.Cycle.RoundLength - Config.Round.LateJoinMinRemaining + 10) -- 80 s left
	T.Advance(0.2, 0.1)
	res = T.Hub(d, "Play")
	expect(not res.ok and res.reason == "Wait" and type(res.nextAt) == "number", "late join with 80 s left: " .. tostring(res.reason))
	noErrors()
end)

test("everyone Out ends the round early -> Results -> Intermission -> next round with 3 balls", function()
	local ps = fakes(2, 3)
	local a, b = ps[1], ps[2]
	T.Advance(Config.Cycle.Intermission + 1, 0.1)
	parkRex()
	local round1 = T.RoundState().round
	for _, p in { a, b } do
		for i = 1, 3 do
			local ok, why = launchAndDrain(p, SAVE + 1)
			expect(ok, p.name .. " drain " .. i .. ": " .. tostring(why))
		end
	end
	T.Advance(0.3, 0.1)
	local rs = T.RoundState()
	print(string.format("[round] all out at r=%.1f -> %s", rs.r, rs.state))
	expect(rs.state == "Results", "early end -> Results, got " .. rs.state)
	local re = T.Outbox(a, "RoundEnd")
	expect(#re == 1 and re[1].payload.reason == "AllOut", "RoundEnd{reason=AllOut}: " .. tostring(re[1] and re[1].payload.reason))
	expect(count(a, "RoundResults") >= 1 and count(b, "RoundResults") >= 1, "RoundResults missing")
	expect(a.attrs.InRound == false and a.attrs.Out == false and b.attrs.InRound == false, "lobby state after Results")
	T.Advance(Config.Cycle.ResultsTime + 0.5, 0.1)
	rs = T.RoundState()
	expect(rs.state == "Intermission", "after Results: " .. rs.state)
	local res = T.Hub(a, "Play")
	expect(not res.ok and res.reason == "Wait" and type(res.nextAt) == "number", "Play in Intermission: Wait + nextAt")
	T.Play(a, "Input")
	T.Play(b, "Input")
	T.Advance(Config.Cycle.Intermission + 1, 0.1)
	rs = T.RoundState()
	expect(rs.state == "Playing" and rs.round == round1 + 1, "next round did not start")
	local at, st = T.Balls(a)
	expect(at == 3 and st == 3 and a.attrs.Out == false, "next round Balls " .. at .. "/" .. st)
	noErrors()
end)

test("round timeout: live runs get GameOver{RoundEnd}, RoundEnd{Time}, late claims refused", function()
	local ps = fakes(1, 5)
	local a = ps[1]
	T.StartGame(a)
	parkRex()
	T.SetCycleTime(Config.Cycle.RoundLength - 1)
	local endsAt = T.RoundState().endsAt
	-- a claim stamped after the round end (+ slack) is Late
	T.Report(a, 0, 8, 0, -60, "Play")
	local ok, why = T.Play(a, "Drain", 0, 8, endsAt + Config.Round.LateClaimSlack + 0.2)
	print("[round] drain stamped after round end: " .. tostring(ok) .. " " .. tostring(why))
	expect(not ok, "late drain accepted")
	T.Advance(2, 0.1)
	expect(T.RoundState().state == "Results", "timeout -> Results")
	local go = T.Outbox(a, "GameOver")
	expect(#go == 1 and go[1].payload.reason == "RoundEnd", "GameOver{reason=RoundEnd}")
	local re = T.Outbox(a, "RoundEnd")
	expect(#re == 1 and re[1].payload.reason == "Time" and re[1].payload.solo == true, "RoundEnd{Time, solo}")
	noErrors()
end)

test("LOBBY while alive counts as Out and sends the personal results card", function()
	local ps = fakes(2, 6)
	local a, b = ps[1], ps[2]
	T.EnterRound(a)
	T.EnterRound(b)
	parkRex()
	T.ClearOutbox(a)
	local res = T.Hub(a, "Lobby")
	expect(res.ok, "Lobby: " .. tostring(res.reason))
	expect(a.run == nil and a.attrs.Out == true and a.attrs.InLobby == true, "Lobby did not make A Out")
	expect(count(a, "RoundResults") == 1, "personal RoundResults missing")
	local rr = T.Outbox(a, "RoundResults")[1].payload
	expect(rr.out == true, "RoundResults.out ~= true")
	res = T.Hub(a, "Play")
	expect(not res.ok and res.reason == "Entered", "re-entry after Lobby quit: " .. tostring(res.reason))
	expect(T.RoundState().state == "Playing", "round ended though B is alive")
	noErrors()
end)

local function scoreRound(p: any, pts: number)
	Sys.Score.add(p, pts, "Catch", {})
end

test("top-3 Fossils only with 2+ players", function()
	-- solo: no podium even with points
	local ps = fakes(1, 7)
	local a = ps[1]
	T.StartGame(a)
	parkRex()
	scoreRound(a, 5000)
	T.EndRound()
	T.Advance(0.2, 0.1)
	expect(#Sys.Cycle.lastPodium() == 0, "solo round paid a podium")
	expect(count(a, "Podium") == 0, "solo Podium event")
	local re = T.Outbox(a, "RoundEnd")
	expect(#re == 1 and re[1].payload.solo == true and re[1].payload.winner == nil, "solo RoundEnd")
	local srr = T.Outbox(a, "RoundResults")
	expect(#srr >= 1 and (srr[#srr].payload.podiumFossils or 0) == 0, "solo podiumFossils " .. tostring(srr[#srr] and srr[#srr].payload.podiumFossils))
	-- three players: 1st/2nd above PodiumMinPoints, 3rd below
	ps = fakes(3, 8)
	for _, p in ps do
		T.StartGame(p)
	end
	parkRex()
	scoreRound(ps[1], 4000)
	scoreRound(ps[2], 2000)
	scoreRound(ps[3], 300)
	local f0 = {}
	for i, p in ps do
		f0[i] = p.data.fossils or 0
	end
	T.EndRound()
	T.Advance(0.2, 0.1)
	local pod = Sys.Cycle.lastPodium()
	print("[round] podium ids: " .. table.concat(pod, ","))
	expect(#pod == 2 and pod[1] == ps[1].id and pod[2] == ps[2].id, "podium should be P1, P2 (P3 below PodiumMinPoints)")
	re = T.Outbox(ps[1], "RoundEnd")
	expect(#re == 1 and re[1].payload.winner and re[1].payload.winner.userId == ps[1].id, "RoundEnd winner")
	local rr = T.Outbox(ps[2], "RoundResults")
	expect(#rr >= 1 and rr[#rr].payload.place == 2 and rr[#rr].payload.of == 3, "RoundResults place/of for P2")
	expect(#T.Outbox(ps[3], "Podium") == 1, "Podium event not broadcast")
	-- QA-20: RoundResults carries podiumFossils (shown on the card)
	local PF = Config.Cycle.PodiumFossils
	for i, want in { PF[1], PF[2], 0 } do
		local list = T.Outbox(ps[i], "RoundResults")
		local got = list[#list] and list[#list].payload.podiumFossils
		print(string.format("[round] P%d RoundResults.podiumFossils = %s (want %d)", i, tostring(got), want))
		expect((got or 0) == want and (i == 3 or got ~= nil), "P" .. i .. " podiumFossils " .. tostring(got) .. " want " .. want)
	end
	print(string.format("[round] fossils gained: %d %d %d", (ps[1].data.fossils or 0) - f0[1], (ps[2].data.fossils or 0) - f0[2], (ps[3].data.fossils or 0) - f0[3]))
	noErrors()
end)

Sys.Rex.step = rexStep
