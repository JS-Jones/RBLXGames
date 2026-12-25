--!strict
--[[
	World/Towns: the five towns (owner: world-builder). Everything sits at Layout positions.
	Towns.impostors(parent)    World.Impostors (Persistent): each town's ground disc + landmark silhouette
	Towns.crumbsby(parent)     World.Towns.Crumbsby (ModelStreamingMode Default; functional models Atomic): the clock
	                           tower with Pip's window, the bakery, stall + pile, chute, Post Board, bell, want bubbles,
	                           Safe Roof ring, houses in Toast, the town sign
	Towns.place(model, pad, offset)   pivots a model so its local `offset` lands on the pad CFrame
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Theme = require(Shared:WaitForChild("Theme") :: ModuleScript)
local Content = require(Shared:WaitForChild("Content") :: ModuleScript)
local Layout = require(Shared:WaitForChild("Layout") :: ModuleScript)
local Models = require(Shared:WaitForChild("Models") :: ModuleScript)
local Plan = require(script.Parent.CrumbsbyPlan)

local Towns = {}

local C = Theme.Colors
local V = Vector3.new
local Util = Models.Util
local T = Layout.Template

local SAFE_R = { Crumbsby = 220, Millwhistle = 220, Gullhaven = 220, Saucerton = 220, Rindleford = 300 }

function Towns.place(model: Model, pad: CFrame, offset: Vector3?): Model
	model:PivotTo(pad * CFrame.new(-(offset or Vector3.zero)))
	return model
end

local function atomic(m: Model, parent: Instance, solid: boolean?): Model
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	if solid then
		Util.solidAll(m)
		local perch = m:FindFirstChild("Perch")
		if perch and perch:IsA("BasePart") then
			perch.CanCollide = false
		end
	end
	m.Parent = parent
	return m
end

function Towns.impostors(parent: Instance): Model
	local f = Instance.new("Model")
	f.Name = "Impostors"
	f.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	for _, id in Layout.TownOrder do
		local t = Layout.Towns[id]
		local base = CFrame.new(t.center)
		local rel = base:ToObjectSpace(t.landmark)
		local m = Models.Town.impostor(id, rel, { anchored = true })
		m:PivotTo(base)
		m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
		m.Parent = f
	end
	f.Parent = parent
	return f
end

local function segDist(p: Vector3, a: Vector3, b: Vector3): number
	local fa, fb, fp = V(a.X, 0, a.Z), V(b.X, 0, b.Z), V(p.X, 0, p.Z)
	local ab = fb - fa
	local t = math.clamp((fp - fa):Dot(ab) / ab:Dot(ab), 0, 1)
	return (fp - (fa + ab * t)).Magnitude
end

-- the plaza kit every town shares (W2 builds the other four with it)
function Towns.plaza(id: string, town: Model)
	local t = Layout.Towns[id]
	local c = t.center
	-- town ground cover over the impostor disc, the cobble plaza
	local cover = Util.add(town, "Cover", "Cylinder", V(0.4, 300, 300), Util.vcyl(c.X, c.Y + 0.25, c.Z), C.Meadow, Theme.Materials.Grass)
	Util.solid(cover)
	local plaza = Util.add(town, "Plaza", "Cylinder", V(0.4, T.PlazaRadius * 2, T.PlazaRadius * 2), Util.vcyl(c.X, c.Y + 0.45, c.Z), C.Cobble)
	Util.solid(plaza)
	-- streets: the roads continue across the cover to the plaza
	for _, r in Models.Ground.Roads do
		for _, pair in { { r.a, r.b }, { r.b, r.a } } do
			local e, o = pair[1], pair[2]
			if (V(e.X, 0, e.Z) - V(c.X, 0, c.Z)).Magnitude < 90 then
				local dir = (V(o.X, 0, o.Z) - V(e.X, 0, e.Z)).Unit
				local a = V(c.X, c.Y, c.Z)
				local b = V(c.X, c.Y, c.Z) + dir * 151
				local mid = (a + b) / 2
				local s = Util.add(town, "Street", "Block", V(14, 0.4, 151), CFrame.lookAt(mid, mid + dir) + V(0, 0.35, 0), Theme.World.Road)
				s.CastShadow = false
			end
		end
	end
	-- functional models (Atomic)
	atomic(Towns.place(Models.Market.stall(id, { anchored = true }), t.stall, T.StallPerch), town, true)
	local pile = Models.Market.pile(t.makes, { anchored = true })
	pile:PivotTo(t.pile)
	atomic(pile, town, true)
	atomic(Towns.place(Models.Market.chute({ anchored = true }), t.chute, T.ChuteRim), town, true)
	atomic(Towns.place(Models.Mail.board(id, { anchored = true }), t.board, T.BoardRidge), town, true)
	atomic(Towns.place(Models.Town.bell({ anchored = true }), t.bell, T.BellAt), town, true)
	for good, pos in t.bubbles do
		local b = Models.Market.bubble(good, { anchored = true })
		b:PivotTo(CFrame.new(pos) * t.frame.Rotation)
		b.Name = "Bubble_" .. good
		atomic(b, town)
	end
	local ring = Models.Town.safeRing(id, SAFE_R[id], Layout.groundY, { anchored = true, center = c })
	ring.Parent = town
	-- the town sign (Content), front-right of the plaza
	local lines = (Content.Towns :: any)[id].Sign
	local sm = Instance.new("Model")
	sm.Name = "TownSign"
	local scf = t.frame * CFrame.new(44, 0, -70)
	local board = Util.add(sm, "Board", "Block", V(18, 10, 1), scf * CFrame.new(0, 9, 0), C.Cream, Theme.Materials.Wood)
	Util.add(sm, "Header", "Block", V(18.6, 2, 1.3), scf * CFrame.new(0, 14.6, 0), Theme.Towns[id].Roof)
	Util.add(sm, "Post", "Block", V(1.2, 9, 1.2), scf * CFrame.new(-7, 4.5, 0.6), C.Bark, Theme.Materials.Wood)
	Util.add(sm, "Post", "Block", V(1.2, 9, 1.2), scf * CFrame.new(7, 4.5, 0.6), C.Bark, Theme.Materials.Wood)
	Util.text(board, Enum.NormalId.Front, table.concat(lines, "\n"), C.Ink, { stroke = false, ppu = 20 })
	sm.PrimaryPart = board
	atomic(sm, town, true)
end

-- seeded houses around the plaza, clear of everything functional
function Towns.houses(id: string, town: Model, count: number, keepOut: { { p: Vector3, r: number } })
	local t = Layout.Towns[id]
	local c = t.center
	local rng = Random.new(#id * 977)
	local placed: { { p: Vector3, r: number } } = {}
	for _, k in keepOut do
		table.insert(placed, k)
	end
	for _, rcp in Layout.Recipients do
		table.insert(placed, { p = rcp.sill, r = 10 })
	end
	local lines = {}
	for _, w in Layout.Washing do
		if w.town == id or (V(w.a.X, 0, w.a.Z) - V(c.X, 0, c.Z)).Magnitude < 260 then
			table.insert(lines, w)
		end
	end
	local n, tries = 0, 0
	while n < count and tries < 1500 do
		tries += 1
		local a = rng:NextNumber() * math.pi * 2
		local rad = 80 + rng:NextNumber() * 95
		local p = V(c.X + math.sin(a) * rad, c.Y, c.Z + math.cos(a) * rad)
		local seed = rng:NextInteger(1, 1e6)
		local sr = Random.new(seed)
		local size = V(16 + sr:NextInteger(0, 10), 10 + sr:NextInteger(0, 6), 14 + sr:NextInteger(0, 8))
		local hr = math.max(size.X, size.Z) / 2 + 4
		local ok = math.abs(Layout.groundY(p.X, p.Z) - c.Y) < 0.5
		for _, q in placed do
			if ok and (V(p.X, 0, p.Z) - V(q.p.X, 0, q.p.Z)).Magnitude < hr + q.r then
				ok = false
			end
		end
		for _, r in Models.Ground.Roads do
			if ok and segDist(p, r.a, r.b) < hr + 8 then
				ok = false
			end
		end
		for _, w in lines do
			if ok and segDist(p, w.a, w.b) < hr + 6 then
				ok = false
			end
		end
		if ok then
			local look = V(c.X, p.Y, c.Z)
			local h = Models.Town.house(id, seed, { anchored = true, size = size })
			h:PivotTo(CFrame.lookAt(p, look) * CFrame.Angles(0, math.rad(rng:NextNumber(-12, 12)), 0))
			atomic(h, town, true)
			table.insert(placed, { p = p, r = hr })
			n += 1
		end
	end
end

function Towns.crumbsby(parent: Instance): Model
	local id = "Crumbsby"
	local t = Layout.Towns[id]
	local town = Instance.new("Model")
	town.Name = id
	town.ModelStreamingMode = Enum.ModelStreamingMode.Default
	Towns.plaza(id, town)
	-- the clock tower (Pip's window faces Windy Hill)
	local tower = Models.Landmark.clockTower({ anchored = true })
	tower:PivotTo(t.landmark)
	Util.solidAll(tower)
	tower.Parent = town
	local pip = Models.Townsfolk.spot("window", id, { anchored = true })
	pip:PivotTo(Layout.Recipients.GrannyPip.spot)
	pip.Name = "Spot_GrannyPip"
	atomic(pip, town)
	-- the bakery (Baker Crumble's window), a loaf sign over its door
	local bkInfo = Layout.Buildings.CrumbsbyBakery
	local bk = Models.Town.house(id, 7, { anchored = true, size = bkInfo.size, windows = false })
	bk:PivotTo(bkInfo.cframe)
	bk.Name = "Bakery"
	Util.add(bk, "Window", "Block", V(6, 7, 0.4), bkInfo.cframe * CFrame.new(0, bkInfo.window + 3.5, -bkInfo.size.Z / 2 - 0.05), Theme.Towns[id].Window)
	local loaf = Models.Goods.icon("Crusts", 2.2, { anchored = true })
	loaf:PivotTo(bkInfo.cframe * CFrame.new(-bkInfo.size.X / 4, bkInfo.size.Y + 0.5, -bkInfo.size.Z / 2 + 2))
	for _, d in loaf:GetChildren() do
		d.Parent = bk
	end
	loaf:Destroy()
	atomic(bk, town, true)
	local bs = Models.Townsfolk.spot("window", id, { anchored = true })
	bs:PivotTo(Layout.Recipients.BakerCrumble.spot)
	bs.Name = "Spot_BakerCrumble"
	atomic(bs, town)
	-- houses at the plan's spots (assets/crumbsby/plan.py): part houses = the fallback look and the colliders the
	-- mesh dress (World/Dress) keeps; attributes KitNode / KitScale tell Dress which mesh goes in
	for i, it in Plan do
		if it.k == "house" then
			local info = Models.Kit.info("crumbsby", it.n)
			local sz = if info then info.s * it.s else V(18, 16, 16)
			local h = Models.Town.house(id, i * 31, { anchored = true, size = V(sz.X * 0.84, sz.Y * 0.45, sz.Z * 0.84) })
			h:PivotTo(CFrame.new(it.x, it.y, it.z) * CFrame.Angles(0, math.rad(it.r), 0))
			h:SetAttribute("KitNode", it.n)
			h:SetAttribute("KitScale", it.s)
			h.Name = "House"
			Util.solidAll(h)
			h.Parent = town
		end
	end
	town.Parent = parent
	return town
end

return Towns
