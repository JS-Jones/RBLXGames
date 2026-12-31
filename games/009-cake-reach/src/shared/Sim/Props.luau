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

local CYL_UP = CFrame.Angles(0, 0, math.rad(90)) -- a Cylinder's axis is X: this stands it up

local builders: { [string]: (Model, CFrame) -> () } = {}

-- The room shell: floor (polished planks, slippery), back wall, left wall, and a ceiling beam for the lamp.
builders.Room = function(m, pv)
	part(m, { name = "Floor", size = Vector3.new(44, 2, 16), at = Vector3.new(1, -1, -1), color = Color3.fromRGB(178, 130, 88), material = Enum.Material.WoodPlanks, friction = 0.22, frictionWeight = 2 }, pv)
	part(m, { name = "BackWall", size = Vector3.new(44, 16, 1), at = Vector3.new(1, 8, -5.5), color = Color3.fromRGB(196, 214, 190) }, pv)
	part(m, { name = "LeftWall", size = Vector3.new(1, 16, 16), at = Vector3.new(-10.5, 8, -1), color = Color3.fromRGB(186, 204, 180) }, pv)
	part(m, { name = "Skirting", size = Vector3.new(44, 0.6, 0.2), at = Vector3.new(1, 0.3, -4.95), color = DARKWOOD }, pv)
	part(m, { name = "Beam", size = Vector3.new(24, 0.8, 1), at = Vector3.new(-1, 11.4, 0.2), color = DARKWOOD }, pv)
	anchorAll(m)
end

-- A round barrel chair on short legs (the rug can slide under it). Anchored: the character never moves.
builders.Chair = function(m, pv)
	local red = Color3.fromRGB(70, 120, 118)
	part(m, { name = "Base", size = Vector3.new(3.4, 1.3, 3.6), at = Vector3.new(0, 1.05, 0), color = red, material = Enum.Material.Fabric }, pv)
	part(m, { name = "Cushion", size = Vector3.new(3.2, 0.5, 3.2), at = Vector3.new(0, 1.95, 0), color = Color3.fromRGB(90, 146, 140), material = Enum.Material.Fabric }, pv)
	part(m, { name = "Back", size = Vector3.new(0.9, 3.6, 3.8), at = Vector3.new(1.55, 3.4, 0), color = red, material = Enum.Material.Fabric }, pv)
	part(m, { name = "ArmBack", size = Vector3.new(3.0, 1.4, 0.7), at = Vector3.new(0.2, 2.6, -1.75), color = red, material = Enum.Material.Fabric }, pv)
	part(m, { name = "ArmFront", size = Vector3.new(3.0, 1.0, 0.6), at = Vector3.new(0.2, 2.4, 1.8), color = red, material = Enum.Material.Fabric }, pv)
	for _, lx in { -1.4, 1.4 } do
		for _, lz in { -1.5, 1.5 } do
			part(m, { name = "Leg", size = Vector3.new(0.35, 0.4, 0.35), at = Vector3.new(lx, 0.2, lz), color = DARKWOOD }, pv)
		end
	end
	anchorAll(m)
end

-- A wide, thin rug. Slides on the polished floor; grips what stands on it.
builders.Rug = function(m, pv)
	part(m, { name = "Rug", size = Vector3.new(10.8, 0.2, 4.4), at = Vector3.new(0, 0.1, 0), color = Color3.fromRGB(176, 72, 60), material = Enum.Material.Fabric, density = 0.6, friction = 0.75, frictionWeight = 1 }, pv)
	m:SetAttribute("Grab", "Drag")
	weldAll(m)
end

