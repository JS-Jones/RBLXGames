--!strict
-- 82_qa_m2_world (qa-playtester, round 3, M2): stages 3-6 ON THE REAL WORLD. Every stage 3-6 pad spawns unobstructed
-- on ground, buys, disappears and builds its thing (gates 4-8, elementals, the Cliff Belt + chute, the altar, the
-- area gates open); the full build stays anchored and under budget; the cave / magma / diamond veins exist with the
-- right attributes, need the right pickaxe and an open area, shrink, and stay mined across a rejoin (finite, saved).
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local Config = require(RS.Shared.Config) :: any
local Formula = require(RS.Shared.Formula) :: any
local Anchors = require(RS.Shared.Anchors) :: any
local World = require(SSS.Server.World) :: any
local Game = require(SSS.Server.Game) :: any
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
	return T.addFake("Qa3", -611)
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

local function obstruction(id: string): string?
	local cf = Anchors.Pads[id]
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { find("Pads") :: Instance }
	for _, p in workspace:GetPartBoundsInBox(cf + Vector3.new(0, 3.5, 0), Vector3.new(7, 5, 7), params) do
		if p.CanCollide and p.Transparency < 1 then
			return p:GetFullName()
		end
	end
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	rp.FilterDescendantsInstances = { find("Pads") :: Instance }
	if not workspace:Raycast(cf.Position + Vector3.new(0, 2, 0), Vector3.new(0, -6, 0), rp) then
		return "no ground"
	end
	return nil
end

local function ws(name: string): any
	return workspace:GetAttribute(name)
end

