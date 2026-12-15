--!strict
--[[
	Models/Shells: the 8 shot skins + the Supply Drop crate (owner: world-builder; design/cosmetics.md "Shell skins").

	Shells.build(key, opts?): Model   a shot body that fits a sphere of radius Shells.Radius (= Config.Shell.Radius)
		at scale 1, centred on its pivot, front = -Z (Cream Pie flies face-first; Water Balloon is stretched along Z).
		PrimaryPart "Core" (the round body). Parts welded to Core, unanchored unless opts.anchored, non-collide,
		Massless. opts { scale: number?, anchored: boolean?, cframe: CFrame?, variant: number? (Gumball colour 1..5) }.
		Attributes "Shell" = key, "Spin" = deg/s the client tumbles it (0 for round ones), "Splat" = Color3 (the ground
		splat / impact colour). The LaserRed -> white shot Trail stays the gameplay code's (threat read).
	Shells.crate(): Model      the Supply Drop: an ArmyOlive crate (6 x 5 x 6) with a Stencil star + "SUPPLY" and a
		LoafGold parachute canopy; pivot = base centre; anchored. ~12 parts.
]]

local Theme = require(script.Parent.Parent.Theme)
local Util = require(script.Parent.Util)
local Looks = require(script.Parent.Looks)
local Config = require(script.Parent.Parent.Config)

local Shells = {}

Shells.Radius = (Config.Shell and Config.Shell.Radius) or 1.5

local K = Looks.Palette
local C = Theme.Colors
local rgb = Color3.fromRGB
local WHITE = rgb(255, 255, 255)
local rad = math.rad

type Add = (name: string, shape: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?) -> BasePart

