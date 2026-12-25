--!strict
--[[
	Models/Ground: the storybook quilt (owner: world-builder; style.md "World props: Ground"). WORLD SPACE, anchored.
	Everything here is built from Layout, so Layout.groundY matches the build (fields/roads/river are <= 0.35 thick
	decals on top of y 0).

	Ground.build(): Model "Ground"   base Grass slabs (top y 0, <= 2,048 each), Layout.Terrain shapes (hills, Windy
		Hill, Roost terrace, Gullhaven headland; NOT the Cheese Mountain tiers: Landmark.cheeseMountain), the field
		quilt (seeded), Sand roads between the towns (+ spokes to the Scarecrow), the river from Cheese Mountain to the
		sea with bridges, the beach. Solid parts (slabs, terrain) are CanCollide + CanQuery; decals are not.
	Ground.sea(): Model "Sea"        PrimaryPart "Water" (top at Layout.SeaY) + more water + foam. Non-collide water.
	Ground.scenery(): Model "Scenery"   seeded puffy trees between the fields (<= 40 tall), Default streaming.
	Ground.Roads: { { a: Vector3, b: Vector3 } }   the road centre lines (ground y)
	Ground.River: { Vector3 }                      the river polyline
]]

local Theme = require(script.Parent.Parent.Theme)
local Layout = require(script.Parent.Parent.Layout)
local Util = require(script.Parent.Util)

local Ground = {}

local C = Theme.Colors
local M = Theme.Materials
local W = Theme.World
local V = Vector3.new
local add = Util.add

local TERRAIN_SKIP = { Foothill = true, RockTier = true, Plateau = true }
local LOOK: { [string]: { Color3 | Enum.Material } } = {
	grass = { C.Meadow, M.Grass },
	rock = { C.Rock, M.Rock },
	rockdark = { C.RockDark, M.Rock },
	cheese = { C.Cheese, M.Default },
	cobble = { C.Cobble, M.Default },
	sand = { C.Sand, M.Default },
}

local function flat(v: Vector3): Vector3
	return V(v.X, 0, v.Z)
end

-- a strip (Block) from a to b on the ground, width w, top at y
local function strip(m: Instance, name: string, a: Vector3, b: Vector3, w: number, y: number, color: Color3, thick: number?): BasePart
	local t = thick or 0.3
	local d = flat(b) - flat(a)
	local mid = (flat(a) + flat(b)) / 2
	return add(m, name, "Block", V(w, t, d.Magnitude), CFrame.lookAt(mid, mid + d) + V(0, y - t / 2, 0), color)
end

---------------------------------------------------------------- road and river network (data)
local TC = {}
for id, t in Layout.Towns do
	TC[id] = flat(t.center)
end
local function edgeR(id: string): number
	return if id == "Rindleford" then 292 else 62
end
local function roadBetween(a: string, b: string): { a: Vector3, b: Vector3 }
	local d = (TC[b] - TC[a]).Unit
	return { a = TC[a] + d * edgeR(a), b = TC[b] - d * edgeR(b) }
end
Ground.Roads = {
	roadBetween("Crumbsby", "Millwhistle"),
	roadBetween("Millwhistle", "Rindleford"),
	roadBetween("Rindleford", "Saucerton"),
	roadBetween("Saucerton", "Gullhaven"),
	roadBetween("Gullhaven", "Crumbsby"),
}
for _, id in Layout.TownOrder do
	local d = (V(0, 0, 0) - TC[id]).Unit
	table.insert(Ground.Roads, { a = TC[id] + d * edgeR(id), b = -d * 40 })
end
table.insert(Ground.Roads, { a = TC.Crumbsby + V(60, 0, 30), b = V(140, 0, 1040) }) -- to Roost Row
table.insert(Ground.Roads, { a = TC.Crumbsby + V(-10, 0, 62), b = V(-96, 0, 1278) }) -- to Windy Hill
Ground.River = { V(-377, 0, -708), V(-60, 0, -600), V(300, 0, -560), V(760, 0, -640), V(1160, 0, -560) }

local function segDist(p: Vector3, a: Vector3, b: Vector3): number
	local ab = flat(b) - flat(a)
	local t = math.clamp((flat(p) - flat(a)):Dot(ab) / ab:Dot(ab), 0, 1)
	return (flat(p) - (flat(a) + ab * t)).Magnitude
end
local function intersect(a: Vector3, b: Vector3, c: Vector3, d: Vector3): Vector3?
	local r, s = flat(b) - flat(a), flat(d) - flat(c)
	local den = r.X * s.Z - r.Z * s.X
	if math.abs(den) < 1e-6 then
		return nil
	end
	local q = flat(c) - flat(a)
	local t = (q.X * s.Z - q.Z * s.X) / den
	local u = (q.X * r.Z - q.Z * r.X) / den
	if t >= 0 and t <= 1 and u >= 0 and u <= 1 then
		return flat(a) + r * t
	end
	return nil
end

