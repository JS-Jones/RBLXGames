--!strict
--[[
	Game/Blockout: a grey-box den with EXACTLY the contract 6.1 anchors, used only when the world-builder's
	World.Build() is not in the place yet (headless smoke tests during parallel builds). Coordinates from style.md
	(den origin = den floor centre at Blockout.Origin). Never used once ServerScriptService.Server.World exists.

	Blockout.build(): Model   idempotent; returns workspace.World
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Blockout = {}

Blockout.Origin = Vector3.new(0, 0, 400)

type Rect = { x0: number, x1: number, z0: number, z1: number }

local function part(parent: Instance, name: string, size: Vector3, pos: Vector3, props: { [string]: any }?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.Position = pos
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Color = Color3.fromRGB(196, 140, 84)
	if props then
		for k, v in props do
			(p :: any)[k] = v
		end
	end
	p.Parent = parent
	return p
end

local function hidden(parent: Instance, name: string, size: Vector3, pos: Vector3): Part
	return part(parent, name, size, pos, { Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
end

function Blockout.build(): Instance
	local existing = workspace:FindFirstChild("World")
	if existing and existing:FindFirstChild("Den") then
		return existing
	end
	local world = existing or Instance.new("Model")
	world.Name = "World"
	world.Parent = workspace
	local O = Blockout.Origin
	local function at(x: number, y: number, z: number): Vector3
		return O + Vector3.new(x, y, z)
	end

	-- the lobby (kit)
	if not world:FindFirstChild("KitLobby") then
		pcall(function()
			local Lobby = require(ReplicatedStorage.Lib.Kit.World.Lobby) :: any
			Lobby.Build(world)
		end)
	end

	local den = Instance.new("Model")
	den.Name = "Den"
	den.Parent = world
	local solid = Instance.new("Folder")
	solid.Name = "Solid"
	solid.Parent = den
	part(den, "Floor", Vector3.new(150, 1, 110), at(0, -0.5, 0), { Color = Color3.fromRGB(196, 140, 84), Material = Enum.Material.WoodPlanks })
	part(den, "Ceiling", Vector3.new(150, 1, 110), at(0, 60.5, 0), { Transparency = 1 })

	local obstacles: { Rect } = {}
	local function block(name: string, x0: number, x1: number, z0: number, z1: number, y0: number, y1: number)
		part(solid, name, Vector3.new(x1 - x0, y1 - y0, z1 - z0), at((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), {
			Color = Color3.fromRGB(110, 48, 34),
		})
		table.insert(obstacles, { x0 = x0, x1 = x1, z0 = z0, z1 = z1 })
	end
	-- walls
	block("WallN", -76, 76, -57, -55, 0, 60)
	block("WallS", -76, 76, 55, 57, 0, 60)
	block("WallW", -77, -75, -55, 55, 0, 60)
	block("WallE", 75, 77, -55, 55, 0, 60)
	-- furniture (skirts at 3.6 so Small players pass under; the ottoman and hearth are solid to the floor)
	block("Sofa", -47.5, -32.5, -13, 23, 3.6, 14)
	block("ArmchairA", -48, -32, -49.5, -34.5, 3.6, 15)
	block("ArmchairB", -24, -8, -49.5, -34.5, 3.6, 15)
	block("Ottoman", 2, 14, -8, 4, 0, 6)
	block("Fireplace", -28, 8, 49, 55, 0, 28)
	block("TvCabinet", 67, 75, -25, 5, 0, 26)

	-- gap volumes (under the skirts)
	local gaps = Instance.new("Folder")
	gaps.Name = "Gaps"
	gaps.Parent = den
	local g1 = hidden(gaps, "Sofa", Vector3.new(15, 3.6, 36), at(-40, 1.8, 5))
	g1:SetAttribute("MaxSize", "Small")
	local g2 = hidden(gaps, "ArmchairA", Vector3.new(16, 3.6, 15), at(-40, 1.8, -42))
	g2:SetAttribute("MaxSize", "Small")
	local g3 = hidden(gaps, "ArmchairB", Vector3.new(16, 3.6, 15), at(-16, 1.8, -42))
	g3:SetAttribute("MaxSize", "Small")

	-- anchors
	local spawn = hidden(den, "DenSpawn", Vector3.new(1, 1, 1), at(60, 0.5, -10))
	spawn.CFrame = CFrame.lookAt(spawn.Position, spawn.Position + Vector3.new(-1, 0, 0))
	local start = hidden(den, "NozzleStart", Vector3.new(1, 1, 1), at(-60, 0.5, 5))
	start.CFrame = CFrame.lookAt(start.Position, start.Position + Vector3.new(1, 0, 0))
	hidden(den, "Bounds", Vector3.new(148, 60, 108), at(0, 30, 0))
	hidden(den, "NozzleRoot", Vector3.new(6, 7, 15), at(-60, 0, 5))

	-- glove 1
	local gloves = Instance.new("Folder")
	gloves.Name = "Gloves"
	gloves.Parent = den
	local g = Instance.new("Model")
	g.Name = "Glove1"
	g:SetAttribute("Gate", "")
	g.Parent = gloves
	part(g, "Zone", Vector3.new(12, 0.2, 12), at(-10, 0.1, 27), { CanCollide = false, CanQuery = false, Color = Color3.fromRGB(255, 196, 56), Transparency = 0.5 })
	part(g, "Spring", Vector3.new(6, 4, 6), at(-10, 2, 40), { CanCollide = false, CanQuery = false, Color = Color3.fromRGB(255, 196, 56) })
	local crank = Instance.new("Model")
	crank.Name = "Crank"
	crank.Parent = g
	part(crank, "CrankPoint", Vector3.new(1.5, 4, 1.5), at(14, 2, 46), { CanCollide = false, CanQuery = false, Color = Color3.fromRGB(214, 160, 70) })

	-- popcorn spots (style.md list; Trophy Room spot is M2)
	local spots = Instance.new("Folder")
	spots.Name = "PopcornSpots"
	spots.Parent = den
	local list = {
		{ 8, 6, -2, "" },
		{ 25, 0, -15, "" },
		{ -20, 0, 25, "" },
		{ 40, 0, 30, "" },
		{ -68, 0, -30, "" },
		{ -58, 0, -38, "" },
		{ 25, 0, 45, "" },
		{ -40, 0, 5, "Small" },
		{ -16, 0, -42, "Small" },
	}
	for i, s in list do
		local p = hidden(spots, string.format("Spot%02d", i), Vector3.new(1, 1, 1), at(s[1], s[2] + 0.5, s[3]))
		p:SetAttribute("Gate", s[4])
	end

	-- nav nodes: a 10-stud grid kept >= 7 studs from every obstacle, linked to clear 8-neighbours
	local nav = Instance.new("Folder")
	nav.Name = "Nav"
	nav.Parent = den
	local function clearance(x: number, z: number): number
		local best = math.huge
		for _, r in obstacles do
			local dx = math.max(r.x0 - x, 0, x - r.x1)
			local dz = math.max(r.z0 - z, 0, z - r.z1)
			best = math.min(best, math.sqrt(dx * dx + dz * dz))
		end
		return best
	end
	local grid: { [string]: string } = {}
	local made: { { name: string, x: number, z: number } } = {}
	local n = 0
	for x = -65, 65, 10 do
		for z = -45, 45, 10 do
			if clearance(x, z) >= 7 then
				n += 1
				local name = string.format("N%02d", n)
				grid[x .. "," .. z] = name
				table.insert(made, { name = name, x = x, z = z })
				hidden(nav, name, Vector3.new(1, 1, 1), at(x, 0.5, z))
			end
		end
	end
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Include
	rp.FilterDescendantsInstances = { solid }
	for _, m in made do
		local links = {}
		for dx = -10, 10, 10 do
			for dz = -10, 10, 10 do
				local other = grid[(m.x + dx) .. "," .. (m.z + dz)]
				if other and other ~= m.name then
					local from = at(m.x, 4.6, m.z)
					local hit = workspace:Spherecast(from, 4.5, Vector3.new(dx, 0, dz), rp)
					if not hit then
						table.insert(links, other)
					end
				end
			end
		end
		local node = nav:FindFirstChild(m.name) :: BasePart
		node:SetAttribute("Links", table.concat(links, ","))
		-- patrol: the outer ring, ordered by angle
		local r = math.sqrt(m.x * m.x + m.z * m.z)
		if r >= 35 then
			node:SetAttribute("Patrol", math.floor((math.atan2(m.z, m.x) + math.pi) * 100))
		end
	end
	return world
end

return Blockout
