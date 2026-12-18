--!strict
-- 84_qa_m2_systems (qa-playtester, round 3, M2): the late-game systems on the real world and one fake.
-- Elemental producers feed the belt (every kind, rate, value, gates); Rebirth end to end (locked, busy, x2 pow pays
-- exactly double, pads / world / veins / runtime reset, the Cliff Belt goes away, never offers a pack).
-- (85_qa_m2_late holds the portal / vortex / cup drops, events, goals / daily / boards and the late safety net.)
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local Config = require(RS.Shared.Config) :: any
local Formula = require(RS.Shared.Formula) :: any
local Anchors = require(RS.Shared.Anchors) :: any
local Wire = require(RS.Shared.Wire) :: any
local World = require(SSS.Server.World) :: any
local Game = require(SSS.Server.Game) :: any
local Kit = require(RS.Lib.Kit.Server) :: any
local T = Game.Test

local W = World.Build()
T.start()

local function resetVeins()
	for area, list in Anchors.Veins do
		for i, e in list do
			local spec = Config.Areas[area].veins[i]
			World.setVein(e.id, spec and spec.rocks or 0)
		end
	end
end

local function fresh(): any
	World.resetPads()
	resetVeins()
	T.reset()
	local h = T.addFake("Qa4", -621)
	T.data(h).stats.drops = 1
	return h
end

local function find(path: string): Instance?
	local cur: Instance? = W
	for part in string.gmatch(path, "[^%.]+") do
		cur = cur and cur:FindFirstChild(part)
	end
	return cur
end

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

local function allPads(): { string }
	local out = {}
	for _, p in Config.Pads do
		table.insert(out, p.id)
	end
	return out
end