test("qa3 every stage 3-6 pad spawns unobstructed, buys, disappears and builds its thing; full build in budget", function()
	local h = fresh()
	local g = T.data(h)
	g.stats.drops = 1
	T.setPads(h, padsTo("area2"))
	h = T.rejoin(h) -- Pads.onJoin applies every owned pad to the world (the real join path)
	g = T.data(h)
	local P = T.P(h)
	T.run(0.3)
	T.grant(h, 1e13)
	local blocked, notSpawned, stale, failed = {}, {}, {}, {}
	local bought = 0
	for _ = 1, 80 do
		local vis = T.sys.Pads.visible(P)
		local nextId = vis[1]
		if not nextId then
			break
		end
		if not find("Pads.Pad_" .. nextId) then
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
		if find("Pads.Pad_" .. nextId) then
			table.insert(stale, nextId)
		end
	end
	local n36 = #Config.Pads - 28
	print(("qa3 pads: %d stage 3-6 pads bought; blocked %d, not spawned %d, stale %d"):format(bought, #blocked, #notSpawned, #stale))
	expect(#failed == 0, "buy failed: " .. table.concat(failed, ","))
	expect(bought == n36, ("all %d stage 3-6 pads bought: %d"):format(n36, bought))
	expect(#notSpawned == 0, "visible pads without a model: " .. table.concat(notSpawned, ","))
	expect(#blocked == 0, "pads blocked / floating: " .. table.concat(blocked, "; "))
	expect(#stale == 0, "bought pads still standing: " .. table.concat(stale, ","))
	-- the altar is the only pad left, and it is never bought
	local altar = find("Pads.Pad_rebirth")
	expect(altar ~= nil, "the Rebirth altar pad is shown after area5")
	expect(find("Rebirth") ~= nil, "Rebirth altar model built")
	for i = 1, 8 do
		expect(find("Factory.Gates.Gate_" .. i) ~= nil, "Gate_" .. i .. " built")
	end
	for _, el in { "water", "fire", "lightning", "void" } do
		expect(find("Factory.Elementals." .. el) ~= nil, "elemental " .. el .. " built")
	end
	expect(find("Factory.Feeder") ~= nil, "elemental feeder built")
	task.wait(0.2) -- the AutoBelt attribute signal (World.syncAutoBelt)
	expect(find("Factory.AutoBelt") ~= nil and find("Factory.Chute") ~= nil, "Cliff Belt + chute built")
	for _, area in { "quarry", "cave", "magma", "diamond" } do -- area5 = the altar + bays, no ground area (by design)
		local m = find("Areas." .. area)
		expect(m ~= nil and m:GetAttribute("Open") == true, area .. " open")
	end
	expect(ws("BoardRows") == 16 and ws("Bins") == 15 and ws("BinBoost") == 3, ("board r%s b%s x%s"):format(tostring(ws("BoardRows")), tostring(ws("Bins")), tostring(ws("BinBoost"))))
	local types = string.split(ws("BoardTypes") or "", ",")
	expect(#types == 8, "8 element types: " .. tostring(ws("BoardTypes")))
	expect(h.attrs.PackCap == 70 and h.attrs.Pickaxe == 6 and ws("TankCap") == 150 and ws("PlatformCap") == 200, ("gear pack %s pick %s tank %s plat %s"):format(tostring(h.attrs.PackCap), tostring(h.attrs.Pickaxe), tostring(ws("TankCap")), tostring(ws("PlatformCap"))))
	task.wait(3) -- sinks, tumbling gates and build-in tweens finish
	local parts, loose = 0, {}
	for _, d in W:GetDescendants() do
		if d:IsA("BasePart") then
			parts += 1
			if not d.Anchored and #loose < 8 then
				table.insert(loose, d:GetFullName())
			end
		end
	end
	print(("qa3 world: %d parts at the FULL build (81 pads + altar); contract §8 budget 3,000, hard cap 6,000"):format(parts))
	expect(parts <= 6000, "parts " .. parts)
	expect(#loose == 0, "unanchored parts at the full build: " .. table.concat(loose, ", "))
	expect(#T.Ctx.errors == 0, "errors: " .. table.concat(T.Ctx.errors, " | "))
end)

test("qa3 veins of stages 3-6: models + attributes match Config; closed area and pickaxe tier are enforced", function()
	local h = fresh()
	local P = T.P(h)
	T.data(h).stats.drops = 1
	local bad = {}
	local count = 0
	for _, area in { "cave", "magma", "diamond" } do
		for i, e in Anchors.Veins[area] do
			local spec = Config.Areas[area].veins[i]
			local m = find("Veins.Vein_" .. e.id)
			count += 1
			if not m then
				table.insert(bad, "missing " .. e.id)
			elseif m:GetAttribute("Area") ~= area or m:GetAttribute("Tier") ~= spec.tier or m:GetAttribute("Rocks") ~= spec.rocks or m:GetAttribute("Max") ~= spec.rocks then
				table.insert(bad, ("%s area %s tier %s rocks %s/%s"):format(e.id, tostring(m:GetAttribute("Area")), tostring(m:GetAttribute("Tier")), tostring(m:GetAttribute("Rocks")), tostring(m:GetAttribute("Max"))))
			end
		end
		local am = find("Areas." .. area)
		local total = 0
		for _, v in Config.Areas[area].veins do
			total += v.rocks
		end
		expect(am and am:GetAttribute("RocksMax") == total and am:GetAttribute("RocksLeft") == total, area .. " arch count " .. tostring(am and am:GetAttribute("RocksLeft")) .. "/" .. total)
	end
	expect(#bad == 0, "vein models: " .. table.concat(bad, "; ", 1, math.min(#bad, 8)))
	expect(count == 14 + 14 + 24 + 20, "72 stage 3-5 veins: " .. count)
	-- closed area: a diamond vein before area4
	T.setPads(h, padsTo("area3"))
	local d1 = Anchors.Veins.diamond[1].id
	T.moveTo(h, "vein:" .. d1)
	local ok, why = T.sys.Mining.start(P, d1)
	expect(not ok and why == "closed", "diamond before area4: " .. tostring(why))
	-- pickaxe tier: with pick5 (magma = tier 5) magma is fine, diamond (tier 6) is not
	T.setPads(h, { "area4" })
	T.moveTo(h, "vein:" .. d1)
	local ok2, why2 = T.sys.Mining.start(P, d1)
	expect(P.d.pickaxe == 5 and not ok2 and why2 == "tier", "diamond needs pick6: " .. tostring(why2) .. " pick " .. P.d.pickaxe)
	T.sys.Mining.stop(P)
	local m1 = Anchors.Veins.magma[1].id
	T.setPack(h, {})
	local got = T.mine(h, m1, Formula.hits("magma", P.d.pickaxe) * P.d.swing + 1.5)
	expect(got >= 1 and T.data(h).pack[1] == "magma", "magma mined with pick5: " .. got)
end)

test("qa3 cave / magma / diamond veins shrink, the arch counts follow, and a rejoin keeps them mined", function()
	local h = fresh()
	local P = T.P(h)
	T.data(h).stats.drops = 1
	T.setPads(h, padsTo("pick6"))
	T.setPads(h, { "area4" })
	local picks = { Anchors.Veins.cave[1].id, Anchors.Veins.magma[2].id, Anchors.Veins.diamond[3].id }
	local mined = {}
	for _, id in picks do
		T.setPack(h, {})
		local spec = T.sys.Mining.spec(id)
		local need = 2 * Formula.hits(spec.tier, P.d.pickaxe) * P.d.swing + 1
		local n = T.mine(h, id, need)
		mined[id] = n
		expect(n >= 2, id .. " mined " .. n)
		local m = find("Veins.Vein_" .. id) :: Instance
		expect(m:GetAttribute("Rocks") == spec.rocks - n, ("%s model %s vs %d"):format(id, tostring(m:GetAttribute("Rocks")), spec.rocks - n))
		expect(T.sys.Mining.left(id) == spec.rocks - n, id .. " left")
	end
	local st = Game.state(h)
	local caveMax = (find("Areas.cave") :: Instance):GetAttribute("RocksMax")
	expect((find("Areas.cave") :: Instance):GetAttribute("RocksLeft") == caveMax - mined[picks[1]], "cave arch count follows")
	expect(st.areasLeft.cave == caveMax - mined[picks[1]], "areasLeft.cave")
	-- empty a vein completely: it becomes a stump and refuses
	local small = Anchors.Veins.cave[2].id
	T.setVeins(h, { [small] = 1 })
	World.setVein(small, 1)
	T.setPack(h, {})
	T.mine(h, small, 8)
	expect(T.sys.Mining.left(small) == 0, "emptied")
	local ok, why = T.sys.Mining.start(P, small)
	expect(not ok and why == "empty", "empty vein refuses: " .. tostring(why))
	T.sys.Mining.stop(P)
	-- a new server: every model full, then the rejoin restores the saved counts (veins never regrow)
	T.run(8)
	resetVeins()
	local h2 = T.rejoin(h)
	T.run(0.2)
	for _, id in picks do
		local spec = T.sys.Mining.spec(id)
		local m = find("Veins.Vein_" .. id) :: Instance
		expect(m:GetAttribute("Rocks") == spec.rocks - mined[id], id .. " stays mined after rejoin: " .. tostring(m:GetAttribute("Rocks")))
	end
	expect(T.sys.Mining.left(small) == 0 and (find("Veins.Vein_" .. small) :: Instance):GetAttribute("Rocks") == 0, "stump stays a stump")
	local smallMax = T.sys.Mining.spec(small).rocks
	expect(Game.state(h2).areasLeft.cave == caveMax - mined[picks[1]] - smallMax, "areasLeft after rejoin: " .. tostring(Game.state(h2).areasLeft.cave))
	expect(#T.Ctx.errors == 0, "errors: " .. table.concat(T.Ctx.errors, " | "))
end)
