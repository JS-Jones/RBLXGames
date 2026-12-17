--!strict
-- 60_qa_integration (qa-playtester, round 1, M1): the server systems ON THE REAL WORLD (World.Build + Game hooks):
-- the opening (platform -> carry -> ledge -> >= $30 -> pickaxe pad), every M1 pad spawned, unobstructed, bought and
-- REMOVED, its thing built; veins deplete visually and stay mined across a rejoin; tank -> furnace -> belt -> platform
-- counts; gates change value; bins split at the bottom; the guide always points at something that exists.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local Config = require(RS.Shared.Config) :: any
local Formula = require(RS.Shared.Formula) :: any
local Anchors = require(RS.Shared.Anchors) :: any
local Layout = require(RS.Shared.Layout) :: any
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
	return T.addFake("Qa", -601)
end

local function find(path: string): Instance?
	local cur: Instance? = W
	for part in string.gmatch(path, "[^%.]+") do
		cur = cur and cur:FindFirstChild(part)
	end
	return cur
end

local function padModel(id: string): Instance?
	return find("Pads.Pad_" .. id)
end

local function ws(name: string): any
	return workspace:GetAttribute(name)
end

-- collidable world parts in the pad's standing volume (the pad itself excluded); and ground under it
local function obstruction(id: string): string?
	local cf = Anchors.Pads[id]
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { find("Pads") :: Instance }
	local hits = workspace:GetPartBoundsInBox(cf + Vector3.new(0, 3.5, 0), Vector3.new(7, 5, 7), params)
	for _, p in hits do
		if p.CanCollide and p.Transparency < 1 then
			return p:GetFullName()
		end
	end
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	rp.FilterDescendantsInstances = { find("Pads") :: Instance }
	local r = workspace:Raycast(cf.Position + Vector3.new(0, 2, 0), Vector3.new(0, -6, 0), rp)
	if not r then
		return "no ground"
	end
	return nil
end

