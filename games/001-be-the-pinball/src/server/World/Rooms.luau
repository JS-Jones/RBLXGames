--!strict
--[[
	World/Rooms: the places no play camera sees (owner: environment-artist).
	- the Overlook ledge and spawn pad just south of the Tar Pit, at table (0, -45, h -6)
	- the hidden Egg Nest room at table (0, 380, h -120) (workspace.World.Nest)
	- the sealed CharacterPark box beside it

	Rooms.Build(world): { spawn: SpawnLocation, nest: { centre, entry, eggs: { CFrame }, camera }, park: CFrame }
]]

local Util = require(script.Parent.Util)
local Signs = require(script.Parent.Signs)
local Valley = require(script.Parent.Valley)

local Theme = Util.Theme
local Layout = Util.Layout
local C = Theme.Colors
local M = Theme.Materials

local Rooms = {}

export type NestInfo = { centre: CFrame, entry: CFrame, eggs: { CFrame }, camera: CFrame }
export type RoomsInfo = { spawn: SpawnLocation, nest: NestInfo, park: CFrame }

local NEST_INNER = Vector3.new(44, 26, 44)

-- A sealed box of 6 slabs around `centre` with the given inner size.
local function box(parent: Instance, centre: Vector3, inner: Vector3, floorColor: Color3, wallColor: Color3)
	local t = 2
	local hx, hy, hz = inner.X / 2, inner.Y / 2, inner.Z / 2
	Util.part(parent, { Name = "Floor", Size = Vector3.new(inner.X + 2 * t, t, inner.Z + 2 * t), CFrame = CFrame.new(centre + Vector3.new(0, -hy - t / 2, 0)), Color = floorColor, Material = M.Bone })
	Util.part(parent, { Name = "Roof", Size = Vector3.new(inner.X + 2 * t, t, inner.Z + 2 * t), CFrame = CFrame.new(centre + Vector3.new(0, hy + t / 2, 0)), Color = wallColor, Material = M.Stone })
	for _, s in { -1, 1 } do
		Util.part(parent, { Name = "Wall", Size = Vector3.new(t, inner.Y, inner.Z + 2 * t), CFrame = CFrame.new(centre + Vector3.new(s * (hx + t / 2), 0, 0)), Color = wallColor, Material = M.Stone })
		Util.part(parent, { Name = "Wall", Size = Vector3.new(inner.X, inner.Y, t), CFrame = CFrame.new(centre + Vector3.new(0, 0, s * (hz + t / 2))), Color = wallColor, Material = M.Stone })
	end
end

local function fallbackNestRoom(): Model
	local m = Instance.new("Model")
	m.Name = "NestRoom"
	box(m, Vector3.zero, NEST_INNER, C.MossDeep, C.StoneDark)
	local floorY = -NEST_INNER.Y / 2
	local bowl = Util.part(m, {
		Name = "Nest",
		Shape = "Cylinder",
		Size = Vector3.new(1.5, 16, 16),
		CFrame = CFrame.new(0, floorY + 0.75, 0) * CFrame.Angles(0, 0, math.pi / 2),
		Color = C.Bark,
		Material = M.Bone,
	})
	for i = 1, 8 do
		local a = i / 8 * 2 * math.pi
		Util.part(m, {
			Name = "Stick",
			Size = Vector3.new(0.8, 0.8, 8),
			CFrame = CFrame.new(math.cos(a) * 7, floorY + 1.8, math.sin(a) * 7) * CFrame.Angles(0, -a + 0.6, 0.2),
			Color = C.BoneShade,
			Material = M.Bone,
		})
	end
	for i = 1, 3 do
		local a = i / 3 * 2 * math.pi
		local att = Instance.new("Attachment")
		att.Name = "Egg" .. i
		att.Position = Vector3.new(math.cos(a) * 3.6, 0.75, math.sin(a) * 3.6)
		att.Parent = bowl
		-- bowl is a cylinder rotated about Z; express the attachment in world-up terms
		att.WorldCFrame = CFrame.new(math.cos(a) * 3.6, floorY + 1.5, math.sin(a) * 3.6)
	end
	local entry = Instance.new("Attachment")
	entry.Name = "Entry"
	entry.Parent = bowl
	entry.WorldCFrame = CFrame.lookAt(Vector3.new(0, floorY + 4, NEST_INNER.Z / 2 - 3), Vector3.new(0, floorY + 4, 0))
	local hole = Util.part(m, {
		Name = "Tunnel",
		Size = Vector3.new(7, 7, 0.4),
		CFrame = CFrame.new(0, floorY + 4, NEST_INNER.Z / 2 - 0.2),
		Color = C.Tar,
		Material = M.Bone,
	})
	Util.part(m, {
		Name = "TunnelFrame",
		Size = Vector3.new(9, 9, 0.2),
		CFrame = CFrame.new(0, floorY + 4, NEST_INNER.Z / 2 - 0.05),
		Color = C.Shrink,
		Material = M.Glow,
	})
	local cam = Instance.new("Attachment")
	cam.Name = "CameraAnchor"
	cam.Parent = hole
	cam.WorldCFrame = CFrame.lookAt(Vector3.new(16, floorY + 18, 18), Vector3.new(0, floorY + 2, 0))
	for i, c in { { -18, -18 }, { 18, -18 }, { -18, 18 } } do
		local crystal = Util.part(m, {
			Name = "Crystal" .. i,
			Size = Vector3.new(2, 7, 2),
			CFrame = CFrame.new(c[1], floorY + 3.5, c[2]) * CFrame.Angles(0.3, i, 0.2),
			Color = C.Glow,
			Material = M.Glow,
		})
		local light = Instance.new("PointLight")
		light.Color = C.Glow
		light.Range = 16
		light.Brightness = 1
		light.Parent = crystal
	end
	m.PrimaryPart = bowl
	m.WorldPivot = CFrame.new()
	return m
