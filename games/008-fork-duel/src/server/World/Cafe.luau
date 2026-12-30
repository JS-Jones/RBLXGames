--!strict
--[[
	World/Cafe: the cosy cake cafe room around the duel tables (owner: world-builder).

	Cafe.build(parent): Model "Cafe"   floor, walls (the room is closed: no edges to fall off), ceiling, the big
	                                   window wall (west, -X) with a sunny view, the counter with a cake display
	                                   (east of the back wall, +Z), pendant lamps over every table, rugs.
	Cafe.dress(model): boolean          mesh lamp shades and the counter display (cake stands with real cakes under
	                                   glass domes, mugs, jars) once the Cafe pack is loaded
	Cafe.Room = { MinX, MaxX, MinZ, MaxZ, Height }   world studs, floor top at y = 0
	Cafe.TableSpots: { CFrame }                    the six table Origins (top centre), index = TableId
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Theme = require(ReplicatedStorage.Shared.Theme)
local Table = require(script.Parent.Table)
local Mesh = require(ReplicatedStorage.Shared.Models.Mesh)
local Cakes = require(ReplicatedStorage.Shared.Models.Cake)

local Cafe = {}

local C = Theme.Colors

Cafe.Room = { MinX = -48, MaxX = 48, MinZ = -58, MaxZ = 58, Height = 22 }
local R = Cafe.Room

Cafe.TableSpots = {}
do
	local i = 0
	for _, z in { -21, 21 } do
		for _, x in { -28, 0, 28 } do
			i += 1
			Cafe.TableSpots[i] = CFrame.new(x, Table.Dims.TopHeight, z)
		end
	end
end

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = mat or Enum.Material.SmoothPlastic
	if shape then
		p.Shape = shape
	end
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Parent = parent
	return p
end

local function deco(p: BasePart): BasePart
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	return p
end

local function walls(m: Model)
	local w = R.MaxX - R.MinX
	local d = R.MaxZ - R.MinZ
	local H = R.Height
	local cx, cz = (R.MinX + R.MaxX) / 2, (R.MinZ + R.MaxZ) / 2
	part(m, "Floor", Vector3.new(w, 1, d), CFrame.new(cx, -0.5, cz), C.Floor, Enum.Material.SmoothPlastic)
	-- a big cream and caramel checker (8-stud tiles, paper-thin over the floor)
	local tiles = Instance.new("Model")
	tiles.Name = "Tiles"
	tiles.Parent = m
	local ts = 8
	for i = 0, math.floor(w / ts) - 1 do
		for j = 0, math.floor(d / ts) - 1 do
			if (i + j) % 2 == 0 then
				local tx = R.MinX + (i + 0.5) * ts
				local tz = R.MinZ + (j + 0.5) * ts
				local t = deco(part(tiles, "Tile", Vector3.new(ts, 0.04, ts), CFrame.new(tx, 0.02, tz), C.Cream))
				t.CastShadow = false
			end
		end
	end
	part(m, "Ceiling", Vector3.new(w, 1, d), CFrame.new(cx, H + 0.5, cz), C.Cream)
	local wainscot = 5
	local function wall(name: string, size: Vector3, pos: Vector3)
		part(m, name, size, CFrame.new(pos), C.Wall)
	end
	local function low(name: string, size: Vector3, pos: Vector3)
		deco(part(m, name, size, CFrame.new(pos), C.WallLow, Enum.Material.WoodPlanks))
	end
	-- north (front, -Z: the entrance side), south (back, +Z: the counter), east (+X)
	wall("WallFront", Vector3.new(w, H, 1), Vector3.new(cx, H / 2, R.MinZ - 0.5))
	wall("WallBack", Vector3.new(w, H, 1), Vector3.new(cx, H / 2, R.MaxZ + 0.5))
	wall("WallEast", Vector3.new(1, H, d), Vector3.new(R.MaxX + 0.5, H / 2, cz))
	low("TrimFront", Vector3.new(w, wainscot, 0.4), Vector3.new(cx, wainscot / 2, R.MinZ + 0.2))
	low("TrimBack", Vector3.new(w, wainscot, 0.4), Vector3.new(cx, wainscot / 2, R.MaxZ - 0.2))
	low("TrimEast", Vector3.new(0.4, wainscot, d), Vector3.new(R.MaxX - 0.2, wainscot / 2, cz))
	-- striped wallpaper above a white chair rail, on the three solid walls
	local stripes = Instance.new("Model")
	stripes.Name = "Wallpaper"
	stripes.Parent = m
	local sh = H - wainscot
	for xw = R.MinX + 3, R.MaxX - 3, 6 do
		for _, zz in { R.MinZ + 0.05, R.MaxZ - 0.05 } do
			deco(part(stripes, "Stripe", Vector3.new(2, sh, 0.1), CFrame.new(xw, wainscot + sh / 2, zz), C.Peach)).CastShadow = false
		end
	end
	for zw = R.MinZ + 3, R.MaxZ - 3, 6 do
		deco(part(stripes, "Stripe", Vector3.new(0.1, sh, 2), CFrame.new(R.MaxX - 0.05, wainscot + sh / 2, zw), C.Peach)).CastShadow = false
	end
	deco(part(m, "RailFront", Vector3.new(w, 0.5, 0.6), CFrame.new(cx, wainscot, R.MinZ + 0.3), C.White))
	deco(part(m, "RailBack", Vector3.new(w, 0.5, 0.6), CFrame.new(cx, wainscot, R.MaxZ - 0.3), C.White))
	deco(part(m, "RailEast", Vector3.new(0.6, 0.5, d), CFrame.new(R.MaxX - 0.3, wainscot, cz), C.White))
	-- ceiling beams
	for zb = R.MinZ + 10, R.MaxZ - 10, 16 do
		deco(part(m, "Beam", Vector3.new(w, 1.2, 1.4), CFrame.new(cx, H - 0.6, zb), C.WoodDark, Enum.Material.Wood))
	end
	-- framed cake pictures on the east wall
	local pics = { C.CakePink, C.Mint, C.Butter, C.Side1Light, C.Peach }
	for i, zp in { -36, -18, 0, 18, 36 } do
		local cf = CFrame.new(R.MaxX - 0.4, 11, zp)
		deco(part(m, "Frame", Vector3.new(0.4, 7, 6), cf, C.WoodDark, Enum.Material.Wood))
		deco(part(m, "Canvas", Vector3.new(0.2, 6, 5), cf * CFrame.new(-0.15, 0, 0), pics[i]))
		deco(part(m, "CakeArt", Vector3.new(0.4, 2.4, 2.4), cf * CFrame.new(-0.2, -0.8, 0) * CFrame.Angles(0, 0, 0), C.Cream, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder))
		deco(part(m, "CakeArtTop", Vector3.new(0.45, 0.8, 0.8), cf * CFrame.new(-0.22, 0.9, 0), C.Cherry, Enum.Material.SmoothPlastic, Enum.PartType.Ball))
	end

	-- west: the big window (sill to lintel), with mullions and a sunny garden outside
	local sill, lintel = 4, 18
	local x = R.MinX - 0.5
	wall("WallWestLow", Vector3.new(1, sill, d), Vector3.new(x, sill / 2, cz))
	wall("WallWestHigh", Vector3.new(1, H - lintel, d), Vector3.new(x, (lintel + H) / 2, cz))
	local wz0, wz1 = -42, 42
	wall("WallWestA", Vector3.new(1, lintel - sill, wz0 - R.MinZ), Vector3.new(x, (sill + lintel) / 2, (R.MinZ + wz0) / 2))
	wall("WallWestB", Vector3.new(1, lintel - sill, R.MaxZ - wz1), Vector3.new(x, (sill + lintel) / 2, (R.MaxZ + wz1) / 2))
	local frame = C.White
	deco(part(m, "Sill", Vector3.new(2, 0.6, wz1 - wz0 + 1), CFrame.new(x + 0.6, sill + 0.3, 0), frame))
	deco(part(m, "Lintel", Vector3.new(1.6, 0.8, wz1 - wz0 + 1), CFrame.new(x + 0.4, lintel - 0.4, 0), frame))
	for i = 0, 6 do
		local z = wz0 + i * (wz1 - wz0) / 6
		deco(part(m, "Mullion", Vector3.new(1.2, lintel - sill, 0.7), CFrame.new(x + 0.3, (sill + lintel) / 2, z), frame))
	end
	deco(part(m, "Transom", Vector3.new(1.2, 0.5, wz1 - wz0), CFrame.new(x + 0.3, 13.5, 0), frame))
	local glass = part(m, "Glass", Vector3.new(0.2, lintel - sill, wz1 - wz0), CFrame.new(x, (sill + lintel) / 2, 0), C.Sky)
	glass.Transparency = 0.82
	glass.CastShadow = false
	-- outside: lawn, hedges and a sky panel (seen through the window)
	local out = Instance.new("Model")
	out.Name = "Outside"
	out.Parent = m
	deco(part(out, "Lawn", Vector3.new(80, 1, 160), CFrame.new(R.MinX - 41, -0.6, 0), C.Mint, Enum.Material.Grass))
	deco(part(out, "SkyPanel", Vector3.new(1, 90, 220), CFrame.new(R.MinX - 80, 30, 0), C.Sky))
	local rng = Random.new(8)
	for i = 1, 9 do
		local z = -50 + (i - 1) * 12.5 + rng:NextNumber(-2, 2)
		local r = rng:NextNumber(4, 6.5)
		deco(part(out, "Bush", Vector3.one * r * 2, CFrame.new(R.MinX - 14 - rng:NextNumber(0, 6), r * 0.6, z), Theme.Colors.Good:Lerp(C.Mint, 0.3), Enum.Material.Grass, Enum.PartType.Ball))
	end
	for i = 1, 5 do
		local z = -48 + (i - 1) * 24 + rng:NextNumber(-3, 3)
		local tx = R.MinX - 36 - rng:NextNumber(0, 10)
		deco(part(out, "Trunk", Vector3.new(1.6, 12, 1.6), CFrame.new(tx, 6, z), C.WoodDark, Enum.Material.Wood))
		deco(part(out, "Crown", Vector3.one * rng:NextNumber(11, 15), CFrame.new(tx, 15, z), Theme.Colors.Good, Enum.Material.Grass, Enum.PartType.Ball))
	end
end

local function titleSign(m: Model)
	local okC, Content = pcall(require, ReplicatedStorage.Shared.Content)
	local title = if okC and type(Content) == "table" and type((Content :: any).GameName) == "string" then (Content :: any).GameName else "Fork It Over!"
	local board = part(m, "TitleBoard", Vector3.new(34, 5, 0.6), CFrame.new(4, 18.6, R.MaxZ - 0.5), C.WoodDark, Enum.Material.Wood)
	board.CanCollide = false
	deco(part(m, "TitleFace", Vector3.new(32.6, 3.8, 0.2), CFrame.new(4, 18.6, R.MaxZ - 0.85), C.Cream))
	local face = m:FindFirstChild("TitleFace") :: BasePart
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.CanvasSize = Vector2.new(1300, 150)
	gui.LightInfluence = 0.2
	gui.Parent = face
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Font = Theme.UI.Font
	t.TextScaled = true
	t.Text = string.upper(title)
	t.TextColor3 = C.CakePink
	t.TextStrokeColor3 = C.Ink
	t.TextStrokeTransparency = 0.3
	t.Parent = gui
	-- the face looks toward -Z (into the room): Front is -Z on an unrotated part
end

local function counter(m: Model)
	local c = Instance.new("Model")
	c.Name = "Counter"
	c.Parent = m
	local z = R.MaxZ - 6
	part(c, "Body", Vector3.new(56, 4.2, 4), CFrame.new(4, 2.1, z), C.Wood, Enum.Material.Wood)
	part(c, "Front", Vector3.new(56.4, 3.2, 0.3), CFrame.new(4, 1.9, z - 2.1), C.Peach)
	part(c, "Top", Vector3.new(57, 0.5, 4.8), CFrame.new(4, 4.45, z), C.Cream2, Enum.Material.Marble)
	-- the cake display case
	local case = part(c, "CaseGlass", Vector3.new(16, 3.6, 3.4), CFrame.new(-12, 6.5, z), C.Sky)
	case.Transparency = 0.8
	deco(part(c, "CaseTop", Vector3.new(16.4, 0.3, 3.8), CFrame.new(-12, 8.45, z), C.White))
	deco(part(c, "Shelf", Vector3.new(15.6, 0.2, 3.0), CFrame.new(-12, 6.4, z), C.White))
	-- back shelves with jars
	part(c, "BackShelf", Vector3.new(50, 0.5, 2.5), CFrame.new(4, 11, R.MaxZ - 1.25), C.Wood, Enum.Material.Wood)
	part(c, "BackShelf", Vector3.new(50, 0.5, 2.5), CFrame.new(4, 15.5, R.MaxZ - 1.25), C.Wood, Enum.Material.Wood)
	local rng = Random.new(21)
	local jars = { C.CakePink, C.Butter, C.Mint, C.Peach, C.Side1Light }
	for row, y in { 11.25, 15.75 } do
		for i = 0, 11 do
			local h = rng:NextNumber(1.4, 2.6)
			deco(part(c, "Jar", Vector3.new(h, 1.4, 1.4), CFrame.new(-19 + i * 4 + rng:NextNumber(-0.6, 0.6), y + h / 2, R.MaxZ - 1.3) * CFrame.Angles(0, 0, math.rad(90)), jars[(i + row) % #jars + 1], Enum.Material.SmoothPlastic, Enum.PartType.Cylinder))
		end
	end
end

local function lamps(m: Model)
	local f = Instance.new("Model")
	f.Name = "Lamps"
	f.Parent = m
	for _, o in Cafe.TableSpots do
		local p = o.Position
		deco(part(f, "Cord", Vector3.new(0.15, R.Height - 17, 0.15), CFrame.new(p.X, (R.Height + 17) / 2, p.Z), C.Ink))
		local shade = deco(part(f, "Shade", Vector3.new(1.6, 4.4, 4.4), CFrame.new(p.X, 17, p.Z) * CFrame.Angles(0, 0, math.rad(90)), C.Butter, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder))
		local bulb = deco(part(f, "Bulb", Vector3.one * 1.2, CFrame.new(p.X, 16, p.Z), C.Cream, Enum.Material.Neon, Enum.PartType.Ball))
		bulb.CastShadow = false
		shade.CastShadow = false
		local l = Instance.new("SpotLight")
		l.Face = Enum.NormalId.Bottom
		l.Angle = 75
		l.Range = 26
		l.Brightness = 2.2
		l.Color = Color3.fromRGB(255, 226, 180)
		l.Shadows = true
		l.Parent = bulb
	end
	-- rugs under the tables
	for i, o in Cafe.TableSpots do
		local p = o.Position
		deco(part(f, "Rug", Vector3.new(16, 0.06, 32), CFrame.new(p.X, 0.03, p.Z), if i % 2 == 0 then C.Peach else C.Butter, Enum.Material.Fabric))
	end
end

-- swaps lamps for mesh shades and dresses the counter with cake stands (real cakes under glass domes), mugs and jars
function Cafe.dress(m: Model): boolean
	if m:GetAttribute("Dressed") then
		return true
	end
	if not Mesh.ready("Cafe") then
		return false
	end
	local look = Instance.new("Model")
	look.Name = "Look"
	local lampsF = m:FindFirstChild("Lamps")
	if lampsF then
		for _, c in lampsF:GetChildren() do
			if c.Name == "Shade" then
				local bulb = Table.meshAt(look, "Bulb", CFrame.new(c.Position - Vector3.new(0, 0.2, 0)), C.Cream)
				local shade = Table.meshAt(look, "Shade", CFrame.new(c.Position - Vector3.new(0, 0.2, 0)), C.Butter)
				if bulb and shade then
					bulb.Material = Enum.Material.Neon
					bulb.CastShadow = false
					shade.CastShadow = false
					c.Transparency = 1
				end
			end
		end
	end
	local counterM = m:FindFirstChild("Counter")
	if counterM then
		for _, n in { "CaseGlass", "CaseTop", "Shelf" } do
			local c = counterM:FindFirstChild(n)
			if c then
				c:Destroy()
			end
		end
	end
	local z = R.MaxZ - 6
	local top = 4.7
	local flavours = { "Strawberry", "Choc", "Lemon" }
	for i, x in { -6, 4, 14 } do
		local base = CFrame.new(x, top, z)
		Table.meshAt(look, "Stand", base)
		local cake = Cakes.build(flavours[i])
		Cakes.setGlow(cake, false)
		cake:PivotTo(base * CFrame.new(0, 1.17, 0))
		for _, d in cake:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true
			end
		end
		cake.Parent = look
		local dome = Table.meshAt(look, "Dome", base)
		if dome then
			dome.Transparency = 0.7
			dome.CastShadow = false
		end
	end
	local rng = Random.new(5)
	for i = 0, 4 do
		local mug = Table.meshAt(look, "Mug", CFrame.new(20 + i * 1.6, top, z - 1 + rng:NextNumber(-0.4, 0.4)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0))
		if mug then
			mug.CastShadow = false
		end
	end
	local jarCols = { C.CakePink, C.Mint, C.Butter, C.Side1Light, C.Peach }
	for i = 0, 5 do
		Table.meshAt(look, "Jar", CFrame.new(-21 + i * 1.5, top, z + 0.8), jarCols[i % #jarCols + 1])
	end
	look.Parent = m
	m:SetAttribute("Dressed", true)
	return true
end

function Cafe.build(parent: Instance): Model
	local m = Instance.new("Model")
	m.Name = "Cafe"
	walls(m)
	counter(m)
	titleSign(m)
	lamps(m)
	m.Parent = parent
	return m
end

return Cafe
