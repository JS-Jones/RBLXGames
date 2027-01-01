--!strict
--[[
	Models/House: whose cottage it is, and the keepsake shelf (story). Only scenery: no physics, no collisions.
	House.Sync(scenery: Model, who: string, progress: any)
		Dresses the room for `who` ("Mortimer" | "Prudence"): wall, curtain and woodwork tints, and the things on the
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
local HIDE: { [string]: { [string]: boolean } } = { Prudence = { WallDecor = true } }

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
	for i, at in { Vector2.new(-4.4, 7.6), Vector2.new(-3.0, 8.5), Vector2.new(-1.6, 7.6) } do
		local d = if i == 2 then 1.35 else 1.15
		add(f, Vector3.new(0.08, d, d), CFrame.new(at.X, at.Y, Z + 0.05) * FACE, BLUE, cyl)
		add(f, Vector3.new(0.1, d * 0.84, d * 0.84), CFrame.new(at.X, at.Y, Z + 0.06) * FACE, CREAM, cyl)
		add(f, Vector3.new(0.12, d * 0.36, d * 0.36), CFrame.new(at.X, at.Y, Z + 0.07) * FACE, if i == 2 then rgb(150, 74, 96) else BLUE, cyl)
	end
	-- a portrait of her mother, who also disapproved
	local c = CFrame.new(2.4, 8.1, Z)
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
	shelf(f, -2.2, 5.2, 4.4)
	for i, x in { -3.9, -3.0, -1.3 } do
		local cf = CFrame.new(x, 5.27, Z + 0.42) * CFrame.Angles(0, math.rad(20 * i), 0)
		still(China.Skin("Saucer", cf), f)
		still(China.Skin("Teacup", cf * CFrame.new(0, 0.12, 0)), f)
	end
	add(f, Vector3.new(0.5, 0.36, 0.36), CFrame.new(-2.15, 5.52, Z + 0.42) * CFrame.Angles(0, 0, math.rad(90)), BLUE, cyl)
	for i, v in { Vector2.new(-0.22, 0.72), Vector2.new(0.02, 0.9), Vector2.new(0.24, 0.7) } do
		add(f, Vector3.new(0.05, 0.6, 0.05), CFrame.new(-2.15 + v.X * 0.6, 5.27 + v.Y * 0.75, Z + 0.42) * CFrame.Angles(0, 0, -v.X), rgb(86, 120, 70))
		add(f, Vector3.one * 0.3, CFrame.new(-2.15 + v.X, 5.27 + v.Y, Z + 0.45), if i == 2 then rgb(236, 190, 90) else rgb(150, 110, 190), ball)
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
	function(f, cf) -- Prudence's cake tin
		add(f, Vector3.new(0.44, 0.62, 0.62), cf * CFrame.new(0, 0.22, 0) * CFrame.Angles(0, 0, math.rad(90)), rgb(92, 52, 84), cyl, Enum.Material.Metal)
		add(f, Vector3.new(0.1, 0.66, 0.66), cf * CFrame.new(0, 0.49, 0) * CFrame.Angles(0, 0, math.rad(90)), GOLD, cyl, Enum.Material.Metal)
		add(f, Vector3.one * 0.12, cf * CFrame.new(0, 0.58, 0), GOLD, ball)
	end,
	function(f, cf) -- a china cat
		add(f, Vector3.one * 0.44, cf * CFrame.new(0, 0.22, 0), rgb(222, 142, 70), ball)
		add(f, Vector3.one * 0.34, cf * CFrame.new(0, 0.54, 0.02), rgb(222, 142, 70), ball)
		for _, sx in { -1, 1 } do
			add(f, Vector3.new(0.1, 0.1, 0.06), cf * CFrame.new(sx * 0.1, 0.71, 0.02) * CFrame.Angles(0, 0, math.rad(45)), rgb(178, 98, 44))
		end
	end,
	function(f, cf) -- a toy engine
		add(f, Vector3.new(0.42, 0.26, 0.26), cf * CFrame.new(-0.08, 0.26, 0), rgb(168, 48, 42), cyl)
		add(f, Vector3.new(0.2, 0.38, 0.3), cf * CFrame.new(0.2, 0.3, 0), rgb(168, 48, 42))
		add(f, Vector3.new(0.2, 0.09, 0.09), cf * CFrame.new(-0.2, 0.46, 0) * CFrame.Angles(0, 0, math.rad(90)), DARK, cyl)
		for _, x in { -0.2, 0.05, 0.25 } do
			add(f, Vector3.new(0.08, 0.16, 0.16), cf * CFrame.new(x, 0.08, 0.14) * FACE, CREAM, cyl)
		end
	end,
	function(f, cf) -- a brass castor
		add(f, Vector3.new(0.14, 0.46, 0.46), cf * CFrame.new(0, 0.23, 0) * FACE, GOLD, cyl, Enum.Material.Metal)
		add(f, Vector3.new(0.16, 0.16, 0.16), cf * CFrame.new(0, 0.23, 0.03) * FACE, DARK, cyl)
		add(f, Vector3.new(0.3, 0.1, 0.2), cf * CFrame.new(0, 0.5, 0), DARK)
	end,
	function(f, cf) -- a weathercock's arrow
		add(f, Vector3.new(0.05, 0.7, 0.05), cf * CFrame.new(0, 0.35, 0), DARK)
		add(f, Vector3.new(0.56, 0.06, 0.05), cf * CFrame.new(0, 0.6, 0), GOLD, nil, Enum.Material.Metal)
		add(f, Vector3.new(0.16, 0.16, 0.05), cf * CFrame.new(-0.28, 0.6, 0) * CFrame.Angles(0, 0, math.rad(45)), GOLD, nil, Enum.Material.Metal)
	end,
	function(f, cf) -- a little basket
		add(f, Vector3.new(0.5, 0.22, 0.36), cf * CFrame.new(0, 0.11, 0), rgb(196, 148, 88), nil, Enum.Material.WoodPlanks)
		for _, sx in { -1, 1 } do
			add(f, Vector3.new(0.05, 0.36, 0.05), cf * CFrame.new(sx * 0.22, 0.38, 0), rgb(150, 104, 58))
		end
		add(f, Vector3.new(0.5, 0.05, 0.05), cf * CFrame.new(0, 0.56, 0), rgb(150, 104, 58))
	end,
	function(f, cf) -- the cherry, under glass
		add(f, Vector3.new(0.06, 0.56, 0.56), cf * CFrame.new(0, 0.03, 0) * CFrame.Angles(0, 0, math.rad(90)), CREAM, cyl)
		add(f, Vector3.one * 0.24, cf * CFrame.new(0, 0.18, 0), rgb(190, 30, 50), ball)
		add(f, Vector3.one * 0.52, cf * CFrame.new(0, 0.26, 0), rgb(206, 232, 238), ball, Enum.Material.Glass).Transparency = 0.7
	end,
	function(f, cf) -- the best cup
		still(China.Skin("Teacup", cf), f)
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
	local any = false
	for n, make in KEEP do
		local l = levels[tostring(n)]
		if type(l) == "table" and l.served then
			any = true
			local row = if n <= 6 then 0 else 1
			local i = if row == 0 then n - 1 else n - 7
			make(f, CFrame.new(-1.5 + i * 0.8, 4.57 - row * 0.0 + row * 1.05, Z + 0.42))
		end
	end
	if any then
		shelf(f, 0.5, 4.5, 5.0)
		if levels["7"] or levels["8"] or levels["9"] or levels["10"] or levels["11"] then
			shelf(f, 0.5, 5.55, 5.0)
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
			if p.Name == "WallDecor" then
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
	else
		keepsakes(f, progress)
	end
	f.Parent = scenery
end

return House