end

local function fallbackEgg(): Model
	local m = Instance.new("Model")
	m.Name = "Egg"
	local bottom = Util.part(m, { Name = "Bottom", Shape = "Ball", Size = Vector3.one * 4.5, CFrame = CFrame.new(0, 2.25, 0), Color = C.Bone, Material = M.Bone })
	Util.part(m, { Name = "Top", Shape = "Ball", Size = Vector3.one * 3.8, CFrame = CFrame.new(0, 3.6, 0), Color = C.Bone, Material = M.Bone })
	m.PrimaryPart = bottom
	m.WorldPivot = CFrame.new()
	return m
end

local function findAttachment(root: Instance, names: { string }): Attachment?
	for _, n in names do
		local a = root:FindFirstChild(n, true)
		if a and a:IsA("Attachment") then
			return a
		end
	end
	return nil
end

local function buildNest(world: Model): NestInfo
	local nest = Instance.new("Model")
	nest.Name = "Nest"
	nest.Parent = world
	local centre = Layout.toWorld(0, 380, -120)
	local room = Util.model("NestRoom") or fallbackNestRoom()
	room.Name = "NestRoom"
	-- centre the room's bounding box on the anchor point, world-upright
	local bb = room:GetBoundingBox()
	room:PivotTo(CFrame.new(centre) * CFrame.new(bb.Position):ToObjectSpace(room:GetPivot()))
	room.Parent = nest

	local _, size = room:GetBoundingBox()
	local floorY = centre.Y - size.Y / 2 + 2
	local eggs: { CFrame } = {}
	for i = 1, 3 do
		local att = findAttachment(room, { "NestEgg" .. i, "Egg" .. i, "EggSpot" .. i })
		local cf = if att
			then CFrame.new(att.WorldPosition)
			else CFrame.new(centre.X + (i - 2) * 4.5, floorY + 1.5, centre.Z)
		eggs[i] = cf
		local egg = Util.model("Egg") or fallbackEgg()
		egg.Name = "Egg" .. i
		Util.placeLocal(egg, cf)
		egg.Parent = nest
	end
	local entryAtt = findAttachment(room, { "NestEntry", "Entry", "EntryAnchor" })
	local entry = if entryAtt then entryAtt.WorldCFrame else CFrame.new(centre + Vector3.new(0, -size.Y / 2 + 6, size.Z / 2 - 4))
	local camAtt = findAttachment(room, { "CameraAnchor", "NestCamera", "Camera" })
	local camera = if camAtt
		then camAtt.WorldCFrame
		else CFrame.lookAt(centre + Vector3.new(16, 6, 18), eggs[2].Position)

	-- the room's two signs, if the modeler left the text to World
	local viewer = camera.Position
	for _, spec in { { "EggNestSign", "EggNest" }, { "EggNestLoreSign", "EggNestLore" }, { "LoreSign", "EggNestLore" }, { "NestSign", "EggNest" } } do
		local s = room:FindFirstChild(spec[1], true)
		if s and not s:FindFirstChildWhichIsA("SurfaceGui", true) then
			Signs.text(s, spec[2], viewer, "Ranger")
		end
	end
	if not room:FindFirstChildWhichIsA("SurfaceGui", true) then
		-- no sign parts at all: hang two plank signs on the walls
		local wallZ = centre.Z - size.Z / 2 + 2.6
		Signs.make(nest, "EggNestSign", "EggNest", 16, 6, "Ranger", CFrame.lookAt(Vector3.new(centre.X, floorY + 8, wallZ), Vector3.new(centre.X, floorY + 8, wallZ + 10)), viewer)
		local wallX = centre.X - size.X / 2 + 2.6
		Signs.make(nest, "EggNestLoreSign", "EggNestLore", 16, 7, "Ranger", CFrame.lookAt(Vector3.new(wallX, floorY + 5, centre.Z), Vector3.new(wallX + 10, floorY + 5, centre.Z)), viewer)
	end
	return { centre = CFrame.new(centre), entry = entry, eggs = eggs, camera = camera }
end