-- true when (x, z) is clear of towns, landmarks, roads and the river by `pad` studs (fields and trees use it)
function Ground.clear(p: Vector3, pad: number): boolean
	for id, c in TC do
		if (flat(p) - c).Magnitude < (if id == "Rindleford" then 300 else 240) + pad then
			return false
		end
	end
	if flat(p).Magnitude < 110 + pad then
		return false
	end
	if (flat(p) - flat(Layout.Crag.base)).Magnitude < 90 + pad then
		return false
	end
	if (flat(p) - V(-100, 0, 1350)).Magnitude < 75 + pad then
		return false
	end
	if p.X > 120 - pad and p.X < 520 + pad and p.Z > 970 - pad and p.Z < 1130 + pad then
		return false
	end
	if p.X > Layout.SeaX - 60 - pad then
		return false
	end
	for _, r in Ground.Roads do
		if segDist(p, r.a, r.b) < 10 + pad then
			return false
		end
	end
	for i = 1, #Ground.River - 1 do
		if segDist(p, Ground.River[i], Ground.River[i + 1]) < 22 + pad then
			return false
		end
	end
	return true
end

---------------------------------------------------------------- build
function Ground.build(): Model
	local m = Instance.new("Model")
	m.Name = "Ground"
	local solids = Instance.new("Model")
	solids.Name = "Terrain"
	solids.Parent = m
	local H = Layout.GroundHalf
	-- base slabs (x to 1,100; the coast strip to SeaX around the cove)
	local first: BasePart? = nil
	for _, xr in { { -H, -200 }, { -200, 1100 } } do
		for _, zr in { { -H, 0 }, { 0, H } } do
			local p = add(solids, "Slab", "Block", V(xr[2] - xr[1], 16, zr[2] - zr[1]), CFrame.new((xr[1] + xr[2]) / 2, -8, (zr[1] + zr[2]) / 2), C.Meadow, M.Grass)
			first = first or p
		end
	end
	local cv = Layout.Cove
	for _, zr in { { -H, cv.min.Z }, { cv.max.Z, H } } do
		add(solids, "Coast", "Block", V(Layout.SeaX - 1100, 16, zr[2] - zr[1]), CFrame.new((1100 + Layout.SeaX) / 2, -8, (zr[1] + zr[2]) / 2), C.Sand)
	end
	-- the terrain shapes
	for _, s in Layout.Terrain do
		if not TERRAIN_SKIP[s.name] then
			local lk = LOOK[s.look or "grass"] or LOOK.grass
			local col, mat = lk[1] :: Color3, lk[2] :: Enum.Material
			if s.kind == "ball" then
				local c = s.c :: Vector3
				local r = s.r :: number
				local col2 = if string.sub(s.name, 1, 4) == "Edge" then C.Hedge:Lerp(C.Meadow, 0.55) else col
				add(solids, s.name, "Ball", V(2 * r, 2 * r, 2 * r), CFrame.new(c), col2, mat)
			elseif s.kind == "cyl" then
				local c = s.c :: Vector3
				local h = s.h :: number
				add(solids, s.name, "Cylinder", V(h, 2 * (s.r :: number), 2 * (s.r :: number)), Util.vcyl(c.X, c.Y - h / 2, c.Z), col, mat)
			elseif s.kind == "box" then
				local mn, mx = s.min :: Vector3, s.max :: Vector3
				add(solids, s.name, "Block", mx - mn, CFrame.new((mn + mx) / 2), col, mat)
			end
		end
	end
	for _, d in solids:GetDescendants() do
		if d:IsA("BasePart") then
			Util.solid(d)
		end
	end
	-- decals: the field quilt
	local deco = Instance.new("Model")
	deco.Name = "Quilt"
	deco.Parent = m
	local rng = Random.new(1006)
	local cell = 230
	for x = -1400, 1050, cell do
		for z = -1400, 1400, cell do
			local cx, cz = x + cell / 2, z + cell / 2
			local w, d = 150 + rng:NextNumber() * 55, 150 + rng:NextNumber() * 55
			local col = W.Fields[rng:NextInteger(1, #W.Fields)]
			local ok = true
			for _, corner in { V(cx - w / 2, 0, cz - d / 2), V(cx + w / 2, 0, cz - d / 2), V(cx - w / 2, 0, cz + d / 2), V(cx + w / 2, 0, cz + d / 2), V(cx, 0, cz) } do
				if not Ground.clear(corner, 4) then
					ok = false
					break
				end
			end
			if ok and col ~= C.Meadow then
				add(deco, "Field", "Block", V(w, 0.3, d), CFrame.new(cx, 0.0, cz), col, M.Grass)
				-- furrows on the wheat and lavender fields read as stripes from the high sky
				if rng:NextNumber() < 0.5 then
					for k = -1, 1 do
						add(deco, "Furrow", "Block", V(w - 16, 0.3, 6), CFrame.new(cx, 0.08, cz + k * d / 4), (col :: Color3):Lerp(C.Bark, 0.18), M.Grass)
					end
				end
			end
		end
	end
	-- roads (Sand) and the river with its bridges
	for _, r in Ground.Roads do
		strip(deco, "Road", r.a, r.b, 14, 0.3, W.Road)
		add(deco, "RoadEnd", "Cylinder", V(0.3, 14, 14), Util.vcyl(r.a.X, 0.15, r.a.Z), W.Road)
		add(deco, "RoadEnd", "Cylinder", V(0.3, 14, 14), Util.vcyl(r.b.X, 0.15, r.b.Z), W.Road)
	end
	local rv = Ground.River
	for i = 1, #rv - 1 do
		strip(deco, "River", rv[i], rv[i + 1], 36, 0.22, C.Sea)
		if i > 1 then
			add(deco, "Bend", "Cylinder", V(0.3, 36, 36), Util.vcyl(rv[i].X, 0.07, rv[i].Z), C.Sea)
		end
		for _, r in Ground.Roads do
			local p = intersect(rv[i], rv[i + 1], r.a, r.b)
			if p then
				local dir = (flat(r.b) - flat(r.a)).Unit
				local cf = CFrame.lookAt(p, p + dir)
				local bridge = add(deco, "Bridge", "Block", V(18, 1.6, 50), cf + V(0, 0.8, 0), C.Bark, M.Wood)
				Util.solid(bridge)
				for _, s in { -1, 1 } do
					add(deco, "Rail", "Block", V(1, 2.4, 50), cf * CFrame.new(s * 8.5, 2.4, 0), C.Leather, M.Wood)
				end
			end
		end
	end
	for _, d in deco:GetDescendants() do
		if d:IsA("BasePart") then
			d.CastShadow = false
		end
	end
	m.PrimaryPart = first
	return m
end

function Ground.sea(): Model
	local m = Instance.new("Model")
	m.Name = "Sea"
	local top = Layout.SeaY
	local water = add(m, "Water", "Block", V(1000, 20, 2000), CFrame.new(1600, top - 10, 0), W.Sea)
	water.Reflectance = W.SeaReflectance
	for _, zs in { -1, 1 } do
		local p = add(m, "Water", "Block", V(1000, 20, 1000), CFrame.new(1600, top - 10, zs * 1500), W.Sea)
		p.Reflectance = W.SeaReflectance
	end
	-- Gullhaven's harbour cove
	local cove = add(m, "Cove", "Block", V(Layout.SeaX - 1100 + 2, 20, Layout.Cove.max.Z - Layout.Cove.min.Z), CFrame.new((1100 + Layout.SeaX) / 2, top - 10, (Layout.Cove.min.Z + Layout.Cove.max.Z) / 2), W.Sea)
	cove.Reflectance = W.SeaReflectance
	-- foam along the shore (gaps at the cove and the headland)
	local H = Layout.GroundHalf
	for _, zr in { { -H, 150 }, { 200, Layout.Cove.min.Z }, { Layout.Cove.max.Z, H } } do
		add(m, "Foam", "Block", V(8, 0.3, zr[2] - zr[1]), CFrame.new(Layout.SeaX + 4, top + 0.1, (zr[1] + zr[2]) / 2), C.Foam)
	end
	-- deep water further out
	for _, zs in { -1, 0, 1 } do
		add(m, "Deep", "Block", V(600, 20, 1100), CFrame.new(2400, top - 10.2, zs * 1100), C.SeaDeep)
	end
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.CastShadow = false
		end
	end
	m.PrimaryPart = water
	return m
end

function Ground.scenery(): Model
	local m = Instance.new("Model")
	m.Name = "Scenery"
	local rng = Random.new(2006)
	local placed = 0
	local tries = 0
	while placed < 55 and tries < 2000 do
		tries += 1
		local x = rng:NextNumber(-1350, 1050)
		local z = rng:NextNumber(-1350, 1350)
		local p = V(x, 0, z)
		if Ground.clear(p, 0) then
			-- small copses: 1-3 trees
			for _ = 1, rng:NextInteger(1, 3) do
				local q = p + V(rng:NextNumber(-18, 18), 0, rng:NextNumber(-18, 18))
				local gy = Layout.groundY(q.X, q.Z)
				local h = 10 + rng:NextNumber() * 8
				local d = 12 + rng:NextNumber() * 8
				local trunk = add(m, "Trunk", "Cylinder", V(h, 2.6, 2.6), Util.vcyl(q.X, gy + h / 2, q.Z), C.Bark, M.Wood)
				trunk.CanCollide = false -- pass-through, the same as the mesh trees that replace it (QA Q5)
				local crown = add(m, "Crown", "Ball", V(d, d, d), CFrame.new(q.X, gy + h + d * 0.3, q.Z), C.Leaf)
				crown.CanCollide = false
				add(m, "Crown", "Ball", V(d * 0.7, d * 0.7, d * 0.7), CFrame.new(q.X + d * 0.3, gy + h + d * 0.55, q.Z - d * 0.15), C.Leaf:Lerp(C.Meadow, 0.25))
				placed += 1
			end
		end
	end
	return m
end

return Ground
