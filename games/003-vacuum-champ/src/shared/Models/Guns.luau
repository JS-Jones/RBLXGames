--!strict
--[[
	Models/Guns: the gun models (contract v2 §6.3, §7; style.md "The 10 guns"). Owner: world-builder.
	Frame for every gun: the grip point (the hand) at the origin, +Y up, muzzle toward -Z. Nodes: Body, Barrel, Mag,
	Detail, Glow (Neon, Theme.Guns[tier].Muzzle), Muzzle (invisible marker at the muzzle tip: the tracer origin).

	Models.Gun(tier, src?): Model     THE hook: `src` (a loaded mesh Model of MeshParts named by node), else the mesh
		in ReplicatedStorage.Assets.Guns.<Config.Guns[tier].key> if loaded, else GunParts(tier). The mesh is cloned and
		styled: Glow -> Neon in the tier colour, Muzzle hidden, every part non-colliding / non-query / massless.
		Unanchored, PrimaryPart Body, pivot = the grip (origin). Attributes on the Model: Tier, Source ("mesh"|"parts").
		Tier 1's Glow is a muzzle-flash disc: Transparency 1 + attribute FlashOnly = true (show it for ~0.05 s on fire).
		Jab Revolver: the Mag node is the cylinder; attributes SpinAxis (Vector3, model space) and SpinAt (a point on
		the axis) say how to turn it 60 degrees per shot.
	Models.GunParts(tier): Model     the Part fallback (3-6 Blocks/Cylinders in the gun's colours + Glow + Muzzle)
	Models.GunRack(opts?): Model     24 x 12 x 3 walnut board with 10 brass pegs, a gold title strip and a
		ProximityPrompt (attribute OpenPanel = "Guns") on the PrimaryPart "Board". Pivot at the base centre, the
		board's face toward -Z. Gun displays sit in a "Displays" folder (Models.Gun at 1.5x per peg).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Theme = require(script.Parent.Parent.Theme)
local Config = require(script.Parent.Parent.Config)
local Content = require(script.Parent.Parent.Content)
local Util = require(script.Parent.Util)

local C = Theme.Colors
local MT = Theme.Materials
local v = Vector3.new
local rad = math.rad

local Guns = {}

local function key(tier: number): string
	local g = (Config.Guns :: any)[tier]
	return if g and type(g.key) == "string" then g.key else "Gun" .. tier
end

local function glowColor(tier: number): Color3
	local g = Theme.Guns[tier]
	return if g then g.Muzzle else C.ChampGold
end

-- a cylinder whose axis runs along Z (Roblox cylinders run along X)
local function zc(x: number, y: number, z: number): CFrame
	return CFrame.new(x, y, z) * CFrame.Angles(0, rad(90), 0)
end

-- a fallback recipe: { node, shape, size, cframe, color, material? }
type Piece = { any }

local ORANGE = C.UppercutOrange
local STEEL = Theme.Colors.Silver
local BLUED = Theme.UI.Shooter.TierFrame.Early
local LIME = if Theme.Guns[3] then Theme.Guns[3].Tracer else C.Good

local function tilt(x: number, y: number, z: number, pitch: number): CFrame
	return CFrame.new(x, y, z) * CFrame.Angles(rad(pitch), 0, 0)
end

local RECIPES: { [number]: { Piece } } = {
	[1] = { -- Pop Pistol: black polymer frame + fat grip, warm gunmetal slide, orange safety tip
		{ "Body", "Block", v(0.2, 0.74, 0.33), tilt(0, 0.0, 0.17, -18), C.Panel },
		{ "Body", "Block", v(0.19, 0.12, 1.0), CFrame.new(0, 0.33, -0.44), C.Panel },
		{ "Barrel", "Block", v(0.19, 0.23, 1.12), CFrame.new(0, 0.49, -0.39), C.Charcoal, MT.Metal },
		{ "Mag", "Block", v(0.2, 0.06, 0.31), CFrame.new(0, -0.37, 0.19), C.Ink },
		{ "Detail", "Block", v(0.195, 0.235, 0.07), CFrame.new(0, 0.49, -0.92), ORANGE },
		{ "Detail", "Block", v(0.04, 0.05, 0.05), CFrame.new(0, 0.63, -0.82), C.Ink },
	},
	[2] = { -- Jab Revolver: polished steel frame and barrel, blued cylinder, walnut grip, a violet-white static ring
		{ "Body", "Block", v(0.15, 0.36, 0.64), CFrame.new(0, 0.435, -0.11), STEEL, MT.Metal },
		{ "Body", "Block", v(0.2, 0.7, 0.3), tilt(0, -0.08, 0.22, -20), C.Walnut, MT.Wood },
		{ "Barrel", "Cylinder", v(0.77, 0.15, 0.15), zc(0, 0.511, -0.805), STEEL, MT.Metal },
		{ "Barrel", "Block", v(0.12, 0.16, 0.77), CFrame.new(0, 0.43, -0.8), STEEL, MT.Metal },
		{ "Mag", "Cylinder", v(0.3, 0.31, 0.31), zc(0, 0.418, -0.197), BLUED, MT.Metal },
		{ "Detail", "Block", v(0.07, 0.15, 0.12), CFrame.new(0, 0.66, 0.19), C.Charcoal, MT.Metal },
	},
	[3] = { -- Combo SMG: black lower + grip, lime anodised upper, vented shroud, long silver stick mag, red-dot rail
		{ "Body", "Block", v(0.26, 0.18, 1.6), CFrame.new(0, 0.43, -0.25), C.Panel },
		{ "Body", "Block", v(0.27, 0.22, 1.6), CFrame.new(0, 0.64, -0.25), LIME, MT.Metal },
		{ "Body", "Block", v(0.25, 0.72, 0.3), tilt(0, -0.05, 0.05, -10), C.Panel },
		{ "Barrel", "Cylinder", v(0.47, 0.24, 0.24), zc(0, 0.606, -1.28), C.Charcoal, MT.Metal },
		{ "Mag", "Block", v(0.18, 1.48, 0.27), CFrame.new(0, -0.43, -0.52), STEEL, MT.Metal },
		{ "Detail", "Block", v(0.15, 0.08, 1.35), CFrame.new(0, 0.79, -0.28), C.Charcoal, MT.Metal },
		{ "Detail", "Cylinder", v(0.37, 0.22, 0.22), zc(0, 0.97, 0.03), C.Charcoal, MT.Metal },
	},
}

-- tiers 4-10 until their meshes exist (M2): a generic silhouette in the style.md colours, growing with tier
local LATE: { [number]: { len: number, body: Color3, accent: Color3, mat: Enum.Material } } = {
	[4] = { len = 3.4, body = C.Copper, accent = C.Walnut, mat = MT.Metal },
	[5] = { len = 3.6, body = C.Cream, accent = C.Chrome, mat = MT.Default },
	[6] = { len = 4.6, body = C.Charcoal, accent = C.Copper, mat = MT.Metal },
	[7] = { len = 3.6, body = C.Chrome, accent = C.Brass, mat = MT.Metal },
	[8] = { len = 4.8, body = C.Charcoal, accent = C.ChampGold, mat = MT.Metal },
	[9] = { len = 4.6, body = C.ChampGold, accent = C.Ink, mat = MT.Metal },
	[10] = { len = 5.5, body = C.ChampGold, accent = C.Ink, mat = MT.Metal },
}

local function lateRecipe(tier: number): ({ Piece }, Vector3, Vector3)
	local L = LATE[tier] or LATE[4]
	local len = L.len
	local d = 0.22 + 0.025 * tier
	local pieces: { Piece } = {
		{ "Body", "Block", v(0.3 + 0.02 * tier, 0.42, len * 0.5), CFrame.new(0, 0.42, -len * 0.12), L.body, L.mat },
		{ "Body", "Block", v(0.24, 0.7, 0.3), tilt(0, -0.05, 0.1, -14), C.Panel },
		{ "Body", "Block", v(0.26, 0.34, len * 0.25), CFrame.new(0, 0.36, len * 0.2), L.accent, L.mat },
		{ "Barrel", "Cylinder", v(len * 0.48, d, d), zc(0, 0.5, -len * 0.55), L.accent, MT.Metal },
		{ "Mag", "Block", v(0.22, 0.5, 0.36), CFrame.new(0, 0.0, -len * 0.25), L.accent, L.mat },
	}
	return pieces, v(0, 0.5, -len * 0.79), v(d * 0.5, 0.06, len * 0.42)
end

local GLOW: { [number]: { any } } = {
	[1] = { "Cylinder", v(0.01, 0.07, 0.07), zc(0, 0.504, -0.96) },
	[2] = { "Cylinder", v(0.16, 0.175, 0.175), zc(0, 0.511, -0.58) },
	[3] = { "Block", v(0.275, 0.025, 1.47), CFrame.new(0, 0.53, -0.28) },
}
local MUZZLE: { [number]: Vector3 } = { [1] = v(0, 0.504, -0.964), [2] = v(0, 0.511, -1.196), [3] = v(0, 0.606, -1.643) }

local function finishGun(m: Model, tier: number, source: string): Model
	m.Name = "Gun"
	m:SetAttribute("Tier", tier)
	m:SetAttribute("Source", source)
	local body = m:FindFirstChild("Body")
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = false
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.Massless = true
			if d.Name == "Glow" then
				d.Material = MT.Neon
				d.Color = glowColor(tier)
				d.CastShadow = false
				if tier == 1 then
					d.Transparency = 1
					d:SetAttribute("FlashOnly", true)
				end
			elseif d.Name == "Muzzle" then
				d.Transparency = 1
				d.CastShadow = false
			end
		end
	end
	if tier == 2 then
		local mag = m:FindFirstChild("Mag")
		if mag then
			mag:SetAttribute("SpinAxis", v(0, 0, -1))
			mag:SetAttribute("SpinAt", v(0, 0.418, 0))
		end
	end
	if body and body:IsA("BasePart") then
		m.PrimaryPart = body
		body.PivotOffset = body.CFrame:Inverse() -- pivot = the grip at the build origin
	end
	return m
end

function Guns.GunParts(tier: number): Model
	local t = math.clamp(math.floor(tier), 1, 10)
	local m = Instance.new("Model")
	local pieces: { Piece }
	local muzzle: Vector3
	local glow: { any }
	if RECIPES[t] then
		pieces, muzzle, glow = RECIPES[t], MUZZLE[t], GLOW[t]
	else
		local p, mz, gsize = lateRecipe(t)
		pieces, muzzle = p, mz
		glow = { "Block", gsize, CFrame.new(0, 0.66, -0.1) }
	end
	local first: { [string]: BasePart } = {}
	for i, pc in pieces do
		local nodeName = pc[1] :: string
		local name = if first[nodeName] then nodeName .. "_" .. i else nodeName
		local part = Util.add(m, name, pc[2], pc[3], pc[4], pc[5], pc[6], "Gun")
		if not first[nodeName] then
			first[nodeName] = part
		end
	end
	Util.add(m, "Glow", glow[1], glow[2], glow[3], glowColor(t), MT.Neon, "Gun")
	Util.add(m, "Muzzle", "Block", v(0.05, 0.05, 0.05), CFrame.new(muzzle), C.Ink, nil, "Gun")
	finishGun(m, t, "parts")
	-- weld every part to Body so the fallback moves as one (the Tool welds Body to its Handle)
	local body = m.PrimaryPart
	if body then
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") and d ~= body then
				local w = Instance.new("WeldConstraint")
				w.Part0 = body
				w.Part1 = d
				w.Parent = d
			end
		end
	end
	return m
end

local function loadedMesh(tier: number): Model?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local folder = assets and assets:FindFirstChild("Guns")
	local mesh = folder and folder:FindFirstChild(key(tier))
	if mesh and mesh:IsA("Model") and mesh:FindFirstChild("Body") then
		return mesh
	end
	return nil
end

function Guns.Gun(tier: number, src: Model?): Model
	local t = math.clamp(math.floor(tier), 1, 10)
	local s = src or loadedMesh(t)
	if s then
		local m = s:Clone()
		-- flat Model of MeshParts named by node, pivot at the grip
		return finishGun(m, t, "mesh")
	end
	return Guns.GunParts(t)
end

function Guns.GunRack(opts: Util.Opts?): Model
	local m = Instance.new("Model")
	m.Name = "GunRack"
	local board = Util.add(m, "Board", "Block", v(24, 12, 1), CFrame.new(0, 7, 0.5), C.Walnut, MT.Wood, "Rack")
	Util.add(m, "Frame", "Block", v(25, 13, 0.6), CFrame.new(0, 7, 1.1), C.Ink, MT.Wood, "Rack")
	Util.add(m, "Base", "Block", v(24, 1, 3), CFrame.new(0, 0.5, 0), C.Walnut, MT.Wood, "Rack")
	local strip = Util.add(m, "TitleStrip", "Block", v(20, 1.6, 0.3), CFrame.new(0, 12.2, -0.1), C.ChampGold, MT.Neon, "Rack")
	Util.text(strip, Enum.NormalId.Front, (Content.Signs :: any).GunRack, C.Ink, { font = Theme.UI.Font })
	local displays = Instance.new("Folder")
	displays.Name = "Displays"
	displays.Parent = m
	for i = 1, 10 do
		local col = (i - 1) % 5
		local row = if i <= 5 then 0 else 1
		local x = -9.6 + col * 4.8
		local y = 9.4 - row * 4.6
		Util.add(m, "Peg" .. i, "Cylinder", v(0.8, 0.3, 0.3), zc(x, y - 0.5, -0.3), C.Brass, MT.Metal, "Peg")
		local gun = Guns.Gun(i)
		gun.Name = "Display" .. i
		gun:ScaleTo(1.5)
		-- lay the gun sideways on its peg, muzzle toward -X, its right side facing out of the board
		gun:PivotTo(CFrame.new(x + 0.6, y - 0.9, -0.55) * CFrame.Angles(0, rad(-90), 0))
		for _, d in gun:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true
			end
		end
		gun.Parent = displays
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "OpenGuns"
	prompt.ActionText = "Open"
	prompt.ObjectText = "Gun Rack"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 14
	prompt.RequiresLineOfSight = false
	prompt:SetAttribute("OpenPanel", "Guns")
	prompt.Parent = board
	return Util.finish(m, board, opts)
end

return Guns
