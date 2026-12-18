--!strict
--[[
	Models/AreaDeep: the two far areas north of the plot (owner: world-builder; style.md "Model list", "Layout notes").
	WORLD-SCALE models built in place (pivot = world origin), like Models/Area. Each holds a child Model "Landmark".
	Positions match Shared/Anchors (Areas.magma / Areas.diamond routes, trails and veins).

	AreaDeep.magma(opts?): Model "Magma"   Magma Vent. An L-shaped canyon from the plot's back edge (x -48..-32 north,
	        then east along z -208..-192, then north up a 24 deg ramp x 22..38 to y 270), a basalt arch bridge (x 22..38,
	        parapets) over a Neon lava chasm (z -262..-290, lava y 243), and the basin (x -80..80, z -290..-410, floor
	        y 270) with a parapet on the chasm edge, basalt rims, smoking vent cones and glowing cracks.
	        Landmark = a 32-tall vent cone at (-40, 270, -390) with a lava top, light, smoke and embers. Parts: ~60.
	AreaDeep.core(opts?): Model "Core"   Diamond Core. A canyon from the Edge's back (x 132..148, y 250) into a square
	        pit (x 100..200, z -240..-340, floor y 200). The way down is a 3-leg spiral ramp along the pit walls
	        (east along z -245 to y 236, north along x 195 to y 218, west along z -335 to the floor at x 110), every
	        inner edge with a parapet (no falls, no jumps). Ice crystals on the walls.
	        Landmark = a giant Neon diamond floating over the pit centre (150, 222..262) on a light pillar. Parts: ~50.
	opts: { anchored: boolean? }
]]

local Mk = require(script.Parent.Mk)
local Shared = script.Parent.Parent
local Anchors = require(Shared:WaitForChild("Anchors") :: ModuleScript)

type Opts = { anchored: boolean? }

local C, M = Mk.C, Mk.M
local Theme = Mk.Theme

local AreaDeep = {}

local G = 250

local function landmarkModel(parent: Instance): Model
	local lm = Instance.new("Model")
	lm.Name = "Landmark"
	lm.Parent = parent
	return lm
end

local function box(m: Instance, name: string, x0: number, x1: number, y0: number, y1: number, z0: number, z1: number, color: Color3, mat: Enum.Material?): Part
	return Mk.block(m, name, Vector3.new(math.abs(x1 - x0), math.abs(y1 - y0), math.abs(z1 - z0)), CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), color, mat or M.Rock)
end

local function finishWorld(m: Model, primary: BasePart, opts: Opts?): Model
	Mk.pivotAt(m, primary, CFrame.new())
	local lm = m:FindFirstChild("Landmark")
	if lm and lm:IsA("Model") and not lm.PrimaryPart then
		local first = lm:FindFirstChildWhichIsA("BasePart")
		if first then
			lm.PrimaryPart = first
		end
	end
	return Mk.finish(m, primary, opts)
end

-- a parapet whose top runs from a to b (surface points), 1 wide, `h` above the surface
local function parapet(m: Instance, a: Vector3, b: Vector3, h: number, color: Color3)
	Mk.beam(m, "Parapet", a + Vector3.new(0, h, 0), b + Vector3.new(0, h, 0), 1, h + 1.5, color, M.Rock, true)
end

local function smoke(parent: BasePart, color: Color3, size: number)
	local s = Instance.new("Smoke")
	s.Color = color
	s.Opacity = 0.15
	s.RiseVelocity = 6
	s.Size = size
	s.Parent = parent
end

local function embers(parent: BasePart, color: Color3, rate: number)
	local pe = Instance.new("ParticleEmitter")
	pe.Name = "Embers"
	pe.Color = ColorSequence.new(color)
	pe.LightEmission = 1
	pe.Rate = rate
	pe.Lifetime = NumberRange.new(1.2, 2)
	pe.Speed = NumberRange.new(6, 10)
	pe.SpreadAngle = Vector2.new(25, 25)
	pe.EmissionDirection = Enum.NormalId.Top
	pe.Size = NumberSequence.new(0.5, 0)
	pe.Parent = parent
end

