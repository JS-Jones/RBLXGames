--!strict
--[[
	Models/Hats: the 10 hats (owner: world-builder; design/cosmetics.md "Hats"). Every hat fits every bird: it is built
	in the pigeon's model space around the Head's "HatAttach" point (0, 4.38, -1.47), tilted back 23 deg, and welded
	to the Head node.

	Hats.Keys: { string }                     (= Looks.Order.hat)
	Hats.AttachCF: CFrame                     the HatAttach frame in pigeon model space (build scale)
	Hats.build(key): Model?                   a free hat: PrimaryPart "HatBase" (invisible), pivot = the HatAttach
		frame, parts unanchored + welded to HatBase, non-collide, Massless. Attribute "Hat" = key. nil = unknown key.
		Mind Helmet = the helmet MESH (MeshIds.Helmet, Models.Mesh "Helmet") when loaded, else a part helmet; both get
		the Neon BrainMagenta bulb "Bulb" (attribute "Blink" = 1 Hz: the client blinks it).
	Hats.attach(pigeon: Model, key): Model?   builds the hat, scales it to the pigeon, pivots it to the Head's
		"HatAttach" attachment and welds it to the Head (removes an earlier "Hat"). Works on a posed/scaled pigeon.
]]

local Theme = require(script.Parent.Parent.Theme)
local Util = require(script.Parent.Util)
local Looks = require(script.Parent.Looks)
local Mesh = require(script.Parent.Mesh)

local Hats = {}

Hats.Keys = Looks.Order.hat
Hats.AttachCF = CFrame.new(0, 4.38, -1.47) * CFrame.Angles(math.rad(23), 0, 0)

local K = Looks.Palette
local C = Theme.Colors
local rgb = Color3.fromRGB
local WHITE = rgb(255, 255, 255)
local METAL = Enum.Material.Metal
local NEON = Enum.Material.Neon
local rad = math.rad

type Add = (shape: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?) -> BasePart

local function L(x: number, y: number, z: number, rx: number?, ry: number?, rz: number?): CFrame
	return CFrame.new(x, y, z) * CFrame.Angles(rad(rx or 0), rad(ry or 0), rad(rz or 0))
end
local function vcyl(x: number, y: number, z: number): CFrame
	return CFrame.new(x, y, z) * CFrame.Angles(0, 0, rad(90))
end
local function zdisc(x: number, y: number, z: number): CFrame
	return CFrame.new(x, y, z) * CFrame.Angles(0, rad(90), 0)
end

local function sparkle(part: BasePart, color: Color3, rate: number)
	local e = Instance.new("ParticleEmitter")
	e.Name = "Sparkle"
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(color)
	e.Rate = rate
	e.Lifetime = NumberRange.new(0.8)
	e.Size = NumberSequence.new(0.35, 0)
	e.Speed = NumberRange.new(0.5, 1.5)
	e.SpreadAngle = Vector2.new(180, 180)
	e.LightEmission = 0.6
	e.Parent = part
end

