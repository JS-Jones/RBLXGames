--!strict
--[[
	Models/China: part-built looks for the small props (no meshes): Teacup, Saucer, Cat, Phone, Handset, Parcel, Book.
	China.Kinds: { string }                                   the prop kinds this file dresses
	China.Skin(kind: string, pivot: CFrame): Model            a visual-only model at the prop's pivot (base centre);
	                                                        Sim/Looks welds it on and hides the plain parts
]]
local China = {}

local rgb = Color3.fromRGB
local CREAM, BLUE, GOLD, TEA = rgb(244, 240, 228), rgb(74, 112, 170), rgb(206, 164, 84), rgb(128, 74, 36)
local UP = CFrame.Angles(0, 0, math.rad(90))

China.Kinds = { "Teacup", "Saucer", "Cat", "Phone", "Handset", "Parcel", "Book" }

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
