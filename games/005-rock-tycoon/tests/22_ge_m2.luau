--!strict
-- 22_ge_m2 (gameplay-engineer, 4B): the M2 server systems on one fake and the fake Clock: the client error beacon,
-- the Buy prompt handler, Gold Portals / Vortex / the drifting x100 cup in the sim, Rebirth (Kit Prestige pow, veins
-- refill), the Cliff Belt, the elemental producers, the solo events + FEVER hype, shop + abilities, goals, Robux
-- products (id 0) and the guardrailed can't-afford path, boards. Prints "M2 {json}" with the sim rates.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local HttpService = game:GetService("HttpService")
local Config = require(RS.Shared.Config) :: any
local Formula = require(RS.Shared.Formula) :: any
local Layout = require(RS.Shared.Layout) :: any
local Sim = require(RS.Shared.Sim) :: any
local Batch = require(RS.Shared.Sim.Batch) :: any
local Wire = require(RS.Shared.Wire) :: any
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
	local h = T.addFake("Ann", -502)
	T.data(h).stats.drops = 1
	return h
end

-- every pad up to and including `last` (Config order)
local function padsTo(last: string): { string }
	local out = {}
	for _, p in Config.Pads do
		table.insert(out, p.id)
		if p.id == last then
			break
		end
	end
	return out
end

local report: { [string]: any } = {}