-- every builder works in the HatAttach frame (y up out of the crown, -Z = forward)
local BUILD: { [string]: (add: Add, m: Model) -> () } = {
	MindHelmet = function(add, m)
		local src = Mesh.get("Helmet")
		local node = src and src:FindFirstChild("Helmet")
		if node and node:IsA("BasePart") then
			local c = node:Clone()
			for _, j in c:GetChildren() do
				if j:IsA("JointInstance") or j:IsA("WeldConstraint") then
					j:Destroy()
				end
			end
			c.Name = "Helmet"
			c.CFrame = Hats.AttachCF:ToObjectSpace(node.CFrame) -- mesh is in pigeon model space
			c.Parent = m
			m:SetAttribute("Source", "mesh")
		else
			add("Ball", Vector3.one * 2.15, L(0, -0.15, 0.05), C.Chrome, METAL)
			add("Cylinder", Vector3.new(2.3, 0.25, 0.25), vcyl(0, -0.15, 0.05), rgb(150, 160, 176))
			add("Cylinder", Vector3.new(1.0, 0.15, 0.15), vcyl(0, 1.35, 0.05), C.Chrome, METAL)
			m:SetAttribute("Source", "fallback")
		end
		local bulb = add("Ball", Vector3.one * 0.5, L(0, 1.95, 0.05), C.BrainMagenta, NEON)
		bulb.Name = "Bulb"
		bulb:SetAttribute("Blink", 1)
	end,
	PilotCap = function(add)
		add("Ellipsoid", Vector3.new(2.2, 1.0, 2.3), L(0, 0.1, 0.05), K.Leather)
		for _, s in { -1, 1 } do
			add("Ball", Vector3.one * 0.7, L(s * 0.95, -0.45, 0.25), K.Leather)
			add("Cylinder", Vector3.new(0.25, 0.75, 0.75), zdisc(s * 0.42, 0.35, -0.98) * CFrame.Angles(0, 0, 0), C.Chrome, METAL)
			local lens = add("Cylinder", Vector3.new(0.27, 0.55, 0.55), zdisc(s * 0.42, 0.35, -1.0), K.GoggleAmber)
			lens.Transparency = 0.25
		end
		add("Block", Vector3.new(2.0, 0.2, 0.1), L(0, 0.35, -0.9), K.Leather)
	end,
	PartyHat = function(add)
		local tilt = CFrame.Angles(0, 0, rad(-12))
		local d = { 1.6, 1.2, 0.8, 0.45 }
		for i, dia in d do
			add("Cylinder", Vector3.new(0.45, dia, dia), tilt * vcyl(0, 0.2 + (i - 1) * 0.45, 0), if i % 2 == 1 then K.PartyPink else K.PartyYellow)
		end
		add("Ball", Vector3.one * 0.55, tilt * L(0, 2.05, 0), WHITE)
	end,
	ChefHat = function(add)
		add("Cylinder", Vector3.new(0.6, 1.9, 1.9), vcyl(0, 0.25, 0), WHITE)
		add("Ball", Vector3.one * 1.3, L(-0.42, 0.95, 0), WHITE)
		add("Ball", Vector3.one * 1.3, L(0.42, 0.95, 0), WHITE)
		add("Ball", Vector3.one * 1.3, L(0, 1.25, 0.05), rgb(236, 238, 242))
	end,
	CowboyHat = function(add)
		add("Cylinder", Vector3.new(0.18, 3.4, 3.4), vcyl(0, 0.05, 0), K.CowboyTan)
		add("Cylinder", Vector3.new(1.0, 1.6, 1.6), vcyl(0, 0.6, 0), K.CowboyTan)
		add("Cylinder", Vector3.new(0.2, 1.62, 1.62), vcyl(0, 0.25, 0), K.Leather)
		add("Wedge", Vector3.new(1.2, 0.3, 1.2), L(0, 1.2, 0, 0, 90, 0), K.CowboyTan)
		for _, s in { -1, 1 } do
			add("Block", Vector3.new(0.6, 0.16, 2.4), L(s * 1.75, 0.22, 0, 0, 0, s * 20), K.CowboyTan)
		end
	end,
	ArmyBeret = function(add)
		local b = add("Ellipsoid", Vector3.new(2.3, 0.6, 2.3), L(-0.1, 0.12, 0, 0, 0, 15), K.BeretGreen)
		local badge = add("Cylinder", Vector3.new(0.08, 0.5, 0.5), zdisc(0.4, 0.15, -1.05), C.Stencil)
		Util.text(badge, Enum.NormalId.Right, "★", C.Coal, { name = "Star", stroke = false })
		local _ = b
	end,
	TopHat = function(add)
		add("Cylinder", Vector3.new(1.8, 1.6, 1.6), vcyl(0, 1.0, 0), C.Coal)
		add("Cylinder", Vector3.new(0.15, 2.6, 2.6), vcyl(0, 0.08, 0), C.Coal)
		add("Cylinder", Vector3.new(0.3, 1.62, 1.62), vcyl(0, 0.3, 0), K.TopBand)
		-- monocle over the right eye (eye centre (0.5, 3.62, -2.21) in model space)
		local eye = Hats.AttachCF:ToObjectSpace(CFrame.new(0.52, 3.62, -2.5))
		add("Cylinder", Vector3.new(0.06, 0.8, 0.8), eye * CFrame.Angles(0, rad(90), 0), C.Chrome, METAL)
		local glass = add("Cylinder", Vector3.new(0.07, 0.65, 0.65), eye * CFrame.Angles(0, rad(90), 0), WHITE)
		glass.Transparency = 0.6
	end,
	VikingHelmet = function(add)
		add("Ball", Vector3.one * 2.2, L(0, -0.2, 0), C.Chrome, METAL)
		add("Cylinder", Vector3.new(0.35, 2.25, 2.25), vcyl(0, -0.15, 0), K.Bronze, METAL)
		add("Block", Vector3.new(0.25, 0.8, 0.15), L(0, -0.5, -1.1), K.Bronze, METAL)
		for _, s in { -1, 1 } do
			local base = L(s * 1.15, 0.25, 0, 0, 0, -s * 55)
			add("Cylinder", Vector3.new(0.8, 0.5, 0.5), base * CFrame.Angles(0, 0, rad(90)), K.HornCream)
			add("Cylinder", Vector3.new(0.7, 0.3, 0.3), base * CFrame.new(0, 0.65, 0) * CFrame.Angles(0, 0, rad(-s * 35 + 90)), K.HornCream)
		end
	end,
	RoyalCrown = function(add)
		local band = add("Cylinder", Vector3.new(0.7, 1.9, 1.9), vcyl(0, 0.3, 0), C.LoafGold, METAL)
		band.Reflectance = 0.15
		for i = 0, 4 do
			local a = i * 2 * math.pi / 5
			local p = add("Wedge", Vector3.new(0.35, 0.7, 0.2), CFrame.Angles(0, a, 0) * L(0, 0.95, -0.86), C.LoafGold, METAL)
			p.Reflectance = 0.15
		end
		for i, col in { K.JewelPurple, K.JewelGreen, K.JewelBlue } do
			add("Ball", Vector3.one * 0.3, CFrame.Angles(0, rad((i - 2) * 35), 0) * L(0, 0.3, -0.97), col)
		end
		sparkle(band, C.LoafGold, 4)
	end,
	VipBeret = function(add)
		local b = add("Ellipsoid", Vector3.new(2.3, 0.6, 2.3), L(-0.1, 0.12, 0, 0, 0, 15), C.LoafGold, METAL)
		b.Reflectance = 0.1
		add("Cylinder", Vector3.new(0.4, 0.12, 0.12), vcyl(0.05, 0.55, 0), C.Ink)
		add("Ball", Vector3.one * 0.35, L(0.05, 0.8, 0), C.Ink)
		local badge = add("Cylinder", Vector3.new(0.08, 0.6, 0.6), zdisc(0.4, 0.15, -1.05), C.Ink)
		Util.text(badge, Enum.NormalId.Right, "VIP", WHITE, { name = "Vip", stroke = false })
	end,
}

