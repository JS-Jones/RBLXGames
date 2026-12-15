--!strict
-- Gameplay-engineer balance band (advisor M1 gate #5): aimer aimer vs "even" bots, flock 3, seeds 4101-4108
-- (paired: every cell runs the same 16 seeds 4101-4116, split over two files). Prints wipes and the pooled
-- P(poofed this round | pigeons alive at the gate). Bots fly through cover (Flight.step has no collision): accepted
-- for M1. Gates only that every match ends (the aimer = ceiling: the engineer reads <= 70 % wipe over both halves).
local SSS = game:GetService("ServerScriptService")

local Game = require(SSS.Server.Game) :: any
local T = Game.Test

test("band aimer flock 3 seeds 4101-4108", function()
	local wipes, n = 0, 0
	local alive: { [number]: number } = {}
	local poofed: { [number]: number } = {}
	for seed = 4101, 4108 do
		local names = { "Turret" }
		for k = 1, 3 do
			table.insert(names, "P" .. k)
		end
		local r = T.simulateMatch(names, seed, { policy = "even", turret = "aimer", dt = 0.1 })
		expect(r.reason == "wipe" or r.reason == "survived", "seed " .. seed .. " ended " .. r.reason)
		n += 1
		if r.reason == "wipe" then
			wipes += 1
		end
		for _, rl in r.roundLog do
			local k = math.min(rl.alive, 6)
			alive[k] = (alive[k] or 0) + rl.alive
			poofed[k] = (poofed[k] or 0) + rl.poofed
		end
	end
	local parts = {}
	for k = 1, 6 do
		if alive[k] then
			table.insert(parts, string.format("a%d %d/%d", k, poofed[k], alive[k]))
		end
	end
	print(string.format("CELL aimer f3 4101-4108: wipe %d/%d | P(poof|alive) %s", wipes, n, table.concat(parts, " ")))
end)
