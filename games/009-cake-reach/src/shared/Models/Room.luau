--!strict
--[[
	Models/Room: Mortimer's cottage living room, the scenery behind and around the play area (owner: world-builder).
	Art: assets/room/build.py (our own textured meshes). Frame = world studs, floor top y = 0, camera looks toward -Z;
	the engineer's Room shell (Sim/Props) has its back wall face at z = -5 and left wall face at x = -10, so every
	visible surface here sits a hair in front of those. The room is long (x -10 .. 33): the play view sees the left
	part, the finish pan shows the right end, where the WallPhone hangs on the end wall (x 33) in the play plane.
	The floor from x -9 to 32, z -4.6 to 4 stays clear for the chair's travel: all scenery there is behind z -4.62.

	Room.Build(parent: Instance?): Model
		Idempotent: returns parent.Scenery if it exists. Builds at once with plain parts (the fallback), then (server)
		loads the meshes in the background and swaps them in; the fallback parts are hidden when the meshes land.
		Always built: the outer shell (so the sun only comes in through the back window), the window view, the fire's
		light and flames (flicker), the floor lamp's glow, the pendulum clock (swings), dust in the window light.
	Room.ApplyLighting()          bright, even afternoon daylight (sun behind the house, in by the back window, high ambient)
	Room.LoadMeshes(): boolean    YIELDS (server only): InsertService:LoadAsset(RoomIds.Room) into ReplicatedStorage
	                              .Assets.Room (flat Model, one MeshPart per node). true when the meshes are there.
	Room.Skin(name, pivot): Model?
		A Model holding a clone of a play-prop skin ("CakeSlice", "Plate"; "Rug" is gone: nil) placed for a prop whose Layout pivot is `pivot`
		(weld it to the prop; it is unanchored, massless, no collision). nil until the meshes have loaded.
	Room.Nodes                    node name -> { c = centre, s = size } (from assets/out/room.json)
	Room.Stats(model): { parts: number, tris: number }
]]

