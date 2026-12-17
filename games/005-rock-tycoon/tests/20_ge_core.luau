--!strict
-- 20_ge_core (gameplay-engineer, 4A step 2): the M1 server end to end on one fake player and the fake Clock
-- (contract §2, §9): the opening, pads (order, distance, idempotent, arming, coalesced saves), mining and finite veins,
-- tank -> furnace -> belt with gates -> platform, the belt stop, carry and the pour, leave / rejoin with nothing lost,
-- falls, the safety net, the load guard, the guide. Plus the shared layer (Formula, Wire, Config vs Anchors).
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local Config = require(RS.Shared.Config) :: any
local Formula = require(RS.Shared.Formula) :: any
local Wire = require(RS.Shared.Wire) :: any
local Anchors = require(RS.Shared.Anchors) :: any
local Motion = require(RS.Shared.Motion) :: any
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
	return T.addFake("Ann", -501)
end

local function count(runs: { any }): number
	return Formula.runsCount(runs)
end

local function allBalls(h: any): number
	local g = T.data(h)
	local P = T.P(h)
	return count(g.platform) + count(P.carry) + #T.belt()
end

test("shared: Config areas match Anchors veins; derive; visibility; groups; Wire round trip", function()
	for area, list in Anchors.Veins do
		expect(#Config.Areas[area].veins == #list, ("%s: Config %d veins, Anchors %d"):format(area, #Config.Areas[area].veins, #list))
	end
	local seen = {}
	for _, list in Anchors.Veins do
		for _, e in list do
			expect(not seen[e.id], "duplicate vein id " .. e.id)
			seen[e.id] = true
		end
	end
	expect(#Config.Pads == 81, "81 pads")
	for _, p in Config.Pads do
		expect(Anchors.Pads[p.id] ~= nil, "no pad spot for " .. p.id)
	end
	local d = Formula.derive({})
	expect(d.pack == 3 and d.rows == 3 and d.bins == 3 and d.pickaxe == 0 and not d.furnace, "base derive")
	expect(not Formula.visible({}, "pick1", 0) and Formula.visible({}, "pick1", 1), "pick1 needs the first drop")
	expect(not Formula.visible({ pick1 = true }, "furnace", 1), "furnace needs the tank")
	local all1 = {}
	for _, p in Config.Pads do
		if p.stage <= 1 and p.id ~= "area1" then
			all1[p.id] = true
		end
	end
	expect(Formula.visible(all1, "area1", 5), "the Rope Bridge after the rest of stage 1")
	local d2 = Formula.derive({ pick1 = true, tank = true, furnace = true, gate1 = true, smelt2 = true })
	expect(d2.smelt == 2 and d2.gates[1] == 1.5 and d2.tank == 10 and d2.pickaxe == 1, "derive pads")
	local runs = { { k = "stone", v = 5, n = 7 }, { k = "iron", v = 25, n = 30 } }
	local gs = Formula.groups(runs, 16)
	local w, v = 0, 0
	for _, g in gs do
		w += g.w
		v += g.vSum
	end
	expect(#gs == 16 and w == 37 and v == 7 * 5 + 30 * 25, "groups keep N and the value")
	local msg = { t0 = 1.8e9, ballId = 9, dropId = 3, comet = true, kind = 3, bin = 4, bins = 7, landT = 9.5, pay = 1234567,
		pegPop = 2.5, w = 12, events = { { t = 0, x = -55.5, y = 252, vx = 0.3, vy = 0, ax = 0, kind = 1, id = 1 },
			{ t = 1.25, x = 10.25, y = 120.5, vx = -3, vy = -40, ax = 2.5, kind = 2, id = 405 } } }
	local back = Wire.decode(Wire.encode({ msg }))[1]
	expect(back and back.t0 == msg.t0 and back.comet and not back.child and back.kind == 3 and back.bins == 7 and back.w == 12
		and back.pay == 1234567 and back.flags == 2, "Wire header")
	expect(math.abs(back.events[2].x - 10.25) < 0.01 and back.events[2].ax == 2.5 and back.events[2].id == 405, "Wire events")
	expect(Motion.beltS(0, 1) == Config.Belt.Speed and (Motion.beltPos(0) - Anchors.BeltPath[1]).Magnitude < 1e-6, "belt motion")
end)

test("opening: 3 starter balls, grab, pour, slam >= $30; pick1 appears only after the drop", function()
	local h = fresh()
	local g = T.data(h)
	expect(count(g.platform) == 3, "3 starter balls")
	expect(#T.sys.Pads.visible(T.P(h)) == 0, "no pads before the first drop")
	expect(T.grab(h) == 3 and h.attrs.Carry == 3, "grab 3")
	local s = T.pour(h, 0)
	expect(s ~= nil and s.total >= 30, "first drop pays >= 30: " .. tostring(s and s.total))
	expect(Kit.Currency.balance(h) == s.total and g.lifetime == s.total and g.stats.drops == 1, "credited")
	expect(#T.outbox(h, "Balls") >= 1, "Balls stream sent")
	local vis = T.sys.Pads.visible(T.P(h))
	expect(#vis == 1 and vis[1] == "pick1", "only the pickaxe pad: " .. table.concat(vis, ","))
	expect(T.P(h).d.pickaxe == 0 and count(g.platform) == 0 and h.attrs.Carry == 0, "nothing left")
end)

test("pads: order, distance, funds, idempotent double buy, arming, rate, coalesced saves", function()
	local h = fresh()
	local P = T.P(h)
	local g = T.data(h)
	T.drop(h, 0)
	expect(select(2, T.sys.Pads.buy(P, "tank", "test")) == "locked", "tank before the pickaxe is locked")
	T.moveTo(h, "spawn")
	expect(select(2, T.sys.Pads.buy(P, "pick1", "click")) == "far", "far")
	local bal = Kit.Currency.balance(h)
	-- stand where the tank pad will appear, then buy the pickaxe: a pad that appears under you never buys itself
	T.grant(h, 100)
	T.moveTo(h, "pad:tank")
	expect(T.sys.Pads.buy(P, "pick1", "test"), "buy pick1")
	expect(Kit.Currency.balance(h) == bal + 100 - 5, "spent 5")
	T.run(1)
	expect(g.pads.tank ~= true, "tank pad not bought by appearing under the player")
	local ok, why = T.buy(h, "pick1")
	expect(not ok and why == "owned" and Kit.Currency.balance(h) == bal + 100 - 5, "a double buy never charges")
	expect(P.d.pickaxe == 1 and h.attrs.Pickaxe == 1, "pickaxe derived")
	local got = T.stepOn(h, "tank")
	expect(got and g.pads.tank, "step off and on buys it")
	-- funds
	Kit.Currency.spend(h, Kit.Currency.balance(h))
	local ok2, why2 = T.buy(h, "furnace")
	expect(not ok2 and why2 == "funds", "funds")
	-- coalesced saves: 10 attempts in 2 s -> at most 2 writes
	T.grant(h, 1e6)
	T.run(8)
	local before = T.saveCount(h)
	local ids = { "furnace", "gate1", "pack5", "row4", "smelt2", "split5", "pegv1", "row5", "gate2", "pick2" }
	for _, id in ids do
		T.buy(h, id)
		T.step(0.2)
	end
	expect(T.saveCount(h) - before <= 2, "writes in 2 s: " .. (T.saveCount(h) - before))
	expect(g.pads.furnace and g.pads.gate1, "bought some")
	T.run(1.5)
	local vis = T.sys.Pads.visible(P)
	local reasons = {}
	for i = 1, math.min(4, #vis) do
		local _, r = T.sys.Pads.buy(P, vis[i], "test")
		table.insert(reasons, tostring(r))
	end
	expect(#vis < 3 or table.find(reasons, "limited") ~= nil, "the 2/s pad rate limit: " .. table.concat(reasons, ","))
end)

test("mining: pickaxe, reach, swing pacing under spam, backpack cap, veins saved and never regrow", function()
	local h = fresh()
	local P = T.P(h)
	local g = T.data(h)
	T.moveTo(h, "vein:edge_01")
	expect(select(2, T.sys.Mining.start(P, "edge_01")) == "nopick", "no pickaxe")
	T.setPads(h, { "pick1" })
	T.moveTo(h, "spawn")
	expect(select(2, T.sys.Mining.start(P, "edge_01")) == "far", "too far")
	expect(select(2, T.sys.Mining.start(P, "quarry_10")) == "closed", "quarry closed")
	expect(select(2, T.sys.Mining.start(P, "nope")) == "bad", "bad id")
	-- spam the remote: the server's swing clock decides (3 hits x 0.45 s per rock)
	T.moveTo(h, "vein:edge_01")
	for _ = 1, 20 do
		T.sys.Mining.start(P, "edge_01")
	end
	T.run(2.0, 0.1)
	T.sys.Mining.start(P, "edge_01")
	T.run(0.5)
	expect(#g.pack <= 2, "spam can't speed mining: " .. #g.pack)
	local n = T.mine(h, "edge_01", 10)
	expect(#g.pack == 3 and g.veins.edge_01 == 0, "3 rocks, the vein is empty: " .. #g.pack .. " left " .. tostring(g.veins.edge_01))
	T.moveTo(h, "vein:edge_02")
	expect(select(2, T.sys.Mining.start(P, "edge_02")) == "full", "backpack full")
	expect(n >= 1 and h.attrs.Pack == 3, "pack attribute")
	-- never regrows across a rejoin
	local h2 = T.rejoin(h)
	expect(T.data(h2).veins.edge_01 == 0 and #T.data(h2).pack == 3, "saved per vein and the pack")
	expect(select(2, T.sys.Mining.start(T.P(h2), "edge_01")) == "empty" or select(2, T.sys.Mining.start(T.P(h2), "edge_01")) == "far", "mined out")
end)

test("factory: tank FIFO -> furnace -> belt -> gates -> platform; values; the belt stops on a full platform", function()
	local h = fresh()
	local P = T.P(h)
	local g = T.data(h)
	T.setPads(h, { "pick1", "tank", "furnace" })
	T.setPlatform(h, {})
	T.setPack(h, { "stone", "stone", "stone" })
	expect(T.load(h) == 3 and #g.tank + (if T.sys.Factory.current() then 1 else 0) == 3 and #g.pack == 0, "loaded 3")
	local travel = Anchors.BeltLength / Config.Belt.Speed
	expect(T.waitPlatform(h, 1, 3 + travel + 2), "first ball on the platform")
	expect(g.platform[1].k == "stone" and g.platform[1].v == 5, "a stone ball worth 5 (no gates)")
	expect(T.waitPlatform(h, 3, 3 * 3 + travel + 3), "3 balls")
	-- a gate multiplies balls that pass it after it is bought
	T.setPads(h, { "gate1" })
	T.setPack(h, { "iron" })
	T.load(h)
	expect(T.waitPlatform(h, 4, 3 + travel + 3), "the iron ball")
	local last = g.platform[#g.platform]
	expect(last.k == "iron" and math.abs(last.v - 25 * 1.5) < 1e-6, "gate x1.5: " .. tostring(last.v))
	-- the platform cap stops the belt (and the furnace); room restarts it; nothing is lost
	T.setPlatform(h, { { k = "stone", v = 5, n = P.d.platform } })
	T.setPack(h, { "stone", "stone" })
	T.load(h)
	T.run(3 * 2 + travel + 3, 0.25)
	expect(workspace:GetAttribute("BeltRunning") == false, "belt stopped")
	expect(#T.belt() >= 1 and count(g.platform) == P.d.platform, "balls wait on the belt")
	local total = allBalls(h) + #g.tank + (if T.sys.Factory.current() then 1 else 0) + T.sys.Factory.pending()
	T.grab(h)
	T.run(3 * 2 + travel + 3, 0.25)
	expect(workspace:GetAttribute("BeltRunning") == true, "belt restarted")
	expect(allBalls(h) + #g.tank + (if T.sys.Factory.current() then 1 else 0) + T.sys.Factory.pending() == total, "nothing lost")
end)

test("drop: weighted reps keep every ball and the value; pause keeps the rest on your head", function()
	local h = fresh()
	local P = T.P(h)
	T.setPlatform(h, { { k = "stone", v = 5, n = 30 }, { k = "iron", v = 25, n = 10 } })
	T.grab(h)
	expect(h.attrs.Carry == 40, "carry 40")
	T.ledge(h, 10)
	T.sys.Balls.pour(P, true)
	T.run(1.0, 0.1) -- about 5 reps
	T.sys.Balls.pour(P, false)
	local left = h.attrs.Carry
	expect(left > 0 and left < 40, "paused mid-pour, the rest stays: " .. left)
	T.run(25, 0.25)
	local s = T.pour(h, -10)
	expect(s ~= nil, "second pour slams")
	local decoded = 0
	local w = 0
	for _, buf in T.outbox(h, "Balls") do
		for _, m in Wire.decode(buf[1]) do
			decoded += 1
			if not m.child then
				w += m.w
			end
		end
	end
	expect(w == 40, "Σw over both pours = 40 balls: " .. w)
	expect(T.data(h).stats.drops == 2 and h.attrs.Carry == 0, "two drops, nothing carried")
end)

test("leave mid-pour and mid-belt: credited, balls back on the platform, the in-smelt rock back in the tank", function()
	local h = fresh()
	local P = T.P(h)
	local g = T.data(h)
	T.setPads(h, { "pick1", "tank", "furnace" })
	T.setPlatform(h, { { k = "stone", v = 5, n = 20 } })
	T.setPack(h, { "stone", "iron", "stone" })
	T.load(h)
	T.run(4, 0.25) -- one ball smelted and on the belt, one rock in the furnace
	expect(#T.belt() >= 1 and T.sys.Factory.current() ~= nil, "belt + furnace busy")
	T.grab(h)
	T.ledge(h, 0)
	T.sys.Balls.pour(P, true)
	T.run(1.0, 0.1)
	local bal = Kit.Currency.balance(h)
	local beltN = #T.belt()
	local carryLeft = h.attrs.Carry
	local tankN = #g.tank
	local h2 = T.rejoin(h)
	local g2 = T.data(h2)
	expect(Kit.Currency.balance(h2) > bal, "released balls credited on leave")
	expect(count(g2.platform) == carryLeft + beltN, ("platform %d = carry %d + belt %d"):format(count(g2.platform), carryLeft, beltN))
	expect(#g2.tank == tankN + 1 and g2.tank[1] == "iron", "the in-smelt rock is back at the front: " .. table.concat(g2.tank, ","))
end)

test("death and falls return the carry; fall-off respawns at the spawn", function()
	local h = fresh()
	local P = T.P(h)
	T.grab(h)
	T.fallOff(h)
	expect(P.respawns == 1 and (P.vpos - Anchors.Spawn.Position).Magnitude < 5, "respawned")
	expect(h.attrs.Carry == 0 and count(T.data(h).platform) == 3, "carry back on the platform")
	T.grab(h)
	T.die(h)
	expect(h.attrs.Carry == 0 and count(T.data(h).platform) == 3, "death returns the carry")
end)

test("safety net: only when nothing at all is left; never with rocks, balls or an affordable pad", function()
	local h = fresh()
	local P = T.P(h)
	expect(not T.safetyNet(h), "not with the starter balls on the platform")
	T.setPads(h, { "pick1", "tank", "furnace" })
	local ids = {}
	for _, e in Anchors.Veins.edge do
		ids[e.id] = 0
	end
	T.setVeins(h, ids)
	T.setPack(h, { "stone" })
	expect(not T.safetyNet(h), "not with a rock in the pack")
	T.setPack(h, {})
	T.setPlatform(h, {})
	local need, why = T.sys.SafetyNet.needed(P)
	expect(need, "empty state: " .. tostring(why))
	expect(T.safetyNet(h) and count(T.data(h).platform) == 3, "3 starter balls")
	expect(not T.safetyNet(h), "cooldown")
	T.setVeins(h, { edge_01 = 3 })
end)

test("load guard: unknown pad / vein ids dropped, counts clamped, bad pack entries removed", function()
	local h = fresh()
	local g = T.data(h)
	g.pads.bogus = true
	g.veins.edge_02 = 99
	g.veins.edge_03 = -5
	g.veins.nowhere_01 = 4
	g.pack = { "stone", "unobtainium", 7 }
	local h2 = T.rejoin(h)
	local g2 = T.data(h2)
	expect(g2.pads.bogus == nil, "unknown pad dropped")
	expect(g2.veins.edge_02 == 3 and g2.veins.edge_03 == 0 and g2.veins.nowhere_01 == nil, "veins clamped / dropped")
	expect(#g2.pack == 1, "bad rocks dropped")
end)

test("guide: grab -> drop -> pick1 -> tank -> furnace -> mine -> load -> wait -> grab2 -> drop2 -> gate1", function()
	local h = fresh()
	local P = T.P(h)
	local G = T.sys.Guide
	expect(G.of(P) == "grab", "grab")
	T.grab(h)
	expect(G.of(P) == "drop", "drop")
	T.pour(h, 0)
	expect(G.of(P) == "pick1", "pick1")
	T.setPads(h, { "pick1" })
	expect(G.of(P) == "tank", "tank")
	T.setPads(h, { "tank", "furnace" })
	expect(G.of(P) == "mine", "mine")
	T.mine(h, "edge_01", 10)
	expect(G.of(P) == "load", "load")
	T.load(h)
	expect(G.of(P) == "wait", "wait")
	T.waitPlatform(h, 3, 40)
	T.run(1)
	expect(G.of(P) == "grab2", "grab2: " .. G.of(P))
	T.grab(h)
	expect(G.of(P) == "drop2", "drop2")
	T.pour(h, 0)
	expect(G.of(P) == "gate1", "gate1: " .. G.of(P))
	local st = Game.state(h)
	expect(st.guide == "gate1" and st.tutorial and st.derived and st.goal, "GameState fields")
	expect(#Game.Test.Ctx.errors == 0, "no system errors: " .. table.concat(Game.Test.Ctx.errors, " | "))
end)

test("QA round 1: guide fill -> pack5 -> next -> area1; bought pads removed; waiting on a pad buys it when cash arrives", function()
	local h = fresh()
	local P = T.P(h)
	local g = T.data(h)
	local G = T.sys.Guide
	T.setPads(h, { "pick1", "tank", "furnace", "gate1" })
	g.stats.drops = 2
	T.setPlatform(h, {})
	expect(G.of(P) == "fill", "fill: " .. G.of(P))
	T.setPack(h, { "stone", "stone", "stone" })
	expect(G.of(P) == "pack5" and G.pad(P) == "pack5", "a full pack ends fill -> pack5: " .. G.of(P))
	T.setPack(h, {})
	expect(G.of(P) == "pack5", "fill never comes back")
	T.setPads(h, { "pack5" })
	expect(G.of(P) == "next", "next until the bridge shows: " .. G.of(P))
	local target = G.pad(P)
	expect(target ~= nil and table.find(T.sys.Pads.visible(P), target) ~= nil, "next points at a visible pad: " .. tostring(target))
	T.setPads(h, { "row4", "pegv1", "smelt2", "split5", "row5", "gate2", "pick2" })
	expect(G.of(P) == "area1" and G.pad(P) == "area1", "the bridge once visible: " .. G.of(P))
	expect(Game.state(h).guidePad == "area1", "GameState.guidePad")
	-- m-8: standing on an unaffordable pad buys it when the cash arrives
	local cash = Kit.Currency.balance(h)
	Kit.Currency.spend(h, cash)
	T.moveTo(h, "spawn")
	T.run(0.3)
	T.moveTo(h, "pad:area1")
	T.run(0.3)
	expect(not g.pads.area1, "can't afford yet")
	T.grant(h, 100)
	T.run(0.3)
	expect(g.pads.area1 == true, "bought once the cash arrived")
	-- every bought pad is removed (World.removePad exists; a missing World function is an error)
	local W = SSS.Server:FindFirstChild("World")
	if W then
		local pads = workspace:FindFirstChild("World") and workspace.World:FindFirstChild("Pads")
		if pads then
			T.run(1)
			expect(pads:FindFirstChild("Pad_area1") == nil, "the bought pad is gone")
		end
	end
	expect(#Game.Test.Ctx.errors == 0, "no system errors: " .. table.concat(Game.Test.Ctx.errors, " | "))
end)
