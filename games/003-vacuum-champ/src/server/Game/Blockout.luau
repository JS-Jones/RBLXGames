--!strict
--[[
	Game/Blockout: a grey-box den with EXACTLY the contract v2 §6.1 anchors, used only when the world-builder's
	World.Build() is missing or doesn't have the v2 anchors yet (headless tests during parallel builds).
	Den origin (0, 0, 0) = the floor centre; north = -Z; the Corner is the east strip x 58..75.

	Blockout.build(): Instance   idempotent; returns workspace.World
	Blockout.hasAnchors(world): boolean   Den.Ring, Den.BossStart, Den.Corner.Zone exist
]]
local Blockout = {}

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, props: { [string]: any }?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Color = Color3.fromRGB(150, 110, 80)
	if props then
		for k, v in props do
			(p :: any)[k] = v
		end
	end
	p.Parent = parent
	return p
end

local HIDDEN = { Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false }

function Blockout.hasAnchors(world: Instance?): boolean
	local den = world and world:FindFirstChild("Den")
	local corner = den and den:FindFirstChild("Corner")
	return den ~= nil
		and den:FindFirstChild("Ring") ~= nil
		and den:FindFirstChild("BossStart") ~= nil
		and corner ~= nil
		and corner:FindFirstChild("Zone") ~= nil
end

function Blockout.build(): Instance
	local existing = workspace:FindFirstChild("World")
	if existing and Blockout.hasAnchors(existing) then
		return existing
	end
	if existing then
		existing:Destroy()
	end
	local world = Instance.new("Model")
	world.Name = "World"
	world:SetAttribute("Blockout", true)
	world.Parent = workspace
	local den = Instance.new("Model")
	den.Name = "Den"
	den.Parent = world
	local solid = Instance.new("Folder")
	solid.Name = "Solid"
	solid.Parent = den
	part(den, "Floor", Vector3.new(150, 1, 110), CFrame.new(0, -0.5, 0), { Material = Enum.Material.WoodPlanks })
	part(solid, "WallN", Vector3.new(154, 60, 2), CFrame.new(0, 30, -56))
	part(solid, "WallS", Vector3.new(154, 60, 2), CFrame.new(0, 30, 56))
	part(solid, "WallW", Vector3.new(2, 60, 110), CFrame.new(-76, 30, 0))
	part(solid, "WallE", Vector3.new(2, 60, 110), CFrame.new(76, 30, 0))
	part(den, "Ring", Vector3.new(112, 1, 84), CFrame.new(0, 0.5, 0), HIDDEN)
	part(den, "BossStart", Vector3.new(2, 1, 2), CFrame.lookAt(Vector3.new(-40, 0.5, 0), Vector3.new(0, 0.5, 0)), HIDDEN)
	part(den, "BossRoot", Vector3.new(15, 20, 26), CFrame.new(-40, 0, 0), HIDDEN)
	local corner = Instance.new("Model")
	corner.Name = "Corner"
	corner.Parent = den
	part(corner, "Zone", Vector3.new(17, 30, 110), CFrame.new(66.5, 15, 0), HIDDEN)
	part(corner, "Spawn", Vector3.new(4, 1, 4), CFrame.lookAt(Vector3.new(66, 0.5, 0), Vector3.new(0, 0.5, 0)), HIDDEN)
	local spots = Instance.new("Folder")
	spots.Name = "RespawnSpots"
	spots.Parent = corner
	for i = 1, 8 do
		local z = -21 + (i - 1) * 6
		part(spots, "Spot" .. i, Vector3.new(2, 1, 2), CFrame.lookAt(Vector3.new(68, 0.5, z), Vector3.new(0, 0.5, z)), HIDDEN)
	end
	part(corner, "PodiumAnchor", Vector3.new(2, 1, 2), CFrame.lookAt(Vector3.new(70, 0.5, -36), Vector3.new(0, 0.5, -36)), HIDDEN)
	return world
end

return Blockout