local InsertService = game:GetService("InsertService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local RoomIds = require(script.Parent.RoomIds)
local RoomNodes = require(script.Parent.RoomNodes)

local Room = {}
Room.Nodes = RoomNodes.Nodes

local rgb = Color3.fromRGB
local X0, X1, Z0, Z1 = -10, 33, -5, 27
local CEIL, WAIN = 11.8, 3.6
local FX = 16
local WIN_X0, WIN_X1, WIN_Y0, WIN_Y1 = -5.5, -0.5, 5.6, 9.2 -- the big window in the back wall
local BZ = Z0 - 2 -- the shell's back wall (behind the recessed firebox), the view further back still
local PHONE = Vector3.new(32.4, 6.6, 1.6)
-- the floor lamp, front left: clear of the table and the cake from every camera distance. The mesh was sculpted at
-- LAMP_ART, so its two nodes are shifted by the difference.
local LAMP = Vector3.new(-8.9, 0, 8)
local LAMP_ART = Vector3.new(-8.1, 0, 5.4)
local CLOCK = Vector3.new(3.1, 8.9, Z0)
local SKINS = { Rug = Vector3.new(-1.9, 0, 0.2), CakeSlice = Vector3.new(0, 0, 0), Plate = Vector3.new(0, 0, 0) }
local EMISSIVE = { Fire = true, WindowView = true }
-- nodes never shown: the foreground side table stood in the camera's way on narrow screens (tests/09_room)
local HIDDEN = { Foreground = true }

-- the stylised cottage palette (assets/room/build.py): sage, cream, honey, brick, navy, brass
local C = {
	Sage = rgb(160, 184, 152),
	Cream = rgb(242, 232, 206),
	Walnut = rgb(242, 188, 96), -- the honey floor
	Oak = rgb(150, 96, 58),
	Stone = rgb(176, 160, 136),
	Soot = rgb(54, 40, 36),
	Duck = rgb(96, 140, 136),
	Navy = rgb(52, 68, 108),
	Linen = rgb(255, 226, 170),
	Brass = rgb(216, 168, 76),
	Fire = rgb(255, 170, 70),
	Sky = rgb(150, 204, 246),
	Sun = rgb(255, 240, 210),
}

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?,
	fallback: boolean?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if fallback then
		p:SetAttribute("Fallback", true)
	end
	p.Parent = parent
	return p
end

local function at(x: number, y: number, z: number): CFrame
	return CFrame.new(x, y, z)
end

-- ------------------------------------------------------------------ shell: closes the room (casts the shadows)
local DEEP = 160 -- the shell runs this far toward the camera: CamMath's camera is at z 27..80 (aspect 3..0.5)

local function buildShell(m: Model)
	-- No front wall: the camera must always see in (it stands at z 27 on 16:9 and far further back on narrow
	-- screens). The sun is kept out instead by its direction: high behind the house (ApplyLighting), so it travels
	-- toward +Z and only enters through the back window; the open front faces away from it.
	local f = Instance.new("Folder")
	f.Name = "Shell"
	f.Parent = m
	local w, h = X1 - X0, CEIL
	local cx = (X0 + X1) / 2
	local d = DEEP - BZ + 2
	local cz = (BZ - 1 + DEEP) / 2
	part(f, "Roof", Vector3.new(w + 6, 1, d), at(cx, CEIL + 0.55, cz), C.Oak)
	part(f, "Right", Vector3.new(1, h + 2, d), at(X1 + 0.6, h / 2, cz), C.Sage)
	part(f, "Left", Vector3.new(1, h + 2, d), at(X0 - 0.75, h / 2, cz), C.Sage)
	part(f, "Under", Vector3.new(w + 6, 1, d), at(cx, -0.75, cz), C.Walnut)
	-- the back, with the window opening
	local bz = BZ - 0.5
	local lw, rw = WIN_X0 - (X0 - 3), (X1 + 3) - WIN_X1
	part(f, "BackA", Vector3.new(lw, h + 2, 1), at(X0 - 3 + lw / 2, h / 2, bz), C.Sage)
	part(f, "BackB", Vector3.new(rw, h + 2, 1), at(WIN_X1 + rw / 2, h / 2, bz), C.Sage)
	part(f, "BackC", Vector3.new(WIN_X1 - WIN_X0, WIN_Y0 + 1, 1), at((WIN_X0 + WIN_X1) / 2, (WIN_Y0 - 1) / 2, bz), C.Sage)
	part(f, "BackD", Vector3.new(WIN_X1 - WIN_X0, h + 1 - WIN_Y1, 1), at((WIN_X0 + WIN_X1) / 2, (WIN_Y1 + h + 1) / 2, bz),
		C.Sage)
	-- past the meshes' end (z 27) the room carries on in plain parts, seen only at the edges of narrow screens
	local e = DEEP - Z1
	local ez = (Z1 + DEEP) / 2
	part(f, "FloorOn", Vector3.new(w, 0.2, e), at(cx, -0.1, ez), C.Walnut, Enum.Material.WoodPlanks)
	part(f, "CeilingOn", Vector3.new(w, 0.2, e), at(cx, CEIL + 0.1, ez), rgb(236, 226, 200), Enum.Material.Wood)
	part(f, "WallLOn", Vector3.new(0.2, CEIL, e), at(X0 - 0.1, CEIL / 2, ez), C.Sage, Enum.Material.Fabric)
	part(f, "WallROn", Vector3.new(0.2, CEIL, e), at(X1 + 0.1, CEIL / 2, ez), C.Sage, Enum.Material.Fabric)
end

-- ------------------------------------------------------------------ fallback: plain parts in the room's colours
local function buildFallback(m: Model)
	local f = Instance.new("Folder")
	f.Name = "Fallback"
	f.Parent = m
	local w, cx = X1 - X0, (X0 + X1) / 2
	part(f, "Floor", Vector3.new(w, 0.2, Z1 - Z0), at(cx, -0.09, (Z0 + Z1) / 2), C.Walnut, Enum.Material.WoodPlanks, true)
	part(f, "Wallpaper", Vector3.new(w, CEIL - WAIN, 0.1), at(cx, (CEIL + WAIN) / 2, Z0 + 0.01), C.Sage,
		Enum.Material.Fabric, true)
	part(f, "Wainscot", Vector3.new(w, WAIN, 0.1), at(cx, WAIN / 2, Z0 + 0.06), C.Cream, Enum.Material.Wood, true)
	part(f, "WallpaperL", Vector3.new(0.1, CEIL - WAIN, Z1 - Z0), at(X0 + 0.01, (CEIL + WAIN) / 2, (Z0 + Z1) / 2), C.Sage,
		Enum.Material.Fabric, true).Transparency = 0
	part(f, "WainscotL", Vector3.new(0.1, WAIN, Z1 - Z0), at(X0 + 0.06, WAIN / 2, (Z0 + Z1) / 2), C.Cream,
		Enum.Material.Wood, true)
	part(f, "Ceiling", Vector3.new(w, 0.1, Z1 - Z0), at(cx, CEIL, (Z0 + Z1) / 2), C.Cream, Enum.Material.Wood, true)
	part(f, "ChairRail", Vector3.new(w, 0.18, 0.24), at(cx, WAIN + 0.07, Z0 + 0.16), C.Cream, nil, true)
	for i, zb in { -4.3, 0.2, 6.2, 12.4 } do
		part(f, "Beam" .. i, Vector3.new(w, 0.8, 1.0), at(cx, CEIL - 0.4, zb), C.Oak, Enum.Material.Wood, true)
	end
	-- fireplace, mantel, hearth
	-- fireplace, set into the wall (nothing in front of z -4.62)
	part(f, "Chimney", Vector3.new(6, 5, 0.36), at(FX, 2.5, Z0 + 0.19), C.Stone, Enum.Material.Cobblestone, true)
	part(f, "Firebox", Vector3.new(2.9, 2.5, 0.2), at(FX, 1.25, Z0 + 0.4), C.Soot, nil, true)
	part(f, "Mantel", Vector3.new(6.8, 0.5, 0.36), at(FX, 5.25, Z0 + 0.19), C.Oak, Enum.Material.Wood, true)
	part(f, "PhoneBox", Vector3.new(0.56, 1.44, 0.88), CFrame.new(PHONE), rgb(168, 72, 54), nil, true)
	-- bookshelf in the back-left corner, curtains, the lamp stand, the pictures
	part(f, "Shelf", Vector3.new(3.0, 8.2, 0.36), at(-8.41, 4.1, Z0 + 0.19), C.Duck, Enum.Material.Wood, true)
	for _, x in { WIN_X0 - 0.2, WIN_X1 + 0.2 } do
		part(f, "Curtain", Vector3.new(1.4, 3.4, 0.1), at(x, 7.9, Z0 + 0.24), rgb(212, 160, 62), Enum.Material.Fabric, true)
	end
	part(f, "LampPole", Vector3.new(0.12, 6.2, 0.12), at(LAMP.X, 3.1, LAMP.Z), C.Brass, Enum.Material.Metal, true)
	part(f, "Picture1", Vector3.new(3.1, 2.4, 0.14), at(29, 7.7, Z0 + 0.07), rgb(70, 110, 120), nil, true)
	part(f, "Picture2", Vector3.new(1.7, 2.0, 0.14), at(25.9, 7.9, Z0 + 0.07), rgb(196, 116, 92), nil, true)
	part(f, "ClockCase", Vector3.new(1.24, 2.9, 0.4), at(CLOCK.X, CLOCK.Y, Z0 + 0.2), C.Oak, Enum.Material.Wood, true)
	local rug = part(f, "RugLook", Vector3.new(0.01, 0.01, 0.01), at(0, -5, 0), C.Cream, nil, true)
	rug.Transparency = 1
end

-- ------------------------------------------------------------------ always: light, fire, view, clock, dust
local function buildLife(m: Model)
	local f = Instance.new("Folder")
	f.Name = "Life"
	f.Parent = m
	-- the bright day outside: an unlit picture behind the back window (assets: WindowView, x -12.5 .. 6.5)
	local view = part(f, "View", Vector3.new(19, 12.1, 0.2), at((WIN_X0 + WIN_X1) / 2, 6.65, BZ - 1.2), C.Sky,
		Enum.Material.SmoothPlastic)
	view.CastShadow = false
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Back
	gui.LightInfluence = 0
	gui.Brightness = 1.15
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 20
	gui.Parent = view
	local grad = Instance.new("Frame")
	grad.Size = UDim2.fromScale(1, 1)
	grad.BorderSizePixel = 0
	grad.BackgroundColor3 = Color3.new(1, 1, 1)
	grad.Parent = gui
	local g = Instance.new("UIGradient")
	g.Rotation = 90
	g.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, rgb(86, 168, 240)),
		ColorSequenceKeypoint.new(0.6, rgb(190, 230, 255)),
		ColorSequenceKeypoint.new(0.66, rgb(150, 214, 110)),
		ColorSequenceKeypoint.new(1, rgb(104, 190, 86)),
	})
	g.Parent = grad
	if RoomIds.View > 0 then
		local img = Instance.new("ImageLabel")
		img.Size = UDim2.fromScale(1, 1)
		img.BackgroundTransparency = 1
		img.Image = "rbxassetid://" .. RoomIds.View
		img.ScaleType = Enum.ScaleType.Stretch
		img.Parent = gui
	end
	-- fire: flames (Neon; the mesh replaces them), a flickering light, embers
	local fire = part(f, "FireGlow", Vector3.new(1.6, 0.3, 0.6), at(FX, 0.45, Z0 - 0.55), C.Fire, Enum.Material.Neon)
	fire.CastShadow = false
	for i, o in { -0.45, 0, 0.4 } do
		local fl = part(f, "Flame" .. i, Vector3.new(0.5, 0.9 + (i % 2) * 0.5, 0.4), at(FX + o, 1.0, Z0 - 0.55),
			rgb(255, 170 - i * 20, 60), Enum.Material.Neon, true)
		fl.CastShadow = false
		fl.Transparency = 0.2
	end
	local light = Instance.new("PointLight")
	light.Name = "FireLight"
	light.Color = rgb(255, 176, 100)
	light.Range = 9
	light.Brightness = 1
	light.Shadows = true
	light.Parent = fire
	local embers = Instance.new("ParticleEmitter")
	embers.Name = "Embers"
	embers.Color = ColorSequence.new(rgb(255, 180, 90), rgb(255, 90, 30))
	embers.LightEmission = 1
	embers.Size = NumberSequence.new(0.06, 0)
	embers.Lifetime = NumberRange.new(0.8, 1.6)
	embers.Rate = 6
	embers.Speed = NumberRange.new(1, 2)
	embers.SpreadAngle = Vector2.new(20, 20)
	embers.Acceleration = Vector3.new(0, 1, 0)
	embers.EmissionDirection = Enum.NormalId.Top
	embers.Parent = fire
	-- the floor lamp's glow (foreground left) and a soft fill on Mortimer from the camera side
	local bulb = part(f, "LampBulb", Vector3.new(0.3, 0.3, 0.3), at(LAMP.X, 6.7, LAMP.Z), C.Linen, Enum.Material.Neon)
	bulb.Transparency = 1
	bulb.CastShadow = false
	local ll = Instance.new("PointLight")
	ll.Color = rgb(255, 200, 130)
	ll.Range = 14
	ll.Brightness = 1.2
	ll.Shadows = false
	ll.Parent = bulb
	-- a soft daylight fill on Mortimer from the camera side (keeps him from reading dark against the wall)
	local fill = part(f, "MortFill", Vector3.new(0.3, 0.3, 0.3), at(6.5, 7.5, 5.5), C.Sun)
	fill.Transparency = 1
	fill.CastShadow = false
	local fl = Instance.new("PointLight")
	fl.Color = rgb(255, 244, 228)
	fl.Range = 12
	fl.Brightness = 0.9
	fl.Shadows = false
	fl.Parent = fill
	-- the pendulum (swings by itself, see animate)
	local pend = part(f, "Pendulum", Vector3.new(0.05, 0.9, 0.04), at(CLOCK.X, CLOCK.Y - 0.45, Z0 + 0.43), C.Brass,
		Enum.Material.Metal)
	local bob = part(f, "Bob", Vector3.new(0.32, 0.32, 0.06), at(CLOCK.X, CLOCK.Y - 0.95, Z0 + 0.43), C.Brass,
		Enum.Material.Metal)
	bob.Shape = Enum.PartType.Cylinder
	bob.CFrame = at(CLOCK.X, CLOCK.Y - 0.95, Z0 + 0.43) * CFrame.Angles(0, math.rad(90), 0)
	pend:SetAttribute("Pivot", Vector3.new(CLOCK.X, CLOCK.Y, Z0 + 0.43))
	-- dust drifting in the window light
	local shaft = part(f, "DustShaft", Vector3.new(6, 4, 4), at((WIN_X0 + WIN_X1) / 2, 6, -2.6), C.Sun)
	shaft.Transparency = 1
	shaft.CastShadow = false
	local dust = Instance.new("ParticleEmitter")
	dust.Name = "Dust"
	dust.Color = ColorSequence.new(rgb(255, 246, 226))
	dust.LightEmission = 0.6
	dust.LightInfluence = 0.4
	dust.Size = NumberSequence.new(0.045)
	dust.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.3, 0.35),
		NumberSequenceKeypoint.new(0.7, 0.35),
		NumberSequenceKeypoint.new(1, 1),
	})
	dust.Lifetime = NumberRange.new(6, 10)
	dust.Rate = 10
	dust.Speed = NumberRange.new(0.05, 0.2)
	dust.SpreadAngle = Vector2.new(180, 180)
	dust.Acceleration = Vector3.new(0.02, -0.01, 0)
	dust.Shape = Enum.ParticleEmitterShape.Box
	dust.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	dust.Parent = shaft
