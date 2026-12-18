--!strict
-- 22_ge_m2 (gameplay-engineer, 4B) part 1: the client error beacon, the Buy prompt handler, Gold Portals / Vortex /
-- the drifting x100 cup in the sim, Rebirth (Kit Prestige pow, veins refill). Prints "M2 {json}" with the sim rates.
-- Part 2 (Cliff Belt, elementals, events, shop, Robux) is 24_ge_m2_late (QA M-3: each file well under 300 s).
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

test("report", function()
	print("M2 " .. HttpService:JSONEncode(report))
	expect(#T.Ctx.errors == 0, "server errors: " .. table.concat(T.Ctx.errors, " | "))
end)
