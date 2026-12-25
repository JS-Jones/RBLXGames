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

-- Session lock (advice 9): two fake servers sharing one memory DataStore through the real Lib.Data lock code.
local Data = require(RS.Lib.Data) :: any
local lockClock = 5000
local function lockServer(mem: any, job: string): any
	return Data.new("CooCarry_LockTest", {}, {
		sessionLock = true,
		store = mem,
		jobId = job,
		now = function()
			return lockClock
		end,
		wait = function(s: number)
			lockClock += s
		end,
	})
end

local function profileOf(h: any): { [string]: any }
	local st = T.state(h)
	local d = Kit.Store.get(h)
	return {
		coins = st.coins,
		tower = h.attrs.Tower,
		load = st.load,
		satchel = st.satchel,
		wings = st.wings,
		whistle = T.arcs(h).Whistle and T.arcs(h).Whistle.step or 0,
		flap = d.game.hintsSeen.Flap == true,
	}
end

local function setUp(h: any)
	T.credit(h, 700)
	Kit.Store.update(h, function(d: any)
		d.game.arcs.Whistle = { step = 2, done = false, second = false }
	end)
	T.hintSeen(h, "Flap")
end

local function same(a: { [string]: any }, b: { [string]: any }, what: string)
	for k, v in a do
		expect(b[k] == v, what .. ": " .. k .. " " .. tostring(v) .. " -> " .. tostring(b[k]))
	end
end

test("session lock: a server hop keeps coins, cargo, upgrades, arcs and hints", function()
	T.boot(47)
	lockClock = 5000
	local mem = Data.memoryStore()
	Kit.Store.setBackend(Kit.Store.sessionBackend(lockServer(mem, "A")))
	local h = T.add("Hopper", { id = -4701, satchel = 3, wings = 2, cargo = { { g = "Fish", n = 9 }, { g = "Cheese", n = 2 } } })
	setUp(h)
	local before = profileOf(h)
	T.remove(h)
	expect(mem:raw("-4701")._lock == nil, "released on leave")
	local t0 = lockClock
	Kit.Store.setBackend(Kit.Store.sessionBackend(lockServer(mem, "B")))
	local h2 = T.rejoin(-4701, "Hopper")
	expect(lockClock == t0, "no wait after a clean release")
	same(before, profileOf(h2), "hop")
	expect((T.stats().dropped or 0) == 0, "nothing dropped")
	T.remove(h2)
	Kit.Store.setBackend(nil)
end)

test("session lock: a crash keeps the last autosave; the old server's late sale can't dupe coins", function()
	T.boot(48)
	lockClock = 5000
	local mem = Data.memoryStore()
	Kit.Store.setBackend(Kit.Store.sessionBackend(lockServer(mem, "A")))
	local h = T.add("Crash", { id = -4801, satchel = 3, cargo = { { g = "Fish", n = 9 } } })
	setUp(h)
	expect(Kit.Store.saveNow(h), "autosave (heartbeat)")
	local saved = profileOf(h)
	-- the player shows up on server B while A still runs: B waits lockWait, then takes over
	local B = lockServer(mem, "B")
	local t0 = lockClock
	local sB = B:Open("-4801")
	expect(sB ~= nil and lockClock - t0 >= 15, "B took over after the wait")
	-- on A the cargo is sold for coins after the takeover: A may not write it
	T.seedCargo(h, {})
	T.credit(h, 5000)
	expect(not Kit.Store.saveNow(h), "A refused")
	T.remove(h)
	expect(mem:raw("-4801").game.cargo[1].n == 9, "the store still has the cargo, not A's sale")
	B:Write(sB, nil, true)
	Kit.Store.setBackend(Kit.Store.sessionBackend(B))
	local h2 = T.rejoin(-4801, "Crash")
	same(saved, profileOf(h2), "after the crash")
	expect(T.state(h2).coins < saved.coins + 5000, "no coins from A's sale")
	T.remove(h2)
	Kit.Store.setBackend(nil)
end)

test("session lock: a shutdown saves 12 birds in parallel, all restored, nothing doubled", function()
	T.boot(49)
	lockClock = 5000
	local mem = Data.memoryStore(0.3)
	local A = Data.new("CooCarry_LockTest", {}, { sessionLock = true, store = mem, jobId = "A" })
	Kit.Store.setBackend(Kit.Store.sessionBackend(A))
	local hs, want = {}, {}
	for i = 1, 12 do
		local h = T.add("Bird" .. i, { id = -4900 - i, satchel = 2, cargo = { { g = "Crusts", n = i % 7 + 1 } } })
		setUp(h)
		T.credit(h, i)
		table.insert(hs, h)
		want[i] = profileOf(h)
	end
	local t0 = os.clock()
	Kit.Store.shutdown()
	local took = os.clock() - t0
	expect(took < 2, "12 saves took " .. string.format("%.2f", took) .. " s (0.3 s per call)")
	for _, h in hs do
		T.remove(h)
	end
	local B = Data.new("CooCarry_LockTest", {}, { sessionLock = true, store = mem, jobId = "B" })
	Kit.Store.setBackend(Kit.Store.sessionBackend(B))
	for i = 1, 12 do
		expect(mem:raw(tostring(-4900 - i))._lock == nil, "bird " .. i .. " released")
		local h2 = T.rejoin(-4900 - i, "Bird" .. i)
		same(want[i], profileOf(h2), "bird " .. i)
		T.remove(h2)
	end
	expect((T.stats().dropped or 0) == 0, "nothing dropped")
	Kit.Store.setBackend(nil)
end)