end

local function animate(m: Model)
	local life = m:FindFirstChild("Life") :: Folder
	local fire = life:FindFirstChild("FireGlow") :: BasePart
	local light = fire:FindFirstChild("FireLight") :: PointLight
	local pend = life:FindFirstChild("Pendulum") :: BasePart
	local bob = life:FindFirstChild("Bob") :: BasePart
	local pivot = pend:GetAttribute("Pivot") :: Vector3
	local rng = Random.new(7)
	local t, nextFlick, target = 0, 0, 1
	local conn: RBXScriptConnection
	conn = RunService.Heartbeat:Connect(function(dt: number)
		if not m.Parent then
			conn:Disconnect()
			return
		end
		t += dt
		-- fire: wander toward a new brightness every ~0.12 s
		if t >= nextFlick then
			nextFlick = t + rng:NextNumber(0.06, 0.18)
			target = rng:NextNumber(0.8, 1.2)
		end
		light.Brightness += (target - light.Brightness) * math.min(1, dt * 12)
		-- pendulum: one swing a second
		local a = math.rad(9) * math.sin(t * math.pi)
		local cf = CFrame.new(pivot) * CFrame.Angles(0, 0, a)
		pend.CFrame = cf * CFrame.new(0, -0.45, 0)
		bob.CFrame = cf * CFrame.new(0, -0.95, 0) * CFrame.Angles(0, math.rad(90), 0)
	end)
