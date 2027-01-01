--!strict
--[[
	Props: builds every prop by name, in plain shapes (gameplay engineer). The art pass replaces a builder's body with
	a real model; the contract stays the same:
	- Props.Build(name, cframe, parent): Model     the prop placed so its pivot is at cframe (pivot = its base centre)
	- the returned Model has attributes Kind = name and, when grabbable, Grab = "Rigid" | "Long" | "Drag";
	  Breakable = true for crockery; the cake's part is named "Cake", the fork's tines "Tines";
	  every part of one prop is welded into one rigid assembly (unless noted), so physics sees one body
	- Props.Names: { string }                      every buildable name
	Static room parts (Floor, Walls, Ceiling) are anchored. Everything else is free and unanchored.
	Masses come from density, so a heavier art model must keep roughly the same mass (set CustomPhysicalProperties).
]]

local Config = require(script.Parent.Parent.Config)
local Plane = require(script.Parent.Plane)

local Props = {}

type Spec = {
	size: Vector3,
	at: Vector3, -- offset from the pivot (pivot = base centre)
	shape: string?, -- "Block" | "Ball" | "Cylinder" | "Wedge"
	color: Color3?,
	material: Enum.Material?,
	density: number?,
	friction: number?,
	frictionWeight: number?,
	elasticity: number?,
	rot: CFrame?,
	name: string?,
	transparency: number?,
}

local WOOD = Color3.fromRGB(156, 108, 70)
local DARKWOOD = Color3.fromRGB(104, 70, 48)
local CREAM = Color3.fromRGB(238, 232, 214)
local CHINA = Color3.fromRGB(214, 232, 236)
local CHINA_BLUE = Color3.fromRGB(96, 140, 190)

local function part(model: Model, s: Spec, pivot: CFrame): BasePart
	local p: BasePart
	if s.shape == "Wedge" then
		p = Instance.new("WedgePart")
	else
		local pp = Instance.new("Part")
		if s.shape == "Ball" then
			pp.Shape = Enum.PartType.Ball
		elseif s.shape == "Cylinder" then
			pp.Shape = Enum.PartType.Cylinder
		end
		p = pp
	end
	p.Name = s.name or "Part"
	p.Size = s.size
	p.CFrame = pivot * CFrame.new(s.at) * (s.rot or CFrame.identity)
	p.Color = s.color or WOOD
	p.Material = s.material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Transparency = s.transparency or 0
	p.CustomPhysicalProperties = PhysicalProperties.new(s.density or 0.7, s.friction or 0.5, s.elasticity or 0.05, s.frictionWeight or 1, 1)
	p.Parent = model
	return p
end

-- Weld every part to the first one (one rigid body) and pick the primary part.
local function weldAll(model: Model)
	local parts = {}
	for _, c in model:GetChildren() do
		if c:IsA("BasePart") then
			table.insert(parts, c)
		end
	end
	local root = parts[1]
	local pv = model.WorldPivot
	model.PrimaryPart = root
	root.PivotOffset = root.CFrame:ToObjectSpace(pv) -- the pivot stays at the base centre
	for i = 2, #parts do
		local w = Instance.new("WeldConstraint")
		w.Part0 = root
		w.Part1 = parts[i]
		w.Parent = root
	end
end

local function newModel(name: string, parent: Instance, pivot: CFrame): Model
	local m = Instance.new("Model")
	m.Name = name
	m:SetAttribute("Kind", name)
	m.WorldPivot = pivot
	m.Parent = parent
	return m
end

local function anchorAll(model: Model)
	local pv = model.WorldPivot
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			if not model.PrimaryPart then
				model.PrimaryPart = d
				d.PivotOffset = d.CFrame:ToObjectSpace(pv)
			end
		end
	end
end

local BEAM_Y = 11.0 -- where ropes hang from
local CYL_UP = CFrame.Angles(0, 0, math.rad(90)) -- a Cylinder's axis is X: this stands it up