function Hats.build(key: string): Model?
	local fn = BUILD[key]
	if not fn then
		return nil
	end
	local m = Instance.new("Model")
	m.Name = "Hat"
	local base = Util.add(m, "HatBase", "Block", Vector3.one * 0.2, CFrame.new(), C.Coal)
	base.Transparency = 1
	local function add(shape: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?): BasePart
		local p = if shape == "Ellipsoid"
			then Util.ellipsoid(m, "HatPart", size, cf, color, mat)
			else Util.add(m, "HatPart", shape, size, cf, color, mat)
		return p
	end
	fn(add, m)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.Massless = true
			d.CastShadow = d ~= base
			if d ~= base then
				local w = Instance.new("WeldConstraint")
				w.Part0 = base
				w.Part1 = d
				w.Parent = d
			end
			d.Anchored = d == base
		end
	end
	m.PrimaryPart = base
	m:SetAttribute("Hat", key)
	base.Anchored = false
	return m
end

function Hats.attach(pigeon: Model, key: string): Model?
	local head = pigeon:FindFirstChild("Head")
	local att = head and head:FindFirstChild("HatAttach")
	if not head or not head:IsA("BasePart") or not att or not att:IsA("Attachment") then
		return nil
	end
	local old = pigeon:FindFirstChild("Hat")
	if old then
		old:Destroy()
	end
	local hat = Hats.build(key)
	if not hat then
		return nil
	end
	local s = pigeon:GetScale()
	if s ~= 1 then
		hat:ScaleTo(s)
	end
	hat:PivotTo(att.WorldCFrame)
	local w = Instance.new("WeldConstraint")
	w.Part0 = head
	w.Part1 = hat.PrimaryPart
	w.Parent = hat.PrimaryPart
	hat.Parent = pigeon
	return hat
end

return Hats
