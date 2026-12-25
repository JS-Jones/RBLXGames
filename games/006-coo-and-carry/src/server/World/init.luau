--!strict
--[[
	World: builds everything under workspace.World (owner: world-builder; contract §6, advice.md point 6).

	World.Build(opts?): Model     idempotent (returns the existing workspace.World). Never yields; headless-safe.
		Applies Theme.Lighting.Base, then builds at Layout positions:
		World.Solid (Folder, the raycast set with World.Towns + World.Roost):
			Ground (Persistent: slabs, hills, Windy Hill, Roost terrace, headland), Scarecrow (Persistent),
			CheeseMountain (Persistent: Rindleford's plateau + peak)
		World.Sea (Model, Persistent; PrimaryPart "Water", top at Layout.SeaY; gameplay uses Layout.isSea)
		World.Impostors (Persistent): 5 town discs + landmark silhouettes
		World.Towns.<TownId> (ModelStreamingMode Default; stall/chute/board/bell/pile/spots/houses Atomic)
			(Saucerton: World/Saucerton, Rindleford: World/Rindleford, dressed with their mesh kits by World/North.async)
		World.Roost.Plot<i> (Atomic, 12; Game calls Models.Roost.tier(n) into them: W5)
		World.Intro (Windy Hill props + 3 DashCyan rings "Ring1..3")
		World.Scenery (trees), World.Ribbons + World.Thermals (Persistent, filled in W4), World.PodiumAnchor
		(invisible Part at Crumbsby's podium), World.Spawn (SpawnLocation at Layout.Spawn)
		Attributes: HeroCamera (CFrame, store poster), Parts (number, built part count).
		Pads' perch parts ("Perch") are CanCollide false so a perching bird never snags.
	World.Sky = World/Sky (Sky.Apply(preset))
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Theme = require(Shared:WaitForChild("Theme") :: ModuleScript)
local Layout = require(Shared:WaitForChild("Layout") :: ModuleScript)
local Models = require(Shared:WaitForChild("Models") :: ModuleScript)
local Sky = require(script.Sky)
local Towns = require(script.Towns)
local Dress = require(script.Dress)
local Saucerton = require(script.Saucerton)
local Millwhistle = require(script.Millwhistle)
local North = require(script.North)
local Rindleford = require(script.Rindleford)
local Gullhaven = require(script.Gullhaven)
local Edge = require(script.Edge)

local World = {}
World.Sky = Sky
World.Dress = Dress

local C = Theme.Colors
local V = Vector3.new
local Util = Models.Util

local function folder(name: string, parent: Instance): Folder
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end
local function model(name: string, parent: Instance, mode: Enum.ModelStreamingMode?): Model
	local m = Instance.new("Model")
	m.Name = name
	if mode then
		m.ModelStreamingMode = mode
	end
	m.Parent = parent
	return m
end

local function roost(world: Model)
	-- W5: Gus's Post Office, the lane and Plot1..12 (Models.Roost; meshes swap in via Sky.upgrade -> Roost.upgrade)
	local r = Models.Roost.row()
	r.Parent = world
	return r
end

local function intro(world: Model)
	local m = model("Intro", world)
	local props = Models.Intro.build({ anchored = true })
	props:PivotTo(Layout.Intro.basket)
	props.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	Util.solidAll(props)
	props.Parent = m
	for i, cf in Layout.Intro.rings do
		local ring = Models.Intro.ring({ anchored = true })
		ring.Name = "Ring" .. i
		ring:PivotTo(cf)
		ring.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
		ring.Parent = m
	end
end

function World.Build(_opts: { [string]: any }?): Model
	local existing = workspace:FindFirstChild("World")
	if existing and existing:IsA("Model") and existing:FindFirstChild("Solid") then
		return existing
	end
	if existing then
		existing:Destroy()
	end
	Sky.Apply("Base")
	local world = Instance.new("Model")
	world.Name = "World"
	local solid = folder("Solid", world)
	local ground = Models.Ground.build()
	ground.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	ground.Parent = solid
	local scare = Models.Landmark.scarecrow({ anchored = true })
	scare:PivotTo(Layout.Scarecrow)
	Util.solidAll(scare)
	scare.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	scare.Parent = solid
	local cheese = Models.Landmark.cheeseMountain()
	cheese.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	cheese.Parent = solid
	local sea = Models.Ground.sea()
	sea.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	sea.Parent = world
	Towns.impostors(world)
	local towns = folder("Towns", world)
	Towns.crumbsby(towns)
	Saucerton.build(towns)
	Gullhaven.build(towns)
	Millwhistle.build(towns)
	Rindleford.build(towns)
	roost(world)
	intro(world)
	local scenery = Models.Ground.scenery()
	scenery.Parent = world
	model("Ribbons", world, Enum.ModelStreamingMode.Persistent)
	model("Thermals", world, Enum.ModelStreamingMode.Persistent)
	Sky.build(world) -- W3/W4: Crag, ribbons, Cloud Line, washing lines, recipients (+ mesh upgrade task)
	Edge.build(world) -- the world's edge: meadow ring + outer bay parts (meshes swap in via Edge.async)
	local anchor = Instance.new("Part")
	anchor.Name = "PodiumAnchor"
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = V(4, 1, 4)
	anchor.CFrame = Layout.Towns.Crumbsby.podium
	anchor.Parent = world
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "Spawn"
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Size = V(10, 1, 10)
	spawn.CFrame = Layout.Spawn - V(0, 0.5, 0)
	spawn.Color = C.PostBlue
	spawn.Material = Theme.Materials.Default
	spawn.TopSurface = Enum.SurfaceType.Smooth
	spawn.Parent = world
	-- everything static is anchored
	local n = 0
	for _, d in world:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			n += 1
		end
	end
	world:SetAttribute("Parts", n)
	local hs = Theme.World.HeroShot
	world:SetAttribute("HeroCamera", CFrame.lookAt(hs.Eye, hs.Target))
	world.Parent = workspace
	Dress.async(world) -- loads the mesh kits in a task and swaps Crumbsby's part visuals for meshes
	North.async(world) -- the north towns' kits (Saucerton, ...) the same way
	Gullhaven.async(world) -- Gullhaven's kits (houses, harbour, lighthouse, boat, ground tiles) the same way
	Edge.async(world) -- the edge meshes: hill rings, hazy mountains, bay cliffs and islands
	return world
end

return World
