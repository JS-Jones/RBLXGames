--!strict
-- Session lock (Lib.Data opt-in) with two fake servers sharing one store: hop, hop while saving, crash (stale and
-- live), takeover (the old server stops saving), DataStore errors, same-server rejoin while saving, shutdown of 12
-- in parallel, both-ways readability, the legacy path unchanged, and a real-DataStore probe on a TEST store name.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local Players = game:GetService("Players")

local Demo = require(SSS.Server.Demo) :: any
Demo.Start({ manual = true })
local Kit = require(RS.Lib.Kit.Server) :: any
local Data = require(RS.Lib.Data) :: any
local T = Kit.Test

local clock = 1000
local onPause: (() -> ())? = nil
local pauses = 0
local function server(mem: any, job: string, extra: { [string]: any }?): any
	local o: { [string]: any } = {
		sessionLock = true,
		store = mem,
		jobId = job,
		now = function()
			return clock
		end,
		wait = function(s: number)
			pauses += 1
			clock += s
			local f = onPause
			if f then
				onPause = nil
				f()
			end
		end,
	}
	for k, v in extra or {} do
		o[k] = v
	end
	return Data.new("KitTest_SessionLock_v1", { coins = 0, bag = {} }, o)
end
local function fresh()
	clock = 1000
	onPause = nil
	pauses = 0
end

test("legacy path unchanged without options", function()
	local d = Data.new("KitTest_Legacy_v1", { coins = 0 }, { store = Data.memoryStore() })
	expect(d.lock == false and d.closeMode == false, "no opts must mean no lock and the old 2 s close")
end)

test("readable both ways: an old raw save loads under the lock; a locked save loads on the old code", function()
	fresh()
	local mem = Data.memoryStore()
	mem:put("7", { coins = 40, bag = { "a" } })
	local A = server(mem, "A")
	local s, saved, status = A:Open("7")
	expect(s and status == "ok" and saved.coins == 40 and saved._lock == nil, "old blob via lock: " .. tostring(status))
	expect(mem:raw("7")._lock.j == "A", "lock written")
	A:Write(s, { coins = 41, bag = { "a" } }, false)
	local legacy = Data.new("KitTest_Legacy_v1", { coins = 0, bag = {} }, { store = mem })
	local p: any = { UserId = 7, Name = "Old", Parent = Players }
	legacy:Load(p)
	local d = legacy:Get(p)
	expect(d.coins == 41 and d._lock == nil, "old code reads the locked save, ignoring _lock")
end)

test("hop: the old server's leave save releases, the new server loads at once with the newest data", function()
	fresh()
	local mem = Data.memoryStore()
	local A, B = server(mem, "A"), server(mem, "B")
	local s, _, st = A:Open("11")
	expect(st == "new", "new player")
	A:Write(s, { coins = 5 }, false)
	expect(A:Write(s, { coins = 9 }, true), "final save")
	expect(mem:raw("11")._lock == nil, "released")
	local s2, saved = B:Open("11")
	expect(s2 and saved.coins == 9 and pauses == 0, "B loads 9 with no wait, pauses " .. pauses)
end)

