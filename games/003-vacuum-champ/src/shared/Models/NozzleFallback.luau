--!strict
--[[
	Models/NozzleFallback: the Part-built K.O. Nozzle, shown at once and whenever the mesh can't load (contract v2
	§5.3, §6.3; style.md "Nodes"). Owner: world-builder.

	NozzleFallback(opts?): Model "Boss"
		The SAME 14 node parts as the mesh (Torso, Legs, Head, UpperArmL/R, ForearmL/R, GloveL/R, VacBody, Bin, Dust,
		Wand, Wheels), each authored IN PLACE in the crawl pose at the style.md positions, plus an invisible `Root`
		(15 x 20 x 26 at (0, 10, -3)) as the PrimaryPart. Pivot = the floor point under the body centre, facing -Z.
		Detail parts are named "<Node>_<What>" and are already welded (WeldConstraint) to their node, so the rigger
		(Models.NozzleMesh or BossView's self-rig from BossRig.Joints) only adds the Motor6Ds between the 14 nodes.
		Node parts are NOT welded to each other (that would fight the Motor6Ds). opts.anchored = true anchors every
		part (a static statue). Gloves start at Transparency 1 (shown in punch poses only).
	Silhouette: a bald head held up and forward, pillar arms to a wide floor head with 3 white LEDs, a handle loop
	and a crown of cones on the back, a clear bin with dust under the belly, two big wheels at the knees.
	About 55 parts.
]]

local Theme = require(script.Parent.Parent.Theme)
local Util = require(script.Parent.Util)

local C = Theme.Colors
local F = Theme.NozzleMesh.Fallback
local MT = Theme.Materials
local v = Vector3.new
local at = Util.at
local rad = math.rad

-- a cylinder between two points (Roblox cylinders run along X)
local function between(a: Vector3, b: Vector3): (CFrame, number)
	local d = b - a
	return CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, rad(90), 0), d.Magnitude
end

