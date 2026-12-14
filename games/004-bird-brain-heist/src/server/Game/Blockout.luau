--!strict
--[[
	Game/Blockout: the grey-box stand-in for World.Build() with every M1 anchor (contract §8). Used only when the
	world-builder's World is missing or lacks anchors; it fills the MISSING anchors into an existing World, so a
	half-built World never ends up doubled. Colours/materials from Theme tokens.

	Blockout.missing(world): { string }    anchor paths the world lacks (empty = complete)
	Blockout.ensure(world?): Instance       workspace.World with every anchor present
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Theme = require(ReplicatedStorage.Shared.Theme)

local Blockout = {}

local CORE = {
	"Solid",
	"Bounds",
	"Nests.Start",
	"Nests.Goal",
	"Nests.Start.Spawns",
	"Nests.Start.Gate",
	"Tower.Pivot",
	"Tower.Cab",
	"Spectate",
	"Lobby.Spawn",
}

local function find(root: Instance, path: string): Instance?
	local cur: Instance? = root
	for name in string.gmatch(path, "[^%.]+") do
		cur = cur and cur:FindFirstChild(name)
	end
	return cur
end

function Blockout.missing(world: Instance?): { string }
	local out = {}
	for _, p in CORE do
		if not world or not find(world, p) then
			table.insert(out, p)
		end
	end
	return out
end

local function folder(parent: Instance, name: string, class: string?): Instance
	local f = parent:FindFirstChild(name)
	if not f then
		f = Instance.new(class or "Folder")
		f.Name = name
		f.Parent = parent
	end
	return f :: Instance
end

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3?, opts: { [string]: any }?): Part
	local o = opts or {}
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Shape = o.shape or Enum.PartType.Block
	p.Material = o.material or Theme.Materials.Default
	if color then
		p.Color = color
	else
		p.Transparency = 1
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
	end
	if o.transparency then
		p.Transparency = o.transparency
	end
	if o.ghost then
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
	end
	p.Parent = parent
	return p
end

function Blockout.ensure(existing: Instance?): Instance
	local C = Theme.Colors
	local world = existing or workspace:FindFirstChild("World")
	if not world then
		local m = Instance.new("Model")
		m.Name = "World"
		m.Parent = workspace
		world = m
	end
	local w = world :: Instance
	local fmin, fmax = Config.Field.Min, Config.Field.Max
	local size = fmax - fmin
	local center = (fmin + fmax) / 2
	if not find(w, "Solid") then
		local solid = folder(w, "Solid")
		part(solid, "Ground", Vector3.new(size.X + 80, 4, size.Z + 200), CFrame.new(center.X, -2, center.Z + 40), C.Grass, { material = Theme.Materials.Grass })
		part(solid, "TowerShaft", Vector3.new(34, 10, 10), CFrame.new(0, 17, 0) * CFrame.Angles(0, 0, math.rad(90)), C.ArmyOlive, { shape = Enum.PartType.Cylinder, material = Theme.Materials.Metal })
		-- a few cover blocks in the three lanes (gaps >= 18, nothing within 40 of the tower or 30 of a nest)
		for _, x in Theme.Field.LaneX do
			for _, z in { -190, -110, 110, 190 } do
				local zz = z + (if x == 0 then 30 else 0)
				part(solid, "Cover", Vector3.new(20, 16, 14), CFrame.new(x, 8, zz), C.ArmyOlive, { material = Theme.Materials.Concrete })
			end
		end
		-- the lobby balcony deck
		part(solid, "Balcony", Vector3.new(60, 2, 30), CFrame.new(Config.Field.LobbyCenter - Vector3.new(0, 1, 0)), C.Tarmac, { material = Theme.Materials.Concrete })
	end
	if not find(w, "Bounds") then
		part(w, "Bounds", size, CFrame.new(center), nil)
	end
	local nests = folder(w, "Nests")
	for _, key in { "Start", "Goal" } do
		if not nests:FindFirstChild(key) then
			local z = if key == "Start" then Config.Field.StartZ else Config.Field.GoalZ
			local r = Config.Field.NestRadius
			part(nests, key, Vector3.new(r * 2, r * 2, r * 2), CFrame.new(0, 0, z), Theme.Nest.Dome, {
				shape = Enum.PartType.Ball,
				material = Theme.Nest.DomeMaterial,
				transparency = Theme.Nest.DomeTransparency,
				ghost = true,
			})
		end
	end
	local start = nests:FindFirstChild("Start") :: BasePart
	if not start:FindFirstChild("Spawns") then
		local sp = folder(start, "Spawns")
		for k = 1, 20 do
			local a = (k - 1) / 20 * math.pi * 2
			local rr = if k % 2 == 0 then 8 else 14
			part(sp, "Spawn" .. k, Vector3.new(1, 1, 1), CFrame.new(start.Position + Vector3.new(math.cos(a) * rr, 4 + (k % 3) * 2, math.sin(a) * rr)), nil)
		end
	end
	if not start:FindFirstChild("Gate") then
		local gate = Instance.new("Model")
		gate.Name = "Gate"
		local g = part(gate, "Wall", Vector3.new(30, 20, 1), CFrame.new(start.Position + Vector3.new(0, 10, -Config.Field.NestRadius + 2)), Theme.Nest.Gate.Color, {
			material = Theme.Nest.Gate.Material,
			transparency = Theme.Nest.Gate.Transparency,
			ghost = true,
		})
		gate.PrimaryPart = g
		gate.Parent = start
	end
	local tower = folder(w, "Tower", "Model")
	if not tower:FindFirstChild("Pivot") then
		part(tower, "Pivot", Vector3.new(2, 2, 2), CFrame.new(Config.Field.TowerPivot), nil)
	end
	if not tower:FindFirstChild("Cab") then
		part(tower, "Cab", Vector3.new(2, 2, 2), CFrame.new(Config.Field.TowerPivot - Vector3.new(0, 6, 0)), nil)
	end
	if not w:FindFirstChild("Spectate") then
		part(w, "Spectate", Vector3.new(2, 2, 2), CFrame.new(0, 300, 0), nil)
	end
	local lobby = folder(w, "Lobby", "Model")
	if not lobby:FindFirstChild("Spawn") then
		part(lobby, "Spawn", Vector3.new(6, 1, 6), CFrame.new(Config.Field.LobbyCenter + Vector3.new(0, 0.5, 0)), nil)
	end
	if not lobby:FindFirstChild("PodiumAnchor") and not workspace:FindFirstChild("PodiumAnchor", true) then
		part(lobby, "PodiumAnchor", Vector3.new(2, 1, 2), CFrame.new(Config.Field.LobbyCenter + Vector3.new(20, 0.5, 0)) * CFrame.Angles(0, math.pi, 0), nil)
	end
	return w
end

return Blockout
