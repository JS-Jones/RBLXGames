--!strict
--[[
	World/Field: the playable field layout (owner: world-builder). style.md "Layout notes", GDD §10.
	Field X -130..130, Z -290..290, ground y 0. Start (0, 0, +260) -> Goal (0, 0, -260); tower at the origin.

	Field.Build(world: Model, opts: { meshes: boolean? })
		Solid (Folder)  ground, every cover piece, fence, trees inside the field, the tower structure ("TowerBody")
		Nests (Folder)  Parts "Start" / "Goal" (invisible Ball 44, dome centre on the ground); Start.Spawns (20 Parts),
		                Start.Gate (Model); the visual "StartNest" / "GoalNest" models
		Tower (Model)   "Pivot" (y 40 = the turret's aim pivot), "Cab", "Turret" (Models.Turret, faces +Z = toward the
		                Start), 2 "TowerLight" balls; attribute TurretSource = "fallback" | "mesh"
		Decor (Folder)  chevrons, runway lights, apron, hills, outer trees (no gameplay)
		Spectate, Bounds (Parts), Hazards, Practice (empty M2 folders)
	Cover lanes (x -80 / 0 / +80): one piece every 50-80 studs (balance v2: <= 2 s in the open at 42 studs/s), staggered; nothing in the open zone (r 40 round the
	tower) or within 30 studs of a dome; nothing on the centreline taller than 5; cover <= 26 tall; trees |x| > 105.
	Hand-placed; only the outer scatter (trees, hills) uses a seeded Random. Solid.Dressing holds windsocks, flagpoles,
	NO PIGEONS signs and pigeon targets; Decor.Backdrop the control tower, barracks and firing range outside the fence.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Theme = require(Shared:WaitForChild("Theme") :: ModuleScript)
local Models = require(Shared:WaitForChild("Models") :: ModuleScript)

local Field = {}

local C = Theme.Colors
local M = Theme.Materials
local U = Models.Util
local rad = math.rad

local START = Theme.Nest.StartPos
local GOAL = Theme.Nest.GoalPos
local SIGHT_Y = Theme.Turret.Tower.SightY

local function folder(parent: Instance, name: string): Folder
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

local function anchor(parent: Instance, name: string, cf: CFrame, size: Vector3, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	if shape then
		p.Shape = shape
	end
	p.Size = size
	p.CFrame = cf
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.CastShadow = false
	p.Parent = parent
	return p
end

local function place(m: Model, parent: Instance, x: number, z: number, yawDeg: number?): Model
	m:PivotTo(CFrame.new(x, 0, z) * CFrame.Angles(0, rad(yawDeg or 0), 0))
	m.Parent = parent
	return m
end

-- hand-placed cover: { kind, x, z, yaw, arg }
local COVER: { { any } } = {
	-- west flank (x -80): 190 crates, 120 hangar, 60 water tower, 16 crates, -28 crates, -72 sandbags, -116 hangar, -190 sandbags
	{ "crates", -80, 190, 8, 11 },
	{ "hangar", -80, 120, 0, "12" },
	{ "waterTower", -80, 60, 15, "W-2" },
	{ "crates", -82, 16, 24, 29 },
	{ "crates", -86, -28, -14, 23 },
	{ "sandbags", -80, -72, -4, 18 },
	{ "hangar", -84, -116, 0, "14" },
	{ "sandbags", -80, -190, 6, 22 },
	-- east flank (x +80): 194 sandbags, 154 crates, 112 hangar, 34 crates, -12 sandbags, -60 radar, -124 hangar, -186 crates
	{ "sandbags", 82, 194, -8, 22 },
	{ "crates", 86, 154, -18, 53 },
	{ "hangar", 82, 112, 0, "11" },
	{ "crates", 84, 34, 20, 37 },
	{ "sandbags", 80, -12, 4, 18 },
	{ "radar", 80, -60, 0 },
	{ "hangar", 80, -124, 0, "13" },
	{ "crates", 78, -186, -6, 41 },
	-- centre lane: low sandbag walls by the runway (<= 5 tall: the centreline sightline stays clear)
	{ "sandbags", -20, 200, 0, 16 },
	{ "sandbags", 22, 150, 0, 18 },
	{ "sandbags", -24, 80, 0, 16 },
	{ "sandbags", 30, 42, 0, 12 },
	{ "sandbags", -30, -42, 0, 12 },
	{ "sandbags", 26, -84, 0, 16 },
	{ "sandbags", -22, -150, 0, 18 },
	{ "sandbags", 20, -200, 0, 16 },
	-- mid-height cover between the lanes (varied silhouettes: 9-10 tall, low and wide, a parked aircraft)
	{ "bunker", -44, 40, 10 },
	{ "fuelTanks", 42, -30, 90 },
	{ "jet", 46, 60, 160 },
	{ "jet", -44, 172, 30 },
	{ "helicopter", -46, -62, 35 },
	-- jeeps parked in pairs near the nests (>= 30 from a dome edge)
	{ "jeep", -46, 214, 25 },
	{ "jeep", -58, 228, 10 },
	{ "jeep", 50, 222, -160 },
	{ "jeep", 44, 208, -175 },
	{ "jeep", 48, -216, 160 },
	{ "jeep", 58, -230, 172 },
	{ "jeep", -50, -222, -20 },
	{ "jeep", -42, -208, -5 },
}

local function buildCover(solid: Instance)
	local Cover = Models.Cover
	for _, c in COVER do
		local kind, x, z, yaw, arg = c[1], c[2], c[3], c[4], c[5]
		local m: Model
		if kind == "hangar" then
			m = Cover.hangar(arg)
		elseif kind == "waterTower" then
			m = Cover.waterTower(arg)
		elseif kind == "crates" then
			m = Cover.crates(arg)
		elseif kind == "sandbags" then
			m = Cover.sandbags(arg)
		elseif kind == "radar" then
			m = Cover.radar()
		elseif kind == "bunker" then
			m = Models.Props.bunker()
		elseif kind == "fuelTanks" then
			m = Models.Props.fuelTanks()
		elseif kind == "jet" then
			m = Models.Props.jet()
		elseif kind == "helicopter" then
			place(Models.Props.helipad(), solid, x, z, 0)
			m = Models.Props.helicopter()
		else
			m = Cover.jeep()
		end
		place(m, solid, x, z, yaw)
		if kind == "radar" then
			Cover.startRadar(m)
		end
	end
end

-- backdrop buildings outside the fence
local BACKDROP = {
	{ "controlTower", 172, 150, -90 },
	{ "barracks", -182, 70, 0 },
	{ "barracks", -182, -40, 0 },
}

local function nearBackdrop(x: number, z: number): boolean
	for _, b in BACKDROP do
		if math.abs(b[2] - x) < 34 and math.abs(b[3] - z) < 46 then
			return true
		end
	end
	return math.abs(x + 152) < 14 and z > 50 and z < 130
end

local DRESS_SPOTS = { Vector3.new(124, 0, 168), Vector3.new(124, 0, -20), Vector3.new(124, 0, -176), Vector3.new(-122, 0, 238), Vector3.new(122, 0, -238) }

local function hangarClear(x: number, z: number): boolean
	for _, p in DRESS_SPOTS do
		if (Vector3.new(x, 0, z) - p).Magnitude < 14 then
			return false
		end
	end
	for _, c in COVER do
		if c[1] == "hangar" or c[1] == "sandbags" or c[1] == "crates" then
			if math.abs(c[3] - z) < 30 and math.abs(c[2] - x) < 40 then
				return false
			end
		end
	end
	return true
end

local function buildTrees(solid: Instance, decor: Instance)
	local rng = Random.new(4004)
	-- inside the field, outer edges only (|x| 108-122), every ~40 studs, never near a hangar or a dome
	local trees = folder(solid, "Trees")
	for _, sx in { -1, 1 } do
		local z = -270 + rng:NextNumber(0, 20)
		while z < 270 do
			local x = sx * rng:NextNumber(110, 121)
			local nearNest = (Vector3.new(x, 0, z) - START).Magnitude < 60 or (Vector3.new(x, 0, z) - GOAL).Magnitude < 60
			if hangarClear(x, z) and not nearNest then
				place(Models.Scenery.tree(rng:NextNumber(10, 24), rng:NextInteger(1, 1e6)), trees, x, z, rng:NextNumber(0, 360))
			end
			z += rng:NextNumber(34, 48)
		end
	end
	-- outside the fence: clumps on the grass apron (decor)
	local outer = folder(decor, "OuterTrees")
	for _ = 1, 46 do
		local a = rng:NextNumber(0, math.pi * 2)
		local x = math.cos(a) * rng:NextNumber(150, 260)
		local z = math.sin(a) * rng:NextNumber(310, 420)
		local inField = math.abs(x) < 140 and math.abs(z) < 300
		local underLobby = math.abs(x) < 70 and z > 290 and z < 410
		if not inField and not underLobby and not nearBackdrop(x, z) then
			place(Models.Scenery.tree(rng:NextNumber(16, 26), rng:NextInteger(1, 1e6)), outer, x, z, rng:NextNumber(0, 360))
		end
	end
	-- low rolling hills far out (no collision; under 40 tall so the sky stays the backdrop)
	local hills = folder(decor, "Hills")
	for i = 1, 22 do
		local a = (i - 1) / 22 * math.pi * 2 + rng:NextNumber(-0.1, 0.1)
		local r = rng:NextNumber(540, 640)
		local size = Vector3.new(rng:NextNumber(150, 230), rng:NextNumber(26, 44), rng:NextNumber(120, 170))
		local col = if i % 2 == 0 then C.Grass else C.Grass:Lerp(C.LeafGreen, 0.35)
		local h = Models.Scenery.hill(size, col)
		h:PivotTo(CFrame.new(math.cos(a) * r, -8, math.sin(a) * r * 1.25) * CFrame.Angles(0, -a, 0))
		h.Parent = hills
		for _, p in h:GetDescendants() do
			if p:IsA("BasePart") then
				p.CanCollide = false
				p.CanQuery = false
			end
		end
	end
end

local function buildFence(solid: Instance)
	local fence = folder(solid, "Fence")
	local n = 0
	local function side(from: Vector3, dir: Vector3, len: number, inward: Vector3)
		-- lookAt(inward): local -Z = inward, local X runs along the side
		local count = math.floor(len / 40 + 0.5)
		local seg = len / count
		for i = 0, count - 1 do
			n += 1
			local centre = from + dir * (seg * (i + 0.5))
			local m = Models.Fence.segment(seg, n % 3 == 0)
			-- segment runs along local X; its sign faces local -Z, so point -Z inward
			m:PivotTo(CFrame.lookAt(centre, centre + inward))
			m.Parent = fence
		end
	end
	side(Vector3.new(-130, 0, -290), Vector3.xAxis, 260, Vector3.zAxis)
	side(Vector3.new(130, 0, 290), -Vector3.xAxis, 260, -Vector3.zAxis)
	side(Vector3.new(130, 0, -290), Vector3.zAxis, 580, -Vector3.xAxis)
	side(Vector3.new(-130, 0, 290), -Vector3.zAxis, 580, Vector3.xAxis)
end

-- base life: taxiways, windsocks, flagpoles, signs, range targets
local function buildDressing(solid: Instance, decor: Instance)
	local P = Models.Props
	local d = folder(solid, "Dressing")
	-- taxiways from each hangar door (local -Z) to the runway
	for _, c in COVER do
		if c[1] == "hangar" then
			local x, z = c[2], c[3] - 21
			local len = math.abs(x) - 12
			local t = U.add(decor, "Taxiway", "Block", Vector3.new(len, 0.1, 10), CFrame.new(math.sign(x) * (12 + len / 2), 0.04, z), C.Tarmac, M.Concrete)
			t.CastShadow = false
		end
	end
	place(P.windsock(), d, -122, 238, 0)
	place(P.windsock(), d, 122, -238, 0)
	for _, x in { -30, 30 } do
		place(P.flagpole(), d, x, START.Z + 4, 0)
	end
	-- "NO PIGEONS" signs facing the waiting flock (+Z)
	for _, x in { -32, 32 } do
		place(P.noPigeonsSign(), d, x, 226, 180)
	end
	-- pigeon targets along the east fence, facing into the field (-X)
	for _, z in { 168, -20, -176 } do
		place(P.targetSign(), d, 124, z, 90)
	end
	-- outside: the firing range by the barracks, the control tower
	local back = folder(decor, "Backdrop")
	for _, b in BACKDROP do
		place((P :: any)[b[1]](), back, b[2], b[3], b[4])
	end
	for i = 0, 4 do
		place(P.targetSign(), back, -152, 120 - i * 14, -90)
	end
end

local function buildGuides(decor: Instance)
	local g = folder(decor, "Guides")
	-- KeyCyan chevrons on the runway, pointing at the Goal (-Z)
	for _, z in { 200, 140, 80, -80, -140, -200 } do
		for _, sx in { -1, 1 } do
			local p = U.add(g, "Chevron", "Block", Vector3.new(8, 0.2, 1.4), CFrame.new(sx * 2.8, 0.15, z + 2.8) * CFrame.Angles(0, rad(45 * -sx), 0), Theme.Nest.Chevron.Color, M.Neon)
			p.CastShadow = false
		end
	end
	-- runway edge lights (KeyCyan / LoafGold, never red)
	local i = 0
	for z = -220, 220, 40 do
		if math.abs(z) > 44 then
			i += 1
			for _, sx in { -1, 1 } do
				local p = U.add(g, "EdgeLight", "Block", Vector3.new(0.8, 0.6, 0.8), CFrame.new(sx * 12.6, 0.3, z), Theme.Lights[(i % 2) + 1], M.Neon)
				p.CastShadow = false
			end
		end
	end
	-- the grass apron beyond the fence (top y -0.3, under the field slabs)
	U.solid(U.add(decor, "Apron", "Block", Vector3.new(1400, 4, 1500), CFrame.new(0, -2.3, 0), C.Grass:Lerp(C.LeafGreen, 0.12), M.Grass))
end

local function buildNests(world: Model): Folder
	local nests = folder(world, "Nests")
	local start = anchor(nests, "Start", CFrame.new(START), Vector3.one * 44, Enum.PartType.Ball)
	anchor(nests, "Goal", CFrame.new(GOAL), Vector3.one * 44, Enum.PartType.Ball)
	local sv = Models.Nest.build("Start", { cframe = CFrame.new(START) })
	sv.Parent = nests
	local gv = Models.Nest.build("Goal", { cframe = CFrame.new(GOAL) * CFrame.Angles(0, math.pi, 0) })
	gv.Parent = nests
	local gate = sv:FindFirstChild("Gate")
	if gate then
		gate.Parent = start
	end
	-- 20 spawn points behind the gate (gate at local z -14): 5 x 4 grid, 6 apart, y 6
	local spawns = folder(start, "Spawns")
	local i = 0
	for _, dz in { -8, -2, 4, 10 } do
		for _, dx in { -12, -6, 0, 6, 12 } do
			i += 1
			anchor(spawns, "Spawn" .. i, CFrame.lookAt(START + Vector3.new(dx, 6, dz), START + Vector3.new(dx, 6, dz - 10)), Vector3.one)
		end
	end
	return nests
end

local function swapTurretMesh(tower: Model)
	task.spawn(function()
		local ok, mesh = pcall(Models.Mesh.load, "Turret")
		if not ok or not mesh or not tower.Parent then
			return
		end
		local old = tower:FindFirstChild("Turret")
		local ok2, m = pcall(Models.Turret.build, { anchored = true })
		if not ok2 or not m or m:GetAttribute("Source") ~= "mesh" then
			return
		end
		m:PivotTo(if old and old:IsA("Model") then old:GetPivot() else CFrame.new(0, Models.Tower.Height, 0) * CFrame.Angles(0, math.pi, 0))
		if old then
			old:Destroy()
		end
		m.Parent = tower
		tower:SetAttribute("TurretSource", "mesh")
	end)
end

local function buildTower(world: Model, solid: Instance, meshes: boolean)
	local body = Models.Tower.build()
	body.Name = "TowerBody"
	body.Parent = solid
	local tower = Instance.new("Model")
	tower.Name = "Tower"
	tower.Parent = world
	for _, p in body:GetChildren() do
		if p.Name == "TowerLight" then
			p.Parent = tower
		end
	end
	local h = Models.Tower.Height
	-- the turret faces +Z (the Start / incoming flock) at rest; Models.Turret.aim takes WORLD directions
	local turretCf = CFrame.new(0, h, 0) * CFrame.Angles(0, math.pi, 0)
	local turret = Models.Turret.build({ anchored = true, mesh = meshes })
	turret:PivotTo(turretCf)
	turret.Parent = tower
	tower:SetAttribute("TurretSource", turret:GetAttribute("Source"))
	tower:SetAttribute("RestYaw", 180)
	local pivot = anchor(tower, "Pivot", CFrame.new(0, SIGHT_Y, 0), Vector3.one * 2)
	anchor(tower, "Cab", CFrame.new(0, h + 7, 0), Vector3.new(3, 3, 3))
	tower.PrimaryPart = pivot
	if meshes and RunService:IsServer() and turret:GetAttribute("Source") ~= "mesh" then
		swapTurretMesh(tower)
	end
end

function Field.Build(world: Model, opts: { meshes: boolean? })
	local meshes = opts.meshes ~= false
	local solid = folder(world, "Solid")
	local decor = folder(world, "Decor")
	local ground = Models.Ground.build()
	ground.Parent = solid
	buildCover(solid)
	buildFence(solid)
	buildTrees(solid, decor)
	buildGuides(decor)
	buildDressing(solid, decor)
	buildNests(world)
	buildTower(world, solid, meshes)
	anchor(world, "Bounds", CFrame.new(0, 55, 0), Vector3.new(260, 110, 580))
	anchor(world, "Spectate", CFrame.new(0, 160, 430), Vector3.one * 4)
	folder(world, "Hazards")
	folder(world, "Practice")
end

return Field