end

-- ------------------------------------------------------------------ meshes
local function assetsFolder(): Folder
	local f = ReplicatedStorage:FindFirstChild("Assets")
	if not f then
		f = Instance.new("Folder")
		f.Name = "Assets"
		f.Parent = ReplicatedStorage
	end
	return f :: Folder
end

local function meshModel(): Model?
	local m = assetsFolder():FindFirstChild("Room")
	return if m and m:IsA("Model") then m else nil
end

function Room.LoadMeshes(): boolean
	if meshModel() then
		return true
	end
	if RoomIds.Room <= 0 or not RunService:IsServer() then
		return false
	end
	for _ = 1, 3 do
		local ok, res = pcall(function()
			return InsertService:LoadAsset(RoomIds.Room)
		end)
		if ok and res then
			local flat = Instance.new("Model")
			flat.Name = "Room"
			for _, d in (res :: Instance):GetDescendants() do
				if d:IsA("MeshPart") then
					local nm = string.gsub(d.Name, "_Node$", "")
					if (nm == "MeshPart" or nm == "") and d.Parent then
						nm = string.gsub(d.Parent.Name, "_Node$", "")
					end
					local info = RoomNodes.Nodes[nm]
					if info then
						d.Name = nm
						d.Anchored = true
						d.CanCollide = false
						d.CanQuery = false
						d.CanTouch = false
						d.CFrame = CFrame.new(info.c)
						d.Parent = flat
					end
				end
			end
			;(res :: Instance):Destroy()
			if #flat:GetChildren() > 0 then
				flat.Parent = assetsFolder()
				return true
			end
		end
		task.wait(2)
	end
	return false
