--!strict
-- Gameplay-engineer sims: whole rounds driven by bots (dt 0.25, <= 10 seeds per file; adv. 10, 12).
local SSS = game:GetService("ServerScriptService")

local Game = require(SSS.Server.Game) :: any
local T = Game.Test

test("solo crank+lure bot can win (rater gap 1)", function()
	local wins = 0
	local lines = {}
	for seed = 1, 3 do
		local r = T.simulateRound({ "Solo" }, seed, { policy = "crank" })
		table.insert(lines, string.format("seed %d: %s kd=%d t=%.0f stuck=%d hops=%d snaps=%d err=%d", seed, tostring(r.reason), r.knockdowns or -1, r.seconds or -1, r.stuck or -1, r.hops or -1, r.snaps or -1, r.errors or -1))
		if r.reason == "teamWin" then
			wins += 1
		end
		expect((r.errors or 0) == 0, "errors in the round")
	end
	print(table.concat(lines, "\n"))
	expect(wins >= 1, "no solo win in 3 seeds:\n" .. table.concat(lines, "\n"))
end)

test("4 mixed bots: rounds end, Nozzle rarely stuck, captures happen", function()
	local lines = {}
	local stuck, caps = 0, 0
	for seed = 1, 4 do
		local r = T.simulateRound({ "A", "B", "C", "D" }, 100 + seed, { policy = "mixed" })
		stuck += r.stuck or 0
		caps += r.captures or 0
		table.insert(lines, string.format("seed %d: %s kd=%d stuck=%d hops=%d caps=%d err=%d", seed, tostring(r.reason), r.knockdowns or -1, r.stuck or -1, r.hops or -1, r.captures or -1, r.errors or -1))
		expect(r.reason ~= nil and r.reason ~= "simulation-timeout", "round never ended")
		expect((r.errors or 0) == 0, "errors")
	end
	print(table.concat(lines, "\n"))
	expect(stuck / 4 < 1, "stuck per round " .. stuck / 4)
	expect(caps > 0, "no captures in 4 rounds")
end)
