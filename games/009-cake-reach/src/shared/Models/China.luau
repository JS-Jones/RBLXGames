--!strict
--[[
	Models/China: part-built looks for the small props (no meshes): Teacup, Saucer, CakeStand, Basket, Cat, Train, Phone, Handset, Kettle, Parcel, Book, BellRing.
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

China.Kinds = { "Teacup", "Saucer", "CakeStand", "Basket", "Cat", "Train", "Phone", "Handset", "Kettle", "Parcel", "Book", "BellRing" }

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

build.Cat = function(m, pv)
	local F = Enum.Material.Fabric
	local GINGER, DARK, PALE, NOSE = rgb(222, 142, 70), rgb(178, 98, 44), rgb(250, 226, 192), rgb(120, 66, 52)
	local ball = Enum.PartType.Ball
	-- a curled loaf: three overlapping balls, a pale chest, stripes over the back
	add(m, pv, "Body", Vector3.one * 0.98, CFrame.new(-0.1, 0.48, 0), GINGER, F, ball)
	add(m, pv, "Rump", Vector3.one * 1.0, CFrame.new(-0.6, 0.5, 0), GINGER, F, ball)
	add(m, pv, "Side", Vector3.one * 0.86, CFrame.new(-0.35, 0.43, 0.42), GINGER, F, ball)
	add(m, pv, "Shoulder", Vector3.one * 0.84, CFrame.new(0.42, 0.42, 0.1), GINGER, F, ball)
	add(m, pv, "Chest", Vector3.one * 0.5, CFrame.new(0.75, 0.26, 0.28), PALE, F, ball)
	for i, x in { -0.85, -0.55, -0.25 } do
		add(m, pv, "Stripe", Vector3.new(0.1, 1.03 - math.abs(i - 2) * 0.06, 1.03 - math.abs(i - 2) * 0.06), CFrame.new(x, 0.49, 0), DARK, F, Enum.PartType.Cylinder)
	end
	-- the head, turned to the camera, asleep
	add(m, pv, "Head", Vector3.one * 0.86, CFrame.new(0.98, 0.5, 0.12), GINGER, F, ball)
	add(m, pv, "Muzzle", Vector3.one * 0.38, CFrame.new(1.1, 0.38, 0.45), PALE, F, ball)
	add(m, pv, "Nose", Vector3.one * 0.09, CFrame.new(1.13, 0.47, 0.63), NOSE, nil, ball)
	for _, sx in { -1, 1 } do
		add(m, pv, "Ear", Vector3.new(0.24, 0.24, 0.1), CFrame.new(0.98 + sx * 0.25, 0.86, 0.14) * CFrame.Angles(0, 0, math.rad(45 + sx * 12)), DARK, F)
		add(m, pv, "Eye", Vector3.new(0.17, 0.035, 0.04), CFrame.new(1.05 + sx * 0.18, 0.58, 0.5) * CFrame.Angles(0, math.rad(sx * 14), math.rad(sx * -14)), NOSE)
		add(m, pv, "Paw", Vector3.one * 0.26, CFrame.new(0.85 + sx * 0.16, 0.13, 0.55), PALE, F, ball)
	end
	-- the tail wrapped along the front
	for i = 0, 6 do
		local a = math.rad(200 - i * 20)
		add(m, pv, "Tail", Vector3.one * (0.26 - i * 0.012), CFrame.new(-0.2 + math.cos(a) * 0.95, 0.14, 0.2 + math.abs(math.sin(a)) * 0.58), if i % 2 == 0 then GINGER else DARK, F, ball)
	end
end

build.Train = function(m, pv)
	local W, M = Enum.Material.Wood, Enum.Material.Metal
	local RED, CREAMY, DARK = rgb(168, 48, 42), rgb(240, 222, 184), rgb(70, 46, 34)
	local cyl, ball = Enum.PartType.Cylinder, Enum.PartType.Ball
	-- the wagon: navy planks, cream trim, birthday bunting on the side
	add(m, pv, "Deck", Vector3.new(2.2, 0.28, 1.6), CFrame.new(0, 0.55, 0), NAVY, W)
	for _, sx in { -1, 1 } do
		add(m, pv, "End", Vector3.new(0.14, 0.32, 1.6), CFrame.new(sx * 1.04, 0.8, 0), CREAMY, W)
	end
	for i = -3, 3 do
		local tone = if i % 3 == 0 then GOLD elseif i % 2 == 0 then CREAMY else rgb(96, 150, 140)
		add(m, pv, "Flag", Vector3.new(0.19, 0.19, 0.03), CFrame.new(i * 0.3, 0.56, 0.82) * CFrame.Angles(0, 0, math.rad(45)), tone, Enum.Material.Fabric)
	end
	-- the engine
	add(m, pv, "Boiler", Vector3.new(1.1, 0.72, 0.72), CFrame.new(-2.2, 0.8, 0), RED, W, cyl)
	add(m, pv, "Cab", Vector3.new(0.5, 0.9, 0.95), CFrame.new(-1.58, 0.88, 0), RED, W)
	add(m, pv, "Window", Vector3.new(0.26, 0.28, 0.98), CFrame.new(-1.58, 1.05, 0), CREAMY, W)
	add(m, pv, "Roof", Vector3.new(0.66, 0.08, 1.08), CFrame.new(-1.58, 1.36, 0), NAVY, W)
	add(m, pv, "Band", Vector3.new(0.08, 0.77, 0.77), CFrame.new(-2.3, 0.8, 0), GOLD, M, cyl)
	add(m, pv, "Smokebox", Vector3.new(0.12, 0.8, 0.8), CFrame.new(-2.76, 0.8, 0), DARK, W, cyl)
	add(m, pv, "Funnel", Vector3.new(0.42, 0.22, 0.22), CFrame.new(-2.5, 1.22, 0) * UP, DARK, W, cyl)
	add(m, pv, "Dome", Vector3.one * 0.26, CFrame.new(-2.02, 1.17, 0), GOLD, M, ball)
	add(m, pv, "Key", Vector3.new(0.08, 0.34, 0.34), CFrame.new(-1.95, 0.8, 0.42) * CFrame.Angles(0, math.rad(90), 0), GOLD, M, cyl)
	add(m, pv, "Chassis", Vector3.new(3.5, 0.14, 0.9), CFrame.new(-0.9, 0.36, 0), DARK, W)
	for _, x in { -2.45, -1.75, -0.7, 0.7 } do
		for _, sz in { -1, 1 } do
			add(m, pv, "Tyre", Vector3.new(0.14, 0.46, 0.46), CFrame.new(x, 0.25, sz * 0.62) * CFrame.Angles(0, math.rad(90), 0), CREAMY, W, cyl)
			add(m, pv, "Hub", Vector3.new(0.18, 0.18, 0.18), CFrame.new(x, 0.25, sz * 0.62) * CFrame.Angles(0, math.rad(90), 0), GOLD, M, cyl)
		end
	end
end

local PHONE, PHONE_DARK = rgb(184, 42, 46), rgb(128, 26, 32)

build.Phone = function(m, pv)
	-- a stepped base, a brass dial facing the room, a cradle
	add(m, pv, "Foot", Vector3.new(1.34, 0.14, 1.12), CFrame.new(0, 0.07, 0), PHONE_DARK)
	add(m, pv, "Body", Vector3.new(1.16, 0.26, 0.94), CFrame.new(0, 0.27, 0), PHONE)
	add(m, pv, "Top", Vector3.new(0.8, 0.1, 0.7), CFrame.new(0, 0.44, 0), PHONE)
	add(m, pv, "Dial", Vector3.new(0.08, 0.46, 0.46), CFrame.new(0, 0.29, 0.5) * CFrame.Angles(0, math.rad(90), 0), GOLD, Enum.Material.Metal, Enum.PartType.Cylinder)
	add(m, pv, "Card", Vector3.new(0.1, 0.2, 0.2), CFrame.new(0, 0.29, 0.51) * CFrame.Angles(0, math.rad(90), 0), CREAM, nil, Enum.PartType.Cylinder)
	for i = 0, 7 do
		local a = math.rad(i * 40 - 60)
		add(m, pv, "Hole", Vector3.one * 0.08, CFrame.new(math.cos(a) * 0.16, 0.29 + math.sin(a) * 0.16, 0.54), PHONE_DARK, nil, Enum.PartType.Ball)
	end
	for _, sx in { -1, 1 } do
		add(m, pv, "Cradle", Vector3.new(0.1, 0.12, 0.5), CFrame.new(sx * 0.36, 0.5, 0), GOLD, Enum.Material.Metal)
	end
end

build.Handset = function(m, pv)
	add(m, pv, "Grip", Vector3.new(1.1, 0.2, 0.22), CFrame.new(0, 0.24, 0), PHONE, nil, Enum.PartType.Cylinder)
	for _, sx in { -1, 1 } do
		add(m, pv, "Cup", Vector3.new(0.22, 0.38, 0.38), CFrame.new(sx * 0.57, 0.14, 0) * UP, PHONE, nil, Enum.PartType.Cylinder)
		add(m, pv, "Ring", Vector3.new(0.05, 0.4, 0.4), CFrame.new(sx * 0.57, 0.05, 0) * UP, GOLD, Enum.Material.Metal, Enum.PartType.Cylinder)
	end
end

build.Kettle = function(m, pv)
	local RED, DARK, STEEL = rgb(172, 62, 48), rgb(58, 60, 68), rgb(206, 208, 204)
	local cyl, ball = Enum.PartType.Cylinder, Enum.PartType.Ball
	add(m, pv, "Warmer", Vector3.new(1.9, 0.34, 1.5), CFrame.new(0, 0.17, 0), DARK)
	disc(m, pv, "Plate", 1.3, 0.08, 0.34, STEEL, Enum.Material.Metal)
	disc(m, pv, "Belly1", 1.24, 0.34, 0.42, RED)
	disc(m, pv, "Belly2", 1.34, 0.36, 0.72, RED)
	disc(m, pv, "Shoulder", 1.1, 0.24, 1.06, RED)
	disc(m, pv, "Lid", 0.66, 0.12, 1.3, rgb(140, 46, 36))
	add(m, pv, "Knob", Vector3.one * 0.2, CFrame.new(0, 1.5, 0), GOLD, Enum.Material.Metal, ball)
	add(m, pv, "Spout", Vector3.new(0.62, 0.26, 0.26), CFrame.new(-0.78, 1.02, 0) * CFrame.Angles(0, 0, math.rad(-38)), RED, nil, cyl)
	for _, sx in { -1, 1 } do
		add(m, pv, "Arm", Vector3.new(0.08, 0.5, 0.1), CFrame.new(sx * 0.42, 1.5, 0) * CFrame.Angles(0, 0, math.rad(sx * 16)), DARK)
	end
	add(m, pv, "Handle", Vector3.new(0.84, 0.13, 0.16), CFrame.new(0, 1.76, 0), DARK, nil, cyl)
	-- the switch: a big brass paddle on a cream plate
	add(m, pv, "SwitchPlate", Vector3.new(0.1, 0.56, 0.8), CFrame.new(0.97, 0.4, 0), CREAM)
	add(m, pv, "Paddle", Vector3.new(0.24, 0.3, 0.46), CFrame.new(1.12, 0.5, 0) * CFrame.Angles(0, 0, math.rad(18)), GOLD, Enum.Material.Metal)
end

build.Parcel = function(m, pv)
	local PAPER, STRING = rgb(206, 164, 112), rgb(170, 52, 44)
	local F = Enum.Material.Cardboard
	add(m, pv, "Box", Vector3.new(0.93, 0.78, 0.88), CFrame.new(), PAPER, F)
	add(m, pv, "Band", Vector3.new(0.96, 0.81, 0.14), CFrame.new(), STRING, Enum.Material.Fabric)
	add(m, pv, "Band", Vector3.new(0.14, 0.81, 0.91), CFrame.new(), STRING, Enum.Material.Fabric)
	for _, sx in { -1, 1 } do
		add(m, pv, "Bow", Vector3.new(0.3, 0.16, 0.12), CFrame.new(sx * 0.15, 0.42, 0) * CFrame.Angles(0, 0, math.rad(sx * 24)), STRING, Enum.Material.Fabric)
	end
	add(m, pv, "Stamp", Vector3.new(0.2, 0.16, 0.02), CFrame.new(0.28, 0.2, 0.45), rgb(64, 124, 124))
end

build.Book = function(m, pv)
	local COVERS = { rgb(150, 58, 46), rgb(44, 62, 104), rgb(64, 124, 118) }
	local cover = COVERS[math.floor(math.abs(pv.Position.Y) * 2.7) % 3 + 1]
	add(m, pv, "Cover", Vector3.new(1.1, 0.06, 0.8), CFrame.new(0, 0.03, 0), cover)
	add(m, pv, "Pages", Vector3.new(1.02, 0.25, 0.74), CFrame.new(0.02, 0.175, 0), CREAM)
	add(m, pv, "Cover", Vector3.new(1.1, 0.06, 0.8), CFrame.new(0, 0.32, 0), cover)
	add(m, pv, "Spine", Vector3.new(0.07, 0.35, 0.8), CFrame.new(-0.53, 0.175, 0), cover)
	add(m, pv, "Title", Vector3.new(0.5, 0.02, 0.1), CFrame.new(0.05, 0.355, 0.1), GOLD)
end

build.BellRing = function(m, pv)
	-- a round brass ring from short pieces, with a red tassel cap where the cord ties on
	for i = 0, 15 do
		local a = math.rad(i * 22.5)
		add(m, pv, "Ring", Vector3.new(0.2, 0.32, 0.26), CFrame.new(math.cos(a) * 0.66, math.sin(a) * 0.6, 0) * CFrame.Angles(0, 0, a), GOLD, Enum.Material.Metal)
	end
	add(m, pv, "Cap", Vector3.new(0.34, 0.34, 0.34), CFrame.new(0, 0.62, 0), rgb(170, 52, 44), Enum.Material.Fabric, Enum.PartType.Ball)
	for i = -1, 1 do
		add(m, pv, "Tassel", Vector3.new(0.1, 0.5, 0.1), CFrame.new(i * 0.13, 0.36, 0.16) * CFrame.Angles(0, 0, math.rad(i * 10)), rgb(170, 52, 44), Enum.Material.Fabric)
	end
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