end

local function swapIn(m: Model)
	local src = meshModel()
	if not src or m:FindFirstChild("Meshes") then
		return
	end
	local f = Instance.new("Folder")
	f.Name = "Meshes"
	for _, p in src:GetChildren() do
		if p:IsA("MeshPart") and not SKINS[p.Name] and not HIDDEN[p.Name] then
			local c = p:Clone()
			if EMISSIVE[c.Name] then
				local sa = c:FindFirstChildOfClass("SurfaceAppearance")
				if sa and c.Name == "Fire" then
					sa:Destroy()
				end
				c.CastShadow = false
				if c.Name == "Fire" then
					c.Material = Enum.Material.Neon
					c.Color = C.Fire
				end
			end
			if c.Name == "LampShade" then
				c.CastShadow = false
			end
			if c.Name == "LampShade" or c.Name == "LampStand" then
				c.CFrame += LAMP - LAMP_ART
			end
			c.Parent = f
		end
	end
	f.Parent = m
	local fb = m:FindFirstChild("Fallback")
	if fb then
		for _, p in fb:GetChildren() do
			if p:IsA("BasePart") then
				p.Transparency = 1
				p.CastShadow = false
			end
		end
	end
	-- the mesh's own window view and flames replace the plain ones
	local life = m:FindFirstChild("Life")
	local view = life and life:FindFirstChild("View")
	if view and f:FindFirstChild("WindowView") then
		(f:FindFirstChild("WindowView") :: BasePart).Transparency = 1
	end
	m:SetAttribute("Meshes", true)