-- a cone of stacked cylinders with a glowing lava top (vents and the landmark)
local function cone(m: Instance, at: Vector3, h: number, r: number, rock: Color3, lava: Color3): BasePart
	local tiers = 3
	local top: BasePart? = nil
	for k = 0, tiers - 1 do
		local th = h / tiers
		local d = 2 * r * (1 - k * 0.28)
		Mk.cyl(m, "Cone", th, d, CFrame.new(at + Vector3.new(0, th * (k + 0.5), 0)) * CFrame.Angles(0, k * 0.5, math.pi / 2), rock, M.Rock)
	end
	-- faceted skirt (rock read)
	for k = 0, 3 do
		local a = k * math.pi / 2 + 0.4
		Mk.wedge(m, "Skirt", Vector3.new(r * 0.9, h * 0.35, r * 0.7), CFrame.new(at + Vector3.new(math.cos(a) * r * 0.85, h * 0.175, math.sin(a) * r * 0.85)) * CFrame.Angles(0, -a - math.pi / 2, 0), rock, M.Rock)
	end
	local dTop = 2 * r * (1 - (tiers - 1) * 0.28) * 0.7
	top = Mk.cyl(m, "Lava", 0.6, dTop, CFrame.new(at + Vector3.new(0, h + 0.1, 0)) * CFrame.Angles(0, 0, math.pi / 2), lava, M.Neon, false)
	return top :: BasePart
end

