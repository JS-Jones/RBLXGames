--!strict
-- 030 profile (contract §7; advice 1): coins, tiers and cargo persist across a rejoin; leaving with cargo drops
-- nothing and the cargo comes back; only a death drops it; bad saved data is clamped; starting coins once;
-- upgrades only in tier order and only at a Post Board or Gus's counter (K8 canBuy); fakes never touch a DataStore.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")

local Game = require(SSS.Server.Game) :: any
local Kit = require(RS.Lib.Kit.Server) :: any
local Config = require(RS.Shared.Config) :: any
local T = Game.Test

test("starting coins once for a new profile, not again on rejoin", function()
	T.boot(41)
	local h = T.add("Newbie")
	expect(T.state(h).coins == Config.Start.Coins, "start coins " .. T.state(h).coins)
	local id = h.id
	T.remove(h)
	local h2 = T.rejoin(id, "Newbie")
	expect(T.state(h2).coins == Config.Start.Coins, "no second gift: " .. T.state(h2).coins)
end)

test("leave with cargo: 0 loose items, the cargo, coins and tiers come back on rejoin", function()
	T.boot(42)
	local h = T.add("Leaver", { satchel = 3, wings = 2, cargo = { { g = "Fish", n = 9 }, { g = "Cheese", n = 2 } } })
	T.credit(h, 500)
	local coins = T.state(h).coins
	local id = h.id
	local drops0 = T.stats().dropped or 0
	T.remove(h)
	T.run(1)
	expect((T.stats().dropped or 0) == drops0, "leaving dropped loose items")
	local h2 = T.rejoin(id, "Leaver")
	local st = T.state(h2)
	expect(st.coins == coins, "coins " .. st.coins)
	expect(st.satchel == 3 and st.wings == 2, "tiers")
	expect(st.load == 13 and h2.attrs.Tower == "FFFHH", "cargo back: " .. tostring(h2.attrs.Tower))
end)

test("only a death drops cargo: every crate pops in one update", function()
	T.boot(43)
	local h = T.add("Bonked", { satchel = 2, cargo = { { g = "Crusts", n = 7 } } })
	local d0 = T.stats().dropped or 0
	T.died(h)
	expect(T.state(h).load == 0 and h.attrs.Tower == "", "cargo cleared")
	expect((T.stats().dropped or 0) - d0 == 3, "3 crates dropped, got " .. ((T.stats().dropped or 0) - d0))
end)

test("clamp on load: unknown goods, bad counts and over-capacity cargo are fixed", function()
	T.boot(44)
	local h = T.add("Messy")
	local id = h.id
	Kit.Store.update(h, function(d: any)
		d.game.cargo = { { g = "Crusts", n = 4 }, { g = "Gold", n = 9 }, { g = "Fish", n = -3 }, { g = "Seeds", n = 2.7 }, 7, { g = "Fish", n = 5 } }
		d.game.playSeconds = -5
		d.game.stats = "x"
	end)
	T.remove(h)
	local h2 = T.rejoin(id, "Messy")
	local st = T.state(h2)
	expect(st.load == 6, "trimmed to the Satchel I capacity: " .. st.load)
	expect(h2.attrs.Tower == "CCS", "kept Crusts 4 + Seeds 2 (top trimmed): " .. tostring(h2.attrs.Tower))
	local d = Kit.Store.get(h2)
	expect(d.game.playSeconds == 0 and type(d.game.stats) == "table", "fields repaired")
end)

test("upgrades: next tier only, only at a Post Board / Gus's counter, the bird updates", function()
	T.boot(45)
	local h = T.add("Shopper")
	T.credit(h, 10000)
	local r = T.upgrade(h, "satchel2")
	expect(not r.ok and r.reason == "perch", "not perched: " .. tostring(r.reason))
	local ok = T.perch(h, "Crumbsby.Board")
	expect(ok, "Crumbsby.Board pad")
	r = T.upgrade(h, "satchel3")
	expect(not r.ok and r.reason == "tier", "skipping a tier: " .. tostring(r.reason))
	local before = T.state(h).coins
	r = T.upgrade(h, "satchel2")
	expect(r.ok and T.state(h).satchel == 2 and h.attrs.Cap == 10, "Satchel II")
	expect(before - T.state(h).coins == Config.Satchel[2].cost, "paid " .. Config.Satchel[2].cost)
	r = T.upgrade(h, "satchel2")
	expect(not r.ok and r.reason == "owned", "owned")
	if T.perch(h, "Roost.Counter") then
		r = T.upgrade(h, "wings2")
		expect(r.ok and h.attrs.Wings == 2 and math.abs(h.attrs.SpeedMult - 1.08) < 1e-6, "Wings II at Gus's counter")
	end
	T.perch(h, "Crumbsby.Stall")
	r = T.upgrade(h, "roost2")
	expect(not r.ok and r.reason == "perch", "a stall isn't a counter")
	-- a poor bird: the kit's funds check still runs after canBuy
	local p = T.add("Poor")
	T.setCoins(p, 10)
	T.perch(p, "Crumbsby.Board")
	expect(T.upgrade(p, "satchel2").reason == "funds", "funds")
end)

test("fakes never reach a DataStore (memory backend)", function()
	T.boot(46)
	local h = T.add("Fake")
	expect(h.id < 0 and h.fake, "a fake id")
	expect(Kit.Store.isLoaded(h), "loaded from memory")
end)
