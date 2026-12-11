--!strict
--[[
	World/Scenery: the park and town round the plaza (owner: world-builder).
	rev 9 (owner 2026-12-11: "a little bit better, still simple, but more filled in"; style.md "Plaza surround"):
	  Lawn + edge barriers (invisible, at +-300: the map's outer edge)
	  Surround   ShopRow (6 shops south, 4 east, facing the plaza), Hedge (a ring outside the shops: west, south and east,
	             with arched gaps at the spawn south, the gym west and the shops east), Paths (south, east and west,
	             with curbs), Lamps, Benches, FlowerBeds, Bins, Fountain (south of the spawn), Carts, Picnic, Bushes
	  Trees      round trees (a ring + more in the park), Pines, TallTrees (crowns at y 40-70, beside Tippy Toes and
	             Treetops), a few trees behind the machine
	  Rooftops   12 townhouses (gabled, windows, doors; scaled for Rooftop Rush) + 4 water towers, 135-215 out
	  Far        hills, a city Skyline 330-470 out (north-west, north-east, south), a few low clouds
	Everything is seeded, and every piece checks a shared footprint list, so nothing overlaps. Kept clear: the plaza
	floor, both staircases and the slide, the Pile, the stands and stations, the GOALS board, the strip in front of the
	board, the hero sightline and the stair review shots.
	Scenery.Build(world, keepClear?): Model "Scenery"   keepClear = { eye, target } (the hero shot)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Theme: any = require(Shared:WaitForChild("Theme") :: ModuleScript)
local Models: any = require(Shared:WaitForChild("Models") :: ModuleScript)
local Util: any = require(ReplicatedStorage:WaitForChild("Lib"):WaitForChild("Kit"):WaitForChild("World"):WaitForChild("Util") :: ModuleScript)

local C, M = Theme.Colors, Theme.Materials
local S = Theme.Surround

local Scenery = {}

local SEED = 2002
local EDGE = 300 -- invisible walls at +-EDGE
local A = { anchored = true }

-- the plaza surround frame
local HEDGE_W, HEDGE_S, HEDGE_E, HEDGE_N = -104, 104, 116, 14 -- west x, south z, east x, the north end of the side runs
local PATH_S, PATH_E, PATH_W = 81, 95, -94 -- path centre lines (z, x, x); 6 wide
local SHOP_S, SHOP_E = 93, 108 -- shop centres (z for the south row, x for the east row)

local function place(m: Model, parent: Instance, cf: CFrame)
	m:PivotTo(cf)
	m.Parent = parent
end

local function folder(parent: Instance, name: string): Model
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

-- distance (XZ) from p to the segment a-b
local function segDist(p: Vector2, a: Vector2, b: Vector2): number
	local ab = b - a
	local t = math.clamp((p - a):Dot(ab) / ab:Dot(ab), 0, 1)
	return (a + ab * t - p).Magnitude
end

function Scenery.Build(world: Model, keepClear: { Vector3 }?): Model
	local root = Instance.new("Model")
	root.Name = "Scenery"
	local rng = Random.new(SEED)

	-- footprints (x, z, radius) of everything placed so far
	local taken: { Vector3 } = {}
	local function take(x: number, z: number, r: number)
		table.insert(taken, Vector3.new(x, z, r))
	end
	local function overlaps(x: number, z: number, r: number): boolean
		for _, t in taken do
			if (Vector2.new(t.X, t.Y) - Vector2.new(x, z)).Magnitude < t.Z + r then
				return true
			end
		end
		return false
	end
	-- the zones nothing new may enter, for anything taller than knee height
	local function blocked(x: number, z: number, r: number, tall: boolean): boolean
		if x > -96 - r and x < 96 + r and z > -66 - r and z < 87 + r then
			return true -- the plaza, the machine's foot, the paths
		end
		if z < -70 - r and math.abs(x) < 115 + r then
			return true -- behind the machine (the board's camera strip and the crown shots)
		end
		if x > 80 - r and x < 125 + r and z > -90 - r and z < -25 + r then
			return true -- the slide
		end
		if x > HEDGE_W - 2 - r and x < HEDGE_E + 2 + r and z > (if x > 90 then 0 else HEDGE_N) - r and z < HEDGE_S + 2 + r then
			return true -- inside the hedge ring (placed by hand)
		end
		if tall then
			local p = Vector2.new(x, z)
			if keepClear then
				local e, t = keepClear[1], keepClear[2]
				if segDist(p, Vector2.new(e.X, e.Z), Vector2.new(t.X, t.Z)) < 30 + r then
					return true
				end
			end
			for _, sx in { -1, 1 } do
				if segDist(p, Vector2.new(sx * 200, 60), Vector2.new(sx * 77, -50)) < 30 + r then
					return true
				end
			end
		end
		return overlaps(x, z, r)
	end
	-- seeded scatter in a ring; returns how many were placed
	local function scatter(n: number, r0: number, r1: number, radius: number, tall: boolean, build: (i: number, x: number, z: number) -> ())
		local done, tries = 0, 0
		while done < n and tries < n * 60 do
			tries += 1
			local a = rng:NextNumber(0, math.pi * 2)
			local r = rng:NextNumber(r0, r1)
			local x, z = math.cos(a) * r, 10 + math.sin(a) * r
			if math.abs(x) < EDGE - 12 and math.abs(z) < EDGE - 12 and not blocked(x, z, radius, tall) then
				done += 1
				take(x, z, radius)
				build(done, x, z)
			end
		end
	end

	-- the lawn and its edges
	Util.part(root, {
		Name = "Lawn",
		Size = Vector3.new(EDGE * 2 + 40, 2, EDGE * 2 + 40),
		CFrame = CFrame.new(0, -1.1, 0),
		Color = C.Grass,
		Material = M.Default,
	})
	for _, e in { { 0, -EDGE, EDGE * 2, 1 }, { 0, EDGE, EDGE * 2, 1 }, { -EDGE, 0, 1, EDGE * 2 }, { EDGE, 0, 1, EDGE * 2 } } do
		local b = Util.part(root, {
			Name = "EdgeBarrier",
			Size = Vector3.new(e[3], 200, e[4]),
			CFrame = CFrame.new(e[1], 100, e[2]),
			Color = C.Grass,
			Transparency = 1,
		})
		b.CastShadow = false
	end

	local sur = folder(root, "Surround")

	-- Shops: 6 along the south (facing north, onto the plaza) and 4 along the east (facing west) ---------------------
	local shops = folder(sur, "ShopRow")
	local n = 0
	-- (none west of x 20: the hero / store shot looks across the plaza's south-west corner)
	for _, x in { 24, 40, 56, 72, 88 } do
		n += 1
		place(Models.buildShop(SEED + n, nil, A), shops, CFrame.lookAt(Vector3.new(x, 0, SHOP_S), Vector3.new(x, 0, 0)))
	end
	for _, z in { 8, 24, 40, 56, 72 } do
		n += 1
		place(Models.buildShop(SEED + n, nil, A), shops, CFrame.lookAt(Vector3.new(SHOP_E, 0, z), Vector3.new(0, 0, z)))
	end

	-- Fountain south of the spawn, in front of the south gap -------------------------------------------------------
	place(Models.buildFountain(A), sur, CFrame.lookAt(Vector3.new(0, 0, 94), Vector3.new(0, 0, 70)))

	-- Hedge ring with a white picket cap, and 3 arched gaps ----------------------------------------------------------
	local hedge = folder(sur, "Hedge")
	local function run(a: Vector2, b: Vector2)
		local d = b - a
		local len = d.Magnitude
		if len < 0.5 then
			return
		end
		local mid = (a + b) / 2
		local cf = CFrame.lookAt(Vector3.new(mid.X, 1.25, mid.Y), Vector3.new(b.X, 1.25, b.Y))
		Util.part(hedge, { Name = "Hedge", Size = Vector3.new(2, 2.5, len), CFrame = cf, Color = S.Hedge, Material = M.Default })
		Util.deco(hedge, { Name = "Picket", Size = Vector3.new(0.6, 0.6, len), CFrame = cf * CFrame.new(0, 1.55, 0), Color = S.Trim, Material = M.Default })
	end
	local function arch(at: Vector2, along: Vector2, gap: number)
		local u = along.Unit
		for _, s in { -1, 1 } do
			local p = at + u * s * (gap / 2 + 0.6)
			Util.part(hedge, { Name = "ArchPost", Size = Vector3.new(1.2, 8, 1.2), CFrame = CFrame.new(p.X, 4, p.Y), Color = S.Trim, Material = M.Default })
			Util.deco(hedge, { Name = "ArchCap", Size = Vector3.new(1.6, 0.6, 1.6), CFrame = CFrame.new(p.X, 8.3, p.Y), Color = S.Roofs[1], Material = M.Default })
		end
		local mid = Vector3.new(at.X, 8.6, at.Y)
		Util.deco(hedge, { Name = "ArchBeam", Size = Vector3.new(0.8, 0.8, gap + 2.4), CFrame = CFrame.lookAt(mid, mid + Vector3.new(u.X, 0, u.Y)), Color = S.Roofs[1], Material = M.Default })
	end
	local W, Sz, E, N = HEDGE_W, HEDGE_S, HEDGE_E, HEDGE_N
	-- west: gap at z 40..48 (the gym side)
	run(Vector2.new(W, N), Vector2.new(W, 40))
	run(Vector2.new(W, 48), Vector2.new(W, Sz))
	arch(Vector2.new(W, 44), Vector2.new(0, 1), 8)
	-- south: gap at x -6..6 (the spawn's south side)
	run(Vector2.new(W, Sz), Vector2.new(-6, Sz))
	run(Vector2.new(6, Sz), Vector2.new(E, Sz))
	arch(Vector2.new(0, Sz), Vector2.new(1, 0), 12)
	-- east: gap at z 84..92 (beside the shops)
	run(Vector2.new(E, Sz), Vector2.new(E, 92))
	run(Vector2.new(E, 84), Vector2.new(E, 0)) -- the east row starts further north (z 1)
	arch(Vector2.new(E, 88), Vector2.new(0, 1), 8)

	-- Paths (6 wide, curbed) just outside the plaza floor --------------------------------------------------------------
	local paths = folder(sur, "Paths")
	local function path(a: Vector2, b: Vector2)
		local d = b - a
		local len = d.Magnitude
		local mid = (a + b) / 2
		local cf = CFrame.lookAt(Vector3.new(mid.X, 0, mid.Y), Vector3.new(b.X, 0, b.Y))
		Util.part(paths, { Name = "Path", Size = Vector3.new(6, 0.3, len), CFrame = cf * CFrame.new(0, 0, 0), Color = S.Path, Material = M.Default })
		for _, s in { -1, 1 } do
			Util.part(paths, { Name = "Curb", Size = Vector3.new(0.5, 0.4, len), CFrame = cf * CFrame.new(s * 3.25, 0.05, 0), Color = S.Curb, Material = M.Default })
		end
	end
	path(Vector2.new(W + 4, PATH_S), Vector2.new(E - 4, PATH_S))
	path(Vector2.new(PATH_E, 16), Vector2.new(PATH_E, PATH_S - 3))
	path(Vector2.new(PATH_W, 26), Vector2.new(PATH_W, PATH_S - 3))
	path(Vector2.new(0, PATH_S + 3), Vector2.new(0, 87)) -- to the fountain
	path(Vector2.new(0, 101), Vector2.new(0, Sz + 8)) -- from the fountain out through the south arch

	-- Lamps, benches, bins, flower beds, carts along the paths ------------------------------------------------------
	local lamps = folder(sur, "Lamps")
	for _, x in { -88, -64, -36, 34, 64, 88 } do
		place(Models.buildLamp(A), lamps, CFrame.new(x, 0, 77))
	end
	for _, z in { 22, 48, 70 } do
		place(Models.buildLamp(A), lamps, CFrame.new(91, 0, z))
	end
	for _, z in { 28, 96 } do
		place(Models.buildLamp(A), lamps, CFrame.new(-100, 0, z))
	end
	place(Models.buildLamp(A), lamps, CFrame.new(-99.4, -0.1, 11.1)) -- by the Pile (the owner's spot)
	local benches = folder(sur, "Benches")
	local bins = folder(sur, "Bins")
	for i, x in { -80, -50, -18, 18, 48, 80 } do
		-- on the path's plaza side, looking north at the machine
		place(Models.buildBench(A), benches, CFrame.lookAt(Vector3.new(x, 0, 77), Vector3.new(x, 0, 0)))
		if i % 2 == 1 then
			place(Models.buildBin(A), bins, CFrame.new(x + 4, 0, 77))
		end
	end
	for _, s in { -1, 1 } do
		-- either side of the fountain, facing it
		place(Models.buildBench(A), benches, CFrame.lookAt(Vector3.new(s * 11, 0, 94), Vector3.new(0, 0, 94)))
		place(Models.buildBin(A), bins, CFrame.new(s * 16, 0, 90))
	end
	for _, z in { 32, 64 } do
		place(Models.buildBench(A), benches, CFrame.lookAt(Vector3.new(99, 0, z), Vector3.new(0, 0, z)))
	end
	for _, z in { 50, 60 } do
		place(Models.buildBin(A), bins, CFrame.new(91, 0, z))
	end
	place(Models.buildBin(A), bins, CFrame.new(-100, 0, 34))
	place(Models.buildBin(A), bins, CFrame.new(-60, 0, 86))
	local beds = folder(sur, "FlowerBeds")
	local bedSpots = {
		{ -14, 101, 0 }, { 14, 101, 0 }, -- either side of the fountain's south side
		{ -10, Sz + 5, 0 }, { 10, Sz + 5, 0 },
		{ W - 4, 38, 90 }, { W - 4, 54, 90 }, -- outside the west arch
		{ E + 4, 80, 90 }, { E + 4, 96, 90 }, -- outside the east arch
		{ -100, 40, 90 }, { -100, 88, 90 }, -- the GOALS board's foot (north and south of it)
	}
	for i, b in bedSpots do
		place(Models.buildFlowerBed(SEED + 700 + i, A), beds, CFrame.new(b[1], 0, b[2]) * CFrame.Angles(0, math.rad(b[3]), 0))
	end
	local carts = folder(sur, "Carts")
	place(Models.buildCart("Snack", A), carts, CFrame.lookAt(Vector3.new(-14, 0, 86), Vector3.new(-14, 0, 0)))
	place(Models.buildCart("Balloon", A), carts, CFrame.lookAt(Vector3.new(14, 0, 86), Vector3.new(14, 0, 0)))
	place(Models.buildCart("Snack", A), carts, CFrame.lookAt(Vector3.new(100, 0, 86), Vector3.new(0, 0, 86)))

	-- Bushes along the outside of the hedge ---------------------------------------------------------------------------
	local bushes = folder(sur, "Bushes")
	local bn = 0
	local function bushAt(x: number, z: number)
		bn += 1
		place(Models.buildBush(SEED + 800 + bn, A), bushes, CFrame.new(x, 0, z))
	end
	for z = N + 4, Sz, 15 do
		if math.abs(z - 44) > 8 then
			bushAt(W - 3.5, z)
		end
		if math.abs(z - 88) > 8 then
			bushAt(E + 3.5, z)
		end
	end
	for x = W + 6, E - 6, 16 do
		if math.abs(x) > 18 then
			bushAt(x, Sz + 3.5)
		end
	end

	-- Picnic tables on the south lawn, outside the hedge ----------------------------------------------------------------
	local picnic = folder(sur, "Picnic")
	for i, p in { Vector2.new(-48, 122), Vector2.new(-30, 132), Vector2.new(-58, 140), Vector2.new(34, 124), Vector2.new(52, 134), Vector2.new(70, 122) } do
		take(p.X, p.Y, 5)
		place(Models.buildPicnic(A), picnic, CFrame.new(p.X, 0, p.Y) * CFrame.Angles(0, math.rad(i * 23), 0))
	end

	-- Trees ------------------------------------------------------------------------------------------------------------
	local trees = folder(root, "Trees")
	-- rev 8 climb scenery: tall trees west of the west stairs and east of the slide whose crowns reach Treetops'
	-- rail (y 40-70), so the first two floors climb through the canopy
	local tall = folder(root, "TallTrees")
	for i, p in {
		Vector2.new(-118, -70), Vector2.new(-132, -38), Vector2.new(-120, -8), Vector2.new(-140, 18), Vector2.new(-128, 44),
		Vector2.new(150, -84), Vector2.new(160, -50), Vector2.new(148, -16), Vector2.new(162, 14), Vector2.new(150, 42),
	} do
		take(p.X, p.Y, 14)
		local tree = Models.buildTree(SEED + 400 + i, { anchored = true, scale = rng:NextNumber(3.3, 4.6) })
		place(tree, tall, CFrame.new(p.X, 0, p.Y) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0))
	end
	-- a few trees behind and beside the machine for depth (low, never above the bins' sightline)
	for i, p in { Vector2.new(-110, -95), Vector2.new(-60, -100), Vector2.new(60, -102), Vector2.new(115, -92), Vector2.new(0, -110) } do
		take(p.X, p.Y, 8)
		place(Models.buildTree(SEED + 100 + i, { anchored = true, scale = 1.8 }), trees, CFrame.new(p.X, 0, p.Y))
	end

	-- Rooftop Rush ring: 12 townhouses + 4 water towers 135-215 out, all below Rooftop Rush (y 95) ------------------
	local roofs = folder(root, "Rooftops")
	scatter(16, 140, 215, 16, true, function(i: number, x: number, z: number)
		local face = CFrame.lookAt(Vector3.new(x, 0, z), Vector3.new(0, 0, 10))
		local m: Model
		if i % 4 == 0 then
			m = Models.buildWaterTower(SEED + 500 + i, { anchored = true, height = rng:NextNumber(24, 34) })
		else
			m = Models.buildHouse(SEED + 500 + i, { anchored = true, scale = rng:NextNumber(1.3, 2.4) })
		end
		place(m, roofs, face)
	end)

	-- round trees and pines through the park, then bushes round the houses
	scatter(16, 110, 230, 5, true, function(i: number, x: number, z: number)
		place(Models.buildTree(SEED + i, { anchored = true, scale = rng:NextNumber(1.1, 1.7) }), trees, CFrame.new(x, 0, z) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0))
	end)
	local pines = folder(root, "Pines")
	scatter(14, 115, 240, 4, true, function(i: number, x: number, z: number)
		place(Models.buildPine(SEED + 900 + i, { anchored = true, scale = rng:NextNumber(1.2, 1.8) }), pines, CFrame.new(x, 0, z))
	end)

	-- Far: hills, the city skyline, low clouds --------------------------------------------------------------------------
	local far = folder(root, "Far")
	for i = 1, 15 do
		local a = math.rad(-170 + (i - 1) * 24 + rng:NextNumber(-8, 8))
		local r = if i % 2 == 0 then rng:NextNumber(230, 270) else rng:NextNumber(262, 290)
		local hill = Models.buildHill(SEED + 200 + i, { anchored = true, scale = rng:NextNumber(0.9, 1.3) })
		local pos = Vector3.new(math.cos(a) * r, -2, math.sin(a) * r)
		place(hill, far, CFrame.lookAt(pos, Vector3.new(0, -2, 0)))
	end
	local sky = folder(far, "Skyline")
	local sectors = { { -165, -115 }, { -65, -15 }, { 65, 115 } } -- north-west, north-east, south (degrees; +z = south)
	for i = 1, 24 do
		local sec = sectors[(i % 3) + 1]
		local a = math.rad(rng:NextNumber(sec[1], sec[2]))
		local r = rng:NextNumber(340, 470)
		local pos = Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
		place(Models.buildSkyline(SEED + 1000 + i, A), sky, CFrame.lookAt(pos, Vector3.new(0, 0, 0)))
	end
	for i = 1, 6 do
		local cloud = Models.buildCloud(SEED + 300 + i, { anchored = true, scale = rng:NextNumber(1.2, 2) })
		local x = rng:NextNumber(-220, 220)
		local z = rng:NextNumber(-260, -60)
		place(cloud, far, CFrame.new(x, rng:NextNumber(150, 200), z) * CFrame.Angles(0, rng:NextNumber(-0.4, 0.4), 0))
	end

	root.Parent = world
	return root
end

return Scenery
