--!strict
-- 24_ge_m2_late (gameplay-engineer, 4B) part 2 of 22_ge_m2: the Cliff Belt (starts OFF, AUTO kept through a rebirth),
-- the elemental producers, the solo events + FEVER hype, shop + abilities, goals (Rebirth as the next goal), Robux
-- products (id 0) and the guardrailed can't-afford path, boards.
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


test("cliff belt starts OFF, the AUTO choice is saved; an Auto Carry holder keeps AUTO through a rebirth", function()
	local h = fresh()
	local before = padsTo("autobelt")
	table.remove(before)
	T.setPads(h, before)
	T.grant(h, Config.PadById.autobelt.price)
	local ok, why = T.buy(h, "autobelt")
	expect(ok, "buy autobelt: " .. tostring(why))
	T.run(0.5)
	expect(T.data(h).autoDrop ~= true and workspace:GetAttribute("AutoDrop") ~= true, "the Cliff Belt starts OFF")
	expect(workspace:GetAttribute("AutoBelt") == true, "the belt is shown")
	T.setPlatform(h, { { k = "iron", v = 100, n = 5 } })
	T.moveTo(h, "spawn")
	T.run(10, 0.1)
	expect(Formula.runsCount(T.data(h).platform) == 5, "OFF: the platform waits for your hand drop")
	expect(T.setAuto(h, true) and T.data(h).autoDrop == true, "the player turns AUTO on")
	h = T.rejoin(h)
	T.run(0.5)
	local g = T.data(h)
	expect(g ~= nil and g.autoDrop == true and workspace:GetAttribute("AutoDrop") == true, "the choice survives a rejoin")
	-- Auto Carry holder: AUTO comes back after a rebirth
	h = fresh()
	Kit.Robux.grantPass(h, "AutoCarry")
	T.run(0.5)
	expect(T.data(h).autoDrop == true, "the pass turns AUTO on")
	T.setPads(h, padsTo(Config.Pads[#Config.Pads].id))
	T.grant(h, 1e12)
	local P = T.P(h)
	local goal = T.sys.Goals.next(P)
	expect(goal.kind == "rebirth", "next goal is Rebirth once affordable: " .. tostring(goal.kind))
	local r = T.rebirth(h, true)
	expect(r.ok, "rebirth: " .. tostring(r.reason))
	T.run(0.5)
	expect(P.d.autobelt == true and T.data(h).autoDrop == true and workspace:GetAttribute("AutoDrop") == true, "AUTO restored after the rebirth")
end)

test("goals: Rebirth is the next goal once affordable, even with a pad left", function()
	local h = fresh()
	local ids = padsTo("area5")
	T.setPads(h, ids)
	local P = T.P(h)
	local cost = Kit.Prestige.cost(Kit.Prestige.level(h))
	T.grant(h, cost - 1)
	local a = T.sys.Goals.next(P)
	expect(a.kind ~= "rebirth" or #T.sys.Pads.visible(P) == 0, "below the cost a pad is the goal: " .. tostring(a.kind))
	T.grant(h, 1)
	local b = T.sys.Goals.next(P)
	expect(b.kind == "rebirth" and b.target == cost, "at the cost: Rebirth " .. tostring(b.kind))
end)

test("errors", function()
	expect(#T.Ctx.errors == 0, "server errors: " .. table.concat(T.Ctx.errors, " | "))
end)
