--!strict
-- QA: collection rarity odds (seeded), found/total, equip slots, duplicates, and the demo's every-5th-hit roll.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")

local Demo = require(SSS.Server.Demo) :: any
Demo.Start({ manual = true })
local Kit = require(RS.Lib.Kit.Server) :: any
local Config = require(RS.Shared.Config) :: any
local T = Kit.Test
local CC = Config.Collection

local function fresh()
	T.reset()
	Demo.Test.clear()
end

test("rarity rolls follow the tier odds (seeded, 20000 rolls, +-1.5%)", function()
	local rng = Random.new(20261209)
	local N = 20000
	local counts = { 0, 0, 0 }
	local tierOf: { [string]: number } = {}
	for i, t in CC.tiers do
		tierOf[t.id] = i
	end
	local itemCounts: { [string]: number } = {}
	for _ = 1, N do
		local item = Kit.Collection.roll(rng)
		local ti = tierOf[item.tier]
		counts[ti] += 1
		itemCounts[item.id] = (itemCounts[item.id] or 0) + 1
	end
	local total = 0
	for _, t in CC.tiers do
		total += t.odds
	end
	for i, t in CC.tiers do
		local want = t.odds / total
		local got = counts[i] / N
		expect(math.abs(got - want) < 0.015, t.id .. " rate " .. got .. " want " .. want)
		expect(math.abs(Kit.Rarity.chance(CC.tiers, i) - want) < 1e-9, "Rarity.chance " .. t.id)
	end
	-- items inside a tier are picked uniformly (the 3 commons each ~1/3 of the common rolls)
	for _, id in { "star_red", "star_blue", "star_green" } do
		local share = (itemCounts[id] or 0) / counts[1]
		expect(math.abs(share - 1 / 3) < 0.03, id .. " share of commons " .. share)
	end
	print(string.format("      [info] rarity Common %.3f Rare %.3f Epic %.3f", counts[1] / N, counts[2] / N, counts[3] / N))
end)

test("a minimum tier excludes lower tiers; the same seed gives the same rolls", function()
	local rng = Random.new(5)
	for _ = 1, 2000 do
		local item = Kit.Collection.roll(rng, 2)
		expect(item.tier ~= "Common", "minTier 2 rolled a Common")
	end
	local r1, r2 = Random.new(99), Random.new(99)
	for _ = 1, 50 do
		expect(Kit.Collection.roll(r1).id == Kit.Collection.roll(r2).id, "same seed, different roll")
	end
end)

