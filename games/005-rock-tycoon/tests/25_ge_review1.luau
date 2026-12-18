--!strict
-- 25_ge_review1 (gameplay-engineer, review round 1): F6 Config.Monetization.Enabled (off: never a can't-afford offer;
-- on: the guarded click path runs), F3 the "wait" step points at an Edge vein while the Edge has rocks and the pack
-- has room (GameState.guideMine) and turns to "grab2" at 3 platform balls, F7 the run timer and the card's last run,
-- and Formula.padDesc filling every row pad's "Row %d of 16: +%d pegs".
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local Config = require(RS.Shared.Config) :: any
local Content = require(RS.Shared.Content) :: any
local Formula = require(RS.Shared.Formula) :: any
local Game = require(SSS.Server.Game) :: any
local T = Game.Test
local Kit = require(RS.Lib.Kit.Server) :: any

local W = SSS.Server:FindFirstChild("World")
if W then
	pcall(function()
		(require(W) :: any).Build()
	end)
end
T.start()

local function fresh(): any
	T.reset()
	local h = T.addFake("Ann", -503)
	T.data(h).stats.drops = 1
	return h
end

test("F6: monetization flag follows the ids; off = no can't-afford, on = the guarded click path", function()
	local any = false
	for _, group in { Config.Robux.passes, Config.Robux.products } do
		for _, p in group do
			any = any or p.id > 0
		end
	end
	expect(Config.Monetization.Enabled == any, "Enabled = any id > 0")
	local was = Config.Monetization.Enabled
	local real = Kit.Offers.cantAfford
	local calls = 0
	for _, on in { false, true } do
		Config.Monetization.Enabled = on
		local h = fresh()
		T.moveTo(h, "spawn")
		T.run(130, 0.5) -- past the kit's first-session guard
		Kit.Offers.cantAfford = function(...)
			calls += 1
			return real(...)
		end
		calls = 0
		local ok, why = T.buy(h, "pick1")
		Kit.Offers.cantAfford = real
		expect(not ok and why == "funds", "a click without cash: " .. tostring(why))
		local r = Kit.Offers.cantAfford(h, "pad:pick1")
		if on then
			expect(calls == 1, "on: the click runs can't-afford once: " .. calls)
			expect(r.reason ~= "busy", "on: past the flag guard: " .. tostring(r.reason))
		else
			expect(calls == 0, "off: the click never runs can't-afford: " .. calls)
			expect(not r.ok and r.reason == "busy", "off: the kit's own path refuses: " .. tostring(r.reason))
			local n0 = #T.outbox(h, "Offer")
			Kit.Test.action(h, "Buy", "ability_magnet")
			expect(#T.outbox(h, "Offer") == n0, "off: a failed shop buy never offers")
		end
	end
	Config.Monetization.Enabled = was
end)

test("F3: mine while it smelts, grab at 3 balls", function()
	local h = fresh()
	T.setPads(h, { "pick1", "tank", "furnace" })
	local P = T.P(h)
	T.setPack(h, {})
	T.setPlatform(h, {})
	T.setTank(h, { "stone", "stone", "stone" })
	T.step(0.1)
	expect(T.sys.Guide.of(P) == "wait", "wait: " .. T.sys.Guide.of(P))
	expect(T.sys.Guide.mine(P) == true, "the Edge has rocks and the pack has room: mine")
	T.setPack(h, table.create(P.d.pack, "stone"))
	expect(T.sys.Guide.mine(P) == false, "a full pack: the furnace")
	T.setPack(h, {})
	T.setPlatform(h, { { k = "stone", v = 10, n = 2 } })
	expect(T.sys.Guide.of(P) == "wait", "2 balls and more coming: still wait")
	T.setPlatform(h, { { k = "stone", v = 10, n = 3 } })
	expect(T.sys.Guide.of(P) == "grab2", "3 balls: grab")
end)

test("F7: the run timer, the last run on the rebirth card", function()
	local h = fresh()
	T.moveTo(h, "spawn")
	T.run(65, 0.5)
	local g = T.data(h)
	expect(g.runSecs >= 60, "runSecs counts: " .. g.runSecs)
	local ids = {}
	for _, p in Config.Pads do
		table.insert(ids, p.id)
	end
	T.setPads(h, ids)
	local P = T.P(h)
	T.sys.Rebirth.card(P)
	local c0 = T.events(h, "RebirthCard")
	expect(#c0 >= 1 and c0[#c0].lastRun == nil and c0[#c0].thisRun >= 60, "first run: no last run, thisRun shown")
	T.grant(h, 1e12)
	local r = T.rebirth(h, true)
	expect(r.ok, "rebirth: " .. tostring(r.reason))
	T.run(0.5)
	g = T.data(h)
	expect(g.lastRun >= 60 and g.runSecs <= 1, ("lastRun %s, runSecs %s"):format(tostring(g.lastRun), tostring(g.runSecs)))
	T.setPads(h, ids)
	T.sys.Rebirth.card(P)
	local c = T.events(h, "RebirthCard")
	local v = c[#c]
	expect(v.lastRun == g.lastRun and type(v.lastRunText) == "string", "card: " .. tostring(v.lastRunText))
	expect(string.format(Content.Rebirth.LastRun, v.lastRunText) == "Last run: 1m", "Content.Rebirth.LastRun: " .. string.format(Content.Rebirth.LastRun, v.lastRunText))
	expect(T.sys.Rebirth.fmt(7080) == "1h 58m" and T.sys.Rebirth.fmt(35) == "35s", "fmt")
end)

test("row pads: Formula.padDesc fills row and pegs", function()
	expect(Formula.padDesc("row5", Content.Pads.row5.Desc) == "Row 5 of 16: +11 pegs, more hits.", Formula.padDesc("row5", Content.Pads.row5.Desc))
	expect(Formula.padDesc("row4", Content.Pads.row4.Desc) == "Row 4 of 16: +10 pegs, more hits.", "row4")
	for _, p in Config.Pads do
		local e = Content.Pads[p.id]
		local d = Formula.padDesc(p.id, e and e.Desc or "")
		expect(not string.find(d, "%%d"), "unfilled %d in " .. p.id)
	end
	expect(Formula.padDesc("gate1", "x%d") == "x%d", "non-row pads unchanged")
end)

test("errors", function()
	expect(#T.Ctx.errors == 0, "server errors: " .. table.concat(T.Ctx.errors, " | "))
end)
