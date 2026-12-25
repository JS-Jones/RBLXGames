--!strict
-- 100 session sim (contract §11; gdd §2, §6; design/economy.py; decision 38): bots on the real server (real flight with
-- the Dive, remotes, market, Flash, Big Orders on the Kit Events schedule, hawks, 3 NPC Postbirds, mail), 5 seeds each.
-- PRINTS the numbers as they are (medians and ranges); the only hard expectations are sanity and the Guard: honest
-- flight (dives included) never flags.
--   A. progression, solo, sky "auto" (low until Satchel III, then high), 50 % dodge, 45 min, per policy
--   B. sky balance at Satchel IV / Wings II (no upgrades, 12 min): low vs high at 25 / 50 / 75 % dodge
local SSS = game:GetService("ServerScriptService")

local Game = require(SSS.Server.Game) :: any
local T = Game.Test

local SEEDS = { 11, 22, 33, 44, 55 }
local MINUTES = 45
local ORDER = { "satchel2", "satchel3", "wings2", "satchel4", "roost2", "wings3", "satchel5" }

local function median(xs: { number }): number
	if #xs == 0 then
		return 0 / 0
	end
	local c = table.clone(xs)
	table.sort(c)
	local n = #c
	return if n % 2 == 1 then c[(n + 1) / 2] else (c[n / 2] + c[n / 2 + 1]) / 2
end

local function range(xs: { number }): string
	if #xs == 0 then
		return "-"
	end
	local c = table.clone(xs)
	table.sort(c)
	return string.format("%.0f-%.0f", c[1], c[#c])
end

for _, policy in { "trader", "letters", "mixed" } do
	test("A. " .. policy .. " progression x5 seeds, " .. MINUTES .. " min solo, auto sky, 50 % dodge", function()
		local cpm, tiers, per = {}, {}, {}
		local sum = { letterCoins = 0, net = 0, dives = 0, high = 0, lost = 0, carried = 0, lossTrips = 0, joined = 0, filled = 0, run = 0, guard = 0, letters = 0, diveS = 0 }
		for _, seed in SEEDS do
			local r = T.simulateSession({ "Bot" }, seed * 7 + #policy, { minutes = MINUTES, policy = policy, sky = "auto", dodge = 0.5 })
			local p = r.players.Bot
			table.insert(cpm, p.coinsPerMin)
			for id, m in p.tierAt do
				tiers[id] = tiers[id] or {}
				table.insert(tiers[id], m)
			end
			for i, v in p.perTier do
				per[i] = per[i] or {}
				table.insert(per[i], v)
			end
			sum.dives += p.dives
			sum.high += p.highTrips
			sum.lost += p.cratesLost
			sum.carried += p.unitsCarried
			sum.lossTrips += p.lossTrips
			sum.letters += p.letters
			sum.letterCoins += p.letterCoins
			sum.net += p.net
			sum.diveS += p.diveSeconds
			sum.run += r.orders.started
			sum.joined += r.orders.joined
			sum.filled += r.orders.filledJoined
			sum.guard += r.flags.guard
		end
		local tparts = {}
		for _, id in ORDER do
			local xs = tiers[id]
			if xs then
				table.insert(tparts, string.format("%s %.1f (%d/5)", id, median(xs), #xs))
			end
		end
		local pparts = {}
		for i = 1, 6 do
			if per[i] then
				table.insert(pparts, string.format("S%d %.0f", i, median(per[i])))
			end
		end
		print(string.format("[100] %s: %.0f coins/min median (%s); per Satchel tier %s", policy, median(cpm), range(cpm), table.concat(pparts, " / ")))
		print(string.format("[100] %s: upgrades at median min: %s", policy, table.concat(tparts, ", ")))
		print(string.format("[100] %s: letters paid %.0f%% of net coins (%.0f per letter)", policy, sum.letterCoins / math.max(1, sum.net) * 100, sum.letterCoins / math.max(1, sum.letters)))
		print(string.format("[100] %s: %.2f dives per loaded high trip (%d trips), crates lost %.1f%% of carried, letters %d, dive time %.0f s; Big Orders %d run, %d joined, %d filled (%d%%); guard flags %d",
			policy, sum.dives / math.max(1, sum.high), sum.high, sum.lost / math.max(1, sum.carried) * 100, sum.letters, sum.diveS, sum.run, sum.joined, sum.filled,
			math.round(sum.filled / math.max(1, sum.joined) * 100), sum.guard))
		expect(median(cpm) > 0, "money flows")
		expect(sum.guard == 0, "honest flight never flags the Guard: " .. sum.guard)
	end)
end

test("B. sky balance x5 seeds at Satchel IV / Wings II, trader, 12 min each", function()
	local base = { minutes = 12, policy = "trader", satchel = 4, wings = 2, upgrades = false, fledged = true }
	local function run(sky: string, skill: number): (number, any)
		local xs = {}
		local agg = { dives = 0, high = 0, lossTrips = 0, lost = 0, carried = 0, guard = 0 }
		for _, seed in SEEDS do
			local o = table.clone(base)
			o.sky = sky
			o.dodge = skill
			local r = T.simulateSession({ "Bot" }, 1200 + seed, o)
			local p = r.players.Bot
			table.insert(xs, p.coinsPerMin)
			agg.dives += p.dives
			agg.high += p.highTrips
			agg.lossTrips += p.lossTrips
			agg.lost += p.cratesLost
			agg.carried += p.unitsCarried
			agg.guard += r.flags.guard
		end
		return median(xs), agg
	end
	local low, la = run("low", 0.5)
	print(string.format("[100] sky low: %.0f coins/min median", low))
	expect(la.guard == 0, "guard low")
	for _, skill in { 0.25, 0.5, 0.75 } do
		local high, a = run("high", skill)
		print(string.format("[100] sky high %d%%: %.0f coins/min median (low = %d%% of high), %.2f dives per loaded high trip, crate lost on %d%% of them, %.1f%% of cargo lost",
			skill * 100, high, math.round(low / math.max(1, high) * 100), a.dives / math.max(1, a.high), math.round(a.lossTrips / math.max(1, a.high) * 100),
			a.lost / math.max(1, a.carried) * 100))
		expect(a.guard == 0, "guard high " .. skill)
	end
end)