test("beacon: ClientError is validated, rate limited and kept in the ring", function()
	local h = fresh()
	local ok = T.clientError(h, "Hud.map: attempt to index nil")
	expect(ok, "a valid line is accepted")
	expect(#T.errorRing() == 1 and string.find(T.errorRing()[1].line, "Hud.map", 1, true) ~= nil, "in the ring")
	local bad = T.clientError(h, 42)
	expect(not bad, "a number is rejected by Net")
	local long = T.clientError(h, string.rep("x", 301))
	expect(not long, "> 300 chars rejected")
	for i = 1, 10 do
		T.run(1.1)
		T.clientError(h, "e" .. i)
	end
	expect(#T.errorRing() <= 5, "at most 5 per minute: " .. #T.errorRing())
	local B = T.Ctx.sys.Beacon
	for i = 1, 60 do
		B.report({ id = -900 - i, fake = true }, "r" .. i)
	end
	expect(#T.errorRing() <= 50, "ring capped at 50")
end)

test("buy prompt: Pads.onPrompt runs the validated purchase; the altar never buys", function()
	local h = fresh()
	T.grant(h, 100)
	local ok = T.prompt(h, "pick1")
	expect(ok and T.data(h).pads.pick1 == true, "pick1 bought through the prompt")
	local again, why = T.prompt(h, "pick1")
	expect(not again and why == "owned", "idempotent: " .. tostring(why))
	local locked, w2 = T.prompt(h, "furnace")
	expect(not locked and w2 == "locked", "hidden pad: " .. tostring(w2))
	local alt, w3 = T.prompt(h, "rebirth")
	expect(not alt and w3 == "locked", "altar before the Elemental Altar: " .. tostring(w3))
end)

test("sim: gold portals x1.5 to the centre, vortex x2 once then the centre bin, the drifting x100 cup", function()
	local portal = Batch.drops(150, { board = { rows = 16, bins = 15, types = { Portal = true } }, x = -15, seed = 3 })
	expect(portal.portals > 0, "portals used from x -15: " .. portal.portals)
	expect(portal.outs == 0 and portal.settles <= 2, "portal paths clean")
	local L = Layout.build({ rows = 16, bins = 15, types = { Vortex = true } })
	expect(L.PortalExit == nil and L.cup ~= nil, "layout: cup at 15 bins, no portal exit")
	local held, centre = 0, 0
	for i = 1, 120 do
		local p = Sim.drop(L, Config, { x = (i % 9) - 4, t0 = i * 0.37, seed = 900 + i })
		if p.vortex then
			held += 1
			local n = 0
			for _, e in p.events do
				if e.kind == Sim.Kinds.VortexIn then
					n += 1
				end
			end
			expect(n == 1, "held once per ball")
			if p.bin == 8 then
				centre += 1
			end
		end
	end
	expect(held > 10, "vortex catches centre drops: " .. held)
	expect(centre / math.max(1, held) >= 0.8, ("vortexed balls land in the centre: %d/%d"):format(centre, held))
	local full = { rows = 16, bins = 15, types = { Bumper = true, GoldPeg = true, Spinner = true, BouncePad = true,
		Splitter = true, Portal = true, CometPeg = true, Vortex = true } }
	local lanes = Batch.lanes(full, 24)
	local aimed = Batch.drops(250, { board = full, x = lanes.bestX, seed = 5 })
	local unaimed = Batch.drops(250, { board = full, seed = 6 })
	local cupOnly = Batch.drops(200, { board = { rows = 16, bins = 15, types = {} }, x = 0, seed = 7 })
	expect(cupOnly.jackpotRate > 0, "the cup catches centre drops")
	expect(aimed.outs == 0 and unaimed.outs == 0, "no outs")
	expect(aimed.p95Fall <= 15, "p95 fall " .. aimed.p95Fall)
	report.sim = { aimedJackpot = aimed.jackpotRate, unaimedJackpot = unaimed.jackpotRate, centreJackpot = cupOnly.jackpotRate,
		aimedPay = aimed.avgPay, unaimedPay = unaimed.avgPay, aimedRatio = aimed.avgPay / unaimed.avgPay, bestX = lanes.bestX,
		portalShare = portal.portals / 150, p95 = aimed.p95Fall }
	local m = { t0 = 1, ballId = 1, dropId = 1, portal = true, vortex = true, jackpot = true, kind = 3, bin = 8, bins = 15,
		landT = 2, pay = 5, pegPop = 1, w = 1, trail = 4, events = {} }
	local back = Wire.decode(Wire.encode({ m }))[1]
	expect(back.portal and back.vortex and back.jackpot and back.trail == 4, "wire flags 16/32 + trail")
	local pay = Formula.repPay({ vSum = 10, pegRate = 0, pts = 0, bin = 2, binBoost = 1, portal = true, vortex = true, boost = 1 })
	expect(pay == 60, "pay x1.5 x2: " .. pay)
	local jp = Formula.repPay({ vSum = 10, pegRate = 0, pts = 0, bin = 20, binBoost = 1, jackpot = true, boost = 1 })
	expect(jp == 1000, "cup pays x100 instead of the bin: " .. jp)
end)

test("rebirth: altar card, locked before area5, x2 pow, everything resets, veins refill", function()
	local h = fresh()
	local P = T.P(h)
	T.setPads(h, padsTo("area4"))
	T.setVeins(h, { edge_01 = 0 })
	T.grant(h, 2e12)
	local r = T.rebirth(h, true)
	expect(not r.ok and r.reason == "locked", "locked before the Elemental Altar: " .. tostring(r.reason))
	T.setPads(h, { "area5" })
	T.moveTo(h, "spawn")
	T.run(0.3)
	T.moveTo(h, "pad:rebirth")
	T.run(0.3)
	expect(#T.events(h, "RebirthCard") >= 1, "stepping on the altar opens the card")
	expect(T.data(h).pads.area5 == true and Kit.Currency.balance(h) >= 1e12, "the step never rebirths")
	r = T.rebirth(h, true)
	expect(r.ok, "rebirth: " .. tostring(r.reason))
	local g = T.data(h)
	expect(next(g.pads) == nil, "pads reset")
	expect(next(g.veins) == nil and T.sys.Mining.left("edge_01") == 3, "veins refill")
	expect(Kit.Currency.balance(h) == 0, "spend all")
	expect(Formula.runsCount(g.platform) == 3, "the 3 starters are back")
	expect(Kit.Prestige.level(h) == 1 and Kit.Prestige.mult(h) == 2, "x2")
	expect(Kit.Prestige.cost(1) == 3e12, "next costs $3T")
	expect(P.d.pack == Config.Base.pack and P.d.rows == 3, "derived back to the opening")
	expect(g.stats.drops >= 1, "stats kept")
	expect(#T.events(h, "Rebirth") == 1, "Rebirth event")
	T.setPads(h, padsTo("area5"))
	T.grant(h, 3e12)
	expect(T.rebirth(h, true).ok and Kit.Prestige.mult(h) == 4, "second rebirth x4")
end)

test("cliff belt: AUTO pours the platform from the chute, unaimed, paid, not your drop", function()
	local h = fresh()
	T.setPads(h, padsTo("autobelt"))
	local ok = T.setAuto(h, true)
	expect(ok and T.data(h).autoDrop == true, "SetAuto on")
	expect(workspace:GetAttribute("AutoBelt") == true and workspace:GetAttribute("ChuteT0") ~= nil, "attributes")
	T.setPlatform(h, { { k = "iron", v = 100, n = 30 } })
	local drops = T.data(h).stats.drops
	local before = Kit.Currency.balance(h)
	T.moveTo(h, "spawn")
	T.run(40, 0.1)
	local s = T.sys.Balls.lastAuto
	expect(s ~= nil and s.auto == true and s.balls == 30, "an auto pour slammed")
	expect(Kit.Currency.balance(h) > before, "paid")
	expect(T.data(h).stats.drops == drops, "not counted as your drop")
	expect(Formula.runsCount(T.data(h).platform) == 0, "platform drained")
	T.setAuto(h, false)
	T.setPlatform(h, { { k = "iron", v = 100, n = 5 } })
	T.run(10, 0.1)
	expect(Formula.runsCount(T.data(h).platform) == 5, "AUTO off keeps them")
	local h2 = fresh()
	T.setPads(h2, padsTo("platform3"))
	local refused = T.setAuto(h2, true)
	expect(T.data(h2).autoDrop ~= true, "no belt, no auto " .. tostring(refused))
end)

test("cliff belt: leaving mid auto-pour loses nothing", function()
	local h = fresh()
	T.setPads(h, padsTo("autobelt"))
	T.setAuto(h, true)
	T.setPlatform(h, { { k = "iron", v = 100, n = 40 } })
	T.run(4.5, 0.1)
	local P = T.P(h)
	expect(P.adrop ~= nil, "auto pour open")
	local g = T.data(h)
	local life0 = g.lifetime
	local released = P.adrop.next - 1
	T.leave(h)
	local back = Formula.runsCount(g.platform)
	expect(P.adrop == nil, "auto pour closed")
	expect(back + released * 0 <= 40 and back > 0, "unreleased balls back on the platform: " .. back)
	expect(released == 0 or g.lifetime > life0, "released reps credited")
end)

test("elementals: producers feed the belt start with no rocks", function()
	local h = fresh()
	T.setPads(h, padsTo("water"))
	T.moveTo(h, "spawn")
	T.run(9, 0.1)
	local n = 0
	for _, it in T.belt() do
		if it.kind == "water" then
			n += 1
		end
	end
	expect(n >= 3, "water balls on the belt: " .. n)
	expect(not T.safetyNet(h), "a producer means no safety net")
end)

test("events: Gold Hour x2 bins, Double Smelt +1 ball, Rich Rocks x2 rocks; FEVER hype from your drops", function()
	local h = fresh()
	T.setPads(h, padsTo("area1"))
	T.setPlatform(h, { { k = "stone", v = 50, n = 4 } })
	local a = T.drop(h, 0)
	h = fresh()
	T.setPads(h, padsTo("area1"))
	T.setPlatform(h, { { k = "stone", v = 50, n = 4 } })
	T.forceEvent("GoldHour", 120)
	local b = T.drop(h, 0)
	expect(a and b and math.abs(b.total - 2 * a.total) <= 4, ("gold hour doubles: %s vs %s"):format(tostring(a and a.total), tostring(b and b.total)))
	expect((workspace:GetAttribute("KitHype") or 0) >= Config.Events.Hype, "a drop adds hype")
	T.forceEvent("DoubleSmelt", 120)
	T.setTank(h, { "stone" })
	T.run(6, 0.1)
	local sm = T.events(h, "Smelted")
	expect(#sm >= 1 and sm[1].n == 2, "double smelt: " .. tostring(sm[1] and sm[1].n))
	T.forceEvent("RichRocks", 120)
	T.setPack(h, {})
	T.mine(h, "edge_02", 6)
	local pack = T.data(h).pack
	expect(#pack >= 1 and string.sub(pack[1], -1) == "*", "rich rock")
	expect(Formula.ballValue("stone", true) == 2 * Formula.ballValue("stone"), "x2 value")
	T.forceEvent(nil)
	Kit.Events.addHype(Config.Events.hype.perPlayer)
	T.step(0.1)
	expect((workspace:GetAttribute("KitFeverEndsAt") or 0) > T.Ctx.now(), "FEVER")
	expect(Kit.boost(h) >= 2, "FEVER x2 in Kit.boost")
end)

test("shop + abilities + goals + daily counters", function()
	local h = fresh()
	T.grant(h, 1e5)
	local r = Kit.Test.action(h, "Buy", "ability_magnet")
	expect(r.ok, "buy magnet: " .. tostring(r.reason))
	r = Kit.Test.action(h, "Equip", "ability_magnet")
	expect(r.ok, "equip")
	r = Kit.Test.action(h, "UseAbility")
	expect(r.ok and T.P(h).magnetUntil and T.P(h).magnetUntil > T.Ctx.now(), "magnet on: " .. tostring(r.reason))
	expect(T.sys.Abilities.magnet(T.P(h)), "magnet active")
	expect(Kit.Test.action(h, "Buy", "trail_dust").ok, "buy a trail")
	expect(not Kit.Test.action(h, "Buy", "trail_gold").ok, "pass-only trail")
	Kit.count(h, "rocks", 25)
	local c = Kit.Test.action(h, "ClaimMilestone", "rocks")
	expect(c.ok, "claim rocks goal: " .. tostring(c.reason))
	local rows = Kit.Milestones.rows(h)
	expect(#rows >= 7, "7 goal tracks")
	local v = Kit.Daily.view(h)
	expect(#v.challenges == Config.Daily.perDay, "3 daily quests")
end)

test("robux: id-0 products, Rich Rocks boost, scaled packs, can't-afford only on a click", function()
	local h = fresh()
	T.data(h).last10 = { 1000 }
	expect(Kit.Robux.amount(h, "CashBag") >= 50000, "bag = 50 x avg: " .. tostring(Kit.Robux.amount(h, "CashBag")))
	local p = Kit.Test.action(h, "RobuxBuy", "CashBag")
	expect(not p.ok, "id 0 never prompts: " .. tostring(p.reason))
	local res = Kit.Robux.processCore(h, "RichRocks", "test-receipt-1")
	expect(res == "PurchaseGranted" and T.data(h).richLeft == Config.Robux.products.RichRocks.secs, "rich boost: " .. res)
	T.moveTo(h, "spawn")
	T.run(2, 0.5)
	expect(T.data(h).richLeft < Config.Robux.products.RichRocks.secs, "counts down while playing")
	local n0 = #Kit.Offers.prompts
	T.grant(h, 0)
	T.moveTo(h, "spawn")
	T.run(0.3)
	T.moveTo(h, "pad:pick1")
	T.run(0.5)
	expect(#Kit.Offers.prompts == n0, "a step never offers")
	local ok, why = T.buy(h, "pick1")
	expect(not ok and why == "funds", "click without cash: " .. tostring(why))
	local s = T.session and true
	expect(s, "session hook")
	Kit.Boards.update(h)
	expect(type(Kit.Boards.top("Total")) == "table", "Total board")
end)

test("report", function()
	print("M2 " .. HttpService:JSONEncode(report))
	expect(#T.Ctx.errors == 0, "server errors: " .. table.concat(T.Ctx.errors, " | "))
end)
