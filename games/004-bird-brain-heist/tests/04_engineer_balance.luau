--!strict
-- Gameplay-engineer balance sim (Balance v2, decisions.md 2026-12-15): the HUMAN aimer (0.3 s reaction, 0.4 s
-- re-target, lead 70-115 %, +-2.5 deg) is the tuning target (40-50 % wipe per flock size); the perfect intercept aimer
-- is only a ceiling (<= 70 % wipe). Even (dashing) pigeon bots, dt 0.1. Reported, gating only the ceiling + endings.
local SSS = game:GetService("ServerScriptService")

local Game = require(SSS.Server.Game) :: any
local T = Game.Test

local function band(turret: string, policy: string, flock: number, seeds: { number }): number
	local wipes, rounds, shots, hits = 0, 0, 0, 0
	for _, seed in seeds do
		local names = { "Turret" }
		for k = 1, flock do
			table.insert(names, "P" .. k)
		end
		local r = T.simulateMatch(names, seed, { policy = policy, turret = turret, dt = 0.1 })
		expect(r.reason == "wipe" or r.reason == "survived", turret .. " seed " .. seed .. " ended " .. r.reason)
		if r.reason == "wipe" then
			wipes += 1
		end
		rounds += r.rounds
		shots += r.turret.shots
		hits += r.turret.hits
	end
	local n = #seeds
	print(string.format("BAND %s/%s flock %d: wipe %d/%d (%.0f%%), mean rounds %.1f, hit rate %.0f%%", turret, policy, flock, wipes, n, wipes / n * 100, rounds / n, if shots > 0 then hits / shots * 100 else 0))
	return wipes / n
end

test("balance: human aimer vs even bots, flock 1", function()
	band("human", "even", 1, { 41, 42, 43, 44 })
end)

test("balance: human aimer vs even bots, flock 3", function()
	band("human", "even", 3, { 45, 46, 47, 48 })
end)

test("balance: human aimer vs even bots, flock 6", function()
	band("human", "even", 6, { 49, 50, 51 })
end)

test("balance ceiling: the perfect aimer wipes <= 70 % (flock 3)", function()
	local w = band("aimer", "even", 3, { 52, 53, 54, 55 })
	expect(w <= 0.7, "perfect aimer wipes " .. math.floor(w * 100) .. " %")
end)
