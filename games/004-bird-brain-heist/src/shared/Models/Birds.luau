--!strict
--[[
	Models/Birds: the code-made feature parts of the 14 bird looks (owner: world-builder; design/cosmetics.md "Birds").
	Colours per node come from Models/Looks.Birds; Models.Pigeon.build(birdKey, hatKey?) calls Birds.dress.

	Birds.Attach: { [name]: { node: string, pos: Vector3 } }   attachment points in model space (build scale, facing -Z)
	Birds.dress(model, key)   adds the feature parts of `key` (welded to their node, non-collide, Massless) and any
		emitters / Fire. Call it BEFORE scaling (model space = the build frame). Unknown key = nothing.
		Attributes on the added parts: "Feature" = true; Robo-Pigeon's antenna bulb "Blink" = 1 (Hz, client blinks it);
		Peacock's fan parts "Fan" = true (fold to pitch 0 during Dash: client).
]]

local Theme = require(script.Parent.Parent.Theme)
local Util = require(script.Parent.Util)
local Looks = require(script.Parent.Looks)

local Birds = {}

local K = Looks.Palette
local C = Theme.Colors
local rgb = Color3.fromRGB
local WHITE = rgb(255, 255, 255)
local NEON = Enum.Material.Neon

Birds.Attach = {
	HatAttach = { node = "Head", pos = Vector3.new(0, 4.38, -1.47) },
	BeakAttach = { node = "Head", pos = Vector3.new(0, 3.2, -2.7) },
	CheekL = { node = "Head", pos = Vector3.new(-0.78, 3.35, -2.0) },
	CheekR = { node = "Head", pos = Vector3.new(0.78, 3.35, -2.0) },
	CrestAttach = { node = "Head", pos = Vector3.new(0, 4.3, -1.3) },
	TipL = { node = "WingL", pos = Vector3.new(-3.55, 2.32, 0.75) },
	TipR = { node = "WingR", pos = Vector3.new(3.55, 2.32, 0.75) },
	TailAttach = { node = "Tail", pos = Vector3.new(0, 2.0, 3.2) },
	NeckAttach = { node = "Body", pos = Vector3.new(0, 2.75, -1.15) },
}

local rad = math.rad
local function at(p: Vector3, rx: number?, ry: number?, rz: number?): CFrame
	return CFrame.new(p) * CFrame.Angles(rad(rx or 0), rad(ry or 0), rad(rz or 0))
end
local function A(name: string): Vector3
	return Birds.Attach[name].pos
end

type Add = (node: string, shape: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?) -> BasePart

local function sparkle(part: BasePart, color: Color3, rate: number)
	local e = Instance.new("ParticleEmitter")
	e.Name = "Sparkle"
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(color)
	e.Rate = rate
	e.Lifetime = NumberRange.new(0.8)
	e.Size = NumberSequence.new(0.4, 0)
	e.Speed = NumberRange.new(1, 2)
	e.SpreadAngle = Vector2.new(180, 180)
	e.LightEmission = 0.6
	e.Parent = part
end

local function tipCaps(add: Add, color: Color3, mat: Enum.Material?, shape: string?)
	for _, s in { "L", "R" } do
		local p = A("Tip" .. s)
		if shape == "Wedge" then
			add("Wing" .. s, "Wedge", Vector3.new(0.9, 0.3, 1.0), at(p + Vector3.new(0, 0.12, 0)), color, mat)
		else
			add("Wing" .. s, "Ellipsoid", Vector3.new(1.1, 0.3, 1.0), at(p + Vector3.new(0, 0.06, 0)), color, mat)
		end
	end
end

