--!strict
--[[
	World: builds the cake cafe (owner: world-builder). Server only.

	World.Build(): Model     IDEMPOTENT (returns workspace.World if it exists). Makes:
		workspace.World
			Tables (Folder): Table1..Table6 (World/Table.luau: PrimaryPart "Origin" at the top centre, Seat1, Seat2,
			                 Plate1, Plate2; attribute TableId)
			Cafe (Model): the room (World/Cafe.luau)
			SpawnLocation: at the entrance (front, -Z), facing the tables
		Attributes on World: HeroCamera (CFrame, the store thumbnail), PartCount.
		Applies Theme.Lighting.
	World.Tables(): { Model }   the six tables in TableId order (builds the world if needed)
	World.Dress(): boolean      swaps in the Cafe mesh look (Build calls it in the background once the pack loads;
	                            tests may call it after Models.Mesh.load("Cafe")). World attribute Dressed.
	World.ApplyLighting()
]]

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Theme = require(ReplicatedStorage.Shared.Theme)
local Mesh = require(ReplicatedStorage.Shared.Models.Mesh)
local Cafe = require(script.Cafe)
local Table = require(script.Table)

local World = {}

local function ensure(className: string, name: string): Instance
	local e = Lighting:FindFirstChild(name)
	if not e then
		e = Instance.new(className)
		e.Name = name
		e.Parent = Lighting
	end
	return e :: Instance
end

function World.ApplyLighting()
	local L = Theme.Lighting
	for k, v in L.Lighting do
		pcall(function()
			(Lighting :: any)[k] = v
		end)
	end
	local sets = { { "Atmosphere", "Atmosphere", L.Atmosphere }, { "ColorCorrectionEffect", "ColorCorrection", L.ColorCorrection }, { "BloomEffect", "Bloom", L.Bloom } }
	for _, s in sets do
		local inst = ensure(s[1], s[2])
		for k, v in s[3] :: any do
			(inst :: any)[k] = v
		end
	end
end

local function count(root: Instance): number
	local n = 0
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			n += 1
		end
	end
	return n
end

function World.Build(): Model
	local existing = workspace:FindFirstChild("World")
	if existing and existing:IsA("Model") then
		return existing
	end
	local world = Instance.new("Model")
	world.Name = "World"
	Cafe.build(world)
	local tables = Instance.new("Folder")
	tables.Name = "Tables"
	tables.Parent = world
	for i, cf in Cafe.TableSpots do
		Table.build(i, cf, tables)
	end
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "SpawnLocation"
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Size = Vector3.new(10, 0.4, 6)
	spawn.CFrame = CFrame.lookAt(Vector3.new(0, 0.2, Cafe.Room.MinZ + 8), Vector3.new(0, 0.2, 0))
	spawn.Color = Theme.Colors.CakePink
	spawn.Material = Enum.Material.SmoothPlastic
	spawn.TopSurface = Enum.SurfaceType.Smooth
	spawn.Parent = world
	local hero = Cafe.TableSpots[2].Position
	world:SetAttribute("HeroCamera", CFrame.lookAt(hero + Vector3.new(-16, 13, -26), hero + Vector3.new(0, 0, 2)))
	world:SetAttribute("PartCount", count(world))
	World.ApplyLighting()
	world.Parent = workspace
	-- meshes load in the background (Models.Mesh); dress the tables and the cafe when the Cafe pack is ready
	task.spawn(function()
		if Mesh.load("Cafe") and world.Parent then
			World.Dress()
		end
	end)
	return world
end

function World.Dress(): boolean
	local w = workspace:FindFirstChild("World")
	if not w or not Mesh.ready("Cafe") then
		return false
	end
	local ok = true
	for _, t in (w :: any).Tables:GetChildren() do
		ok = Table.dress(t) and ok
	end
	local cafe = w:FindFirstChild("Cafe")
	if cafe then
		Cafe.dress(cafe :: Model)
	end
	w:SetAttribute("PartCount", count(w))
	w:SetAttribute("Dressed", ok)
	return ok
end

function World.Tables(): { Model }
	local w = World.Build()
	local out = {}
	for i = 1, #Cafe.TableSpots do
		out[i] = (w :: any).Tables["Table" .. i]
	end
	return out
end

return World
