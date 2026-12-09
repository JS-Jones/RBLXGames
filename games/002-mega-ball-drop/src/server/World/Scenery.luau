--!strict
--[[
	World/Scenery: the park around the plaza (owner: world-builder). M1 keeps it light: the lawn, edge barriers, a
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

	-- lamp posts round the plaza edge (Peg-cyan globes)
	local lamps = Instance.new("Model")
	lamps.Name = "Lamps"
	lamps.Parent = root
	for _, p in {
		Vector2.new(-92, 74),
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
