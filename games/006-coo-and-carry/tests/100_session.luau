--!strict
-- 100 session sim (contract §11; gdd §2, §6; design/economy.py): bots on the real server (real flight, remotes, market,
-- Flash, Big Orders on the Kit Events schedule, hawks, 3 NPC Postbirds, mail). PRINTS the numbers as they are; the
-- only hard expectations are sanity (it ran, money flows) and the Guard: honest flight never flags.
--   A. progression sessions (solo, sky "auto" = low until Satchel III, then high; 50 % dodger), per policy:
--      coins/min overall and per Satchel tier, minutes to each upgrade, Big Orders joined / filled, dives, crates lost
--   B. sky balance at Satchel IV / Wings II (no upgrades): low vs high coins/min at 25 / 50 / 75 % dodge
local SSS = game:GetService("ServerScriptService")

local Game = require(SSS.Server.Game) :: any
local T = Game.Test

local MINUTES = 45

local function fmtTiers(t: { [string]: number }): string
	local order = { "satchel2", "satchel3", "wings2", "satchel4", "roost2", "wings3", "satchel5", "roost3", "wings4", "satchel6", "roost4", "wings5" }
	local parts = {}
	for _, id in order do
		if t[id] then
			table.insert(parts, string.format("%s %.1f", id, t[id]))
		end
	end
	return table.concat(parts, ", ")
end

local function fmtPer(t: { [number]: number }): string
	local parts = {}
	for i = 1, 6 do
		if t[i] then
			table.insert(parts, string.format("S%d %.0f", i, t[i]))
		end
	end
	return table.concat(parts, " / ")
end

local function report(tag: string, r: any)
	for name, p in r.players do
		print(string.format("[100] %s %s: %.0f coins/min over %.1f min (net %d); per tier %s", tag, name, p.coinsPerMin, p.minutes, p.net, fmtPer(p.perTier)))
		print(string.format("[100] %s %s: upgrades at min: %s", tag, name, fmtTiers(p.tierAt)))
		print(string.format("[100] %s %s: trips %d (high %d), dives %d (hit %d, dodged %d), crates lost %d of %d carried on %d trips, letters %d",
			tag, name, p.trips, p.highTrips, p.dives, p.hits, p.dodges, p.cratesLost, p.unitsCarried, p.lossTrips, p.letters))
	end
	print(string.format("[100] %s Big Orders: %d run, %d joined, %d filled of the joined (%d filled in all); guard flags %d; cpu %.0f s",
		tag, r.orders.started, r.orders.joined, r.orders.filledJoined, r.orders.filled, r.flags.guard, r.cpu))
end

for _, policy in { "trader", "letters", "mixed" } do
	test("A. " .. policy .. " progression, " .. MINUTES .. " min solo, auto sky, 50 % dodge", function()
		local r = T.simulateSession({ "Bot" }, 1000 + #policy, { minutes = MINUTES, policy = policy, sky = "auto", dodge = 0.5 })
		report(policy, r)
		local p = r.players.Bot
		expect(p.coinsPerMin > 0 and p.trips > 10, "money flows")
		expect(r.flags.guard == 0, "honest flight never flags the Guard: " .. r.flags.guard)
	end)
end

test("B. sky balance at Satchel IV / Wings II, trader, 12 min each", function()
	local low = T.simulateSession({ "Bot" }, 1201, { minutes = 12, policy = "trader", sky = "low", satchel = 4, wings = 2, upgrades = false, fledged = true })
	local lp = low.players.Bot
	print(string.format("[100] sky low: %.0f coins/min, dives %d", lp.coinsPerMin, lp.dives))
	expect(low.flags.guard == 0, "guard low")
	for _, skill in { 0.25, 0.5, 0.75 } do
		local high = T.simulateSession({ "Bot" }, 1202, { minutes = 12, policy = "trader", sky = "high", satchel = 4, wings = 2, upgrades = false, fledged = true, dodge = skill })
		local hp = high.players.Bot
		print(string.format("[100] sky high %d%%: %.0f coins/min (low = %d%% of high), %.2f dives/high trip, crate lost on %d%% of high trips, %.1f%% of cargo lost",
			skill * 100, hp.coinsPerMin, math.round(lp.coinsPerMin / math.max(1, hp.coinsPerMin) * 100), hp.dives / math.max(1, hp.highTrips),
			math.round(hp.lossTrips / math.max(1, hp.highTrips) * 100), hp.cratesLost / math.max(1, hp.unitsCarried) * 100))
		expect(high.flags.guard == 0, "guard high " .. skill)
	end
end)