test("grant: new vs duplicate, dupe coins by tier, found/total and KitFound", function()
	fresh()
	local h = T.addFake("Finder")
	local f, total = Kit.Collection.found(h)
	expect(f == 0 and total == #CC.items, "start found/total " .. f .. "/" .. total)
	local isNew, coins = Kit.Collection.grant(h, "star_red")
	expect(isNew == true and coins == 0, "first grant")
	isNew, coins = Kit.Collection.grant(h, "star_red")
	expect(isNew == false and coins == 5, "common dupe coins " .. tostring(coins))
	isNew, coins = Kit.Collection.grant(h, "star_gold")
	isNew, coins = Kit.Collection.grant(h, "star_gold")
	expect(isNew == false and coins == 50, "epic dupe coins " .. tostring(coins))
	expect(Kit.Currency.balance(h) == 55 and h.attrs.KitCoins == 55, "dupe coins balance " .. Kit.Currency.balance(h))
	f, total = Kit.Collection.found(h)
	expect(f == 2 and total == 6 and h.attrs.KitFound == 2, "found/total after dupes " .. f .. "/" .. total)
	local found = T.outbox(h, "Found")
	expect(#found == 4, "Found events " .. #found)
	expect(found[1].isNew == true and found[2].isNew == false and found[2].coins == 5, "Found payloads")
	expect(found[4].found == 2 and found[4].total == 6 and found[4].tier == "Epic", "Found counts")
	local dup = 0
	for _, e in T.outbox(h, "Coins") do
		if e.reason == "Duplicate" then
			dup += 1
		end
	end
	expect(dup == 2, "Duplicate Coins events " .. dup)
	local ok = Kit.Collection.grant(h, "not_a_star")
	expect(ok == false and Kit.Collection.found(h) == 2, "unknown id granted")
	local v = T.state(h).coll
	expect(v.foundCount == 2 and v.total == 6 and v.slots == 2 and v.found.star_red == 2, "State.coll")
end)

test("equip slots: limit, unfound, dupes, empty, always exactly `slots` entries", function()
	fresh()
	local h = T.addFake("Slots")
	Kit.Collection.grant(h, "star_red")
	Kit.Collection.grant(h, "star_blue")
	Kit.Collection.grant(h, "star_prism")
	local r = T.action(h, "CollectEquip", 3, "star_red")
	expect(not r.ok and r.reason == "slot", "slot over the limit: " .. tostring(r.reason))
	r = T.action(h, "CollectEquip", 0, "star_red")
	expect(not r.ok, "slot 0 accepted")
	r = T.action(h, "CollectEquip", 1.5, "star_red")
	expect(not r.ok and r.reason == "bad", "fractional slot: " .. tostring(r.reason))
	r = T.action(h, "CollectEquip", 1, "star_gold")
	expect(not r.ok and r.reason == "notFound", "unfound: " .. tostring(r.reason))
	r = T.action(h, "CollectEquip", 1, "nope")
	expect(not r.ok and r.reason == "unknown", "unknown: " .. tostring(r.reason))
	T.run(2) -- refill the CollectEquip bucket (4/s, burst 8)
	r = T.action(h, "CollectEquip", 1, "star_red")
	expect(r.ok and r.state.coll.equipped[1] == "star_red" and #r.state.coll.equipped == 2, "equip slot 1")
	r = T.action(h, "CollectEquip", 2, "star_red")
	expect(not r.ok and r.reason == "dupe", "same item twice: " .. tostring(r.reason))
	r = T.action(h, "CollectEquip", 1, "star_red")
	expect(r.ok, "re-equip into the same slot")
	r = T.action(h, "CollectEquip", 2, "star_prism")
	expect(r.ok and r.state.coll.equipped[2] == "star_prism", "equip slot 2")
	r = T.action(h, "CollectEquip", 2, "star_blue")
	expect(r.ok and r.state.coll.equipped[2] == "star_blue", "replace slot 2")
	T.run(2)
	r = T.action(h, "CollectEquip", 1, "")
	expect(r.ok and r.state.coll.equipped[1] == "" and r.state.coll.equipped[2] == "star_blue", "empty slot 1: " .. tostring(r.reason))
	local eq = Kit.Collection.equipped(h)
	expect(#eq == 2, "equipped size " .. #eq)
end)

test("collection persists across leave + rejoin", function()
	fresh()
	local h = T.addFake("Keep", -7401)
	Kit.Collection.grant(h, "star_frost")
	expect(T.action(h, "CollectEquip", 2, "star_frost").ok, "equip")
	T.removeFake(h)
	local h2 = T.addFake("Keep", -7401)
	expect(Kit.Collection.has(h2, "star_frost") and Kit.Collection.equipped(h2)[2] == "star_frost", "not persisted")
	expect(h2.attrs.KitFound == 1, "KitFound after rejoin " .. tostring(h2.attrs.KitFound))
end)

test("demo: every 5th hit rolls a collectible", function()
	fresh()
	local h = T.addFake("Hitter")
	expect(T.toPhase("Playing", 30), "not playing")
	local hitsDone = 0
	local guard = 0
	while hitsDone < 10 and guard < 600 do
		guard += 1
		T.step(0.1)
		for _, id in Demo.Test.targets(h) do
			if Demo.Test.hit(h, id) then
				hitsDone += 1
				local found = #T.outbox(h, "Found")
				expect(found == math.floor(hitsDone / 5), "after " .. hitsDone .. " hits, Found events " .. found)
			end
		end
	end
	expect(hitsDone >= 10, "only " .. hitsDone .. " hits")
	expect(#T.outbox(h, "TargetHit") == hitsDone, "TargetHit remote count")
	T.reset()
end)