function AreaDeep.magma(opts: Opts?): Model
	local m = Instance.new("Model")
	m.Name = "Magma"
	local ore = Theme.Ores.Magma
	local basalt = ore.Rock
	local lava = Theme.Scenery.Lava
	-- canyon floors (leg 1 north, leg 2 east, leg 3 north + the ramp up to y 270)
	local floor = box(m, "Floor", -48, -32, 0, G, -208, -142, C.CliffLight)
	box(m, "Floor", -32, 22, 0, G, -208, -192, C.CliffLight)
	box(m, "Floor", 22, 38, 0, G, -262, -192, C.CliffLight)
	Mk.ramp(m, "Ramp", Vector3.new(30, G, -210), Vector3.new(30, 270, -255), 16, basalt, M.Rock)
	box(m, "Landing", 22, 38, G, 270, -262, -255, basalt)
	-- canyon walls (the mountain between the plot and the vent)
	box(m, "Wall", -32, 95, 0, 290, -192, -142, C.Cliff)
	box(m, "Wall", -48, 22, 0, 295, -262, -208, C.CliffDark)
	box(m, "Wall", 38, 95, 0, 295, -262, -192, C.Cliff)
	-- faceted wedges leaning on the canyon walls (no plain faces)
	local rng = Random.new(51)
	for _, f in {
		{ x = -31, z0 = -150, z1 = -190, rot = -math.pi / 2 },
		{ x = 21, z0 = -214, z1 = -256, rot = -math.pi / 2 },
		{ x = 39, z0 = -198, z1 = -256, rot = math.pi / 2 },
	} do
		local z = f.z0
		while z > f.z1 do
			local h = rng:NextNumber(14, 26)
			local w = Mk.wedge(m, "Facet", Vector3.new(10, h, 3), CFrame.new(f.x, G + h / 2 + 6, z - 5) * CFrame.Angles(0, f.rot, rng:NextNumber(-0.15, 0.15)), if rng:NextNumber() < 0.5 then C.CliffDark else basalt, M.Rock)
			Mk.quiet(w)
			z -= 14
		end
	end
	-- the lava chasm and the basalt arch bridge (parapets both sides; the chasm is closed at both ends)
	box(m, "ChasmFloor", -100, 95, 0, 242, -290, -262, basalt)
	local lavaPart = Mk.neon(m, "Lava", Vector3.new(180, 1.2, 28), CFrame.new(-2.5, 242.6, -276), lava)
	Mk.quiet(lavaPart)
	local heat = Mk.Util.light(lavaPart, lava, 40, 1.5)
	heat.Name = "Heat"
	box(m, "ChasmEnd", -110, -90, 0, 290, -290, -262, C.CliffDark)
	box(m, "ChasmEnd", 92, 95, 0, 290, -290, -262, C.CliffDark)
	box(m, "Bridge", 22, 38, 266, 270, -291, -261, basalt)
	for _, s in { -1, 1 } do
		-- arch legs down to the lava
		Mk.ramp(m, "Arch", Vector3.new(30, 243, -276 + s * 13), Vector3.new(30, 266, -276 + s * 4), 10, basalt, M.Rock, false)
	end
	parapet(m, Vector3.new(22.5, 270, -258), Vector3.new(22.5, 270, -292), 3, basalt)
	parapet(m, Vector3.new(37.5, 270, -258), Vector3.new(37.5, 270, -292), 3, basalt)
	-- the basin
	box(m, "Basin", -90, 92, 0, 270, -410, -290, Theme.Ores.Magma.Rock)
	parapet(m, Vector3.new(-90, 270, -290.5), Vector3.new(22.5, 270, -290.5), 3, basalt)
	parapet(m, Vector3.new(37.5, 270, -290.5), Vector3.new(92, 270, -290.5), 3, basalt)
	box(m, "Rim", -110, -90, 0, 302, -430, -290, C.CliffDark)
	box(m, "Rim", 92, 100, 0, 300, -430, -262, C.CliffDark)
	box(m, "Rim", -90, 92, 0, 306, -430, -410, C.Cliff)
	-- basalt columns along the rims (hexagon-ish cylinders), glowing cracks, vent cones
	for k = 0, 7 do
		local side = if k % 2 == 0 then -1 else 1
		local z = -300 - k * 13
		local h = rng:NextNumber(8, 16)
		Mk.cyl(m, "Column", h, rng:NextNumber(4, 6), CFrame.new(side * 86, 270 + h / 2, z) * CFrame.Angles(0, rng:NextNumber(0, 1), math.pi / 2), basalt, M.Rock)
	end
	for _, c in { { -20, -326, 0.4 }, { 30, -372, -0.6 }, { -36, -360, 1.1 }, { 44, -330, 0.2 }, { 0, -398, -1.2 } } do
		Mk.quiet(Mk.neon(m, "Crack", Vector3.new(0.5, 0.1, rng:NextNumber(8, 14)), CFrame.new(c[1], 270.05, c[2]) * CFrame.Angles(0, c[3], 0), lava))
	end
	for _, v in { Vector3.new(-30, 270, -336), Vector3.new(38, 270, -362), Vector3.new(72, 270, -404) } do
		local top = cone(m, v, 7, 4, basalt, lava)
		smoke(top, Color3.fromRGB(90, 80, 80), 4)
	end
	-- landmark: the big vent cone
	local lm = landmarkModel(m)
	local at = Anchors.Areas.magma.landmark
	local top = cone(lm, at, 32, 15, basalt, lava)
	smoke(top, Color3.fromRGB(70, 60, 60), 12)
	embers(top, ore.Ore, 14)
	local glow = Mk.Util.light(top, lava, 30, 2)
	glow.Name = "Glow"
	-- a lava tongue down the cone's south face
	Mk.quiet(Mk.neon(lm, "Flow", Vector3.new(2, 0.4, 26), CFrame.new(at + Vector3.new(0, 16, 9)) * CFrame.Angles(math.rad(-50), 0, 0), lava))
	return finishWorld(m, floor, opts)
end