test("hop while the old server is still saving: the new server waits, then gets the final save", function()
	fresh()
	local mem = Data.memoryStore()
	local A, B = server(mem, "A"), server(mem, "B")
	local s = A:Open("12")
	A:Write(s, { coins = 5, bag = { "crate" } }, false) -- the last autosave
	onPause = function()
		A:Write(s, { coins = 30, bag = {} }, true) -- sold the crate, then the leave save lands
	end
	local s2, saved = B:Open("12")
	expect(s2 ~= nil and pauses == 1, "one retry, pauses " .. pauses)
	expect(saved.coins == 30 and #saved.bag == 0, "final data, no duplicated crate: coins " .. saved.coins)
end)

test("crash with a fresh heartbeat: wait lockWait, take over, old server can never write again", function()
	fresh()
	local mem = Data.memoryStore()
	local A, B = server(mem, "A"), server(mem, "B")
	local s = A:Open("13")
	A:Write(s, { coins = 50 }, false) -- heartbeat
	local t0 = clock
	local s2, saved = B:Open("13")
	expect(s2 and saved.coins == 50, "B got the last autosave")
	expect(clock - t0 >= 15 and clock - t0 <= 17, "waited about lockWait: " .. (clock - t0))
	local ok, why = A:Write(s, { coins = 999 }, false)
	expect(not ok and why == "lost" and s.state == "lost", "the old server stops: " .. tostring(why))
	expect(not A:Write(s, { coins = 999 }, true), "nor on its leave save")
	expect(mem:raw("13").coins == 50 and mem:raw("13")._lock.j == "B", "store untouched by A")
	expect(B:Write(s2, { coins = 51 }, false), "B saves")
end)

test("crash with a stale heartbeat: take over at once", function()
	fresh()
	local mem = Data.memoryStore()
	local A, B = server(mem, "A"), server(mem, "B")
	local s = A:Open("14")
	A:Write(s, { coins = 3 }, false)
	clock += 151
	local s2, saved = B:Open("14")
	expect(s2 and saved.coins == 3 and pauses == 0, "no wait on a stale lock")
end)

test("DataStore errors and throttling: retry, then fail safely without writing", function()
	fresh()
	local mem = Data.memoryStore()
	mem:put("15", { coins = 77 })
	local B = server(mem, "B")
	mem:fail(3, "DataStore request was added to queue. If request queue fills, further requests will be dropped.")
	local s, saved = B:Open("15")
	expect(s and saved.coins == 77, "loaded after 3 errors")
	B:Write(s, nil, true)
	local C = server(mem, "C")
	mem:fail(1000)
	local t0 = clock
	local s3, _, st = C:Open("15")
	expect(s3 == nil and st == "failed", "gives up: " .. st)
	expect(clock - t0 >= 25 and clock - t0 <= 27, "within lockWait + errorWait: " .. (clock - t0))
	mem:fail(0)
	expect(mem:raw("15").coins == 77 and mem:raw("15")._lock == nil, "real data untouched")
	-- a failing write keeps the lock (the next server takes it over later), never a partial blob
	local s4 = server(mem, "D"):Open("15")
	mem:fail(3)
	local ok, why = server(mem, "D"):Write(s4, { coins = 1 }, false)
	expect(not ok and (why == "error" or why == "lost"), "write failed: " .. tostring(why))
	mem:fail(0)
	expect(mem:raw("15").coins == 77, "no write")
end)

test("real players: a lost lock kicks (onLost) and stops saving; leave while loading hands the lock back", function()
	fresh()
	local mem = Data.memoryStore()
	local lost = {}
	local A = server(mem, "A", {
		onLost = function(p: any)
			table.insert(lost, p.Name)
		end,
	})
	local B = server(mem, "B")
	local p: any = { UserId = 21, Name = "Hopper", Parent = Players }
	A:Load(p)
	expect(A:IsLoaded(p) and A:CanSave(p), "loaded + can save")
	A:Update(p, function(d: any)
		d.coins = 12
	end)
	expect(A:Save(p), "autosave")
	B:Open("21") -- waits lockWait, takes over
	A:Update(p, function(d: any)
		d.coins = 9999
	end)
	expect(not A:Save(p) and not A:CanSave(p), "A stops saving")
	expect(#lost == 1 and lost[1] == "Hopper", "onLost fired")
	expect(mem:raw("21").coins == 12, "store keeps the real data")
	-- leaving while the load waits for a lock: nothing is written, the lock is handed back
	fresh()
	local q: any = { UserId = 22, Name = "Quick", Parent = Players }
	mem:put("22", { coins = 8, _lock = { j = "Z", s = "Z#1", t = clock } })
	onPause = function()
		q.Parent = nil
	end
	A:Load(q)
	expect(not A:IsLoaded(q), "not loaded after leaving")
	expect(mem:raw("22").coins == 8 and mem:raw("22")._lock == nil, "lock handed back, data kept")
end)

test("same server: a quick rejoin while the leave save is in flight waits for it", function()
	local mem = Data.memoryStore(0.3)
	local A = Data.new("KitTest_SessionLock_v1", { coins = 0 }, { sessionLock = true, store = mem, jobId = "A" })
	local s = A:Open("31")
	local done = false
	task.spawn(function()
		A:Write(s, { coins = 64 }, true)
		done = true
	end)
	task.wait()
	expect(s.state == "closing", "saving")
	local s2, saved = A:Open("31")
	expect(done and s2 and saved.coins == 64, "loaded the final save, not the old one")
end)

test("kit fakes through the lock: hop, crash, takeover and a 12-player shutdown in parallel", function()
	T.reset()
	fresh()
	local mem = Data.memoryStore()
	local A, B = server(mem, "A"), server(mem, "B")
	Kit.Store.setBackend(Kit.Store.sessionBackend(A))
	local h = T.addFake("Hop", -501)
	Kit.Store.update(h, function(d: any)
		d.coins = 70
	end)
	T.removeFake(h)
	expect(mem:raw("-501")._lock == nil and mem:raw("-501").coins == 70, "released with 70")
	Kit.Store.setBackend(Kit.Store.sessionBackend(B))
	local h2 = T.addFake("Hop", -501)
	expect(Kit.Store.get(h2).coins == 70 and pauses == 0, "hop: 70 on B")
	-- crash on B after an autosave; A (another server) takes over after lockWait
	expect(Kit.Store.saveNow(h2), "autosave")
	Kit.Store.update(h2, function(d: any)
		d.coins = 90
	end)
	Kit.Store.crashFake(h2)
	Kit.Handles.remove(h2)
	Kit.Store.setBackend(Kit.Store.sessionBackend(A))
	local h3 = T.addFake("Hop", -501)
	expect(Kit.Store.get(h3).coins == 70, "crash: the last autosave (70), never defaults")
	-- takeover while A is alive: B steals; A's saves stop
	server(mem, "B2"):Open("-501")
	expect(not Kit.Store.saveNow(h3) and not Kit.Store.canSave(h3), "A stops saving after a takeover")
	T.removeFake(h3)
	expect(mem:raw("-501")._lock.j == "B2", "B2 still holds it")
	-- shutdown: 12 fakes, 0.4 s per call, all saved in parallel well inside the limit
	T.reset()
	local slow = Data.memoryStore(0.4)
	local S = Data.new("KitTest_SessionLock_v1", {}, { sessionLock = true, store = slow, jobId = "S" })
	Kit.Store.setBackend(Kit.Store.sessionBackend(S))
	local hs = {}
	for i = 1, 12 do
		local f = T.addFake("P" .. i, -600 - i)
		Kit.Store.update(f, function(d: any)
			d.coins = i
		end)
		table.insert(hs, f)
	end
	local t0 = os.clock()
	Kit.Store.shutdown()
	local took = os.clock() - t0
	expect(took < 2, "12 saves in parallel took " .. string.format("%.2f", took) .. " s")
	for i = 1, 12 do
		local raw = slow:raw(tostring(-600 - i))
		expect(raw and raw.coins == i and raw._lock == nil, "player " .. i .. " saved + released")
	end
	expect(not Kit.Store.saveNow(hs[1]), "no saves after the shutdown")
	T.reset()
	Kit.Store.setBackend(nil)
end)

test("real DataStore probe on a test store name (two servers, hop)", function()
	local DSS = game:GetService("DataStoreService")
	local okDs, ds = pcall(function()
		return DSS:GetDataStore("KitTest_SessionLock_v1")
	end)
	expect(okDs, "GetDataStore failed: " .. tostring(ds))
	local key = "probe_" .. tostring(math.random(1, 1e9))
	local A = Data.new("KitTest_SessionLock_v1", {}, { sessionLock = true, store = ds, jobId = "probeA" })
	local B = Data.new("KitTest_SessionLock_v1", {}, { sessionLock = true, store = ds, jobId = "probeB", lockWait = 4, errorWait = 4 })
	local s, _, st = A:Open(key)
	expect(s ~= nil, "A open on a real store: " .. st)
	expect(A:Write(s, { coins = 3 }, false), "heartbeat write")
	local t0 = os.clock()
	local s0 = B:Open(key) -- held by a live A: B waits 4 s, then takes over
	expect(s0 ~= nil and os.clock() - t0 >= 3.5, "takeover after the wait")
	expect(not A:Write(s, { coins = 4 }, true), "A refused after the takeover")
	expect(B:Write(s0 :: any, { coins = 5 }, true), "B released")
	local s2, saved = A:Open(key)
	expect(s2 and saved.coins == 5, "A reads B's save")
	A:Write(s2 :: any, nil, true)
	pcall(function()
		ds:RemoveAsync(key)
	end)
end)
