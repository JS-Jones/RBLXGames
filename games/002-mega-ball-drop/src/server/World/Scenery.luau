--!strict
--[[
	World/Scenery: the park around the plaza (owner: world-builder). rev 8 adds TallTrees (crowns at y 40-70, beside
	Tippy Toes and Treetops) and Rooftops (12 buildings + 4 water towers 135-215 out, below Rooftop Rush). M1 keeps it light: the lawn, edge barriers, a
	seeded ring of low-poly trees, a few lamp posts, distant blue hills and block clouds. Trees and lamps stay off
	the plaza, both staircases and the sightline from the spawn to the machine.
	Scenery.Build(world, keepClear?): Model "Scenery"   keepClear = { eye, target }: no trees on that sightline
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Theme: any = require(Shared:WaitForChild("Theme") :: ModuleScript)
local Models: any = require(Shared:WaitForChild("Models") :: ModuleScript)
local Util: any = require(ReplicatedStorage:WaitForChild("Lib"):WaitForChild("Kit"):WaitForChild("World"):WaitForChild("Util") :: ModuleScript)

local C, M = Theme.Colors, Theme.Materials

local Scenery = {}

local SEED = 2002
local EDGE = 300 -- invisible walls at +-EDGE

local function place(m: Model, parent: Instance, cf: CFrame)
	m:PivotTo(cf)
	m.Parent = parent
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

	-- trees: a loose ring outside the plaza (x +-90, z -55..75), clear of both stairs and the spawn sightline
	local trees = Instance.new("Model")
	trees.Name = "Trees"
	trees.Parent = root
	local placed = 0
	local tries = 0
	while placed < 24 and tries < 400 do
		tries += 1
		local a = rng:NextNumber(0, math.pi * 2)
		local r = rng:NextNumber(118, 190)
		local x, z = math.cos(a) * r, 10 + math.sin(a) * r * 0.85
		local behindMachine = z < -80 and math.abs(x) < 110
		local inStairs = math.abs(x) > 58 and math.abs(x) < 110 and z > -80 and z < 40
		local inSlide = x > 80 and x < 130 and z > -85 and z < -30
		local inShot = false
		if keepClear then
			local e, t = keepClear[1], keepClear[2]
			inShot = segDist(Vector2.new(x, z), Vector2.new(e.X, e.Z), Vector2.new(t.X, t.Z)) < 30
		end
		if not (behindMachine or inStairs or inSlide or inShot) then
			placed += 1
			local tree = Models.buildTree(SEED + placed, { anchored = true, scale = rng:NextNumber(1.1, 1.6) })
			place(tree, trees, CFrame.new(x, 0, z) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0))
		end
	end
	-- a few trees behind and beside the machine for depth (low, never above the bins' sightline)
	for i, p in { Vector2.new(-110, -95), Vector2.new(-60, -100), Vector2.new(60, -102), Vector2.new(115, -92), Vector2.new(0, -110) } do
		local tree = Models.buildTree(SEED + 100 + i, { anchored = true, scale = 1.8 })
		place(tree, trees, CFrame.new(p.X, 0, p.Y))
	end

	-- rev 8 climb scenery: tall trees west of the west stairs and east of the slide whose crowns reach Treetops'
	-- rail (y 40-70), so the first two floors climb through the canopy
	local tall = Instance.new("Model")
	tall.Name = "TallTrees"
	tall.Parent = root
	for i, p in {
		Vector2.new(-118, -70), Vector2.new(-132, -38), Vector2.new(-120, -8), Vector2.new(-140, 18), Vector2.new(-128, 44),
		Vector2.new(150, -84), Vector2.new(160, -50), Vector2.new(148, -16), Vector2.new(162, 14), Vector2.new(150, 42),
	} do
		local tree = Models.buildTree(SEED + 400 + i, { anchored = true, scale = rng:NextNumber(3.3, 4.6) })
		place(tree, tall, CFrame.new(p.X, 0, p.Y) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0))
	end

	-- rev 8 Rooftop Rush: a ring of low-poly rooftops and water towers 130-215 out, all below the Rooftop Rush deck
	-- (y 95), clear of the hero sightline, the spawn view and the strip in front of the board
	local roofs = Instance.new("Model")
	roofs.Name = "Rooftops"
	roofs.Parent = root
	local built, towers, n = 0, 0, 0
	while built < 16 and n < 400 do
		n += 1
		local a = rng:NextNumber(0, math.pi * 2)
		local r = rng:NextNumber(135, 215)
		local x, z = math.cos(a) * r, math.sin(a) * r
		local clear = true
		if keepClear then
			local e, t = keepClear[1], keepClear[2]
			clear = segDist(Vector2.new(x, z), Vector2.new(e.X, e.Z), Vector2.new(t.X, t.Z)) > 45
		end
		local southView = z > 60 and math.abs(x) < 90 -- behind the spawn: keeps the plaza's south edge open
		-- the art director's 3/4 stair review shots (style.md "Stair form"), both sides
		for _, sx in { -1, 1 } do
			if segDist(Vector2.new(x, z), Vector2.new(sx * 200, 60), Vector2.new(sx * 77, -50)) < 40 then
				clear = false
			end
		end
		for _, c in roofs:GetChildren() do
			local cp = (c :: Model):GetPivot().Position
			if Vector2.new(cp.X - x, cp.Z - z).Magnitude < 34 then
				clear = false
			end
		end
		if clear and not southView then
			built += 1
			local face = CFrame.lookAt(Vector3.new(x, 0, z), Vector3.new(0, 0, 0))
			local m: Model
			if towers < 4 and built % 4 == 0 then
				towers += 1
				m = Models.buildWaterTower(SEED + 500 + built, { anchored = true, height = rng:NextNumber(24, 34) })
			else
				m = Models.buildBuilding(SEED + 500 + built, { anchored = true, height = rng:NextNumber(30, 75) })
			end
			place(m, roofs, face)
		end
	end

	-- lamp posts round the plaza edge (Peg-cyan globes)
	local lamps = Instance.new("Model")
	lamps.Name = "Lamps"
	lamps.Parent = root
	for _, p in {
		Vector2.new(-92, 86), -- rev 8: south of the GOALS board, out of its view from the spawn
		Vector2.new(-30, 77),
		Vector2.new(30, 77),
		Vector2.new(92, 74),
		Vector2.new(-93, 20),
		Vector2.new(93, 20),
	} do
		place(Models.buildLamp({ anchored = true }), lamps, CFrame.new(p.X, 0, p.Y))
	end

	-- distant hills and clouds
	local far = Instance.new("Model")
	far.Name = "Far"
	far.Parent = root
	for i = 1, 9 do
		local a = math.rad(-170 + (i - 1) * 42 + rng:NextNumber(-10, 10))
		local r = rng:NextNumber(230, 270)
		local hill = Models.buildHill(SEED + 200 + i, { anchored = true, scale = rng:NextNumber(0.9, 1.3) })
		local pos = Vector3.new(math.cos(a) * r, -2, math.sin(a) * r)
		place(hill, far, CFrame.lookAt(pos, Vector3.new(0, -2, 0)))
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