test("qa3 elementals: every producer feeds the belt at its rate and value, gates multiply them, no rocks needed", function()
	local h = fresh()
	T.setPads(h, padsTo("void"))
	h = T.rejoin(h) -- build the factory and the producers in the world
	T.data(h).stats.drops = 1
	T.moveTo(h, "spawn")
	T.run(20.05, 0.05)
	local added: { [string]: number } = {}
	local vals: { [string]: number } = {}
	for _, e in T.events(h, "BeltAdd") do
		added[e.kind] = (added[e.kind] or 0) + 1
		vals[e.kind] = e.v
	end
	local rows = {}
	for _, el in { "water", "fire", "lightning", "void" } do
		local E = Config.Elementals[el]
		local n = added[el] or 0
		table.insert(rows, ("%s %d x $%s"):format(el, n, tostring(vals[el])))
		expect(n >= 9 and n <= 11, ("%s: %d balls in 20 s (every %d s)"):format(el, n, E.every))
		expect(vals[el] == E.value, el .. " value " .. tostring(vals[el]))
		expect(find("Factory.Elementals." .. el) ~= nil, el .. " producer model")
	end
	print("qa3 elementals 20 s: " .. table.concat(rows, ", "))
	local gated = T.events(h, "BeltGate")
	local gk = {}
	for _, e in gated do
		gk[#gk + 1] = e
	end
	expect(#gk > 0, "elemental balls cross the owned gates")
	-- the platform fills with elemental balls; the safety net is never in play
	local plat = Formula.runsCount(T.data(h).platform)
	expect(plat > 0, "elemental balls reach the platform: " .. plat)
	expect(#T.data(h).tank == 0 and #T.data(h).pack == 0, "no rocks were needed")
	expect(not T.safetyNet(h), "no safety net with producers")
	expect(#T.Ctx.errors == 0, "errors: " .. table.concat(T.Ctx.errors, " | "))
end)

test("qa3 rebirth end to end: locked, busy, x2 pays exactly double, world + veins + runtime reset, no offer", function()
	local h = fresh()
	local P = T.P(h)
	-- baseline drop on the opening board (3 starters, rows 3, bins 3), fixed seed
	T.sys.Balls.seed(11)
	local a = T.drop(h, 0)
	expect(a and a.total > 0, "baseline drop")
	-- the whole game owned, some veins mined, rocks in the pack / tank, balls everywhere
	T.setPads(h, allPads())
	h = T.rejoin(h)
	P = T.P(h)
	local g = T.data(h)
	T.run(0.5)
	T.setVeins(h, { [Anchors.Veins.cave[1].id] = 0, [Anchors.Veins.diamond[1].id] = 5, edge_01 = 0 })
	World.setVein(Anchors.Veins.cave[1].id, 0)
	T.setPack(h, { "diamond", "diamond" })
	T.setTank(h, { "magma" })
	-- cost check: not enough Cash -> refused, and never a can't-afford offer
	local offers = 0
	local realCA = Kit.Offers.cantAfford
	Kit.Offers.cantAfford = function(...)
		offers += 1
		return realCA(...)
	end
	T.grant(h, 5e11)
	local r = T.rebirth(h, true)
	expect(not r.ok, "rebirth below $1T refused: " .. tostring(r.reason))
	T.grant(h, 1e12)
	-- busy: a pour in flight
	T.setPlatform(h, { { k = "iron", v = 100, n = 10 } })
	T.grab(h)
	T.ledge(h, 0)
	T.sys.Balls.pour(P, true)
	T.run(0.5)
	r = T.rebirth(h, true)
	expect(not r.ok, "rebirth during a pour refused: " .. tostring(r.reason))
	T.sys.Balls.pour(P, false)
	T.run(45, 0.25)
	expect(P.drop == nil, "pour finished")
	-- the step opens the card (never rebirths)
	T.moveTo(h, "spawn")
	T.run(0.3)
	T.moveTo(h, "pad:rebirth")
	T.run(0.3)
	expect(#T.events(h, "RebirthCard") >= 1 and Kit.Prestige.level(h) == 0, "card, no rebirth on a step")
	T.moveTo(h, "spawn")
	T.run(0.3)
	r = T.rebirth(h, true)
	expect(r.ok, "rebirth: " .. tostring(r.reason))
	Kit.Offers.cantAfford = realCA
	expect(offers == 0, "rebirth never runs the can't-afford offer: " .. offers)
	T.run(0.5)
	task.wait(0.3) -- AutoBelt attribute signal
	-- data
	expect(next(g.pads) == nil and next(g.veins) == nil and #g.pack == 0 and #g.tank == 0, "data reset")
	expect(Formula.runsCount(g.platform) == 3 and g.platform[1].k == "starter", "3 starters back")
	expect(Kit.Currency.balance(h) == 0 and Kit.Prestige.mult(h) == 2, "spend all, x2")
	-- runtime
	expect(#T.belt() == 0 and T.sys.Factory.current() == nil and Formula.runsCount(P.carry) == 0 and P.drop == nil, "belt, furnace, carry, drop cleared")
	expect(workspace:GetAttribute("BoardRows") == 3 and workspace:GetAttribute("Bins") == 3 and workspace:GetAttribute("AutoDrop") == false, "board back to 3 rows / 3 bins, AUTO off")
	-- world
	expect(find("Rebirth") == nil and find("Pads.Pad_rebirth") == nil, "altar gone")
	expect(find("Factory.Elementals") == nil and find("Factory.AutoBelt") == nil and find("Factory.Chute") == nil, "elementals + Cliff Belt gone")
	expect(find("Factory.Tank") == nil and find("Factory.Furnace") == nil, "tank + furnace gone")
	local gates = find("Factory.Gates")
	expect(gates == nil or #gates:GetChildren() == 0, "gates gone")
	for _, area in { "quarry", "cave", "magma", "diamond" } do
		expect(find("Areas." .. area .. ".Gate") ~= nil, area .. " gate closed again")
	end
	local live = {}
	for _, m in (find("Pads") :: Instance):GetChildren() do
		if not string.match(m.Name, "_Bought$") then
			table.insert(live, (string.gsub(m.Name, "^Pad_", "")))
		end
	end
	table.sort(live)
	local vis = T.sys.Pads.visible(P)
	table.sort(vis)
	expect(table.concat(live, ",") == table.concat(vis, ",") and #vis >= 1, "pads respawn = the opening's: " .. table.concat(live, ",") .. " vs " .. table.concat(vis, ","))
	local notFull = {}
	for area, list in Anchors.Veins do
		for i, e in list do
			local m = find("Veins.Vein_" .. e.id)
			if m and m:GetAttribute("Rocks") ~= Config.Areas[area].veins[i].rocks then
				table.insert(notFull, e.id)
			end
		end
	end
	expect(#notFull == 0, "every vein model full again: " .. table.concat(notFull, ","))
	expect(T.sys.Mining.areaLeft("cave") == (find("Areas.cave") :: Instance):GetAttribute("RocksMax"), "cave count full")
	expect(Game.state(h).guide == "done" or not g.tutorial.done, "guide does not restart: " .. Game.state(h).guide)
	-- the same drop now pays exactly x2
	T.sys.Balls.seed(11)
	local b = T.drop(h, 0)
	expect(b and math.abs(b.total - 2 * a.total) <= 1e-6 * a.total + 1, ("x2 pay: %s vs %s"):format(tostring(b and b.total), tostring(a.total)))
	-- a rejoin keeps the rebirth
	local h2 = T.rejoin(h)
	expect(Kit.Prestige.level(h2) == 1 and next(T.data(h2).pads) == nil, "rebirth saved")
	expect(#T.Ctx.errors == 0, "errors: " .. table.concat(T.Ctx.errors, " | "))
end)