end

function Room.Skin(name: string, pivot: CFrame, rugLen: number?): Model?
	local src = meshModel()
	local p = src and src:FindFirstChild(name)
	local info = RoomNodes.Nodes[name]
	if not (p and p:IsA("MeshPart") and info and SKINS[name]) then
		return nil
	end
	local c = p:Clone()
	if name == "Rug" then
		-- the rug skin follows Config.RugLen (the Props rug's length)
		local ok, cfg = pcall(function()
			return require(ReplicatedStorage.Shared.Config) :: any
		end)
		local len = if rugLen then rugLen elseif ok and type(cfg) == "table" and type(cfg.RugLen) == "number" then cfg.RugLen else info.s.X
		c.Size = Vector3.new(len * info.s.X / 11.8, c.Size.Y, c.Size.Z)
	end
	c.Anchored = false
	c.Massless = true
	c.CanCollide = false
	c.CanQuery = false
	c.CanTouch = false
	c.CFrame = pivot * CFrame.new(info.c - SKINS[name])
	-- wrapped in a Model: Sim/Looks hides the prop's own BasePart children, so a bare MeshPart skin would vanish too
	local m = Instance.new("Model")
	m.Name = name .. "Skin"
	c.Parent = m
	m.PrimaryPart = c
	return m :: any
end

-- ------------------------------------------------------------------ lighting
function Room.ApplyLighting()
	-- bright, happy, even daylight: an afternoon sun in the west (in by the window only), high ambient, soft
	-- shadows, a light warm key, no orange gloom
	Lighting.ClockTime = 13.6
	Lighting.GeographicLatitude = -20 -- afternoon sun high behind the house (-Z, a little west): in by the back window
	Lighting.Brightness = 2.4
	Lighting.Ambient = rgb(120, 114, 106)
	Lighting.OutdoorAmbient = rgb(140, 138, 136)
	Lighting.EnvironmentDiffuseScale = 0.5
	Lighting.EnvironmentSpecularScale = 0.4
	Lighting.ShadowSoftness = 0.6
	Lighting.GlobalShadows = true
	Lighting.ColorShift_Top = rgb(255, 240, 218)
	local function fx(class: string, name: string): Instance
		local e = Lighting:FindFirstChild(name)
		if not e then
			e = Instance.new(class)
			e.Name = name
			e.Parent = Lighting
		end
		return e :: Instance
	end
	local cc = fx("ColorCorrectionEffect", "RoomGrade") :: ColorCorrectionEffect
	cc.Saturation = 0.14
	cc.Contrast = 0.1
	cc.Brightness = 0
	cc.TintColor = rgb(255, 252, 246)
	local bl = fx("BloomEffect", "RoomBloom") :: BloomEffect
	bl.Intensity = 0.15
	bl.Size = 20
	bl.Threshold = 1.6
	local dof = fx("DepthOfFieldEffect", "RoomFocus") :: DepthOfFieldEffect
	dof.FocusDistance = 24
	dof.InFocusRadius = 9
	dof.NearIntensity = 0.1
	dof.FarIntensity = 0
end

-- ------------------------------------------------------------------ build
function Room.Build(parent: Instance?): Model
	local par = parent or workspace
	local have = par:FindFirstChild("Scenery")
	if have and have:IsA("Model") then
		return have
	end
	local m = Instance.new("Model")
	m.Name = "Scenery"
	buildShell(m)
	buildFallback(m)
	buildLife(m)
	m.Parent = par
	Room.ApplyLighting()
	animate(m)
	if meshModel() then
		swapIn(m)
	else
		task.spawn(function()
			if RunService:IsServer() then
				Room.LoadMeshes()
			else
				assetsFolder():WaitForChild("Room", 30)
			end
			if m.Parent then
				swapIn(m)
			end
		end)
	end
	return m
end

function Room.Stats(m: Model): { parts: number, tris: number }
	local parts, tris = 0, 0
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			parts += 1
			local info = RoomNodes.Nodes[d.Name]
			if d:IsA("MeshPart") and info then
				tris += info.t
			end
		end
	end
	return { parts = parts, tris = tris }
end

return Room