test("opening on the real world: 3 balls on the platform -> carry -> ledge -> >= $30 -> only the pickaxe pad appears", function()
	local h = fresh()
	local P = T.P(h)
	expect(#(find("Pads") :: Instance):GetChildren() == 0, "no pad models before the first drop")
	expect(ws("PlatformCount") == 3 and ws("PlatformValue") == 30 and ws("PlatformCap") == 20, "platform attrs 3 / $30 / 20")
	expect(T.sys.Guide.of(P) == "grab", "guide grab")
	-- spawn -> platform: walking onto the dais grabs (the 10 Hz step check, not the test grab)
	T.moveTo(h, "platform")
	T.run(0.3)
	expect(h.attrs.Carry == 3 and h.attrs.CarryValue == 30 and h.attrs.CarryKind == "starter", "carry 3 starters by walking in")
	expect(ws("PlatformCount") == 0 and T.sys.Guide.of(P) == "drop", "platform empty, guide drop")
	-- the ledge: OnLedge flips; Pour off the ledge does nothing
	T.moveTo(h, "spawn")
	T.run(0.2)
	expect(h.attrs.OnLedge == false, "OnLedge false at spawn")
	Kit.Test.remote(h, "Pour", true)
	T.run(0.5)
	expect(h.attrs.Carry == 3 and not h.attrs.Pouring, "no pour off the ledge")
	T.ledge(h, 0)
	T.run(0.2)
	expect(h.attrs.OnLedge == true, "OnLedge on the ledge")
	local ok = Kit.Test.remote(h, "Pour", true)
	expect(ok, "Pour accepted")
	T.run(0.15)
	expect(h.attrs.Pouring == true, "Pouring attr")
	local t = 0
	while T.data(h).stats.drops == 0 and t < 40 do
		T.run(0.5, 0.1)
		t += 0.5
	end
	local slam = T.events(h, "Slam")[1]
	expect(slam ~= nil and slam.total >= 30, "first drop pays >= $30: " .. tostring(slam and slam.total))
	expect(h.attrs.KitCoins == Kit.Currency.balance(h) and h.attrs.KitCoins == slam.total, "KitCoins = the slam total")
	expect(h.attrs.Carry == 0 and h.attrs.Pouring == false, "carry 0, pouring off")
	print(("qa opening: first drop $%d in %.1f s of fall"):format(slam.total, t))
	local pads = (find("Pads") :: Instance):GetChildren()
	expect(#pads == 1 and pads[1].Name == "Pad_pick1", "only Pad_pick1 spawned")
	local pm = padModel("pick1") :: any
	expect(pm and pm:GetAttribute("PadId") == "pick1" and pm:GetAttribute("Price") == 5 and pm.PrimaryPart, "pad attrs")
	expect(pm:FindFirstChild("BuyPrompt", true) ~= nil, "BuyPrompt inside")
	expect(T.sys.Guide.of(P) == "pick1", "guide pick1")
end)

test("the first buys on the real world: pickaxe -> tank -> furnace, each pad removed and its thing built", function()
	local h = fresh()
	local P = T.P(h)
	T.drop(h, 0)
	local stale = {}
	for _, id in { "pick1", "tank", "furnace" } do
		expect(padModel(id) ~= nil, id .. " pad spawned before buying")
		local got, why = T.stepOn(h, id)
		expect(got, "step on " .. id .. ": " .. tostring(why))
		T.run(0.2)
		if padModel(id) then
			table.insert(stale, id)
		end
	end
	expect(find("Rack.Pickaxe") ~= nil and (find("Rack") :: Instance):GetAttribute("Level") == 1, "rack shows the pickaxe")
	expect(find("Factory.Tank") and find("Factory.TankPad") and find("Factory.Furnace") and find("Factory.Belt"), "tank, tank pad, furnace, belt built")
	local tp = find("Factory.TankPad") :: BasePart
	expect((Vector3.new(tp.Position.X, 0, tp.Position.Z) - Vector3.new(Anchors.TankPad.center.X, 0, Anchors.TankPad.center.Z)).Magnitude < 1, "TankPad at its anchor")
	expect((find("Factory.Belt") :: Instance):GetAttribute("Length") == Anchors.BeltLength, "belt length")
	expect(P.d.pickaxe == 1 and h.attrs.Pickaxe == 1 and ws("TankCap") == 10, "Pickaxe 1, TankCap 10")
	expect(#stale == 0, "bought pads still standing in the world (World.removePad missing?): " .. table.concat(stale, ","))
end)

test("every M1 pad (stages 0-2) spawns unobstructed on ground, buys, disappears and builds its thing", function()
	local h = fresh()
	local P = T.P(h)
	local g = T.data(h)
	T.drop(h, 0)
	T.grant(h, 1e7)
	local blocked, notSpawned, stale, failed, stacked = {}, {}, {}, {}, {}
	local bought = 0
	for _ = 1, 60 do
		local vis = T.sys.Pads.visible(P)
		local nextId = nil
		for _, id in vis do
			if Config.PadById[id].stage <= 2 then
				nextId = id
				break
			end
		end
		if not nextId then
			break
		end
		if not padModel(nextId) then
			table.insert(notSpawned, nextId)
		end
		local why = obstruction(nextId)
		if why then
			table.insert(blocked, nextId .. " (" .. why .. ")")
		end
		T.run(0.6)
		local ok, r = T.buy(h, nextId)
		if not ok then
			table.insert(failed, nextId .. ":" .. tostring(r))
			break
		end
		bought += 1
		T.run(0.1)
		if padModel(nextId) then
			table.insert(stale, nextId)
		end
		-- round 2: no two live (not "_Bought") pad models on one spot
		local live = {}
		for _, m in (find("Pads") :: Instance):GetChildren() do
			if m:IsA("Model") and not string.match(m.Name, "_Bought$") then
				local p = m:GetPivot().Position
				for _, q in live do
					if (q[2] - p).Magnitude < 4 then
						table.insert(stacked, q[1] .. "+" .. m.Name)
					end
				end
				table.insert(live, { m.Name, p })
			end
		end
	end
	task.wait(1.5) -- the sink + fade (Debris, real time) has finished
	local leftovers, liveNames = {}, {}
	for _, m in (find("Pads") :: Instance):GetChildren() do
		if string.match(m.Name, "_Bought$") then
			table.insert(leftovers, m.Name)
		else
			table.insert(liveNames, (string.gsub(m.Name, "^Pad_", "")))
		end
	end
	local vis = T.sys.Pads.visible(P)
	table.sort(vis)
	table.sort(liveNames)
	print(("qa pads: %d bought; blocked %d, not spawned %d, stale %d, stacked %d, leftovers %d"):format(bought, #blocked, #notSpawned, #stale, #stacked, #leftovers))
	expect(#stacked == 0, "pads stacked on one spot: " .. table.concat(stacked, ","))
	expect(#leftovers == 0, "bought pads not destroyed after the sink: " .. table.concat(leftovers, ","))
	expect(table.concat(vis, ",") == table.concat(liveNames, ","), "pad models = visible pads: " .. table.concat(liveNames, ",") .. " vs " .. table.concat(vis, ","))
	expect(#failed == 0, "buy failed: " .. table.concat(failed, ","))
	expect(bought == 28 and g.pads.area2 == true, "all 28 M1 pads bought: " .. bought)
	expect(#notSpawned == 0, "visible pads without a model: " .. table.concat(notSpawned, ","))
	expect(#blocked == 0, "pads blocked / floating: " .. table.concat(blocked, "; "))
	expect(#stale == 0, "bought pads still standing: " .. table.concat(stale, ","))
	for i = 1, 3 do
		local gm = find("Factory.Gates.Gate_" .. i)
		expect(gm ~= nil and gm:GetAttribute("S") == Anchors.GateS[i], "Gate_" .. i .. " built at its slot")
	end
	expect(find("Areas.quarry.Gate") == nil and find("Areas.cave.Gate") == nil, "quarry and cave gates open")
	expect((find("Areas.quarry") :: Instance):GetAttribute("Open") == true, "quarry Open attr")
	expect(ws("BoardRows") == 8 and ws("Bins") == 7 and ws("BinBoost") == 1.25, ("board r%s b%s x%s"):format(tostring(ws("BoardRows")), tostring(ws("Bins")), tostring(ws("BinBoost"))))
	expect(ws("BoardTypes") == "Bumper", "BoardTypes " .. tostring(ws("BoardTypes")))
	expect(h.attrs.PackCap == 12 and h.attrs.Pickaxe == 3 and ws("TankCap") == 25 and ws("PlatformCap") == 50, "gear attrs")
	-- the board in the world follows the layout: rows 1-8 shown, 9-16 hidden, bumpers where the layout says
	local L = Layout.build(T.sys.Board.current(P))
	local wrong = {}
	for _, s in L.Pegs do
		local part = find("Board.Pegs.Peg_" .. s.id)
		if not part then
			table.insert(wrong, "missing " .. s.id)
		elseif part:GetAttribute("Element") ~= s.el then
			table.insert(wrong, ("%d %s~=%s"):format(s.id, tostring(part:GetAttribute("Element")), s.el))
		elseif (part :: BasePart).Transparency >= 1 then
			table.insert(wrong, "hidden " .. s.id)
		end
	end
	local p901 = find("Board.Pegs.Peg_901") :: BasePart
	expect(p901 and p901.Transparency >= 1, "row 9 hidden")
	expect(#wrong == 0, "world board vs layout: " .. table.concat(wrong, ", ", 1, math.min(#wrong, 10)))
	expect(#T.Ctx.errors == 0, "system errors: " .. table.concat(T.Ctx.errors, " | "))
end)

test("veins: each rock shrinks the vein model, 0 = stump; a rejoin keeps them mined (never regrow)", function()
	local h = fresh()
	local P = T.P(h)
	T.setPads(h, { "pick1" })
	local v1 = find("Veins.Vein_edge_01") :: Instance
	expect(v1:GetAttribute("Rocks") == 3, "full vein")
	T.moveTo(h, "vein:edge_01")
	local seen = {}
	local t = 0
	while #T.data(h).pack < 3 and t < 15 do
		T.sys.Mining.start(P, "edge_01")
		T.run(0.25, 0.05)
		t += 0.25
		if h.attrs.Mining == "edge_01" then
			seen.mining = true
		end
		if (h.attrs.MineHits or 0) > 0 then
			seen.hits = true
		end
		local r = v1:GetAttribute("Rocks")
		if r == 2 then
			seen.two = true
		elseif r == 1 then
			seen.one = true
		end
	end
	expect(seen.mining and seen.hits, "Mining / MineHits attrs moved")
	expect(seen.two and seen.one and v1:GetAttribute("Rocks") == 0, "vein model 3 -> 2 -> 1 -> 0")
	expect(h.attrs.Pack == 3 and h.attrs.PackCap == 3, "Pack 3/3")
	T.sys.Mining.stop(P)
	expect(h.attrs.Mining == "", "Mining attr cleared")
	-- one rock out of edge_02
	T.setPack(h, {})
	local n = T.mine(h, "edge_02", 1.6)
	expect(n == 1 and (find("Veins.Vein_edge_02") :: Instance):GetAttribute("Rocks") == 2, "edge_02 down to 2: " .. n)
	-- a new server: every vein model full again, then the rejoin rebuilds from the save
	T.run(8)
	resetVeins()
	local h2 = T.rejoin(h)
	T.run(0.2)
	expect((find("Veins.Vein_edge_01") :: Instance):GetAttribute("Rocks") == 0, "edge_01 stays a stump after rejoin")
	expect((find("Veins.Vein_edge_02") :: Instance):GetAttribute("Rocks") == 2, "edge_02 stays at 2 after rejoin")
	expect((find("Veins.Vein_edge_03") :: Instance):GetAttribute("Rocks") == 3, "untouched vein full")
	expect(select(2, T.sys.Mining.start(T.P(h2), "edge_01")) ~= nil, "a stump can't be mined")
	expect(Game.state(h2).areasLeft.edge == 45 - 4, "areasLeft edge 41: " .. tostring(Game.state(h2).areasLeft.edge))
end)

test("tank -> furnace -> belt -> platform: counts add up every step; the platform gets one ball per rock", function()
	local h = fresh()
	local P = T.P(h)
	T.setPads(h, { "pick1", "tank", "furnace" })
	T.setPlatform(h, {})
	T.setPack(h, { "stone", "stone", "stone" })
	expect(h.attrs.Pack == 3, "Pack attr 3")
	-- walking onto the tank pad loads it (the 10 Hz step check)
	T.moveTo(h, "tank")
	T.run(0.3)
	expect(h.attrs.Pack == 0 and #T.events(h, "TankLoaded") >= 1, "the tank pad loads the pack")
	local bad = {}
	local maxBelt = 0
	local t = 0
	while (ws("PlatformCount") or 0) < 3 and t < 40 do
		T.run(0.25, 0.25)
		t += 0.25
		local inFurnace = (if T.sys.Factory.current() then 1 else 0) + T.sys.Factory.pending()
		local belt = #T.belt()
		maxBelt = math.max(maxBelt, belt)
		local total = ws("TankCount") + inFurnace + belt + ws("PlatformCount")
		if total ~= 3 then
			table.insert(bad, ("t %.2f tank %d furnace %d belt %d platform %d"):format(t, ws("TankCount"), inFurnace, belt, ws("PlatformCount")))
		end
	end
	print(("qa factory: 3 rocks -> 3 balls on the platform in %.1f s (belt max %d)"):format(t, maxBelt))
	expect(#bad == 0, "rock/ball count broke: " .. table.concat(bad, " | ", 1, math.min(#bad, 4)))
	expect(ws("PlatformCount") == 3 and ws("PlatformValue") == 15 and ws("TankCount") == 0, "3 stone balls worth $15")
	local travel = Anchors.BeltLength / Config.Belt.Speed
	expect(t <= 3 * Config.Pads[3].effect.furnace + travel + 1.5, ("took %.1f s (smelt 3 x 3 s + belt %.1f s)"):format(t, travel))
	-- the state the HUD reads
	local st = Game.state(h)
	expect(#st.platform == 1 and st.platform[1].n == 3 and st.platform[1].k == "stone" and #st.tank == 0, "GameState platform / tank")
end)

test("gates: owned gates multiply balls that pass AFTER the purchase; PlatformValue follows", function()
	local h = fresh()
	local P = T.P(h)
	T.setPads(h, { "pick1", "tank", "furnace" })
	T.setPlatform(h, {})
	-- a ball already past gate 1's slot when gate 1 is bought keeps its value
	T.setTank(h, { "stone" })
	local t = 0
	while #T.belt() == 0 and t < 6 do
		T.run(0.25)
		t += 0.25
	end
	T.run((Anchors.GateS[1] + 2) / Config.Belt.Speed)
	T.grant(h, 100)
	T.run(0.6)
	expect(T.buy(h, "gate1"), "buy gate1 with a ball past its slot")
	expect(find("Factory.Gates.Gate_1") ~= nil, "Gate_1 model built")
	expect(T.waitPlatform(h, 1, 20), "ball arrives")
	expect(T.data(h).platform[1].v == 5, "past the gate before it was bought: still $5, got " .. T.data(h).platform[1].v)
	-- the next ball passes gate 1 (x1.5); then gates 1 + 2 on an iron ball
	T.setTank(h, { "stone" })
	expect(T.waitPlatform(h, 2, 20), "second ball")
	expect(ws("PlatformValue") == 5 + 7.5, "PlatformValue 12.5: " .. tostring(ws("PlatformValue")))
	T.setPads(h, { "gate2", "gate3" })
	T.setTank(h, { "iron" })
	expect(T.waitPlatform(h, 3, 20), "iron ball")
	local v = T.data(h).platform[#T.data(h).platform].v
	expect(math.abs(v - 25 * 1.5 ^ 3) < 1e-6, "iron through 3 gates = 84.375, got " .. v)
	-- carrying and dropping it pays more than an un-gated iron ball would on the same seed
	expect(#T.events(h, "BeltGate") >= 4, "BeltGate events for the client flash")
	expect(#T.Ctx.errors == 0, "errors: " .. table.concat(T.Ctx.errors, " | "))
end)

test("bins: split5 / split7 rebuild the row at the bottom with the right values; the sim lands in them", function()
	local h = fresh()
	local P = T.P(h)
	T.setPads(h, { "pick1", "tank", "furnace" })
	for _, step in { { "split5", 5 }, { "split7", 7 } } do
		T.setPads(h, { step[1] })
		expect(ws("Bins") == step[2], "Bins attr " .. tostring(ws("Bins")))
		local bins = find("Board.Bins") :: Instance
		local values = Config.Bins.Values[step[2]]
		local L = Layout.build(T.sys.Board.current(P))
		local bad = {}
		for i = 1, step[2] do
			local b = bins:FindFirstChild("Bin_" .. i) :: BasePart
			if not b then
				table.insert(bad, "no Bin_" .. i)
				continue
			end
			if math.abs(b.Position.X - L.Bins[i].x) > 0.6 or b.Position.Y > 8 then
				table.insert(bad, ("Bin_%d at x %.1f y %.1f, layout x %.1f"):format(i, b.Position.X, b.Position.Y, L.Bins[i].x))
			end
			local v = b:GetAttribute("Value") or b:GetAttribute("Bin")
			if b:GetAttribute("Bin") ~= i or (b:GetAttribute("Value") ~= nil and math.abs(b:GetAttribute("Value") - values[i]) > 1e-6) then
				table.insert(bad, ("Bin_%d attrs Bin %s Value %s want %s"):format(i, tostring(b:GetAttribute("Bin")), tostring(v), tostring(values[i])))
			end
			if not find("Board.BinLabels.Value_" .. i) then
				table.insert(bad, "no label " .. i)
			end
		end
		expect(#bad == 0, table.concat(bad, "; "))
	end
	-- Bin Boost scales the shown value and the pay
	T.setPads(h, { "boost1" })
	local b4 = find("Board.Bins.Bin_4") :: Instance
	expect(ws("BinBoost") == 1.25 and math.abs((b4:GetAttribute("Value") or 0) - 8 * 1.25) < 1e-6, "centre bin shows x10 with Bin Boost: " .. tostring(b4:GetAttribute("Value")))
	T.setPlatform(h, { { k = "stone", v = 5, n = 16 } })
	local s = T.drop(h, 0)
	expect(s and s.total >= 16 * 5 * 1.25, "16 stones pay at least x1.25 each: " .. tostring(s and s.total))
end)

test("guide (round 2): every pad step names a pad that exists; fill ends on a full pack; pack5; next until the bridge shows", function()
	local h = fresh()
	local P = T.P(h)
	local G = T.sys.Guide
	local problems = {}
	local PADSTEP = { pick1 = true, tank = true, furnace = true, gate1 = true, pack5 = true, area1 = true, next = true }
	local function check(label: string): string
		local st = Game.state(h)
		local step = st.guide
		if PADSTEP[step] then
			local gp = st.guidePad
			if type(gp) ~= "string" or not padModel(gp) then
				table.insert(problems, ("%s: step %s guidePad %s not in the world"):format(label, step, tostring(gp)))
			end
			if step ~= "next" and gp ~= step then
				table.insert(problems, ("%s: step %s guidePad %s"):format(label, step, tostring(gp)))
			end
		end
		return step
	end
	T.drop(h, 0)
	check("after drop 1")
	for _, id in { "pick1", "tank", "furnace" } do
		T.run(0.6)
		T.stepOn(h, id)
		check("after " .. id)
	end
	T.mine(h, "edge_01", 10)
	T.load(h)
	T.waitPlatform(h, 3, 40)
	T.drop(h, 0)
	expect(check("after drop 2") == "gate1", "gate1 step")
	T.grant(h, 20)
	T.run(0.6)
	T.buy(h, "gate1")
	expect(check("after gate1") == "fill", "fill step")
	T.setPack(h, { "stone", "stone" })
	expect(G.of(P) == "fill", "fill while the pack is 2/3")
	T.setPack(h, { "stone", "stone", "stone" })
	expect(check("pack full") == "pack5", "a full pack ends fill -> pack5: " .. G.of(P))
	T.setPack(h, {})
	expect(G.of(P) == "pack5", "fill never comes back (saved)")
	T.grant(h, 20)
	T.run(0.6)
	T.buy(h, "pack5")
	expect(check("after pack5") == "next", "next until the bridge shows: " .. G.of(P))
	-- follow the arrow: buy whatever guidePad names until the Rope Bridge shows
	T.grant(h, 1000)
	local guard = 0
	while G.of(P) == "next" and guard < 12 do
		guard += 1
		local gp = Game.state(h).guidePad
		T.run(0.6)
		local ok, why = T.buy(h, gp)
		if not ok then
			table.insert(problems, "guidePad " .. tostring(gp) .. " not buyable: " .. tostring(why))
			break
		end
		check("next #" .. guard)
	end
	expect(check("bridge visible") == "area1" and padModel("area1") ~= nil, "area1 once Pad_area1 exists: " .. G.of(P))
	T.run(0.6)
	T.buy(h, "area1")
	expect(G.of(P) == "mineIron", "mineIron")
	print("qa guide r2: " .. #problems .. " problems, " .. guard .. " 'next' pads")
	expect(#problems == 0, table.concat(problems, " || "))
end)

test("safety net on the real loop: 0 fires while anything is left; fires once (and only once) in the true dead end", function()
	local h = fresh()
	local P = T.P(h)
	-- after the first drop with no money spent: no balls, but the pickaxe is affordable -> never
	T.drop(h, 0)
	T.run(130, 0.5)
	expect(T.data(h).stats.nets == 0, "net fired while the pickaxe was affordable")
	-- broke, everything empty, but a stone vein is left at the Edge -> never
	T.setPads(h, { "pick1", "tank", "furnace" })
	Kit.Currency.spend(h, Kit.Currency.balance(h))
	T.run(130, 0.5)
	expect(T.data(h).stats.nets == 0, "net fired with Edge rocks left")
	-- a rock in the tank -> never
	local ids = {}
	for _, e in Anchors.Veins.edge do
		ids[e.id] = 0
	end
	T.setVeins(h, ids)
	T.setTank(h, { "stone" })
	T.run(70, 0.5)
	expect(T.data(h).stats.nets == 0, "net fired with a rock in the tank / balls coming")
	-- now the balls it made reach the platform: grab and drop them away, spend the cash: the true dead end
	T.drop(h, 0)
	Kit.Currency.spend(h, Kit.Currency.balance(h))
	expect(Formula.runsCount(T.data(h).platform) == 0 and #T.belt() == 0, "empty")
	T.run(130, 0.5)
	expect(T.data(h).stats.nets == 1, "exactly one net in the dead end, got " .. T.data(h).stats.nets)
	expect(ws("PlatformCount") == 3, "3 starter balls back on the platform")
	expect(#T.events(h, "SafetyNet") == 1, "SafetyNet event once")
end)

test("mining reach (round 2): every vein model resolves to its Anchors entry; the client's edge (reach - 0.5) is accepted", function()
	local h = fresh()
	local P = T.P(h)
	T.setPads(h, { "pick1", "tank", "furnace", "pack5", "pick2", "area1" })
	local bad = {}
	for _, list in Anchors.Veins do
		for _, e in list do
			local m = find("Veins.Vein_" .. e.id)
			if not (m and m:GetAttribute("VeinId") == e.id) then
				table.insert(bad, e.id .. " VeinId")
				continue
			end
			local r = Config.Mine.Reach + (if e.big then Config.Mine.BigRadius else Config.Mine.SmallRadius) - 0.5
			for k = 0, 7 do
				local a = k * math.pi / 4
				T.moveTo(h, e.pos + Vector3.new(math.cos(a) * r, 3, math.sin(a) * r))
				local _, why = T.sys.Mining.start(P, e.id)
				T.sys.Mining.stop(P)
				if why == "far" then
					table.insert(bad, e.id .. " far at the client's edge")
					break
				end
			end
		end
	end
	expect(#bad == 0, table.concat(bad, ", ", 1, math.min(#bad, 10)))
end)

test("round 2 regressions: one toast path; buy-on-arrival while standing on an unaffordable pad", function()
	local h = fresh()
	local P = T.P(h)
	local g = T.data(h)
	T.setPads(h, { "pick1", "tank", "furnace" })
	T.setPack(h, { "stone", "stone" })
	T.load(h)
	local dup = 0
	for _, e in Kit.Test.outbox(h, "GameEvent") do
		if e[1] == "Toast" and type(e[2]) == "table" and (e[2].key == "Mining.TankLoaded" or e[2].key == "Mining.TankFull" or e[2].key == "SafetyNet.Toast") then
			dup += 1
		end
	end
	expect(dup == 0 and #T.events(h, "TankLoaded") >= 1, "TankLoaded is an event only (no server Toast): " .. dup)
	-- m-8: on the gate1 pad without the cash; the drop pays while you stand there -> bought
	Kit.Currency.spend(h, Kit.Currency.balance(h))
	T.run(0.6)
	T.moveTo(h, "spawn")
	T.run(0.3)
	T.moveTo(h, "pad:gate1")
	T.run(0.5)
	expect(g.pads.gate1 ~= true, "not bought without cash")
	T.grant(h, 12)
	T.run(0.5)
	expect(g.pads.gate1 == true and Kit.Currency.balance(h) == 0, "bought when the cash arrived")
	-- and walking off / on an unaffordable pad still never charges twice or goes negative
	expect(Kit.Currency.balance(h) >= 0, "balance >= 0")
	expect(#T.Ctx.errors == 0, "errors: " .. table.concat(T.Ctx.errors, " | "))
	local _ = P
end)
