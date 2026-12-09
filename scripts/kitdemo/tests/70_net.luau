--!strict
-- QA: remote validation (types, NaN/inf, extra args, long strings, unknown actions), loading gate, rate limits.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")

local Demo = require(SSS.Server.Demo) :: any
Demo.Start({ manual = true })
local Kit = require(RS.Lib.Kit.Server) :: any
local T = Kit.Test

local function fresh()
	T.reset()
	Demo.Test.clear()
end

test("game remote (Click): wrong types, NaN/inf, long/bad strings and extra args are rejected as bad", function()
	fresh()
	local h = T.addFake("Val")
	Kit.Net.resetStats()
	local bads = {
		{ 5 },
		{ true },
		{ {} },
		{ 0 / 0 },
		{ math.huge },
		{ -math.huge },
		{ string.rep("a", 65) },
		{ "has space" },
		{ "" },
		{ Vector3.new(1, 2, 3) },
		{ "T1", "extra" },
		{},
	}
	for i, args in bads do
		local ok, why = T.remote(h, "Click", table.unpack(args))
		expect(ok == false and why == "bad", "case " .. i .. " -> " .. tostring(ok) .. " " .. tostring(why))
	end
	local ok, extra = T.remote(h, "Click", "T1", nil, "x")
	expect(ok == false and extra == "bad", "trailing extra after nil accepted")
	expect(Kit.Net.stats().rejected == #bads + 1, "rejected count " .. Kit.Net.stats().rejected)
	local ok2, res = T.remote(h, "Click", "T_not_mine")
	expect(ok2 == true and res == false, "a valid Click should reach the handler (false: no such target)")
	expect(Kit.Net.stats().errors == 0, "handler errors")
end)

test("unknown remotes, server->client remotes and unknown actions are rejected", function()
	fresh()
	local h = T.addFake("Unk")
	local ok, why = T.remote(h, "Nope")
	expect(not ok and why == "unknown", "unknown remote " .. tostring(why))
	ok, why = T.remote(h, "TargetHit", "T1", 10, 1)
	expect(not ok, "client fired an out-only remote")
	ok, why = T.remote(h, "KitEvent", "State", {})
	expect(not ok, "client fired KitEvent")
	local r = T.action(h, "GiveMeCoins", 999)
	expect(not r.ok and r.reason == "unknown", "unknown action " .. tostring(r.reason))
	r = T.action(h, 5)
	expect(not r.ok and r.reason == "bad", "numeric action name " .. tostring(r.reason))
	expect(Kit.Currency.balance(h) == 0, "coins changed")
end)

test("KitAction argument validation per action", function()
	fresh()
	local h = T.addFake("Args")
	Kit.Currency.credit(h, 1000, "Test")
	local cases = {
		{ "Buy" },
		{ "Buy", 5 },
		{ "Buy", 0 / 0 },
		{ "Buy", string.rep("x", 65) },
		{ "Buy", "skin_mint", "extra" },
		{ "Sync", "extra" },
		{ "Equip", true },
		{ "Unequip", "hat" },
		{ "CollectEquip", 0 / 0, "star_red" },
		{ "CollectEquip", math.huge, "star_red" },
		{ "CollectEquip", 1, 5 },
		{ "CollectEquip", 1, string.rep("s", 65) },
		{ "UseAbility", 1 },
		{ "Enter", "now" },
	}
	for i, c in cases do
		local r = T.action(h, c[1], c[2], c[3])
		expect(not r.ok and r.reason == "bad", "case " .. i .. " (" .. tostring(c[1]) .. ") -> " .. tostring(r.ok) .. " " .. tostring(r.reason))
		expect(r.state ~= nil, "rejection without state, case " .. i)
	end
	-- 4 values through the raw KitAction remote (action + 3 args)
	local ok, why = T.remote(h, "KitAction", "Buy", "skin_mint", nil, "x")
	expect(not ok and why == "bad", "raw KitAction extra arg")
	ok, why = T.remote(h, "KitAction", "Buy", { "skin_mint" })
	expect(not ok and why == "bad", "table arg through raw KitAction")
	expect(Kit.Currency.balance(h) == 1000 and not Kit.Shop.owns(h, "skin_mint"), "a rejected call changed state")
end)

test("actions and remotes are rejected before the player has loaded", function()
	fresh()
	local ghost = Kit.Handles.fake("Ghost", -7601)
	expect(ghost.present and not Kit.Store.isLoaded(ghost), "ghost should be present, not loaded")
	for _, a in { "Sync", "Enter", "UseAbility", "ClaimDaily" } do
		local r = T.action(ghost, a)
		expect(not r.ok and r.reason == "loading", a .. " -> " .. tostring(r.reason))
	end
	local r = T.action(ghost, "Buy", "skin_mint")
	expect(not r.ok and r.reason == "loading", "Buy -> " .. tostring(r.reason))
	local ok, why = T.remote(ghost, "Click", "T1")
	expect(not ok and why == "loading", "Click -> " .. tostring(why))
	Kit.Handles.remove(ghost)
	ok, why = T.remote(ghost, "Click", "T1")
	expect(not ok and why == "unknown", "a removed handle should be rejected: " .. tostring(why))
	r = T.action(ghost, "Sync")
	expect(not r.ok, "removed handle Sync")
end)

test("spam is rate-limited; normal-rate calls pass", function()
	fresh()
	local h = T.addFake("Spam")
	Kit.Net.resetStats()
	local passed = 0
	for _ = 1, 100 do
		local ok = T.remote(h, "Click", "T1")
		if ok then
			passed += 1
		end
	end
	local s = Kit.Net.stats()
	expect(s.limited > 0, "no rate limiting")
	expect(passed >= 12 and passed <= 13, "burst should allow ~12 Clicks, got " .. passed)
	expect(passed + s.limited == 100, "passed + limited ~= 100")
	-- per-action limit on KitAction (Sync: 1/s, burst 3)
	local syncOk = 0
	for _ = 1, 10 do
		local r = T.action(h, "Sync")
		if r.ok then
			syncOk += 1
		else
			expect(r.reason == "limited", "Sync spam reason " .. tostring(r.reason))
		end
	end
	expect(syncOk == 3, "Sync burst " .. syncOk)
	-- the overall KitAction limit (12/s burst 24) also applies
	local outerLimited = 0
	for _ = 1, 40 do
		local ok, why = T.remote(h, "KitAction", "SitOut")
		if ok == false and why == "limited" then
			outerLimited += 1
		end
	end
	expect(outerLimited == 40 - (24 - 10), "overall KitAction limit (burst 24): outer-limited " .. outerLimited)
	-- refill, then a normal 5/s rate for 6 s all passes
	T.run(3)
	Kit.Net.resetStats()
	local rejectedNormal = 0
	for _ = 1, 30 do
		T.step(0.2)
		local ok = T.remote(h, "Click", "T1")
		if not ok then
			rejectedNormal += 1
		end
	end
	expect(rejectedNormal == 0 and Kit.Net.stats().limited == 0, "normal-rate Clicks limited: " .. rejectedNormal)
	-- limits are per player
	local other = T.addFake("Calm")
	local ok = T.remote(other, "Click", "T1")
	expect(ok, "another player's spam limited this player")
end)

test("Net.check (pure) edge cases", function()
	local C = Kit.Net.check
	expect(C("num", 1.5) and not C("num", 0 / 0) and not C("num", math.huge) and not C("num", "1"), "num")
	expect(C("int", 3) and not C("int", 3.5), "int")
	expect(C({ t = "int", min = 1, max = 3 }, 3) and not C({ t = "int", min = 1, max = 3 }, 4), "int range")
	expect(C("vec3", Vector3.new(1, 2, 3)) and not C("vec3", Vector3.new(0 / 0, 0, 0)) and not C("vec3", Vector3.new(math.huge, 0, 0)), "vec3")
	expect(C("id", "abc_1-2.x") and not C("id", "a/b") and not C("id", ""), "id")
	expect(C("str?", nil) and not C("str", nil), "optional")
	expect(C("scalar", nil) and C("scalar", true) and not C("scalar", {}) and not C("scalar", 0 / 0), "scalar")
	expect(C({ t = "enum", values = { "a", "b" } }, "a") and not C({ t = "enum", values = { "a", "b" } }, "c"), "enum")
	expect(not C("bool", "true") and C("bool", false), "bool")
	T.reset()
end)