local function NozzleFallback(opts: Util.Opts?): Model
	local o: Util.Opts = opts or {}
	local m = Instance.new("Model")
	m.Name = "Boss"
	local nodes: { [string]: BasePart } = {}

	local function node(name: string, shape: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?): BasePart
		local p = Util.add(m, name, shape, size, cf, color, mat, "Node")
		nodes[name] = p
		return p
	end
	local function detail(nodeName: string, what: string, shape: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?): BasePart
		local p = Util.add(m, nodeName .. "_" .. what, shape, size, cf, color, mat, "Detail")
		local w = Instance.new("WeldConstraint")
		w.Part0 = nodes[nodeName]
		w.Part1 = p
		w.Parent = p
		return p
	end

	local skin, shade = F.Skin, C.SkinShadow
	local metal = MT.Metal

	-- Root (invisible, the PrimaryPart and the Motor6D base)
	local root = Util.add(m, "Root", "Block", v(15, 20, 26), CFrame.new(0, 10, -3), F.Gunmetal, nil, "Root")
	root.Transparency = 1
	root.CastShadow = false

	-- Torso: chest + traps + neck, sloping down from the shoulders to the hips
	node("Torso", "Block", v(10, 6.6, 8.2), at(0, 10.7, -8.6, 8, 0, 0), skin)
	detail("Torso", "Traps", "Block", v(7.4, 2.4, 5.2), at(0, 13.4, -8.6, -12, 0, 0), skin)
	detail("Torso", "Neck", "Cylinder", v(3.2, 3.8, 3.8), at(0, 13.4, -11.2, 0, 0, 90), skin)
	detail("Torso", "Pecs", "Block", v(8.6, 2.4, 1.2), at(0, 9.2, -12.6, 10, 0, 0), shade)

	-- Legs: glutes round the motor, thighs kneeling straight down onto the hubs
	node("Legs", "Block", v(9.4, 5.6, 7.4), at(0, 9.4, 5.6, -6, 0, 0), skin)
	detail("Legs", "ThighL", "Block", v(3.4, 7.6, 4.2), at(-4.4, 5.6, 7.0, -4, 0, 0), skin)
	detail("Legs", "ThighR", "Block", v(3.4, 7.6, 4.2), at(4.4, 5.6, 7.0, -4, 0, 0), skin)

	-- Head: a bald ball held up and forward, heavy brow, square jaw, the gold tooth, the face mark on HIS LEFT (-X)
	node("Head", "Ball", v(4.8, 4.8, 4.8), CFrame.new(0, 15.3, -12.4), skin)
	detail("Head", "Jaw", "Block", v(3.8, 1.9, 3.2), at(0, 13.6, -13.3), skin)
	detail("Head", "Brow", "Block", v(4.0, 0.75, 1.1), at(0, 15.75, -14.35, -8, 0, 0), shade)
	detail("Head", "Nose", "Block", v(1.1, 0.9, 0.7), at(0, 14.75, -14.85), shade)
	detail("Head", "EyeL", "Block", v(0.95, 0.28, 0.12), at(-0.78, 15.2, -14.74), C.Ink)
	detail("Head", "EyeR", "Block", v(0.95, 0.28, 0.12), at(0.78, 15.2, -14.74), C.Ink)
	detail("Head", "Mouth", "Block", v(1.9, 0.18, 0.12), at(0, 13.62, -14.92), C.Ink)
	detail("Head", "Tooth", "Block", v(0.34, 0.3, 0.14), at(-0.27, 13.56, -14.94), C.ChampGold, MT.Neon)
	detail("Head", "MarkA", "Block", v(0.16, 1.5, 0.16), at(-1.45, 16.3, -13.95, -20, 0, 18), C.Ink)
	detail("Head", "MarkB", "Block", v(0.14, 1.0, 0.14), at(-1.95, 16.0, -13.4, -10, 0, 48), C.Ink)
	detail("Head", "EarL", "Block", v(0.4, 1.0, 0.7), at(-2.4, 15.1, -12.2), shade)
	detail("Head", "EarR", "Block", v(0.4, 1.0, 0.7), at(2.4, 15.1, -12.2), shade)

	-- arms: deltoid ball + upper arm, forearm pillar down to a flat hand on the floor head
	for _, s in { { "L", -1 }, { "R", 1 } } do
		local side, sx = s[1] :: string, s[2] :: number
		node("UpperArm" .. side, "Block", v(3.4, 5.0, 3.6), at(sx * 5.1, 9.6, -10.1), skin)
		detail("UpperArm" .. side, "Delt", "Ball", v(4.2, 4.2, 4.2), CFrame.new(sx * 5.3, 11.6, -9.9), skin)
		node("Forearm" .. side, "Block", v(2.9, 4.8, 3.0), at(sx * 4.85, 4.9, -11.3, 6, 0, 0), skin)
		detail("Forearm" .. side, "Hand", "Block", v(2.6, 0.8, 3.2), at(sx * 4.75, 2.75, -12.7), shade)
		local g = node("Glove" .. side, "Ball", v(3.2, 3.2, 3.2), CFrame.new(sx * 4.7, 2.6, -12.6), F.Glove)
		g.Transparency = 1
	end

	-- VacBody: the motor cylinder at the hips, the cone crown, copper rings, the handle loop with the red trigger
	local motorCf, motorLen = between(v(0, 12.4, -1.5), v(0, 12.4, 6.5))
	node("VacBody", "Cylinder", v(motorLen, 6.2, 6.2), motorCf, F.Gunmetal, metal)
	local ringCf = between(v(0, 12.4, 6.0), v(0, 12.4, 6.7))
	detail("VacBody", "MotorRing", "Cylinder", v(0.7, 6.5, 6.5), ringCf, F.Accent, metal)
	local capCf = between(v(0, 12.4, 6.7), v(0, 12.4, 7.2))
	detail("VacBody", "VentCap", "Cylinder", v(0.5, 5.3, 5.3), capCf, C.Charcoal, metal)
	detail("VacBody", "ConePlate", "Cylinder", v(0.7, 7.5, 7.5), at(0, 12.65, -4.0, 0, 0, 90), F.Gunmetal, metal)
	detail("VacBody", "BinRing", "Cylinder", v(0.45, 7.7, 7.7), at(0, 12.1, -4.0, 0, 0, 90), F.Accent, metal)
	detail("VacBody", "Cones", "Cylinder", v(2.2, 6.4, 6.4), at(0, 14.0, -4.0, 0, 0, 90), C.Chrome, metal)
	detail("VacBody", "ConeTop", "Cylinder", v(1.6, 3.4, 3.4), at(0, 15.4, -4.0, 0, 0, 90), C.Chrome, metal)
	detail("VacBody", "HandleFront", "Block", v(1.3, 3.8, 1.3), at(0, 16.9, -1.8), C.Charcoal)
	detail("VacBody", "HandleGrip", "Block", v(1.4, 1.4, 6.4), at(0, 18.9, 1.2), C.Charcoal)
	detail("VacBody", "HandleRear", "Block", v(1.3, 3.8, 1.3), at(0, 16.9, 4.4), C.Charcoal)
	detail("VacBody", "Trigger", "Block", v(0.55, 1.0, 0.7), at(0, 18.0, -0.9), C.FightRed)

	-- Bin (clear) + Dust under the belly on the tilted axis
	local binCf, binLen = between(v(0, 5.6, -3.0), v(0, 12.0, -4.3))
	local bin = node("Bin", "Cylinder", v(binLen, 7.4, 7.4), binCf, F.Bin)
	bin.Transparency = Theme.NozzleMesh.Nodes.Bin.Transparency or 0.5
	bin.CastShadow = false
	local dustCf, dustLen = between(v(0, 5.8, -3.05), v(0, 9.4, -3.75))
	node("Dust", "Cylinder", v(dustLen, 6.6, 6.6), dustCf, Theme.Nozzle.DustPuff.Color, MT.Fabric)

	-- Wand: hose collar, chrome wand, red button, the wide floor head with a copper brush roll and 3 white LEDs
	local wandCf, wandLen = between(v(0, 8.6, -12.75), v(0, 3.2, -13.4))
	node("Wand", "Cylinder", v(wandLen, 1.3, 1.3), wandCf, F.Wand, metal)
	local colCf, colLen = between(v(0, 8.4, -12.8), v(0, 11.9, -12.4))
	detail("Wand", "Collar", "Cylinder", v(colLen, 1.9, 1.9), colCf, F.Gunmetal, metal)
	detail("Wand", "Button", "Block", v(0.5, 0.5, 0.3), at(0, 5.4, -13.95), C.FightRed)
	detail("Wand", "Head", "Block", v(12.4, 2.0, 1.9), at(0, 1.35, -12.8), F.Gunmetal, metal)
	detail("Wand", "Brush", "Cylinder", v(11.7, 2.16, 2.16), CFrame.new(0, 1.2, -14.25), F.Accent, metal)
	detail("Wand", "CapL", "Block", v(0.6, 2.3, 2.6), at(-6.2, 1.3, -13.8), F.Gunmetal, metal)
	detail("Wand", "CapR", "Block", v(0.6, 2.3, 2.6), at(6.2, 1.3, -13.8), F.Gunmetal, metal)
	for i, x in { -3.2, 0, 3.2 } do
		detail("Wand", "Led" .. i, "Block", Theme.NozzleMesh.Leds.Size, CFrame.new(x, 0.42, -15.42), Theme.NozzleMesh.Leds.Idle, MT.Neon)
	end

	-- Wheels: both on the shared axle at the knees
	node("Wheels", "Cylinder", v(12.7, 1.2, 1.2), CFrame.new(0, 2.4, 7.5), C.Chrome, metal)
	for _, sx in { -1, 1 } do
		detail("Wheels", if sx < 0 then "TyreL" else "TyreR", "Cylinder", v(2.6, 4.8, 4.8), CFrame.new(sx * 4.8, 2.4, 7.5), C.Charcoal)
		detail("Wheels", if sx < 0 then "RimL" else "RimR", "Cylinder", v(2.7, 2.7, 2.7), CFrame.new(sx * 4.8, 2.4, 7.5), F.Accent, metal)
		detail("Wheels", if sx < 0 then "HubL" else "HubR", "Cylinder", v(2.8, 1.2, 1.2), CFrame.new(sx * 4.8, 2.4, 7.5), C.Chrome, metal)
	end

	m.PrimaryPart = root
	root.PivotOffset = root.CFrame:Inverse()
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = o.anchored == true
		end
	end
	if o.cframe then
		m:PivotTo(o.cframe)
	end
	return m
end

return NozzleFallback