function AreaDeep.core(opts: Opts?): Model
	local m = Instance.new("Model")
	m.Name = "Core"
	local ore = Theme.Ores.Diamond
	local rock = ore.Rock
	local ice = ore.Ore
	-- the canyon from the Edge's back
	local floor = box(m, "Floor", 132, 148, 0, G, -240, -142, C.CliffLight)
	box(m, "Wall", 95, 132, 0, 290, -240, -142, C.Cliff)
	box(m, "Wall", 148, 205, 0, 290, -240, -142, C.CliffDark)
	-- the pit (interior x 100..200, z -240..-340, floor y 200) and its walls
	box(m, "PitFloor", 95, 205, 0, 200, -345, -235, rock)
	box(m, "PitWall", 85, 100, 0, 270, -345, -240, C.CliffDark)
	box(m, "PitWall", 200, 215, 0, 270, -345, -240, C.Cliff)
	box(m, "PitWall", 85, 215, 0, 285, -372, -340, C.CliffDark)
	-- spiral ramp, leg 1: east along the south wall (y 250 -> 236)
	box(m, "Lane", 132, 200, 200, 236, -250, -240, rock)
	box(m, "Lane", 132, 148, 236, G, -250, -240, rock)
	Mk.ramp(m, "Ramp", Vector3.new(190, 236, -245), Vector3.new(148, G, -245), 10, C.CliffLight, M.Rock)
	-- leg 2: north along the east wall (236 -> 218)
	box(m, "Lane", 190, 200, 200, 218, -340, -250, rock)
	Mk.ramp(m, "Ramp", Vector3.new(195, 218, -330), Vector3.new(195, 236, -250), 10, C.CliffLight, M.Rock)
	-- leg 3: west along the north wall down to the floor (218 -> 200)
	Mk.ramp(m, "Ramp", Vector3.new(110, 200, -335), Vector3.new(190, 218, -335), 10, C.CliffLight, M.Rock)
	-- parapets on every inner edge (the canyon mouth, then each leg)
	local P = C.CliffLight
	parapet(m, Vector3.new(132, G, -249.5), Vector3.new(148, G, -249.5), 3, P)
	parapet(m, Vector3.new(148, G, -249.5), Vector3.new(190, 236, -249.5), 3, P)
	parapet(m, Vector3.new(190.5, 236, -250), Vector3.new(190.5, 218, -330), 3, P)
	parapet(m, Vector3.new(190, 218, -330.5), Vector3.new(114, 200, -330.5), 3, P)
	-- ice crystals on the pit walls (non-colliding, glowing)
	local rng = Random.new(61)
	for k = 1, 10 do
		local side = k % 4
		local x, z, rot
		if side == 0 then
			x, z, rot = 100.5, rng:NextNumber(-325, -262), 0.5
		elseif side == 1 then
			x, z, rot = 199.5, rng:NextNumber(-325, -262), -0.5
		elseif side == 2 then
			x, z, rot = rng:NextNumber(112, 186), -339.5, 0.5
		else
			x, z, rot = rng:NextNumber(112, 186), -240.5, -0.5
		end
		local y = rng:NextNumber(240, 262)
		local h = rng:NextNumber(4, 8)
		local c = Mk.wedge(m, "Ice", Vector3.new(1.8, h, 1.8), CFrame.new(x, y, z) * CFrame.Angles(rot, rng:NextNumber(0, 6), rot), ice, M.Neon, false)
		c.CastShadow = false
	end
	-- landmark: a giant diamond floating over the pit centre on a pillar of light
	local lm = landmarkModel(m)
	local at = Anchors.Areas.diamond.landmark
	local base = Mk.cyl(lm, "Plinth", 2, 12, CFrame.new(at + Vector3.new(0, 1, 0)) * CFrame.Angles(0, 0, math.pi / 2), rock, M.Rock)
	base.Name = "Plinth"
	Mk.quiet(Mk.cyl(lm, "Beam", 20, 2, CFrame.new(at + Vector3.new(0, 12, 0)) * CFrame.Angles(0, 0, math.pi / 2), ice, M.Neon, false))
	local cy = at.Y + 40
	-- the gem: an upper crown (4 wedges) and a lower point (4 wedges), turned 45 degrees for the facets
	local gem: BasePart? = nil
	for k = 0, 3 do
		local a = k * math.pi / 2 + math.pi / 4
		local cf = CFrame.new(at.X, cy, at.Z) * CFrame.Angles(0, a, 0)
		local up = Mk.wedge(lm, "Gem", Vector3.new(18, 8, 9), cf * CFrame.new(0, 4, 4.5) * CFrame.Angles(0, math.pi, 0), ice, M.Neon, false)
		Mk.wedge(lm, "Gem", Vector3.new(18, 18, 9), cf * CFrame.new(0, -9, 4.5) * CFrame.Angles(math.pi, 0, 0), Color3.fromRGB(170, 225, 245), M.Neon, false)
		gem = gem or up
	end
	local g = gem :: BasePart
	local l = Mk.Util.light(g, ice, 50, 2)
	l.Name = "Glow"
	local sp = Instance.new("Sparkles")
	sp.SparkleColor = ice
	sp.Parent = g
	return finishWorld(m, floor, opts)
end

return AreaDeep