local builders: { [string]: (Model, CFrame) -> () } = {}
local opts: { [string]: any }? = nil -- per-item options for the builder being run (Props.Build's 4th argument)

-- The room shell: floor (polished planks, slippery), back wall, left wall, and a ceiling beam for the lamp.
builders.Room = function(m, pv)
	part(m, { name = "Floor", size = Vector3.new(90, 2, 16), at = Vector3.new(20, -1, -1), color = Color3.fromRGB(178, 130, 88), material = Enum.Material.WoodPlanks, friction = 0.22, frictionWeight = 2 }, pv)
	part(m, { name = "BackWall", size = Vector3.new(60, 16, 1), at = Vector3.new(11, 8, -5.5), color = Color3.fromRGB(196, 214, 190) }, pv)
	part(m, { name = "LeftWall", size = Vector3.new(1, 16, 16), at = Vector3.new(-10.5, 8, -1), color = Color3.fromRGB(186, 204, 180) }, pv)
	part(m, { name = "Skirting", size = Vector3.new(44, 0.6, 0.2), at = Vector3.new(1, 0.3, -4.95), color = DARKWOOD }, pv)
	part(m, { name = "Beam", size = Vector3.new(24, 0.8, 1), at = Vector3.new(-1, 11.4, Config.PlaneZ), color = DARKWOOD }, pv)
	anchorAll(m)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.CollisionGroup = Plane.ROOM -- shards bounce off the room only
			d.Transparency = 1 -- physics only: the cottage scenery (Models/Room) is what's seen
		end
	end
end

-- A wooden captain's chair with arms and a spindle back (sizes in Config). Anchored: the character never moves.
-- The rug slides under its seat rails (the legs stand clear of the rug's path at the sides).
builders.Chair = function(m, pv)
	local c = Config
	local w, d, seat = c.ChairW, c.ChairD, c.ChairSeatY
	local hw, hd = w / 2, d / 2
	part(m, { name = "Seat", size = Vector3.new(d, 0.35, w - 0.3), at = Vector3.new(0, seat - 0.175, 0), color = WOOD, material = Enum.Material.Wood }, pv)
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			part(m, { name = "Leg", size = Vector3.new(0.3, seat - 0.35, 0.3), at = Vector3.new(sx * (hd - 0.25), (seat - 0.35) / 2, sz * (hw - 0.3)), color = DARKWOOD, material = Enum.Material.Wood }, pv)
		end
		-- arms: a post at the front, the armrest running back to the back posts
		part(m, { name = "ArmPost", size = Vector3.new(0.22, c.ChairArmY - seat, 0.22), at = Vector3.new(-hd + 0.35, seat + (c.ChairArmY - seat) / 2, sx * (hw - 0.2)), color = DARKWOOD, material = Enum.Material.Wood }, pv)
		part(m, { name = "Arm", size = Vector3.new(d + 0.2, 0.22, 0.4), at = Vector3.new(0.1, c.ChairArmY - 0.11, sx * (hw - 0.2)), color = WOOD, material = Enum.Material.Wood }, pv)
		part(m, { name = "BackPost", size = Vector3.new(0.3, c.ChairBackY - seat, 0.3), at = Vector3.new(hd - 0.2, seat + (c.ChairBackY - seat) / 2, sx * (hw - 0.35)), color = DARKWOOD, material = Enum.Material.Wood }, pv)
	end
	part(m, { name = "BackRail", size = Vector3.new(0.4, 0.5, w - 0.2), at = Vector3.new(hd - 0.2, c.ChairBackY - 0.25, 0), color = WOOD, material = Enum.Material.Wood }, pv)
	for i = -2, 2 do
		part(m, { name = "Spindle", size = Vector3.new(0.16, c.ChairBackY - seat - 0.5, 0.16), at = Vector3.new(hd - 0.2, seat + (c.ChairBackY - seat - 0.5) / 2, i * (w - 1.0) / 5), color = DARKWOOD, material = Enum.Material.Wood }, pv)
	end
	anchorAll(m)
	for _, leg in m:GetChildren() do
		if leg.Name == "Leg" then
			(leg :: BasePart).CanCollide = false -- the rug slides in under the chair's legs
		end
	end
end

-- A long, thin rug. Slides on the polished floor (and under the chair, between its legs); grips what stands on it.
builders.Rug = function(m, pv)
	part(m, { name = "Rug", size = Vector3.new(opts and opts.len or Config.RugLen, 0.2, 3.0), at = Vector3.new(0, 0.1, 0), color = Color3.fromRGB(176, 72, 60), material = Enum.Material.Fabric, density = 0.6, friction = 0.75, frictionWeight = 1 }, pv)
	m:SetAttribute("Grab", "Drag")
	weldAll(m)
end

-- A wooden table (sizes in Config): a thick top, an apron (the lip) under its edge, four legs and a low rail all
-- round near the floor. Fork tines catch behind the low rail (drags smoothly) or under the lip (easier to reach,
-- but it pulls high and tips the table). Grippy felt feet: dragged low it slides, pulled high it tips.
builders.Table = function(m, pv)
	local c = Config
	local w, d, top, th = c.TableW, c.TableD, c.TableTopY, c.TableTopThick
	local dens = c.TableDensity
	local ls = c.LegSize
	local castors = opts ~= nil and opts.castors == true -- On Castors: rolls on after every pull
	part(m, { name = "Top", size = Vector3.new(w, th, d), at = Vector3.new(0, top - th / 2, 0), color = WOOD, material = Enum.Material.Wood, density = dens, friction = 0.6 }, pv)
	local inW, inD = w - 2 * c.LipInset, d - 2 * c.LipInset
	local lipY = top - th - c.LipDepth / 2
	part(m, { name = "LipNear", size = Vector3.new(0.12, c.LipDepth, inD), at = Vector3.new(inW / 2 - 0.06, lipY, 0), color = DARKWOOD, density = dens }, pv)
	part(m, { name = "LipFar", size = Vector3.new(0.12, c.LipDepth, inD), at = Vector3.new(-inW / 2 + 0.06, lipY, 0), color = DARKWOOD, density = dens }, pv)
	part(m, { name = "LipBack", size = Vector3.new(inW, c.LipDepth, 0.12), at = Vector3.new(0, lipY, -inD / 2 + 0.06), color = DARKWOOD, density = dens }, pv)
	part(m, { name = "LipFront", size = Vector3.new(inW, c.LipDepth, 0.12), at = Vector3.new(0, lipY, inD / 2 - 0.06), color = DARKWOOD, density = dens }, pv)
	local legH = top - th
	local lx, lz = inW / 2 - ls / 2, inD / 2 - ls / 2
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			part(m, { name = "Leg", size = Vector3.new(ls, legH - 0.1, ls), at = Vector3.new(sx * lx, 0.1 + (legH - 0.1) / 2, sz * lz), color = DARKWOOD, density = dens }, pv)
			part(m, { name = "Foot", size = Vector3.new(ls + 0.04, 0.1, ls + 0.04), at = Vector3.new(sx * lx, 0.05, sz * lz), color = Color3.fromRGB(60, 50, 44), friction = if castors then c.CastorFriction else c.TableFootFriction, frictionWeight = if castors then 100 else 3, density = 1.2 }, pv)
		end
	end
	-- the low rail all round, flush with the legs' outer faces
	local rt = c.RailThick
	local ry = c.RailGap + rt / 2
	part(m, { name = "RailNear", size = Vector3.new(rt, rt, 2 * lz - ls), at = Vector3.new(lx + ls / 2 - rt / 2, ry, 0), color = WOOD, density = dens }, pv)
	part(m, { name = "RailFar", size = Vector3.new(rt, rt, 2 * lz - ls), at = Vector3.new(-lx - ls / 2 + rt / 2, ry, 0), color = WOOD, density = dens }, pv)
	part(m, { name = "RailBack", size = Vector3.new(2 * lx - ls, rt, rt), at = Vector3.new(0, ry, -lz - ls / 2 + rt / 2), color = WOOD, density = dens }, pv)
	part(m, { name = "RailFront", size = Vector3.new(2 * lx - ls, rt, rt), at = Vector3.new(0, ry, lz + ls / 2 - rt / 2), color = WOOD, density = dens }, pv)
	m:SetAttribute("Grab", "Drag")
	weldAll(m)
	if castors then
		-- brass wheels beside the feet, for show (in a folder, so the table's mesh look doesn't hide them)
		local f = Instance.new("Folder")
		f.Name = "Castors"
		f.Parent = m
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				local wheel = part(m, { name = "Wheel", size = Vector3.new(0.16, 0.46, 0.46), at = Vector3.new(sx * lx, 0.23, sz * (lz + ls / 2 + 0.08)), shape = "Cylinder", rot = CFrame.Angles(0, math.rad(90), 0), color = Color3.fromRGB(196, 150, 70), material = Enum.Material.Metal }, pv)
				wheel.Massless = true
				wheel.CanCollide = false
				wheel.CanQuery = false
				wheel.CanTouch = false
				wheel.Parent = f
				local j = Instance.new("WeldConstraint")
				j.Part0 = m.PrimaryPart
				j.Part1 = wheel
				j.Parent = wheel
			end
		end
	end
end

-- The hanging basket: a shallow wicker tray with two posts and a bar behind the cake, on one rope from the beam.
-- It swings in the play plane, and can be hooked, pushed or grabbed. Pivot = the tray's underside.
builders.Basket = function(m, pv)
	local wicker = Color3.fromRGB(188, 140, 82)
	local base = part(m, { name = "Base", size = Vector3.new(2.4, 0.2, 1.6), at = Vector3.new(0, 0.1, 0), color = wicker, material = Enum.Material.WoodPlanks, density = 0.8, friction = 0.9, frictionWeight = 2 }, pv)
	for _, sx in { -1, 1 } do
		part(m, { name = "Side", size = Vector3.new(0.15, 0.5, 1.6), at = Vector3.new(sx * 1.13, 0.45, 0), color = wicker, material = Enum.Material.WoodPlanks, density = 0.8 }, pv)
		part(m, { name = "Post", size = Vector3.new(0.12, 2.2, 0.12), at = Vector3.new(sx * 1.13, 1.7, -0.9), color = DARKWOOD, material = Enum.Material.Wood, density = 0.5 }, pv)
	end
	part(m, { name = "Bar", size = Vector3.new(2.4, 0.15, 0.15), at = Vector3.new(0, 2.8, -0.9), color = DARKWOOD, material = Enum.Material.Wood, density = 0.5 }, pv)
	weldAll(m)
	local hook = part(m, { name = "Hook", size = Vector3.new(0.3, 0.3, 0.3), at = Vector3.new(0, BEAM_Y - pv.Position.Y, 0), color = DARKWOOD }, pv)
	hook.Anchored = true
	hook.CanCollide = false
	local a0 = Instance.new("Attachment")
	a0.Parent = hook
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, 2.8, 0) -- over the middle of the tray, level with the bar
	a1.Parent = base
	local rope = Instance.new("RopeConstraint")
	rope.Attachment0 = a0
	rope.Attachment1 = a1
	rope.Length = BEAM_Y - pv.Position.Y - 2.9
	rope.Visible = true
	rope.Thickness = 0.1
	rope.Color = BrickColor.new("Brown")
	rope.Parent = hook
	-- two thin cords from the rope's end to the bar's ends, for show
	for _, sx in { -1, 1 } do
		local b = Instance.new("Attachment")
		b.Position = Vector3.new(sx * 1.13, 2.7, -0.9)
		b.Parent = base
		local cord = Instance.new("RopeConstraint")
		cord.Attachment0 = a1
		cord.Attachment1 = b
		cord.Length = 2
		cord.Visible = true
		cord.Thickness = 0.06
		cord.Color = BrickColor.new("Brown")
		cord.Enabled = true
		cord.Parent = base
	end
	m:SetAttribute("Grab", "Drag")
end

-- The telephone: a base (stands on the table) and a handset on a curly cord. Ring Ring: the handset goes to his ear.
-- Both are light, and neither breaks. The phone's pivot = its base centre; the handset lies across the cradle.
builders.Phone = function(m, pv)
	part(m, { name = "Base", size = Vector3.new(1.3, 0.55, 1.1), at = Vector3.new(0, 0.28, 0), color = Color3.fromRGB(176, 40, 44), density = 0.9, friction = 0.9, frictionWeight = 3 }, pv)
	m:SetAttribute("Grab", "Rigid")
	weldAll(m)
end
-- The hook of the wall telephone (the telephone itself is scenery): unseen, it only holds the handset and its cord.
builders.PhoneHook = function(m, pv)
	part(m, { name = "Hook", size = Vector3.new(0.2, 0.2, 0.2), at = Vector3.new(0, 0, 0), transparency = 1 }, pv)
	anchorAll(m)
	for _, d in m:GetChildren() do
		(d :: BasePart).CanCollide = false;
		(d :: BasePart).CanQuery = false
	end
end
builders.Handset = function(m, pv)
	part(m, { name = "Handset", size = Vector3.new(1.5, 0.34, 0.4), at = Vector3.new(0, 0.17, 0), color = Color3.fromRGB(176, 40, 44), density = 0.6, friction = 0.9, frictionWeight = 3 }, pv)
	m:SetAttribute("Grab", "Rigid")
	weldAll(m)
end

-- Whistle Stop: a fat kettle on its warmer, with a big switch on the near side (the part named Switch).
builders.Kettle = function(m, pv)
	local brick = Color3.fromRGB(172, 62, 48)
	part(m, { name = "Warmer", size = Vector3.new(1.9, 0.4, 1.5), at = Vector3.new(0, 0.2, 0), color = Color3.fromRGB(60, 62, 70), density = 2.5, friction = 0.9, frictionWeight = 3 }, pv)
	part(m, { name = "Pot", size = Vector3.new(1.2, 1.3, 1.3), at = Vector3.new(-0.15, 1.0, 0), shape = "Cylinder", rot = CYL_UP, color = brick, density = 0.8 }, pv)
	part(m, { name = "Handle", size = Vector3.new(0.9, 0.24, 0.24), at = Vector3.new(0, 1.76, 0), color = Color3.fromRGB(60, 62, 70), density = 0.4 }, pv)
	part(m, { name = "Switch", size = Vector3.new(0.34, 0.62, 0.9), at = Vector3.new(1.12, 0.42, 0), color = Color3.fromRGB(214, 168, 84), density = 0.8 }, pv)
	m:SetAttribute("Grab", "None")
	weldAll(m)
end

-- Catch!: one of Pip's soft parcels. Light and floaty (Session gives it some lift), never breaks.
builders.Parcel = function(m, pv)
	local box = part(m, { name = "Box", size = Vector3.new(0.95, 0.8, 0.9), at = Vector3.new(0, 0, 0), color = Color3.fromRGB(198, 156, 104), density = 0.35, friction = 0.9, elasticity = 0.3 }, pv)
	box.Name = "Box"
	m:SetAttribute("Grab", "Rigid")
	weldAll(m)
end

-- Shut It: the open window sash high on the left wall, and the stool the books wait on.
builders.Sash = function(m, pv)
	part(m, { name = "Board", size = Vector3.new(0.3, 3.4, 3.6), at = Vector3.new(0, 0, 0), color = Color3.fromRGB(176, 216, 232) }, pv)
	local navy = Color3.fromRGB(44, 62, 104)
	for _, s in { { 0, 1.6, 0.3, 3.7 }, { 0, -1.6, 0.3, 3.7 }, { 0, 0, 0.16, 3.5 } } do
		part(m, { name = "Rail", size = Vector3.new(0.44, s[3], s[4]), at = Vector3.new(0, s[2], s[1]), color = navy, material = Enum.Material.Wood }, pv)
	end
	for _, z in { -1.7, 0, 1.7 } do
		part(m, { name = "Stile", size = Vector3.new(0.44, 3.4, if z == 0 then 0.16 else 0.3), at = Vector3.new(0, 0, z), color = navy, material = Enum.Material.Wood }, pv)
	end
	anchorAll(m)
end
builders.Stool = function(m, pv)
	part(m, { name = "Seat", size = Vector3.new(0.3, 1.9, 1.9), at = Vector3.new(0, 2.05, 0), shape = "Cylinder", rot = CYL_UP, color = WOOD, material = Enum.Material.Wood, friction = 0.9 }, pv)
	for _, sx in { -1, 1 } do -- a low rim, so nothing rolls off
		part(m, { name = "Rim", size = Vector3.new(0.14, 0.5, 1.2), at = Vector3.new(sx * 0.94, 2.35, 0), color = DARKWOOD, material = Enum.Material.Wood }, pv)
	end
	for i = 0, 2 do
		local a = math.rad(i * 120 + 30)
		part(m, { name = "Leg", size = Vector3.new(0.2, 1.95, 0.2), at = Vector3.new(math.cos(a) * 0.6, 0.97, math.sin(a) * 0.6), color = DARKWOOD, material = Enum.Material.Wood }, pv)
	end
	anchorAll(m)
end

-- Knock Knock: the door pull, a big brass ring on a springy cord from the beam. Pivot = the ring's middle at rest.
builders.BellRing = function(m, pv)
	local brass = Color3.fromRGB(214, 168, 84)
	local top = part(m, { name = "Ring", size = Vector3.new(1.5, 0.2, 0.3), at = Vector3.new(0, 0.6, 0), color = brass, material = Enum.Material.Metal, density = 0.5 }, pv)
	part(m, { name = "Ring", size = Vector3.new(1.5, 0.24, 0.3), at = Vector3.new(0, -0.6, 0), color = brass, material = Enum.Material.Metal, density = 0.5 }, pv)
	for _, sx in { -1, 1 } do
		part(m, { name = "Ring", size = Vector3.new(0.2, 1.1, 0.3), at = Vector3.new(sx * 0.7, 0, 0), color = brass, material = Enum.Material.Metal, density = 0.5 }, pv)
	end
	weldAll(m)
	local hook = part(m, { name = "Hook", size = Vector3.new(0.3, 0.3, 0.3), at = Vector3.new(0, BEAM_Y - pv.Position.Y, 0), color = DARKWOOD }, pv)
	hook.Anchored = true
	hook.CanCollide = false
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Parent = hook
	a1.Position = Vector3.new(0, 0.1, 0)
	a1.Parent = top
	local mass = top.AssemblyMass
	local sp = Instance.new("SpringConstraint")
	sp.Name = "Cord"
	sp.Attachment0 = a0
	sp.Attachment1 = a1
	sp.Stiffness = Config.BellSpring
	sp.Damping = 6
	sp.FreeLength = BEAM_Y - pv.Position.Y - 0.7 - mass * Config.Gravity / Config.BellSpring -- hangs still at the pivot
	sp.Visible = true
	sp.Thickness = 0.07
	sp.Radius = 0.1
	sp.Coils = 14
	sp.Color = BrickColor.new("Crimson")
	sp.Parent = hook
	m:SetAttribute("Grab", "Drag")
end

-- Bath Time: a round footbath (open at the top) and the citrus that goes in it.
builders.Tub = function(m, pv)
	local wood, hoop = Color3.fromRGB(196, 148, 96), Color3.fromRGB(110, 150, 156)
	part(m, { name = "Bottom", size = Vector3.new(3.4, 0.2, 2.8), at = Vector3.new(0, 0.1, 0), color = wood, material = Enum.Material.Wood, friction = 1 }, pv)
	for _, sx in { -1, 1 } do
		part(m, { name = "Wall", size = Vector3.new(0.25, 1.7, 2.8), at = Vector3.new(sx * 1.68, 0.85, 0), color = wood, material = Enum.Material.Wood }, pv)
		part(m, { name = "Hoop", size = Vector3.new(0.32, 0.18, 2.9), at = Vector3.new(sx * 1.68, 1.35, 0), color = hoop, material = Enum.Material.Metal }, pv)
	end
	part(m, { name = "Back", size = Vector3.new(3.4, 1.7, 0.25), at = Vector3.new(0, 0.85, -1.3), color = wood, material = Enum.Material.Wood }, pv)
	local front = part(m, { name = "Front", size = Vector3.new(3.4, 1.1, 0.25), at = Vector3.new(0, 0.55, 1.3), color = wood, material = Enum.Material.Wood }, pv)
	front.CanCollide = true
	-- a folding screen behind it: the backboard, so a long throw drops in
	for i = 0, 2 do
		part(m, { name = "Screen", size = Vector3.new(0.2, 7, 1.05), at = Vector3.new(-1.95 - (i % 2) * 0.12, 3.5, (i - 1) * 1.05), color = if i == 1 then Color3.fromRGB(244, 238, 224) else Color3.fromRGB(226, 218, 196), material = Enum.Material.Fabric, elasticity = 0 }, pv)
	end
	for _, y in { 0.1, 7 } do
		part(m, { name = "ScreenRail", size = Vector3.new(0.34, 0.16, 3.2), at = Vector3.new(-2.0, y, 0), color = DARKWOOD, material = Enum.Material.Wood }, pv)
	end
	part(m, { name = "Water", size = Vector3.new(3.1, 0.1, 2.4), at = Vector3.new(0, 0.95, 0), color = Color3.fromRGB(150, 214, 224), material = Enum.Material.Glass, transparency = 0.35 }, pv).CanCollide = false
	anchorAll(m)
end
builders.Citrus = function(m, pv)
	part(m, { name = "Fruit", size = Vector3.one * 0.8, at = Vector3.new(0, 0.4, 0), shape = "Ball", color = Color3.fromRGB(246, 206, 70), density = 0.6, friction = 0.8, elasticity = 0.15 }, pv)
	local leaf = part(m, { name = "Leaf", size = Vector3.new(0.3, 0.05, 0.16), at = Vector3.new(0.1, 0.8, 0), color = Color3.fromRGB(92, 140, 84), density = 0.1 }, pv)
	leaf.CanCollide = false
	m:SetAttribute("Grab", "Rigid")
	weldAll(m)
end

-- Biscuit, asleep. Poked with the tines it hops toward him and sleeps on (Session.StepCat). Soft, light, shoveable.
builders.Cat = function(m, pv)
	local ginger = Color3.fromRGB(214, 132, 62)
	part(m, { name = "Loaf", size = Vector3.new(2.0, 0.8, 1.5), at = Vector3.new(0, 0.4, 0), color = ginger, material = Enum.Material.Fabric, density = 0.5, friction = 0.4 }, pv)
	part(m, { name = "Rump", size = Vector3.new(1, 1, 1), at = Vector3.new(-0.6, 0.5, 0), shape = "Ball", color = ginger, material = Enum.Material.Fabric, density = 0.5, friction = 0.4 }, pv)
	part(m, { name = "Head", size = Vector3.new(0.9, 0.9, 0.9), at = Vector3.new(0.95, 0.5, 0), shape = "Ball", color = ginger, material = Enum.Material.Fabric, density = 0.5, friction = 0.4 }, pv)
	m:SetAttribute("Grab", "Drag")
	weldAll(m)
end

-- The Birthday Express: a toy engine and a flat wagon with low ends, driven along the floor by a motor with a
-- limited pull (Session.StepTrain sets its speed). The pivot is the wagon's middle, on the floor. Not grabbable.
builders.Train = function(m, pv)
	local red, navy = Color3.fromRGB(176, 52, 44), Color3.fromRGB(44, 62, 104)
	local wagon = part(m, { name = "Wagon", size = Vector3.new(2.2, 0.3, 1.6), at = Vector3.new(0, 0.55, 0), color = navy, material = Enum.Material.Wood, density = 1.5, friction = 0.9, frictionWeight = 2 }, pv)
	for _, sx in { -1, 1 } do
		part(m, { name = "End", size = Vector3.new(0.12, 0.3, 1.6), at = Vector3.new(sx * 1.04, 0.8, 0), color = navy, material = Enum.Material.Wood, density = 0.8 }, pv)
	end
	part(m, { name = "Boiler", size = Vector3.new(1.4, 1.0, 1.0), at = Vector3.new(-2.1, 0.9, 0), color = red, material = Enum.Material.Wood, density = 0.8 }, pv)
	part(m, { name = "Chassis", size = Vector3.new(3.6, 0.35, 1.2), at = Vector3.new(-0.9, 0.2, 0), color = DARKWOOD, density = 2.0, friction = 0.02, frictionWeight = 100 }, pv)
	weldAll(m)
	local a = Instance.new("Attachment")
	a.Name = "Motor"
	a.Parent = wagon
	local lv = Instance.new("LinearVelocity")
	lv.Name = "Drive"
	lv.Attachment0 = a
	lv.RelativeTo = Enum.ActuatorRelativeTo.World
	lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Line
	lv.LineDirection = Vector3.xAxis
	lv.LineVelocity = 0
	lv.MaxForce = Config.TrainForce
	lv.Parent = wagon
	m:SetAttribute("Grab", "None") -- on the play plane, but the hand can't take hold of it
end

-- A heavy wooden crate (crockery stands on it). Too heavy to lift far; drags.
builders.Crate = function(m, pv)
	part(m, { name = "Crate", size = Vector3.new(2.2, 1.5, 2.2), at = Vector3.new(0, 0.75, 0), color = Color3.fromRGB(150, 118, 74), material = Enum.Material.Wood, density = 1.4, friction = 0.6 }, pv)
	part(m, { name = "Slat", size = Vector3.new(2.24, 0.25, 2.24), at = Vector3.new(0, 1.2, 0), color = DARKWOOD, density = 1.4 }, pv)
	m:SetAttribute("Grab", "Drag")
	weldAll(m)
end

-- The plate under the cake (breakable china): a shallow dish with a raised rim, grippy underneath, so steady pulls
-- carry the cake safely and only jerks or tipping lose it.
builders.Plate = function(m, pv)
	part(m, { name = "Plate", size = Vector3.new(0.2, 1.9, 1.9), at = Vector3.new(0, 0.1, 0), shape = "Cylinder", rot = CYL_UP, color = CREAM, density = 1.0, friction = 0.9, frictionWeight = 2 }, pv)
	for i = 0, 7 do
		local a = i * math.pi / 4
		part(m, { name = "Rim", size = Vector3.new(0.12, 0.14, 0.78), at = Vector3.new(math.cos(a) * 0.9, 0.27, math.sin(a) * 0.9), rot = CFrame.Angles(0, -a, 0), color = CREAM, density = 1.0, friction = 0.9 }, pv)
	end
	m:SetAttribute("Grab", "Rigid")
	m:SetAttribute("Breakable", true)
	weldAll(m)
end

-- The cake slice: a tall wedge, sticky (high friction) so it never creeps off by itself.
builders.Cake = function(m, pv)
	part(m, { name = "Cake", size = Vector3.new(0.9, 1.0, 1.3), at = Vector3.new(0, 0.5, 0), color = Color3.fromRGB(238, 196, 150), density = 0.5, friction = 1.0, frictionWeight = 3, rot = CFrame.Angles(0, math.rad(90), 0) }, pv)
	part(m, { name = "Icing", size = Vector3.new(0.92, 0.18, 1.32), at = Vector3.new(0, 1.05, 0), color = Color3.fromRGB(120, 70, 150), density = 0.3, rot = CFrame.Angles(0, math.rad(90), 0) }, pv)
	m:SetAttribute("Grab", "Rigid")
	weldAll(m)
end

builders.Teacup = function(m, pv)
	part(m, { name = "Cup", size = Vector3.new(0.6, 0.62, 0.62), at = Vector3.new(0, 0.3, 0), shape = "Cylinder", rot = CYL_UP, color = CHINA, density = 0.9 }, pv)
	part(m, { name = "Handle", size = Vector3.new(0.12, 0.3, 0.2), at = Vector3.new(0.38, 0.32, 0), color = CHINA_BLUE, density = 0.9 }, pv)
	m:SetAttribute("Grab", "Rigid")
	m:SetAttribute("Breakable", true)
	weldAll(m)
end

builders.Saucer = function(m, pv)
	part(m, { name = "Saucer", size = Vector3.new(0.14, 1.0, 1.0), at = Vector3.new(0, 0.07, 0), shape = "Cylinder", rot = CYL_UP, color = CHINA_BLUE, density = 0.9 }, pv)
	m:SetAttribute("Grab", "Rigid")
	m:SetAttribute("Breakable", true)
	weldAll(m)
end

builders.Teapot = function(m, pv)
	part(m, { name = "Pot", size = Vector3.new(1.2, 1.2, 1.2), at = Vector3.new(0, 0.6, 0), shape = "Ball", color = CHINA_BLUE, density = 0.9 }, pv)
	part(m, { name = "Spout", size = Vector3.new(0.6, 0.18, 0.18), at = Vector3.new(-0.75, 0.75, 0), color = CHINA_BLUE, density = 0.9, rot = CFrame.Angles(0, 0, math.rad(-35)) }, pv)
	part(m, { name = "Lid", size = Vector3.new(0.2, 0.5, 0.5), at = Vector3.new(0, 1.22, 0), shape = "Cylinder", rot = CYL_UP, color = CHINA, density = 0.9 }, pv)
	m:SetAttribute("Grab", "Rigid")
	m:SetAttribute("Breakable", true)
	weldAll(m)
end

-- Level 3's glass cake stand: a small round foot, a tall thin stem and a wide dish. Top-heavy with the cake on it,
-- so a jerk sets it rocking and a yank topples it. Breakable.
builders.CakeStand = function(m, pv)
	local glass = Color3.fromRGB(200, 226, 232)
	local h = Config.StandH
	part(m, { name = "Foot", size = Vector3.new(0.15, 1.2, 1.2), at = Vector3.new(0, 0.075, 0), shape = "Cylinder", rot = CYL_UP, color = glass, material = Enum.Material.Glass, density = 1.6, friction = 0.6, transparency = 0.2 }, pv)
	part(m, { name = "Stem", size = Vector3.new(0.2, h - 0.27, 0.2), at = Vector3.new(0, 0.15 + (h - 0.27) / 2, 0), color = glass, material = Enum.Material.Glass, density = 1.2, transparency = 0.2 }, pv)
	part(m, { name = "Dish", size = Vector3.new(0.12, 2.0, 2.0), at = Vector3.new(0, h - 0.06, 0), shape = "Cylinder", rot = CYL_UP, color = glass, material = Enum.Material.Glass, density = 1.0, friction = 0.9, transparency = 0.2 }, pv)
	m:SetAttribute("Grab", "Rigid")
	m:SetAttribute("Breakable", true)
	weldAll(m)
end

-- A heavy book: throwable, never breaks.
builders.Book = function(m, pv)
	part(m, { name = "Book", size = Vector3.new(1.1, 0.35, 0.8), at = Vector3.new(0, 0.175, 0), color = Color3.fromRGB(70, 90, 140), density = 1.1, friction = 0.6 }, pv)
	m:SetAttribute("Grab", "Rigid")
	weldAll(m)
end

-- The very long fork: a real four-tined dinner fork on a very long handle (sizes in Config). Local +X runs from the
-- handle end (pivot) to the tine tips; every part's X axis runs along the fork, so a held fork is pointed by its X
-- axis. The head (neck, dished palm with raised sides, four tines whose ends turn up) is heavy, so the tip sags.
-- Every tine segment is named "Tines" (they spear the cake and catch rails).
builders.Fork = function(m, pv)
	local c = Config
	local steel = Color3.fromRGB(190, 196, 204)
	local L, hw, hl = c.ForkLen, c.ForkHeadW, c.ForkHeadL
	local tt, hd = c.ForkTineThick, c.ForkHeadDensity
	local y = 0.17
	local shaftEnd = L - hl
	part(m, { name = "Grip", size = Vector3.new(2.2, 0.34, 0.34), at = Vector3.new(1.1, y, 0), color = DARKWOOD, density = 0.6, friction = 0.8 }, pv)
	part(m, { name = "Shaft", size = Vector3.new(shaftEnd - 2.2, 0.2, 0.2), at = Vector3.new((2.2 + shaftEnd) / 2, y, 0), color = steel, material = Enum.Material.Metal, density = 1.5 }, pv)
	local neckL, palmL = 0.4, 0.8
	local tineL = hl - neckL - palmL
	part(m, { name = "Neck", size = Vector3.new(neckL, 0.14, 0.45), at = Vector3.new(shaftEnd + neckL / 2, y, 0), color = steel, material = Enum.Material.Metal, density = hd }, pv)
	local palmX = shaftEnd + neckL + palmL / 2
	part(m, { name = "Palm", size = Vector3.new(palmL, 0.1, hw), at = Vector3.new(palmX, y, 0), color = steel, material = Enum.Material.Metal, density = hd }, pv)
	for _, sz in { -1, 1 } do
		-- the dish: raised sides
		part(m, { name = "PalmRim", size = Vector3.new(palmL, 0.12, 0.08), at = Vector3.new(palmX, y + 0.08, sz * (hw / 2 - 0.04)), color = steel, material = Enum.Material.Metal, density = hd }, pv)
	end
	local gap = (hw - 4 * tt) / 3
	local straight = tineL * 0.62
	local bentL = tineL - straight
	local a = math.rad(c.ForkTineCurve)
	for i = 0, 3 do
		local z = -hw / 2 + tt / 2 + i * (tt + gap)
		local x0 = shaftEnd + neckL + palmL
		part(m, { name = "Tines", size = Vector3.new(straight, tt, tt), at = Vector3.new(x0 + straight / 2, y, z), color = steel, material = Enum.Material.Metal, density = hd, friction = 0.4 }, pv)
		-- the end turns up (rotated about Z, still running along +X)
		local cx = x0 + straight + math.cos(a) * bentL / 2
		local cy = y + math.sin(a) * bentL / 2
		part(m, { name = "Tines", size = Vector3.new(bentL, tt, tt), at = Vector3.new(cx, cy, z), rot = CFrame.Angles(0, 0, a), color = steel, material = Enum.Material.Metal, density = hd, friction = 0.4 }, pv)
	end
	m:SetAttribute("Grab", "Long")
	weldAll(m)
end

-- The umbrella stand the fork waits in: a fat enamel pot with a brass rim. For show: nothing collides with it.
builders.ForkStand = function(m, pv)
	local teal, brass = Color3.fromRGB(96, 140, 136), Color3.fromRGB(206, 164, 92)
	for _, s in { { 0.95, 0.12, 0, brass }, { 0.86, 0.5, 0.12, teal }, { 0.94, 0.5, 0.6, teal }, { 1.06, 0.14, 1.1, brass } } do
		part(m, { name = "Pot", size = Vector3.new(s[2] :: number, s[1] :: number, s[1] :: number), at = Vector3.new(0, (s[3] :: number) + (s[2] :: number) / 2, 0), shape = "Cylinder", rot = CYL_UP, color = s[4] :: Color3 }, pv)
	end
	anchorAll(m)
	for _, d in m:GetChildren() do
		if d:IsA("BasePart") then
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		end
	end
end

-- A lamp hanging from the beam on a cord, high over the gap: swings when hit, gets in the way of a fork swung high. The anchor is anchored;
-- the shade hangs on a RopeConstraint. Pivot = the ceiling point.
builders.Lamp = function(m, pv)
	local anchor = part(m, { name = "Hook", size = Vector3.new(0.3, 0.3, 0.3), at = Vector3.new(0, 0, 0), color = DARKWOOD }, pv)
	anchor.Anchored = true
	local shade = part(m, { name = "Shade", size = Vector3.new(1.0, 1.4, 1.4), at = Vector3.new(0, -4.1, 0), shape = "Cylinder", rot = CYL_UP, color = Color3.fromRGB(236, 200, 110), density = 0.5 }, pv)
	local bulb = part(m, { name = "Bulb", size = Vector3.new(0.5, 0.5, 0.5), at = Vector3.new(0, -4.7, 0), shape = "Ball", color = Color3.fromRGB(255, 244, 200), material = Enum.Material.Neon, density = 0.5 }, pv)
	local w = Instance.new("WeldConstraint")
	w.Part0 = shade
	w.Part1 = bulb
	w.Parent = shade
	local a0 = Instance.new("Attachment")
	a0.Parent = anchor
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0.5, 0, 0) -- shade top (the cylinder axis is X before the stand-up rotation)
	a1.Parent = shade
	local rope = Instance.new("RopeConstraint")
	rope.Attachment0 = a0
	rope.Attachment1 = a1
	rope.Length = 3.6
	rope.Visible = true
	rope.Thickness = 0.06
	rope.Color = BrickColor.new("Black")
	rope.Parent = anchor
	m.PrimaryPart = shade
	shade.PivotOffset = shade.CFrame:ToObjectSpace(pv)
	m:SetAttribute("Grab", "Drag")
end

-- Shards of broken china: small flat wedges, for show only (not grabbable, off the play plane, bouncing off the
-- room and nothing else).
builders.Shard = function(m, pv)
	local p = part(m, { name = "Shard", size = Vector3.new(0.08, 0.32, 0.42), at = Vector3.new(0, 0.05, 0), shape = "Wedge", color = CHINA, density = 0.9, friction = 0.6, rot = CFrame.Angles(0, 0, math.rad(90)) }, pv)
	p.CollisionGroup = Plane.SHARD
	p.CanQuery = false
	weldAll(m)
end

Props.Names = {}
for k in builders do
	table.insert(Props.Names, k)
end
table.sort(Props.Names)

function Props.Build(name: string, cframe: CFrame, parent: Instance, options: { [string]: any }?): Model
	local b = builders[name]
	assert(b, "no prop named " .. name)
	local m = newModel(name, parent, cframe)
	opts = options
	b(m, cframe)
	opts = nil
	return m
end

return Props