-- A tea trolley: two shelves, four corner posts, glides for feet (no rolling wheels: it slides and tips),
-- a low gallery rail round the top shelf, a push handle on the far (-X) side (pull it and the trolley tips), and a
-- towel rail low on the far side between the shelves (hook the fork behind it and the trolley slides).
builders.Trolley = function(m, pv)
	local w, d = 3.2, 2.2
	local topY, lowY = 3.0, 1.1
	part(m, { name = "Top", size = Vector3.new(w, 0.2, d), at = Vector3.new(0, topY - 0.1, 0), color = WOOD, friction = 0.6 }, pv)
	part(m, { name = "Low", size = Vector3.new(w, 0.2, d), at = Vector3.new(0, lowY - 0.1, 0), color = WOOD }, pv)
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local x, z = sx * (w / 2 - 0.12), sz * (d / 2 - 0.12)
			part(m, { name = "Post", size = Vector3.new(0.2, topY - 0.25, 0.2), at = Vector3.new(x, 0.25 + (topY - 0.25) / 2, z), color = DARKWOOD }, pv)
			part(m, { name = "Glide", size = Vector3.new(0.4, 0.25, 0.4), at = Vector3.new(x, 0.125, z), color = Color3.fromRGB(60, 50, 44), friction = 0.7, frictionWeight = 1, density = 1.2 }, pv)
		end
	end
	-- gallery rail (low lip that keeps the plate on unless it's tipped)
	part(m, { name = "RailN", size = Vector3.new(w, 0.22, 0.1), at = Vector3.new(0, topY + 0.11, d / 2 - 0.05), color = DARKWOOD }, pv)
	part(m, { name = "RailS", size = Vector3.new(w, 0.22, 0.1), at = Vector3.new(0, topY + 0.11, -d / 2 + 0.05), color = DARKWOOD }, pv)
	part(m, { name = "RailE", size = Vector3.new(0.1, 0.22, d), at = Vector3.new(w / 2 - 0.05, topY + 0.11, 0), color = DARKWOOD }, pv)
	part(m, { name = "RailW", size = Vector3.new(0.1, 0.22, d), at = Vector3.new(-w / 2 + 0.05, topY + 0.11, 0), color = DARKWOOD }, pv)
	-- push handle on the far side: two struts and a bar (the fork hooks behind it)
	for _, sz in { -1, 1 } do
		part(m, { name = "Strut", size = Vector3.new(0.6, 0.14, 0.14), at = Vector3.new(-w / 2 - 0.3, topY + 0.55, sz * (d / 2 - 0.2)), color = DARKWOOD }, pv)
		part(m, { name = "StrutUp", size = Vector3.new(0.14, 0.6, 0.14), at = Vector3.new(-w / 2 + 0.05, topY + 0.3, sz * (d / 2 - 0.2)), color = DARKWOOD }, pv)
	end
	part(m, { name = "Handle", size = Vector3.new(d - 0.2, 0.2, 0.2), at = Vector3.new(-w / 2 - 0.6, topY + 0.55, 0), color = Color3.fromRGB(200, 170, 90), shape = "Cylinder", rot = CFrame.Angles(0, math.rad(90), 0), material = Enum.Material.Metal }, pv)
	-- towel rail: low on the far side, between the shelves
	for _, sz in { -1, 1 } do
		part(m, { name = "RailArm", size = Vector3.new(0.5, 0.12, 0.12), at = Vector3.new(-w / 2 - 0.25, 1.9, sz * (d / 2 - 0.2)), color = DARKWOOD }, pv)
	end
	part(m, { name = "TowelRail", size = Vector3.new(d - 0.2, 0.16, 0.16), at = Vector3.new(-w / 2 - 0.5, 1.9, 0), color = Color3.fromRGB(200, 170, 90), shape = "Cylinder", rot = CFrame.Angles(0, math.rad(90), 0), material = Enum.Material.Metal }, pv)
	m:SetAttribute("Grab", "Drag")
	weldAll(m)
end

-- A heavy wooden crate (crockery stands on it). Too heavy to lift far; drags.
builders.Crate = function(m, pv)
	part(m, { name = "Crate", size = Vector3.new(2.2, 1.5, 2.2), at = Vector3.new(0, 0.75, 0), color = Color3.fromRGB(150, 118, 74), material = Enum.Material.Wood, density = 1.4, friction = 0.6 }, pv)
	part(m, { name = "Slat", size = Vector3.new(2.24, 0.25, 2.24), at = Vector3.new(0, 1.2, 0), color = DARKWOOD, density = 1.4 }, pv)
	m:SetAttribute("Grab", "Drag")
	weldAll(m)
end

-- The plate under the cake (breakable china).
builders.Plate = function(m, pv)
	part(m, { name = "Plate", size = Vector3.new(0.2, 1.9, 1.9), at = Vector3.new(0, 0.1, 0), shape = "Cylinder", rot = CYL_UP, color = CREAM, density = 1.0, friction = 0.6 }, pv)
	m:SetAttribute("Grab", "Rigid")
	m:SetAttribute("Breakable", true)
	weldAll(m)
end

-- The cake slice: a tall wedge, sticky (high friction) so it never creeps off by itself.
builders.Cake = function(m, pv)
	part(m, { name = "Cake", size = Vector3.new(0.9, 1.0, 1.3), at = Vector3.new(0, 0.5, 0), color = Color3.fromRGB(238, 196, 150), density = 0.5, friction = 0.9, frictionWeight = 2, rot = CFrame.Angles(0, math.rad(90), 0) }, pv)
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

-- A heavy book: throwable, never breaks.
builders.Book = function(m, pv)
	part(m, { name = "Book", size = Vector3.new(1.1, 0.35, 0.8), at = Vector3.new(0, 0.175, 0), color = Color3.fromRGB(70, 90, 140), density = 1.1, friction = 0.6 }, pv)
	m:SetAttribute("Grab", "Rigid")
	weldAll(m)
end

-- The very long fork: 10 studs along local +X from the handle end (pivot) to the tine tips. Heavy at the tip.
-- Every part's X axis runs along the fork, so a held fork can be pointed by its X axis.
builders.Fork = function(m, pv)
	local steel = Color3.fromRGB(190, 196, 204)
	part(m, { name = "Grip", size = Vector3.new(2.2, 0.34, 0.34), at = Vector3.new(1.1, 0.17, 0), color = DARKWOOD, density = 0.6, friction = 0.8 }, pv)
	part(m, { name = "Shaft", size = Vector3.new(6.4, 0.2, 0.2), at = Vector3.new(5.4, 0.17, 0), color = steel, material = Enum.Material.Metal, density = 1.5 }, pv)
	part(m, { name = "Neck", size = Vector3.new(0.4, 0.16, 0.9), at = Vector3.new(8.8, 0.17, 0), color = steel, material = Enum.Material.Metal, density = 6.0 }, pv)
	for i = 0, 3 do
		local z = -0.36 + i * 0.24
		part(m, { name = "Tines", size = Vector3.new(1.2, 0.12, 0.1), at = Vector3.new(9.6, 0.17, z), color = steel, material = Enum.Material.Metal, density = 6.0, friction = 0.4 }, pv)
	end
	m:SetAttribute("Grab", "Long")
	weldAll(m)
end

-- A lamp hanging from the beam on a cord: swings when hit, gets in the way of the fork. The anchor is anchored;
-- the shade hangs on a RopeConstraint. Pivot = the ceiling point.
builders.Lamp = function(m, pv)
	local anchor = part(m, { name = "Hook", size = Vector3.new(0.3, 0.3, 0.3), at = Vector3.new(0, 0, 0), color = DARKWOOD }, pv)
	anchor.Anchored = true
	local shade = part(m, { name = "Shade", size = Vector3.new(1.0, 1.4, 1.4), at = Vector3.new(0, -5.6, 0), shape = "Cylinder", rot = CYL_UP, color = Color3.fromRGB(236, 200, 110), density = 0.5 }, pv)
	local bulb = part(m, { name = "Bulb", size = Vector3.new(0.5, 0.5, 0.5), at = Vector3.new(0, -6.2, 0), shape = "Ball", color = Color3.fromRGB(255, 244, 200), material = Enum.Material.Neon, density = 0.5 }, pv)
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
	rope.Length = 5.1
	rope.Visible = true
	rope.Thickness = 0.06
	rope.Color = BrickColor.new("Black")
	rope.Parent = anchor
	m.PrimaryPart = shade
	shade.PivotOffset = shade.CFrame:ToObjectSpace(pv)
	m:SetAttribute("Grab", "Drag")
end

-- Shards of broken china: small flat wedges.
builders.Shard = function(m, pv)
	part(m, { name = "Shard", size = Vector3.new(0.08, 0.32, 0.42), at = Vector3.new(0, 0.05, 0), shape = "Wedge", color = CHINA, density = 0.9, friction = 0.6, rot = CFrame.Angles(0, 0, math.rad(90)) }, pv)
	m:SetAttribute("Grab", "Rigid")
	weldAll(m)
end

Props.Names = {}
for k in builders do
	table.insert(Props.Names, k)
end
table.sort(Props.Names)

function Props.Build(name: string, cframe: CFrame, parent: Instance): Model
	local b = builders[name]
	assert(b, "no prop named " .. name)
	local m = newModel(name, parent, cframe)
	b(m, cframe)
	return m
end

return Props
