--!strict
--[[
	Models/China: part-built looks for the small props (no meshes): Teacup, Saucer, CakeStand, Basket.
	China.Kinds: { string }                                   the prop kinds this file dresses
	China.Skin(kind: string, pivot: CFrame): Model            a visual-only model at the prop's pivot (base centre);
	                                                        Sim/Looks welds it on and hides the plain parts
]]
local China = {}

local rgb = Color3.fromRGB
local CREAM, BLUE, GOLD, TEA = rgb(244, 240, 228), rgb(74, 112, 170), rgb(206, 164, 84), rgb(128, 74, 36)
local GLASS = rgb(206, 232, 238)
local WICKER, WICKER_DARK, NAVY = rgb(196, 148, 88), rgb(150, 104, 58), rgb(40, 58, 104)
local UP = CFrame.Angles(0, 0, math.rad(90))

China.Kinds = { "Teacup", "Saucer", "CakeStand", "Basket" }

local function add(m: Model, pv: CFrame, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, shape: Enum.PartType?, transparency: number?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = shape or Enum.PartType.Block
	p.Size = size
	p.CFrame = pv * cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Transparency = transparency or 0
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = m
	if not m.PrimaryPart then
		m.PrimaryPart = p
	end
	return p
end

-- a flat round slice: diameter d, height h, its underside at y
local function disc(m: Model, pv: CFrame, name: string, d: number, h: number, y: number, color: Color3, material: Enum.Material?, transparency: number?)
	add(m, pv, name, Vector3.new(h, d, d), CFrame.new(0, y + h / 2, 0) * UP, color, material, Enum.PartType.Cylinder, transparency)
end

local build: { [string]: (Model, CFrame) -> () } = {}

build.Teacup = function(m, pv)
	disc(m, pv, "Foot", 0.36, 0.06, 0, CREAM)
	disc(m, pv, "Bowl1", 0.44, 0.1, 0.05, CREAM)
	disc(m, pv, "Bowl2", 0.56, 0.12, 0.14, CREAM)
	disc(m, pv, "Band", 0.625, 0.12, 0.25, BLUE)
	disc(m, pv, "Bowl3", 0.66, 0.2, 0.36, CREAM)
	disc(m, pv, "Gilt", 0.7, 0.05, 0.55, GOLD)
	disc(m, pv, "Tea", 0.58, 0.02, 0.595, TEA)
	-- a round handle in five short pieces
	for i = -2, 2 do
		local a = math.rad(i * 38)
		add(m, pv, "Handle", Vector3.new(0.07, 0.14, 0.08), CFrame.new(0.32 + math.cos(a) * 0.17, 0.36 + math.sin(a) * 0.17, 0) * CFrame.Angles(0, 0, a), CREAM)
	end
end

build.Saucer = function(m, pv)
	disc(m, pv, "Foot", 0.5, 0.05, 0, CREAM)
	disc(m, pv, "Dish", 0.86, 0.05, 0.04, CREAM)
	disc(m, pv, "Rim", 1.02, 0.04, 0.08, BLUE)
	disc(m, pv, "Well", 0.84, 0.03, 0.1, CREAM)
end

build.CakeStand = function(m, pv)
	local root = (require(game:GetService("ReplicatedStorage").Shared.Config) :: any).StandH :: number
	local G = Enum.Material.Glass
	disc(m, pv, "Foot", 1.24, 0.08, 0, GLASS, G, 0.15)
	disc(m, pv, "Foot2", 0.8, 0.08, 0.08, GLASS, G, 0.15)
	disc(m, pv, "Foot3", 0.42, 0.1, 0.16, GLASS, G, 0.15)
	disc(m, pv, "Stem", 0.2, root - 0.42, 0.24, GLASS, G, 0.15)
	add(m, pv, "Knop", Vector3.one * 0.42, CFrame.new(0, root * 0.52, 0), GLASS, G, Enum.PartType.Ball, 0.1)
	disc(m, pv, "Collar", 0.6, 0.1, root - 0.22, GLASS, G, 0.15)
	disc(m, pv, "Dish", 2.0, 0.1, root - 0.12, GLASS, G, 0.15)
	-- scalloped edge
	for i = 0, 15 do
		local a = i * math.pi / 8
		add(m, pv, "Scallop", Vector3.one * 0.2, CFrame.new(math.cos(a) * 1.0, root - 0.08, math.sin(a) * 1.0), GLASS, G, Enum.PartType.Ball, 0.1)
	end
end

build.Basket = function(m, pv)
	local W = Enum.Material.Wood
	add(m, pv, "Base", Vector3.new(2.3, 0.18, 1.6), CFrame.new(0, 0.1, 0), WICKER_DARK, W)
	-- woven sides: staggered bands, front and back low enough to see the cake
	for row = 0, 2 do
		local y = 0.16 + row * 0.17
		local tone = if row % 2 == 0 then WICKER else WICKER_DARK
		for _, sx in { -1, 1 } do
			add(m, pv, "Weave", Vector3.new(0.16, 0.16, 1.66), CFrame.new(sx * 1.13, y, 0), tone, W)
		end
		add(m, pv, "Weave", Vector3.new(2.3, 0.16, 0.1), CFrame.new(0, y, -0.8), tone, W)
	end
	for i = -5, 5 do
		add(m, pv, "Stitch", Vector3.new(0.13, 0.2, 0.06), CFrame.new(i * 0.21, 0.12, 0.81), if i % 2 == 0 then WICKER else WICKER_DARK, W)
	end
	for _, sx in { -1, 1 } do
		add(m, pv, "Edge", Vector3.new(1.74, 0.2, 0.2), CFrame.new(sx * 1.13, 0.7, 0) * CFrame.Angles(0, math.rad(90), 0), WICKER, W, Enum.PartType.Cylinder)
		add(m, pv, "Post", Vector3.new(2.15, 0.14, 0.14), CFrame.new(sx * 1.13, 1.72, -0.9) * UP, WICKER_DARK, W, Enum.PartType.Cylinder)
		-- a navy ribbon tied round each post
		add(m, pv, "Ribbon", Vector3.new(0.24, 0.2, 0.24), CFrame.new(sx * 1.13, 1.0, -0.9), NAVY, Enum.Material.Fabric)
	end
	add(m, pv, "Bar", Vector3.new(2.5, 0.18, 0.18), CFrame.new(0, 2.8, -0.9), WICKER_DARK, W, Enum.PartType.Cylinder)
end

function China.Skin(kind: string, pivot: CFrame): Model
	local m = Instance.new("Model")
	m.Name = kind .. "Skin"
	build[kind](m, pivot)
	for _, p in m:GetChildren() do
		if p:IsA("BasePart") then
			p.Massless = true
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
		end
	end
	return m
end

return China