local function buildPark(world: Model): CFrame
	local park = Instance.new("Model")
	park.Name = "CharacterParkBox"
	park.Parent = world
	local centre = Layout.toWorld(70, 380, -120)
	box(park, centre, Vector3.new(14, 12, 14), C.MossDeep, C.StoneDark)
	-- the HumanoidRootPart stands about 3 studs above the floor
	return CFrame.new(centre + Vector3.new(0, -6 + 3, 0))
end

local function fallbackSpawnPad(): Model
	local m = Instance.new("Model")
	m.Name = "SpawnPad"
	local sp = Instance.new("SpawnLocation")
	sp.Name = "SpawnLocation"
	sp.Size = Vector3.new(18, 1, 18)
	sp.CFrame = CFrame.new(0, 0.5, 0)
	sp.Anchored = true
	sp.Color = C.Bone
	sp.Material = M.Bone
	sp.TopSurface = Enum.SurfaceType.Smooth
	sp.BottomSurface = Enum.SurfaceType.Smooth
	sp.Parent = m
	Util.part(m, {
		Name = "Ring",
		Shape = "Cylinder",
		Size = Vector3.new(0.2, 21, 21),
		CFrame = CFrame.new(0, 0.1, 0) * CFrame.Angles(0, 0, math.pi / 2),
		Color = C.Glow,
		Material = M.Glow,
		CastShadow = false,
	})
	m.PrimaryPart = sp
	m.WorldPivot = CFrame.new()
	return m
end

local function buildOverlook(world: Model): SpawnLocation
	local ov = Instance.new("Model")
	ov.Name = "Overlook"
	ov.Parent = world
	local top = Layout.toWorld(0, -45, -6)
	local ledge = Util.part(ov, {
		Name = "Ledge",
		Size = Vector3.new(70, top.Y + 6, 46),
		CFrame = CFrame.new(top.X, (top.Y - 6) / 2, top.Z + 2),
		Color = C.Stone,
		Material = M.Stone,
		CanCollide = true,
	})
	ledge.CanQuery = true
	Util.part(ov, {
		Name = "LedgeLip",
		Size = Vector3.new(71, 1.2, 47),
		CFrame = CFrame.new(top.X, top.Y - 0.5, top.Z + 2),
		Color = C.StoneLight,
		Material = M.Stone,
		CanCollide = true,
	})
	Util.part(ov, {
		Name = "LedgeTop",
		Size = Vector3.new(66, 0.4, 42),
		CFrame = CFrame.new(top.X, top.Y + 0.1, top.Z + 2),
		Color = C.MossDeep,
		Material = M.Bone,
		CanCollide = true,
	})
	-- a lower step out front, so the ledge reads as rock rather than a box
	Util.part(ov, {
		Name = "Step",
		Size = Vector3.new(90, top.Y - 6, 30),
		CFrame = CFrame.new(top.X, (top.Y - 6) / 2 - 3, top.Z + 30) * CFrame.Angles(0, math.rad(4), 0),
		Color = C.StoneDark,
		Material = M.Stone,
	})
	local pad = Util.model("SpawnPad") or fallbackSpawnPad()
	pad.Name = "SpawnPad"
	Util.placeLocal(pad, CFrame.lookAt(top + Vector3.new(0, 0.3, 0), top + Vector3.new(0, 0.3, -10)))
	pad.Parent = ov
	local spawn = pad:FindFirstChildWhichIsA("SpawnLocation", true)
	if not spawn then
		local fb = fallbackSpawnPad()
		Util.placeLocal(fb, CFrame.new(top + Vector3.new(0, 0.3, 0)))
		spawn = fb:FindFirstChildWhichIsA("SpawnLocation", true)
		fb.Parent = ov
	end
	assert(spawn and spawn:IsA("SpawnLocation"), "spawn")
	-- GDD 26.3: the terrace lobby owns the only enabled spawn; the Overlook pad stays as dressing
	spawn.Name = "OverlookSpawn"
	spawn.Enabled = false
	spawn.Neutral = false

	-- dressing: 2 dead trees, ferns, a fossil arch, rocks
	Valley.tree(ov, top + Vector3.new(-28, 0, 18), 26, 501, 6)
	Valley.tree(ov, top + Vector3.new(29, 0, 16), 22, 502, -6)
	-- the arch stands at the side, so the hub camera and the gallery shot look past it
	Valley.arch(ov, CFrame.new(top + Vector3.new(-25, 0, 2)) * CFrame.Angles(0, math.rad(90), 0), 30)
	local rng = Random.new(77)
	for _ = 1, 6 do
		Valley.fern(ov, top + Vector3.new(rng:NextNumber(-30, 30), 0.2, rng:NextNumber(4, 22)), rng:NextNumber(4, 7), rng:NextNumber(0, 360))
	end
	for _ = 1, 3 do
		Valley.rock(ov, top + Vector3.new(rng:NextNumber(-32, 32), 0, rng:NextNumber(8, 22)), rng:NextNumber(3, 6), rng:NextNumber(0, 360))
	end
	return spawn
end

function Rooms.Build(world: Model): RoomsInfo
	local spawn = buildOverlook(world)
	local nest = buildNest(world)
	local park = buildPark(world)
	return { spawn = spawn, nest = nest, park = park }
end

return Rooms
