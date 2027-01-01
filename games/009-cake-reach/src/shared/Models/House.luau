--!strict
--[[
	Models/House: whose cottage it is, and the keepsake shelf (story). Only scenery: no physics, no collisions.
	House.Sync(scenery: Model, who: string, progress: any)
		Dresses the room for `who` ("Mortimer" or any of the friends): wall, curtain and woodwork tints, and the things on the
		wall. At Mortimer's, one small keepsake per served level stands on the shelf. Cheap when nothing changed.
	House.Keepsakes: number      how many there are (one per level)
]]
local China = require(script.Parent.China)

local House = {}

local rgb = Color3.fromRGB
local Z = -4.78 -- the face of the back wall
local FACE = CFrame.Angles(0, math.rad(90), 0) -- a cylinder facing the camera
local GOLD, CREAM, DARK, BLUE = rgb(206, 164, 84), rgb(244, 238, 224), rgb(96, 62, 44), rgb(74, 112, 170)
local cyl, ball = Enum.PartType.Cylinder, Enum.PartType.Ball

local TINT: { [string]: { [string]: Color3 } } = {
	Prudence = {
		WallBack = rgb(255, 180, 250), WallLeft = rgb(255, 180, 250), WallRight = rgb(255, 180, 250),
		Curtains = rgb(255, 196, 200), Shelf = rgb(255, 214, 190), WainBack = rgb(255, 244, 244),
	},
}
TINT.Yuzu = {
	WallBack = rgb(176, 226, 255), WallLeft = rgb(176, 226, 255), WallRight = rgb(176, 226, 255),
	Curtains = rgb(214, 244, 236), Shelf = rgb(236, 226, 190), WainBack = rgb(246, 255, 248),
}
TINT.Pip = {
	WallBack = rgb(255, 232, 150), WallLeft = rgb(255, 232, 150), WallRight = rgb(255, 232, 150),
	Curtains = rgb(150, 200, 255), Shelf = rgb(255, 200, 190), WainBack = rgb(255, 236, 214),
}
TINT.Dolores = {
	WallBack = rgb(255, 150, 170), WallLeft = rgb(255, 150, 170), WallRight = rgb(255, 150, 170),
	Curtains = rgb(214, 120, 160), Shelf = rgb(255, 206, 160), WainBack = rgb(255, 226, 226),
}
TINT.Bartleby = {
	WallBack = rgb(150, 214, 150), WallLeft = rgb(150, 214, 150), WallRight = rgb(150, 214, 150),
	Curtains = rgb(150, 190, 120), Shelf = rgb(206, 226, 170), WainBack = rgb(226, 244, 214),
}
-- WallDecor and MantelDecor (lighthouse, photo, ship's wheel) are Mortimer's own things
local HIDE: { [string]: { [string]: boolean } } = {
	Prudence = { WallDecor = true, MantelDecor = true },
	Yuzu = { WallDecor = true, MantelDecor = true },
	Pip = { WallDecor = true, MantelDecor = true },
	Dolores = { WallDecor = true, MantelDecor = true },
	Bartleby = { WallDecor = true, MantelDecor = true },
}
-- the mantel (Room: fireplace set into the wall at x 16, mantel top y 5.5, its front z -4.62) and the wall above it.
-- The big window is on the back wall at x -5.5 .. -0.5, y 5.6 .. 9.2; the floor from x -9 to 32, z -4.6 to 4 stays clear.
local MX, MY, MZ = 16, 5.5, -4.81
local UP = CFrame.Angles(0, 0, math.rad(90)) -- a cylinder standing upright


local function add(f: Instance, size: Vector3, cf: CFrame, color: Color3, shape: Enum.PartType?, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Shape = shape or Enum.PartType.Block
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = f
	return p
end

local function oval(f: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
	local p = add(f, size, cf, color, nil, material)
	local m = Instance.new("SpecialMesh")
	m.MeshType = Enum.MeshType.Sphere
	m.Parent = p
	return p
end

local function still(m: Model, f: Instance)
	for _, p in m:GetChildren() do
		if p:IsA("BasePart") then
			p.Anchored = true
			p.CastShadow = false
		end
	end
	m.Parent = f
end

local function shelf(f: Instance, x: number, y: number, w: number)
	add(f, Vector3.new(w, 0.14, 0.8), CFrame.new(x, y, Z + 0.4), DARK, nil, Enum.Material.Wood)
	for _, sx in { -1, 1 } do
		add(f, Vector3.new(0.12, 0.36, 0.5), CFrame.new(x + sx * (w / 2 - 0.35), y - 0.24, Z + 0.28), DARK, nil, Enum.Material.Wood)
	end
end

local function prudence(f: Instance)
	-- her best plates on the wall
	for i, at in { Vector2.new(1.7, 8.2), Vector2.new(3.1, 9.0), Vector2.new(4.5, 8.2) } do
		local d = if i == 2 then 1.35 else 1.15
		add(f, Vector3.new(0.08, d, d), CFrame.new(at.X, at.Y, Z + 0.05) * FACE, BLUE, cyl)
		add(f, Vector3.new(0.1, d * 0.84, d * 0.84), CFrame.new(at.X, at.Y, Z + 0.06) * FACE, CREAM, cyl)
		add(f, Vector3.new(0.12, d * 0.36, d * 0.36), CFrame.new(at.X, at.Y, Z + 0.07) * FACE, if i == 2 then rgb(150, 74, 96) else BLUE, cyl)
	end
	-- a portrait of her mother, who also disapproved
	local c = CFrame.new(27.5, 8.0, Z)
	add(f, Vector3.new(0.14, 2.3, 2.3), c * CFrame.new(0, 0, 0.07) * FACE, GOLD, cyl, Enum.Material.Metal)
	add(f, Vector3.new(0.16, 1.95, 1.95), c * CFrame.new(0, 0, 0.08) * FACE, rgb(112, 130, 112), cyl)
	for i = -4, 4 do
		local a = math.rad(i * 22)
		add(f, Vector3.new(0.2, 0.5, 0.06), c * CFrame.new(math.sin(a) * 0.55, 0.1 + math.cos(a) * 0.5, 0.17) * CFrame.Angles(0, 0, -a), rgb(104, 78, 62))
	end
	add(f, Vector3.new(0.18, 1.0, 1.0), c * CFrame.new(0, 0, 0.13) * FACE, rgb(104, 78, 62), cyl)
	add(f, Vector3.new(0.2, 0.74, 0.74), c * CFrame.new(0, -0.06, 0.14) * FACE, rgb(236, 220, 196), cyl)
	add(f, Vector3.new(0.14, 0.14, 0.14), c * CFrame.new(0, -0.1, 0.27), rgb(40, 30, 28), ball)
	for _, sx in { -1, 1 } do
		add(f, Vector3.new(0.18, 0.04, 0.04), c * CFrame.new(sx * 0.17, 0.08, 0.26) * CFrame.Angles(0, 0, math.rad(sx * 12)), rgb(40, 30, 28))
	end
	add(f, Vector3.new(0.9, 0.3, 0.06), c * CFrame.new(0, -0.62, 0.2), rgb(92, 52, 84), nil, Enum.Material.Fabric)
	-- a shelf with the second-best china and some flowers
	shelf(f, 3.1, 5.2, 4.4)
	for i, x in { 1.4, 2.3, 4.0 } do
		local cf = CFrame.new(x, 5.27, Z + 0.42) * CFrame.Angles(0, math.rad(20 * i), 0)
		still(China.Skin("Saucer", cf), f)
		still(China.Skin("Teacup", cf * CFrame.new(0, 0.12, 0)), f)
	end
	add(f, Vector3.new(0.5, 0.36, 0.36), CFrame.new(3.15, 5.52, Z + 0.42) * CFrame.Angles(0, 0, math.rad(90)), BLUE, cyl)
	for i, v in { Vector2.new(-0.22, 0.72), Vector2.new(0.02, 0.9), Vector2.new(0.24, 0.7) } do
		add(f, Vector3.new(0.05, 0.6, 0.05), CFrame.new(3.15 + v.X * 0.6, 5.27 + v.Y * 0.75, Z + 0.42) * CFrame.Angles(0, 0, -v.X), rgb(86, 120, 70))
		add(f, Vector3.one * 0.3, CFrame.new(3.15 + v.X, 5.27 + v.Y, Z + 0.45), if i == 2 then rgb(236, 190, 90) else rgb(150, 110, 190), ball)
	end
	-- over the mantel: an oval mirror in a brass frame
	oval(f, Vector3.new(2.0, 2.7, 0.12), CFrame.new(MX, 8.3, Z + 0.06), GOLD, Enum.Material.Metal)
	oval(f, Vector3.new(1.62, 2.3, 0.14), CFrame.new(MX, 8.3, Z + 0.08), rgb(206, 222, 226), Enum.Material.Glass).Reflectance = 0.2
	add(f, Vector3.new(0.3, 0.3, 0.3), CFrame.new(MX, 9.72, Z + 0.1), GOLD, ball, Enum.Material.Metal)
	-- a pair of china dogs, facing each other at the mantel's ends
	for _, sx in { -1, 1 } do
		local cf = CFrame.new(MX + sx * 2.4, MY, MZ) * CFrame.Angles(0, math.rad(-sx * 35), 0)
		add(f, Vector3.new(0.5, 0.12, 0.3), cf * CFrame.new(0, 0.06, 0), GOLD)
		add(f, Vector3.new(0.5, 0.56, 0.5), cf * CFrame.new(0, 0.38, 0), CREAM, ball)
		add(f, Vector3.one * 0.42, cf * CFrame.new(-sx * 0.08, 0.8, 0.02), CREAM, ball)
		add(f, Vector3.one * 0.18, cf * CFrame.new(-sx * 0.2, 0.76, 0.14), CREAM, ball)
		add(f, Vector3.one * 0.07, cf * CFrame.new(-sx * 0.24, 0.79, 0.23), rgb(40, 30, 28), ball)
		for _, ez in { -0.12, 0.12 } do
			add(f, Vector3.new(0.1, 0.26, 0.12), cf * CFrame.new(-sx * 0.02, 0.86, ez) * CFrame.Angles(math.rad(ez * 80), 0, 0), rgb(170, 96, 58))
		end
		add(f, Vector3.new(0.16, 0.18, 0.5), cf * CFrame.new(0.02, 0.56, 0.02), rgb(170, 96, 58)) -- a rust patch
	end
	-- a mantel clock: a dark wood case with a round top and a cream dial
	local mc = CFrame.new(MX, MY, MZ)
	add(f, Vector3.new(1.3, 0.7, 0.34), mc * CFrame.new(0, 0.35, 0), DARK, nil, Enum.Material.Wood)
	add(f, Vector3.new(0.34, 1.1, 1.1), mc * CFrame.new(0, 0.75, 0) * FACE, DARK, cyl, Enum.Material.Wood)
	add(f, Vector3.new(0.06, 0.72, 0.72), mc * CFrame.new(0, 0.72, 0.18) * FACE, GOLD, cyl, Enum.Material.Metal)
	add(f, Vector3.new(0.06, 0.6, 0.6), mc * CFrame.new(0, 0.72, 0.2) * FACE, CREAM, cyl)
	add(f, Vector3.new(0.04, 0.22, 0.02), mc * CFrame.new(0, 0.8, 0.23), rgb(40, 30, 28))
	add(f, Vector3.new(0.16, 0.04, 0.02), mc * CFrame.new(0.07, 0.72, 0.23), rgb(40, 30, 28))
	add(f, Vector3.new(1.42, 0.08, 0.38), mc * CFrame.new(0, 0.04, 0), GOLD, nil, Enum.Material.Metal)
end

-- Yuzu's den: paper lanterns, a bamboo scroll, buckets for the drips
local function yuzu(f: Instance)
	for i, at in { Vector3.new(-6.6, 8.4, -4.2), Vector3.new(6.2, 8.9, -4.1), Vector3.new(8.4, 8.0, -4.2) } do
		local d = if i == 2 then 1.5 else 1.2
		add(f, Vector3.one * d, CFrame.new(at), if i == 2 then rgb(244, 206, 120) else CREAM, ball, Enum.Material.Fabric)
		add(f, Vector3.new(0.12, d * 0.4, d * 0.4), CFrame.new(at + Vector3.new(0, d * 0.48, 0)) * CFrame.Angles(0, 0, math.rad(90)), DARK, cyl)
		add(f, Vector3.new(0.05, 11.4 - at.Y - d / 2, 0.05), CFrame.new(at.X, (11.4 + at.Y + d / 2) / 2, at.Z), DARK)
	end
	-- a hanging scroll: a citrus branch
	add(f, Vector3.new(1.9, 3.2, 0.06), CFrame.new(3.1, 7.4, Z + 0.06), CREAM, nil, Enum.Material.Fabric)
	for _, sy in { -1, 1 } do
		add(f, Vector3.new(2.2, 0.16, 0.16), CFrame.new(3.1, 7.4 + sy * 1.6, Z + 0.12), DARK, cyl, Enum.Material.Wood)
	end
	add(f, Vector3.new(0.08, 2.0, 0.04), CFrame.new(3.0, 7.5, Z + 0.11) * CFrame.Angles(0, 0, math.rad(-24)), DARK)
	for i, v in { Vector2.new(3.5, 7.9), Vector2.new(2.8, 7.3), Vector2.new(3.3, 6.8) } do
		add(f, Vector3.new(0.06, 0.5, 0.5), CFrame.new(v.X, v.Y, Z + 0.13) * FACE, rgb(240, 200, 70), cyl)
		add(f, Vector3.new(0.3, 0.14, 0.05), CFrame.new(v.X + 0.25, v.Y + 0.25, Z + 0.15) * CFrame.Angles(0, 0, math.rad(20 * i)), rgb(92, 140, 84))
	end
	-- buckets along the wall for the leaky roof
	-- (in the corners, out of the chair's path)
	for i, v in { Vector2.new(-9.5, -3.9), Vector2.new(32.45, -3.9), Vector2.new(32.45, 4.6) } do
		add(f, Vector3.new(0.9, 0.95, 0.95), CFrame.new(v.X, 0.45, v.Y) * CFrame.Angles(0, 0, math.rad(90)), if i == 2 then rgb(150, 58, 46) else rgb(110, 150, 156), cyl)
		add(f, Vector3.new(0.04, 0.84, 0.84), CFrame.new(v.X, 0.89, v.Y) * CFrame.Angles(0, 0, math.rad(90)), rgb(150, 206, 220), cyl)
	end
	-- on the mantel: a shallow bowl of yellow citrus
	local bx = MX - 1.7
	add(f, Vector3.new(0.24, 0.76, 0.76), CFrame.new(bx, MY + 0.12, MZ) * UP, rgb(150, 74, 56), cyl)
	add(f, Vector3.new(0.1, 0.84, 0.84), CFrame.new(bx, MY + 0.27, MZ) * UP, rgb(176, 92, 66), cyl)
	for i, v in { Vector3.new(-0.2, 0, 0.02), Vector3.new(0.2, 0, -0.04), Vector3.new(0.0, 0.02, 0.06), Vector3.new(0.02, 0.3, 0.0) } do
		add(f, Vector3.one * (if i == 4 then 0.34 else 0.36), CFrame.new(bx + v.X, MY + 0.46 + v.Y, MZ + v.Z), rgb(244, 204, 60), ball)
	end
	add(f, Vector3.new(0.26, 0.08, 0.14), CFrame.new(bx + 0.1, MY + 0.86, MZ) * CFrame.Angles(0, 0, math.rad(25)), rgb(92, 140, 84))
	-- a small stone lantern
	local lc = CFrame.new(MX + 1.9, MY, MZ)
	local stone = rgb(160, 158, 150)
	add(f, Vector3.new(0.34, 0.14, 0.34), lc * CFrame.new(0, 0.07, 0), stone, nil, Enum.Material.Slate)
	add(f, Vector3.new(0.5, 0.2, 0.2), lc * CFrame.new(0, 0.39, 0) * UP, stone, cyl, Enum.Material.Slate)
	add(f, Vector3.new(0.34, 0.46, 0.34), lc * CFrame.new(0, 0.76, 0), stone, nil, Enum.Material.Slate)
	add(f, Vector3.new(0.26, 0.22, 0.04), lc * CFrame.new(0, 0.78, 0.17), rgb(255, 206, 120), nil, Enum.Material.Neon)
	add(f, Vector3.new(0.6, 0.16, 0.36), lc * CFrame.new(0, 1.07, 0), stone, nil, Enum.Material.Slate)
	add(f, Vector3.new(0.34, 0.14, 0.3), lc * CFrame.new(0, 1.2, 0), stone, nil, Enum.Material.Slate)
	add(f, Vector3.one * 0.22, lc * CFrame.new(0, 1.34, 0), stone, ball, Enum.Material.Slate)
	-- a round woven fan on the wall above the mantel
	local fc = CFrame.new(MX, 8.5, Z)
	add(f, Vector3.new(0.08, 0.2, 1.7), fc * CFrame.new(0, -1.55, 0.05) * FACE, rgb(120, 84, 52), nil, Enum.Material.Wood)
	add(f, Vector3.new(0.08, 2.3, 2.3), fc * CFrame.new(0, 0, 0.06) * FACE, rgb(214, 180, 112), cyl, Enum.Material.Fabric)
	add(f, Vector3.new(0.09, 2.0, 2.0), fc * CFrame.new(0, 0, 0.07) * FACE, rgb(226, 196, 132), cyl, Enum.Material.Fabric)
	for i = 0, 3 do
		add(f, Vector3.new(2.0, 0.04, 0.03), fc * CFrame.new(0, 0, 0.12) * CFrame.Angles(0, 0, math.rad(i * 45)), rgb(176, 136, 80))
	end
	add(f, Vector3.new(0.1, 0.4, 0.4), fc * CFrame.new(0, 0, 0.13) * FACE, rgb(168, 72, 54), cyl)
end

-- Pip's shed: shelves of parcels, a wall of wheels, a kite
local function pip(f: Instance)
	for i = 0, 2 do
		local y = 5.0 + i * 1.7
		shelf(f, 4.2, y, 5.6)
		for k = 0, 3 do
			if (i + k) % 4 ~= 3 then
				local w = 0.7 + ((i * 3 + k * 5) % 4) * 0.14
				local cf = CFrame.new(2.3 + k * 1.25, y + 0.07, Z + 0.45) * CFrame.Angles(0, math.rad((i * 7 + k * 11) % 20 - 10), 0)
				local c = ({ rgb(206, 164, 112), rgb(222, 184, 130), rgb(190, 146, 96) })[(i + k) % 3 + 1]
				add(f, Vector3.new(w, w * 0.8, 0.6), cf * CFrame.new(0, w * 0.4, 0), c)
				add(f, Vector3.new(w + 0.02, w * 0.8 + 0.02, 0.1), cf * CFrame.new(0, w * 0.4, 0), if k % 2 == 0 then rgb(190, 60, 48) else rgb(64, 110, 160))
			end
		end
	end
	for i, v in { Vector3.new(10.3, 8.6, 1.7), Vector3.new(11.9, 7.6, 1.1), Vector3.new(9.3, 6.9, 1.0) } do
		local c = CFrame.new(v.X, v.Y, Z + 0.1)
		add(f, Vector3.new(0.14, v.Z, v.Z), c * FACE, rgb(52, 48, 50), cyl)
		add(f, Vector3.new(0.16, v.Z * 0.72, v.Z * 0.72), c * FACE, if i == 1 then rgb(226, 90, 60) else CREAM, cyl)
		add(f, Vector3.new(0.18, v.Z * 0.2, v.Z * 0.2), c * FACE, GOLD, cyl, Enum.Material.Metal)
	end
	add(f, Vector3.new(1.5, 1.5, 0.05), CFrame.new(-8.6, 10, Z + 0.5) * CFrame.Angles(0, 0, math.rad(45)), rgb(84, 160, 200), nil, Enum.Material.Fabric)
	for i = 1, 4 do
		add(f, Vector3.new(0.4, 0.2, 0.04), CFrame.new(-8.6 + math.sin(i * 1.4) * 0.3, 8.9 - i * 0.45, Z + 0.5) * CFrame.Angles(0, 0, math.rad(i * 40)), if i % 2 == 0 then GOLD else rgb(226, 90, 60), nil, Enum.Material.Fabric)
	end
end

-- Dolores, upstairs: a dressing mirror with bulbs, playbills, feathers
local function dolores(f: Instance)
	local c = CFrame.new(3.6, 7.8, Z)
	oval(f, Vector3.new(3.0, 3.9, 0.14), c * CFrame.new(0, 0, 0.06), GOLD, Enum.Material.Metal)
	oval(f, Vector3.new(2.5, 3.4, 0.16), c * CFrame.new(0, 0, 0.09), rgb(214, 224, 232), Enum.Material.Glass).Reflectance = 0.2
	for i = 0, 11 do
		local a = i * math.pi / 6
		add(f, Vector3.one * 0.3, c * CFrame.new(math.cos(a) * 1.55, math.sin(a) * 2.0, 0.22), rgb(255, 236, 180), ball, Enum.Material.Neon)
	end
	for i, x in { 9.2, 11.6 } do
		add(f, Vector3.new(1.7, 2.4, 0.06), CFrame.new(x, 8.0 - (i - 1) * 0.4, Z + 0.05) * CFrame.Angles(0, 0, math.rad(i * 5 - 7)), CREAM)
		oval(f, Vector3.new(1.1, 1.2, 0.05), CFrame.new(x, 8.1 - (i - 1) * 0.4, Z + 0.09), if i == 1 then rgb(150, 90, 150) else rgb(200, 70, 90))
		add(f, Vector3.new(1.3, 0.14, 0.05), CFrame.new(x, 7.2 - (i - 1) * 0.4, Z + 0.09) * CFrame.Angles(0, 0, math.rad(i * 5 - 7)), rgb(120, 40, 60))
	end
	for i = -3, 3 do -- a fan of plumes over the mantel
		local a = math.rad(i * 17)
		oval(f, Vector3.new(0.5, 2.4, 0.1), CFrame.new(MX, MY + 0.3, Z + 0.15) * CFrame.Angles(0, 0, -a) * CFrame.new(0, 1.4, 0), if i % 2 == 0 then rgb(236, 120, 150) else rgb(255, 214, 220), Enum.Material.Fabric)
	end
end

-- Bartleby's: a throne room, by his own account. Reeds, lily pads, a painted crest
local function bartleby(f: Instance)
	for i, x in { -9.2, -8.7, 1.4, 2.0, 2.6, 11.0, 11.6 } do
		local h = 4 + (i * 37 % 10) * 0.28
		add(f, Vector3.new(0.14, h, 0.14), CFrame.new(x, h / 2, Z + 0.35) * CFrame.Angles(0, 0, math.rad((i % 3 - 1) * 4)), rgb(92, 140, 70))
		add(f, Vector3.new(0.9, 0.34, 0.34), CFrame.new(x + (i % 3 - 1) * -0.14, h, Z + 0.35) * UP, rgb(120, 78, 46), cyl, Enum.Material.Fabric)
	end
	local c = CFrame.new(5.6, 8.2, Z)
	add(f, Vector3.new(0.1, 2.6, 2.6), c * CFrame.new(0, 0, 0.06) * FACE, GOLD, cyl, Enum.Material.Metal)
	add(f, Vector3.new(0.12, 2.3, 2.3), c * CFrame.new(0, 0, 0.07) * FACE, rgb(110, 60, 110), cyl, Enum.Material.Fabric)
	for i = -1, 1 do
		add(f, Vector3.new(0.34, 0.9, 0.06), c * CFrame.new(i * 0.46, 0.2, 0.16) * CFrame.Angles(0, 0, math.rad(-i * 12)), GOLD, nil, Enum.Material.Metal)
		add(f, Vector3.one * 0.24, c * CFrame.new(i * 0.56, 0.72, 0.18), rgb(200, 50, 60), ball)
	end
	add(f, Vector3.new(1.5, 0.34, 0.08), c * CFrame.new(0, -0.32, 0.17), GOLD, nil, Enum.Material.Metal)
	for i, v in { Vector2.new(9.2, 6.4), Vector2.new(10.1, 7.3), Vector2.new(8.6, 7.9) } do
		add(f, Vector3.new(0.08, 1.1, 1.1), CFrame.new(v.X, v.Y, Z + 0.06) * FACE, rgb(100, 160, 84), cyl)
		if i == 2 then
			add(f, Vector3.one * 0.4, CFrame.new(v.X, v.Y, Z + 0.2), rgb(244, 190, 210), ball)
		end
	end
end

-- one small thing per level, in story order; each stands on the shelf at cf (its base centre), about 0.6 wide
local KEEP: { (Instance, CFrame) -> () } = {
	function(f, cf) -- the birthday candle, in a bun
		add(f, Vector3.new(0.24, 0.44, 0.44), cf * CFrame.new(0, 0.12, 0) * CFrame.Angles(0, 0, math.rad(90)), rgb(214, 160, 96), cyl)
		add(f, Vector3.one * 0.46, cf * CFrame.new(0, 0.26, 0), CREAM, ball)
		add(f, Vector3.new(0.07, 0.36, 0.07), cf * CFrame.new(0, 0.6, 0), BLUE)
		add(f, Vector3.one * 0.11, cf * CFrame.new(0, 0.84, 0), rgb(255, 196, 90), ball, Enum.Material.Neon)
	end,
	function(f, cf) -- the telephone
		add(f, Vector3.new(0.6, 0.26, 0.46), cf * CFrame.new(0, 0.13, 0), rgb(176, 40, 44))
		add(f, Vector3.new(0.06, 0.24, 0.24), cf * CFrame.new(0, 0.16, 0.22) * FACE, GOLD, cyl)
		add(f, Vector3.new(0.72, 0.13, 0.17), cf * CFrame.new(0, 0.36, 0), rgb(150, 30, 36), cyl)
	end,
	function(f, cf) -- one of Pip's parcels
		add(f, Vector3.new(0.5, 0.42, 0.46), cf * CFrame.new(0, 0.21, 0), rgb(206, 164, 112))
		add(f, Vector3.new(0.52, 0.44, 0.08), cf * CFrame.new(0, 0.21, 0), rgb(170, 52, 44))
		add(f, Vector3.new(0.08, 0.44, 0.48), cf * CFrame.new(0, 0.21, 0), rgb(170, 52, 44))
	end,
	function(f, cf) -- a brass castor
		add(f, Vector3.new(0.14, 0.46, 0.46), cf * CFrame.new(0, 0.23, 0) * FACE, GOLD, cyl, Enum.Material.Metal)
		add(f, Vector3.new(0.16, 0.16, 0.16), cf * CFrame.new(0, 0.23, 0.03) * FACE, DARK, cyl)
		add(f, Vector3.new(0.3, 0.1, 0.2), cf * CFrame.new(0, 0.5, 0), DARK)
	end,
	function(f, cf) -- one navy sock, rolled up
		add(f, Vector3.new(0.5, 0.46, 0.46), cf * CFrame.new(0, 0.23, 0), rgb(44, 62, 104), cyl, Enum.Material.Fabric)
		add(f, Vector3.new(0.14, 0.48, 0.48), cf * CFrame.new(0.16, 0.23, 0), CREAM, cyl, Enum.Material.Fabric)
	end,
	function(f, cf) -- a china cat
		add(f, Vector3.one * 0.44, cf * CFrame.new(0, 0.22, 0), rgb(222, 142, 70), ball)
		add(f, Vector3.one * 0.34, cf * CFrame.new(0, 0.54, 0.02), rgb(222, 142, 70), ball)
		for _, sx in { -1, 1 } do
			add(f, Vector3.new(0.1, 0.1, 0.06), cf * CFrame.new(sx * 0.1, 0.71, 0.02) * CFrame.Angles(0, 0, math.rad(45)), rgb(178, 98, 44))
		end
	end,
	function(f, cf) -- a curtain ring
		for i = 0, 7 do
			local a = i * math.pi / 4
			add(f, Vector3.new(0.24, 0.09, 0.09), cf * CFrame.new(math.cos(a) * 0.24, 0.3 + math.sin(a) * 0.24, 0) * CFrame.Angles(0, 0, a + math.pi / 2), GOLD, cyl, Enum.Material.Metal)
		end
	end,
	function(f, cf) -- a little basket
		add(f, Vector3.new(0.5, 0.22, 0.36), cf * CFrame.new(0, 0.11, 0), rgb(196, 148, 88), nil, Enum.Material.WoodPlanks)
		for _, sx in { -1, 1 } do
			add(f, Vector3.new(0.05, 0.36, 0.05), cf * CFrame.new(sx * 0.22, 0.38, 0), rgb(150, 104, 58))
		end
		add(f, Vector3.new(0.5, 0.05, 0.05), cf * CFrame.new(0, 0.56, 0), rgb(150, 104, 58))
	end,
	function(f, cf) -- a spare flag
		add(f, Vector3.new(0.05, 0.8, 0.05), cf * CFrame.new(-0.2, 0.4, 0), DARK)
		for i = 0, 3 do
			add(f, Vector3.new(0.13, 0.4 - i * 0.1, 0.04), cf * CFrame.new(-0.1 + i * 0.12, 0.6, 0), rgb(190, 60, 48), nil, Enum.Material.Fabric)
		end
	end,
	function(f, cf) -- the best cup
		still(China.Skin("Teacup", cf), f)
	end,
	function(f, cf) -- a citrus in a little tub
		add(f, Vector3.new(0.3, 0.6, 0.6), cf * CFrame.new(0, 0.15, 0) * CFrame.Angles(0, 0, math.rad(90)), rgb(196, 148, 96), cyl)
		add(f, Vector3.one * 0.36, cf * CFrame.new(0, 0.36, 0), rgb(246, 206, 70), ball)
	end,
	function(f, cf) -- a bow off the present
		for _, sx in { -1, 1 } do
			oval(f, Vector3.new(0.34, 0.26, 0.16), cf * CFrame.new(sx * 0.17, 0.3, 0) * CFrame.Angles(0, 0, math.rad(sx * 24)), rgb(200, 60, 80), Enum.Material.Fabric)
		end
		add(f, Vector3.one * 0.16, cf * CFrame.new(0, 0.28, 0.04), rgb(160, 40, 60), ball)
	end,
	function(f, cf) -- a bottle cap
		add(f, Vector3.new(0.18, 0.56, 0.56), cf * CFrame.new(0, 0.3, 0) * CFrame.Angles(0, math.rad(70), 0), GOLD, cyl, Enum.Material.Metal)
		add(f, Vector3.new(0.2, 0.4, 0.4), cf * CFrame.new(0, 0.3, 0) * CFrame.Angles(0, math.rad(70), 0), rgb(190, 50, 50), cyl)
	end,
	function(f, cf) -- a cork
		add(f, Vector3.new(0.5, 0.3, 0.3), cf * CFrame.new(0, 0.25, 0) * CFrame.Angles(0, 0, math.rad(90)), rgb(206, 164, 112), cyl)
		add(f, Vector3.new(0.14, 0.42, 0.42), cf * CFrame.new(0, 0.5, 0) * CFrame.Angles(0, 0, math.rad(90)), rgb(190, 146, 96), cyl)
	end,
	function(f, cf) -- a party hat
		for i = 0, 4 do
			add(f, Vector3.new(0.13, 0.5 - i * 0.1, 0.5 - i * 0.1), cf * CFrame.new(0, 0.07 + i * 0.13, 0) * CFrame.Angles(0, 0, math.rad(90)), if i % 2 == 0 then rgb(64, 124, 124) else GOLD, cyl)
		end
		add(f, Vector3.one * 0.16, cf * CFrame.new(0, 0.74, 0), CREAM, ball)
	end,
}
House.Keepsakes = #KEEP

local function keepsakes(f: Instance, progress: any)
	local levels = (progress and progress.levels) or {}
	local any, upper = false, false
	for n, make in KEEP do
		local l = levels[tostring(n)]
		if type(l) == "table" and l.served then
			any = true
			upper = upper or n > 8
			local row = if n <= 8 then 0 else 1
			local i = if row == 0 then n - 1 else n - 9
			make(f, CFrame.new(0.85 + i * 0.65, 4.57 + row * 1.05, Z + 0.42))
		end
	end
	if any then
		shelf(f, 3.1, 4.5, 5.0)
		if upper then
			shelf(f, 3.1, 5.55, 5.0)
		end
	end
end

local function key(scenery: Model, who: string, progress: any): string
	local out = { who, tostring(scenery:GetAttribute("Meshes")) }
	for n = 1, #KEEP do
		local l = ((progress and progress.levels) or {})[tostring(n)]
		table.insert(out, if type(l) == "table" and l.served then "1" else "0")
	end
	return table.concat(out, ",")
end

function House.Sync(scenery: Model, who: string, progress: any)
	local home = if TINT[who] then who else "Mortimer"
	local k = key(scenery, home, progress)
	if scenery:GetAttribute("House") == k then
		return
	end
	scenery:SetAttribute("House", k)
	local meshes = scenery:FindFirstChild("Meshes")
	if meshes then
		for _, p in meshes:GetChildren() do
			if not p:IsA("MeshPart") then
				continue
			end
			local tint = (TINT[home] or {})[p.Name] or Color3.new(1, 1, 1)
			local sa = p:FindFirstChildOfClass("SurfaceAppearance")
			if sa then
				pcall(function()
					(sa :: any).Color = tint
				end)
			end
			if p.Name == "WallDecor" or p.Name == "MantelDecor" then
				p.Transparency = if (HIDE[home] or {})[p.Name] then 1 else 0
			end
		end
	end
	local old = scenery:FindFirstChild("HouseThings")
	if old then
		old:Destroy()
	end
	local f = Instance.new("Folder")
	f.Name = "HouseThings"
	if home == "Prudence" then
		prudence(f)
	elseif home == "Yuzu" then
		yuzu(f)
	elseif home == "Pip" then
		pip(f)
	elseif home == "Dolores" then
		dolores(f)
	elseif home == "Bartleby" then
		bartleby(f)
	else
		keepsakes(f, progress)
	end
	f.Parent = scenery
end

return House