local DRESS: { [string]: (add: Add, m: Model) -> () } = {
	Dove = function(add)
		local b = A("BeakAttach") + Vector3.new(0, -0.1, -0.35)
		add("Head", "Cylinder", Vector3.new(1.2, 0.15, 0.15), at(b), C.Bark)
		for _, s in { -1, 1 } do
			add("Head", "Ellipsoid", Vector3.new(0.35, 0.15, 0.6), at(b + Vector3.new(s * 0.45, 0.08, 0), 0, s * 30, 0), C.LeafGreen)
		end
	end,
	Sparrow = function(add)
		for _, s in { "L", "R" } do
			local p = A("Cheek" .. s)
			add("Head", "Ellipsoid", Vector3.new(0.2, 0.6, 0.75), at(p + Vector3.new(math.sign(p.X) * 0.12, 0, 0)), C.BeakCream)
		end
		add("Head", "Ellipsoid", Vector3.new(0.8, 0.5, 0.3), at(Vector3.new(0, 2.85, -2.3)), C.Coal)
	end,
	Seagull = function(add)
		tipCaps(add, C.Coal)
		add("Head", "Wedge", Vector3.new(0.5, 0.45, 1.0), at(A("BeakAttach") + Vector3.new(0, 0, -0.1)), K.GullBill)
		add("Head", "Ball", Vector3.one * 0.2, at(A("BeakAttach") + Vector3.new(0, -0.18, -0.4)), rgb(240, 120, 40))
	end,
	Duck = function(add)
		add("Head", "Ellipsoid", Vector3.new(0.9, 0.3, 1.1), at(A("BeakAttach") + Vector3.new(0, -0.05, -0.15)), K.DuckBill)
		add("Body", "Cylinder", Vector3.new(0.12, 1.7, 1.7), at(A("NeckAttach"), 0, 0, 90), WHITE)
	end,
	Crow = function(add)
		add("Head", "Wedge", Vector3.new(0.55, 0.5, 1.1), at(A("BeakAttach") + Vector3.new(0, 0, -0.2)), C.Coal)
	end,
	Parrot = function(add)
		add("Head", "Ball", Vector3.one * 0.8, at(A("BeakAttach") + Vector3.new(0, 0.05, 0.05)), C.BeakCream)
		add("Head", "Wedge", Vector3.new(0.4, 0.5, 0.4), at(A("BeakAttach") + Vector3.new(0, -0.3, -0.35), 180, 0, 0), C.Coal)
		for _, s in { "L", "R" } do
			local p = A("Cheek" .. s)
			add("Head", "Ellipsoid", Vector3.new(0.2, 0.6, 0.6), at(p + Vector3.new(math.sign(p.X) * 0.12, 0.05, 0)), WHITE)
		end
	end,
	Owl = function(add)
		for _, s in { -1, 1 } do
			add("Head", "Wedge", Vector3.new(0.4, 0.9, 0.4), at(Vector3.new(s * 0.6, 4.4, -1.55), 0, 0, -s * 15), K.OwlDark)
			add("Head", "Ellipsoid", Vector3.new(0.95, 0.95, 0.2), at(Vector3.new(s * 0.48, 3.6, -2.05), 0, -s * 22, 0), K.OwlFace)
		end
		add("Head", "Wedge", Vector3.new(0.35, 0.4, 0.4), at(A("BeakAttach") + Vector3.new(0, 0.05, -0.05), 180, 0, 0), C.Coal)
	end,
	Flamingo = function(add)
		local b = A("BeakAttach")
		add("Head", "Cylinder", Vector3.new(0.8, 0.35, 0.35), at(b + Vector3.new(0, 0, -0.15), 0, 90, 0), C.BeakCream)
		add("Head", "Wedge", Vector3.new(0.35, 0.35, 0.5), at(b + Vector3.new(0, -0.2, -0.65), -40, 0, 0), C.Coal)
		tipCaps(add, C.Coal)
		for i = -1, 1 do
			add("Head", "Wedge", Vector3.new(0.1, 0.8, 0.4), at(A("CrestAttach") + Vector3.new(i * 0.12, 0.35, 0.05), 0, 0, i * 20), K.FlamingoPink)
		end
	end,
	Toucan = function(add)
		local z = -3.35
		add("Head", "Block", Vector3.new(0.9, 0.45, 1.8), at(Vector3.new(0, 3.05, z)), K.ToucanOrange)
		add("Head", "Wedge", Vector3.new(0.9, 0.45, 1.8), at(Vector3.new(0, 3.5, z)), K.ToucanOrange)
		add("Head", "Block", Vector3.new(0.92, 0.15, 1.8), at(Vector3.new(0, 3.28, z)), K.ToucanStripe)
		add("Head", "Wedge", Vector3.new(0.9, 0.45, 0.5), at(Vector3.new(0, 3.05, z - 1.15), 180, 180, 0), C.Coal)
		add("Head", "Ellipsoid", Vector3.new(1.1, 0.8, 0.3), at(Vector3.new(0, 2.85, -2.25)), WHITE)
	end,
	GoldenPigeon = function(_add, m)
		local body = m:FindFirstChild("Body")
		if body and body:IsA("BasePart") then
			sparkle(body, C.LoafGold, 3)
		end
	end,
	Phoenix = function(add)
		for i = -1, 1 do
			add("Head", "Wedge", Vector3.new(0.25, 0.9, 0.5), at(A("CrestAttach") + Vector3.new(i * 0.2, 0.4, 0.05), -10, 0, i * 25), K.PhoenixYellow)
		end
		tipCaps(add, K.PhoenixFlame, NEON, "Wedge")
		local tail: BasePart? = nil
		for i = -1, 1 do
			tail = add("Tail", "Wedge", Vector3.new(0.3, 0.2, 1.4), at(A("TailAttach") + Vector3.new(i * 0.4, 0, 0.5), 0, 180 + i * 20, 0), K.PhoenixYellow)
		end
		if tail then
			local f = Instance.new("Fire")
			f.Size = 2
			f.Heat = 0
			f.Color = rgb(255, 150, 40)
			f.SecondaryColor = K.PhoenixFlame
			f.Parent = tail
			sparkle(tail, rgb(255, 150, 40), 6)
		end
	end,
	RoboPigeon = function(add)
		local c = A("CrestAttach")
		add("Head", "Cylinder", Vector3.new(1.0, 0.12, 0.12), at(c + Vector3.new(0, 0.5, 0), 0, 0, 90), K.RoboGrey)
		local bulb = add("Head", "Ball", Vector3.one * 0.35, at(c + Vector3.new(0, 1.05, 0)), K.RoboMint, NEON)
		bulb:SetAttribute("Blink", 1)
		for _, s in { "L", "R" } do
			local p = A("Cheek" .. s)
			add("Head", "Cylinder", Vector3.new(0.25, 0.4, 0.4), at(p + Vector3.new(math.sign(p.X) * 0.2, 0.1, 0.1)), K.RoboGrey)
		end
		add("Body", "Block", Vector3.new(1.2, 0.15, 0.1), at(Vector3.new(0, 2.0, -1.98)), K.RoboMint, NEON)
		add("Tail", "Cylinder", Vector3.new(0.6, 0.6, 0.6), at(A("TailAttach") + Vector3.new(0, 0.05, -0.4), 0, 90, 0), C.SteelSlate)
	end,
	Peacock = function(add)
		for i = -1, 1 do
			local p = A("CrestAttach") + Vector3.new(i * 0.18, 0.35, 0)
			add("Head", "Cylinder", Vector3.new(0.7, 0.1, 0.1), at(p, 0, 0, 90 + i * 15), K.PeacockBlue)
		end
		-- the fan stands up behind the tail (raised 70 deg), its display face toward the front
		local fanCF = at(A("TailAttach") + Vector3.new(0, 1.55, -0.2)) * CFrame.Angles(rad(-20), 0, 0)
		local fan = add("Tail", "Ellipsoid", Vector3.new(5.0, 3.5, 0.25), fanCF, K.PeacockGreen)
		fan:SetAttribute("Fan", true)
		for _, o in { Vector2.new(-1.6, 0.2), Vector2.new(-0.55, 0.9), Vector2.new(0.55, 0.9), Vector2.new(1.6, 0.2) } do
			local cf = fanCF * CFrame.new(o.X, o.Y, -0.15)
			add("Tail", "Cylinder", Vector3.new(0.1, 0.9, 0.9), cf * CFrame.Angles(0, rad(90), 0), K.Bronze):SetAttribute("Fan", true)
			add("Tail", "Ball", Vector3.one * 0.5, cf * CFrame.new(0, 0, -0.08), K.PeacockBlue):SetAttribute("Fan", true)
		end
	end,
}

function Birds.dress(m: Model, key: string)
	local fn = DRESS[key]
	if not fn then
		return
	end
	local function add(node: string, shape: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?): BasePart
		local parent = m:FindFirstChild(node) :: BasePart
		local p = if shape == "Ellipsoid"
			then Util.ellipsoid(m, "Feature", size, cf, color, mat)
			else Util.add(m, "Feature", shape, size, cf, color, mat)
		p:SetAttribute("Feature", true)
		local w = Instance.new("WeldConstraint")
		w.Part0 = parent
		w.Part1 = p
		w.Parent = p
		return p
	end
	fn(add, m)
end

return Birds
