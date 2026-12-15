--!strict
-- Gameplay-engineer balance sim (GDD §3 targets, reported, not gating): aimer turret vs route / even / straight
-- flocks over a few seeds (dt 0.1, the intercept aimer). Prints wipe rate, mean rounds and turret hit rate; asserts only
-- that every match ends.
local SSS = game:GetService("ServerScriptService")

local Game = require(SSS.Server.Game) :: any
local T = Game.Test

local function band(policy: string, flock: number, seeds: { number })
	local wipes, rounds, shots, hits = 0, 0, 0, 0
	for _, seed in seeds do
		local names = { "Turret" }
		for k = 1, flock do
			table.insert(names, "P" .. k)
		end
		local r = T.simulateMatch(names, seed, { policy = policy })
		expect(r.reason == "wipe" or r.reason == "survived", policy .. " seed " .. seed .. " ended " .. r.reason)
		if r.reason == "wipe" then
			wipes += 1
		end
		rounds += r.rounds
		shots += r.turret.shots
		hits += r.turret.hits
	end
	local n = #seeds
	print(string.format("BAND %s flock %d: wipe %d/%d, mean rounds %.1f, hit rate %.0f%%", policy, flock, wipes, n, rounds / n, if shots > 0 then hits / shots * 100 else 0))
end

test("balance: straight bots, flock 3", function()
	band("straight", 3, { 41, 42, 43 })
end)

test("balance: route bots, flock 3", function()
	band("route", 3, { 44, 45, 46 })
end)

test("balance: even (dashing) bots, flock 1 and 4", function()
	band("even", 1, { 47, 48 })
	band("even", 4, { 49, 50 })
end)