local function sparkle(part: BasePart, colors: { Color3 }, rate: number)
	local e = Instance.new("ParticleEmitter")
	e.Name = "Sparkle"
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	local keys = {}
	for i, c in colors do
		table.insert(keys, ColorSequenceKeypoint.new((i - 1) / math.max(1, #colors - 1), c))
	end
	e.Color = ColorSequence.new(keys)
	e.Rate = rate
	e.Lifetime = NumberRange.new(0.6)
	e.Size = NumberSequence.new(0.5, 0)
	e.Speed = NumberRange.new(1, 3)
	e.SpreadAngle = Vector2.new(180, 180)
	e.LightEmission = 0.7
	e.Parent = part
end

local R = Shells.Radius
local D = R * 2

local BUILD: { [string]: (add: Add, m: Model, o: { [string]: any }) -> number } = {
	PaintShell = function(add)
		add("Core", "Ball", Vector3.one * D, CFrame.new(), C.SplatWhite)
		add("Glow", "Ball", Vector3.one * R, CFrame.new(), WHITE, Enum.Material.Neon)
		return 0
	end,
	WaterBalloon = function(add)
		local core = add("Core", "Ball", Vector3.one * D, CFrame.new(), K.BalloonBlue)
		core.Transparency = 0.15
		local sm = Instance.new("SpecialMesh")
		sm.MeshType = Enum.MeshType.Sphere
		sm.Scale = Vector3.new(0.93, 0.93, 1.07)
		sm.Parent = core
		add("Knot", "Ball", Vector3.one * R * 0.33, CFrame.new(0, 0, R * 1.02), K.BalloonBlue)
		return 0
	end,
	Tomato = function(add)
		add("Core", "Ball", Vector3.one * D, CFrame.new(), K.TomatoRed)
		for _, a in { 0, 120 } do
			add("Stem", "Wedge", Vector3.new(R * 0.15, R * 0.3, R * 0.6), CFrame.Angles(0, rad(a), 0) * CFrame.new(0, R * 1.02, -R * 0.2), K.Stem)
		end
		return 180
	end,
	PopcornBall = function(add)
		add("Core", "Ball", Vector3.one * D, CFrame.new(), K.PopcornCream)
		for i, d in { Vector3.new(1, 0.6, -0.4), Vector3.new(-0.8, 0.7, 0.3), Vector3.new(0.2, -0.8, -0.8), Vector3.new(-0.3, 0.1, 1) } do
			add("Bump", "Ball", Vector3.one * R * 0.8, CFrame.new(d.Unit * R * 0.85), if i % 2 == 0 then K.Butter else K.PopcornCream)
		end
		return 220
	end,
	Gumball = function(add, _m, o)
		local pal = K.Pastels
		local i = (math.floor(o.variant or 1) - 1) % #pal + 1
		local core = add("Core", "Ball", Vector3.one * D, CFrame.new(), pal[i])
		core.Reflectance = 0.2
		return 0
	end,
	CreamPie = function(add)
		local core = add("Core", "Cylinder", Vector3.new(R * 0.5, D, D), CFrame.new(0, 0, R * 0.15) * CFrame.Angles(0, rad(90), 0), K.PieCrust)
		Util.ellipsoid(core.Parent :: Instance, "Cream", Vector3.new(D * 0.9, D * 0.9, R * 0.6), CFrame.new(0, 0, -R * 0.15), WHITE)
		add("Cherry", "Ball", Vector3.one * R * 0.3, CFrame.new(0, 0, -R * 0.5), K.Cherry)
		return 0
	end,
	RubberChicken = function(add, m)
		local core = add("Core", "Ball", Vector3.one * R * 1.2, CFrame.new(0, 0, 0.1 * R), K.ChickenYellow)
		local body = Util.ellipsoid(m, "Body", Vector3.new(R * 1.1, R * 1.1, R * 1.9), CFrame.new(0, 0, 0.2 * R), K.ChickenYellow)
		local _ = core
		local _b = body
		add("HeadBall", "Ball", Vector3.one * R * 0.7, CFrame.new(0, R * 0.45, -R * 0.85), K.ChickenYellow)
		add("Comb", "Wedge", Vector3.new(R * 0.15, R * 0.35, R * 0.4), CFrame.new(0, R * 0.9, -R * 0.85), K.Comb)
		add("Beak", "Wedge", Vector3.new(R * 0.2, R * 0.2, R * 0.35), CFrame.new(0, R * 0.4, -R * 1.25) * CFrame.Angles(rad(180), 0, 0), K.ChickBeak)
		for _, s in { -1, 1 } do
			add("Leg", "Cylinder", Vector3.new(R * 0.7, R * 0.15, R * 0.15), CFrame.new(s * R * 0.3, -R * 0.2, R * 1.15) * CFrame.Angles(0, rad(90), 0), K.ChickBeak)
		end
		return 400
	end,
	GlitterBomb = function(add)
		local core = add("Core", "Ball", Vector3.one * D, CFrame.new(), C.Chrome, Enum.Material.Foil)
		core.Reflectance = 0.3
		sparkle(core, K.Pastels, 30)
		return 0
	end,
}

function Shells.build(key: string, opts: { [string]: any }?): Model
	local o = opts or {}
	local k = if BUILD[key] then key else "PaintShell"
	local m = Instance.new("Model")
	m.Name = "Shell"
	local function add(name: string, shape: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?): BasePart
		return Util.add(m, name, shape, size, cf, color, mat)
	end
	local spin = BUILD[k](add, m, o)
	local core = m:FindFirstChild("Core") :: BasePart
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.Massless = true
			d.Anchored = false
			if d ~= core then
				local w = Instance.new("WeldConstraint")
				w.Part0 = core
				w.Part1 = d
				w.Parent = d
			end
		end
	end
	m.PrimaryPart = core
	core.PivotOffset = core.CFrame:Inverse()
	m:SetAttribute("Shell", k)
	m:SetAttribute("Spin", spin)
	m:SetAttribute("Splat", (Looks.Shells :: any)[k].color)
	if o.scale and o.scale ~= 1 then
		m:ScaleTo(o.scale)
	end
	core.Anchored = o.anchored == true
	if o.cframe then
		m:PivotTo(o.cframe)
	end
	return m
end

function Shells.crate(): Model
	local m = Instance.new("Model")
	m.Name = "SupplyCrate"
	local box = Util.add(m, "Crate", "Block", Vector3.new(6, 5, 6), CFrame.new(0, 2.5, 0), C.ArmyOlive)
	for _, y in { 0.6, 4.4 } do
		Util.add(m, "Band", "Block", Vector3.new(6.15, 0.5, 6.15), CFrame.new(0, y, 0), C.OliveDark)
	end
	Util.text(box, Enum.NormalId.Front, "★ SUPPLY", C.Stencil, { name = "Stencil", stroke = false })
	Util.text(box, Enum.NormalId.Back, "★ SUPPLY", C.Stencil, { name = "Stencil2", stroke = false })
	-- parachute: a LoafGold half-dome canopy with white stripes, on 4 ropes
	local canopy = Util.ellipsoid(m, "Canopy", Vector3.new(10, 4, 10), CFrame.new(0, 12, 0), C.LoafGold)
	local _ = canopy
	for _, x in { -2.5, 2.5 } do
		Util.ellipsoid(m, "Stripe", Vector3.new(1.2, 4.1, 10.1), CFrame.new(x, 12, 0), WHITE)
	end
	for _, c in { Vector3.new(-1, 0, -1), Vector3.new(1, 0, -1), Vector3.new(-1, 0, 1), Vector3.new(1, 0, 1) } do
		local a = Vector3.new(c.X * 2.8, 5, c.Z * 2.8)
		local b = Vector3.new(c.X * 4.3, 11, c.Z * 4.3)
		Util.add(m, "Rope", "Cylinder", Vector3.new((b - a).Magnitude, 0.12, 0.12), CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, rad(90), 0), C.Stencil)
	end
	m.PrimaryPart = box
	box.PivotOffset = CFrame.new(0, -2.5, 0)
	return m
end

return Shells
