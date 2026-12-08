--!strict
-- Scratch S1 self-check: Balls 3->2->1->0 -> Out -> early round end -> Results -> Intermission.
local SSS = game:GetService("ServerScriptService")
local Game = require(SSS.Server.Game)
local T = Game.Test
local Sys = T.Sys

local function count(ps: any, name: string): number
	local n = 0
	for _, e in T.Outbox(ps) do
		if e.name == name then
			n += 1
		end
	end
	return n
end

local function launchAndDrain(ps: any, wait: number): (boolean, string?)
	local ok1, r1 = T.Play(ps, "Launch", 0.6, false)
	expect(ok1, "launch: " .. tostring(r1))
	T.Report(ps, 0, 150, 0, 0, "Play")
	T.Advance(wait, 0.1)
	T.Play(ps, "Input")
	T.Report(ps, 0, 8, 0, -60, "Play")
	return T.Play(ps, "Drain", 0, 8)
end

test("S1: Balls 3->2->1->0, save keeps Balls, second player keeps 3, early end, results, lobby", function()
	T.Init({ seed = 3, ambient = false })
	local a = T.AddFake({ name = "A", gamesPlayed = 5 })
	local b = T.AddFake({ name = "B", gamesPlayed = 5 })
	expect(T.RoundState().state == "Intermission", "starts in Intermission: " .. T.RoundState().state)
	T.Advance(21, 0.1)
	local rs = T.RoundState()
	print("[s1] after 21 s:", rs.state, "round", rs.round, "entered", #rs.entered)
	expect(rs.state == "Playing", "round started by itself")
	expect(a.run ~= nil and b.run ~= nil, "both entered")
	local at, st = T.Balls(a)
	expect(at == 3 and st == 3, "Balls start 3/3 got " .. at .. "/" .. st)
	-- a drain inside the save leaves Balls unchanged
	local ok, why = launchAndDrain(a, 1)
	expect(ok, "save drain accepted: " .. tostring(why))
	at, st = T.Balls(a)
	expect(at == 3 and st == 3 and count(a, "BallSave") == 1, "save kept Balls " .. at .. "/" .. st)
	-- three real losses
	local seen = {}
	for i = 1, 3 do
		ok, why = launchAndDrain(a, 10)
		expect(ok, "drain " .. i .. ": " .. tostring(why))
		at, st = T.Balls(a)
		table.insert(seen, at .. "/" .. st)
	end
	print("[s1] A balls after each loss:", table.concat(seen, " "))
	expect(table.concat(seen, " ") == "2/2 1/1 0/0", "sequence " .. table.concat(seen, " "))
	expect(a.attrs.Out == true and a.run == nil, "A is Out")
	expect(count(a, "PlayerOut") == 1 and count(a, "BallLost") == 3, "PlayerOut/BallLost events")
	local bb, bs = T.Balls(b)
	expect(bb == 3 and bs == 3, "B keeps 3, got " .. bb)
	expect(T.RoundState().state == "Playing", "round still live while B plays")
	-- Out players can't re-enter this round
	local res = T.Hub(a, "Play")
	expect(not res.ok and res.reason == "Entered", "re-entry refused: " .. tostring(res.reason))
	-- B goes out too -> early end
	for i = 1, 3 do
		ok, why = launchAndDrain(b, 10)
		expect(ok, "B drain " .. i .. ": " .. tostring(why))
	end
	T.Advance(0.3, 0.1)
	rs = T.RoundState()
	print("[s1] after all out:", rs.state, "r", rs.r)
	expect(rs.state == "Results", "early end -> Results, got " .. rs.state)
	expect(count(a, "RoundResults") >= 1 and count(b, "RoundResults") >= 1, "RoundResults sent")
	expect(a.attrs.InRound == false and a.attrs.Out == false, "lobby state after results")
	T.Advance(12.5, 0.1)
	rs = T.RoundState()
	print("[s1] after results:", rs.state)
	expect(rs.state == "Intermission", "back to Intermission, got " .. rs.state)
	-- late join refused in Intermission with nextAt
	res = T.Hub(a, "Play")
	expect(not res.ok and res.reason == "Wait" and type(res.nextAt) == "number", "Wait + nextAt")
	-- next round: both enter again with 3
	T.Play(a, "Input")
	T.Play(b, "Input")
	T.Advance(21, 0.1)
	at = T.Balls(a)
	expect(T.RoundState().state == "Playing" and at == 3, "next round, fresh 3 balls")
	expect(#Sys.errors == 0, "errors: " .. table.concat(Sys.errors, " | "))
end)

test("S1: late join rules and Lobby quit", function()
	T.Init({ seed = 4, ambient = false })
	local a = T.AddFake({ name = "A", gamesPlayed = 5 })
	T.EnterRound(a)
	T.SetCycleTime(200) -- 100 s left
	T.Advance(0.2, 0.1)
	local c = T.AddFake({ name = "C", gamesPlayed = 5 })
	local res = T.Hub(c, "Play")
	expect(res.ok, "late join with 100 s left: " .. tostring(res.reason))
	local d = T.AddFake({ name = "D", gamesPlayed = 5 })
	T.SetCycleTime(220) -- 80 s left
	T.Advance(0.2, 0.1)
	res = T.Hub(d, "Play")
	expect(not res.ok and res.reason == "Wait", "too late: " .. tostring(res.reason))
	res = T.Hub(c, "Lobby")
	expect(res.ok and c.run == nil and c.attrs.Out == true and c.attrs.InLobby == true, "Lobby quit -> Out")
	expect(count(c, "RoundResults") == 1, "personal results card")
	expect(#Sys.errors == 0, "errors: " .. table.concat(Sys.errors, " | "))
end)
