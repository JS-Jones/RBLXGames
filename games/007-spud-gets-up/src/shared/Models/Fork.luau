--!strict
--[[
	Models/Fork: the giant telescoping fork, 2.5 to 9 studs (owner: world-builder). Mesh: assets/fork/build.py
	(MeshIds.Fork); part fallback (about 13 parts), same nodes.

	Drawn to the simulation's shape (design/advice.md): tine tip circle r 0.3 centred on the tip, neck circle r 0.35
	one stud back, shaft r 0.25 (the inner rod is r 0.22). The head is turned 68 degrees about the fork's axis so the
	four tines fit inside those circles in the side view and still read as a fork.

	FRAME: Root = the fork pivot (the chair's centre of mass); the fork points along +X of the model at angle 0 and
	turns about the model's +Z. Models.Rig mounts it at z = -1.45 (in front of Spud's belly).

	Fork.build(opts?): Model
		opts { skin: Color3? (handle colour, default Theme.Fork.Handle), length: number? (default 4),
		       angle: number? (radians, default 0), anchored: boolean? (default false), mesh: boolean? }
		Nodes: Handle (tinted), Shaft (fixed outer tube), Rod (telescopes: scaled along its length), Head, TipFlash
		(a Neon ball on the tip, hidden). Attributes: Source, Length, Angle.
	Fork.setPose(model, length, angle)   length = pivot to tip (clamped to Fork.Reach), angle in radians (model frame)
	Fork.flash(model)                    shows TipFlash for Theme.Fork.TipFlash.Time (a plant / dig-in cue)
	Fork.setSkin(model, color)           tints the handle
	Fork.Reach = { 2.5, 9 }
]]

local Theme = require(script.Parent.Parent.Theme)
local MeshData = require(script.Parent.MeshData)
local Mesh = require(script.Parent.Mesh)
local Util = require(script.Parent.Util)

local Fork = {}

local D: any = MeshData.Nodes.Fork
local P: any = MeshData.Pivots.Fork
local TF = Theme.Fork
local rad = math.rad

Fork.Reach = { 2.5, 9 }
local ROD_START = P.RodStart :: number
local HEAD_BACK = P.HeadBack :: number
local TILT = rad(P.Tilt :: number)
local STEEL = TF.Steel

local function cyl(m: Model, node: string, x0: number, x1: number, r: number, color: Color3, mat: Enum.Material?, at: CFrame?): BasePart
	return Util.part(m, node, "Cylinder", Vector3.new(x1 - x0, r * 2, r * 2), (at or CFrame.identity) * CFrame.new((x0 + x1) / 2, 0, 0), color, mat)
end

local function buildFallback(m: Model, skin: Color3)
	local h = P.Handle :: { number }
	local s = P.Shaft :: { number }
	cyl(m, "Handle", h[1], h[2] - 0.06, 0.24, skin):SetAttribute("Role", "Tint")
	Util.part(m, "Handle", "Ball", Vector3.one * 0.56, CFrame.new(h[1] - 0.02, 0, 0), skin):SetAttribute("Role", "Tint")
	cyl(m, "Handle", h[2] - 0.07, h[2] + 0.05, 0.29, STEEL, Enum.Material.Metal)
	cyl(m, "Shaft", s[1], s[2], 0.25, STEEL, Enum.Material.Metal)
	cyl(m, "Shaft", s[2] - 0.12, s[2] + 0.02, 0.3, STEEL, Enum.Material.Metal)
	cyl(m, "Rod", 0, 1, P.RodRadius :: number, STEEL, Enum.Material.Metal)
	-- head (head frame: tip at 0), built flat then turned TILT about the fork axis
	local tilt = CFrame.Angles(TILT, 0, 0)
	cyl(m, "Head", -HEAD_BACK, -0.95, 0.2, STEEL, Enum.Material.Metal)
	Util.part(m, "Head", "Block", Vector3.new(0.5, 1.2, 0.13), tilt * CFrame.new(-0.85, 0, 0), STEEL, Enum.Material.Metal)
	for _, y in { -0.57, -0.19, 0.19, 0.57 } do
		cyl(m, "Head", -0.8, 0.21, 0.09, STEEL, Enum.Material.Metal, tilt * CFrame.new(0, y, 0))
	end
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") and p.Material == Enum.Material.Metal then
			p.Reflectance = 0.2
		end
	end
end

local function buildMesh(m: Model, skin: Color3): boolean
	for node in D do
		local p = Util.mesh(m, "Fork", node)
		if not p then
			return false
		end
		if node == "Handle" then
			p.Color = skin
		end
	end
	return true
end

function Fork.setPose(model: Model, length: number, angle: number)
	local L = math.clamp(length, Fork.Reach[1], Fork.Reach[2])
	local R = CFrame.Angles(0, 0, angle)
	local nodes = Util.nodes(model)
	for _, n in { "Handle", "Shaft" } do
		Util.place(model, n, R)
	end
	local rl = L - HEAD_BACK - ROD_START
	local base = R * CFrame.new(ROD_START, 0, 0)
	for _, p in nodes.Rod or {} do
		local rest = p:GetAttribute("Rest") :: CFrame
		local b = p:GetAttribute("BaseSize") :: Vector3
		local k = math.max(rl, 0.02)
		p.Size = Vector3.new(b.X * k, b.Y, b.Z)
		local a = p:GetAttribute("Alpha")
		p.Transparency = if rl > 0.02 then (if type(a) == "number" then a else 0) else 1
		Util.placePart(p, base * CFrame.new(rest.X * k, rest.Y, rest.Z) * rest.Rotation)
	end
	local tip = R * CFrame.new(L, 0, 0)
	Util.place(model, "Head", tip)
	Util.place(model, "TipFlash", tip)
	model:SetAttribute("Length", L)
	model:SetAttribute("Angle", angle)
end

function Fork.flash(model: Model)
	Util.visible(model, "TipFlash", true)
	local token = (model:GetAttribute("FlashToken") or 0) + 1
	model:SetAttribute("FlashToken", token)
	task.delay(TF.TipFlash.Time, function()
		if model:GetAttribute("FlashToken") == token then
			Util.visible(model, "TipFlash", false)
		end
	end)
end

function Fork.setSkin(model: Model, color: Color3)
	for _, p in Util.nodes(model).Handle or {} do
		if p:IsA("MeshPart") or p:GetAttribute("Role") == "Tint" then
			p.Color = color
		end
	end
end

function Fork.build(opts: { skin: Color3?, length: number?, angle: number?, anchored: boolean?, mesh: boolean? }?): Model
	local o = opts or {}
	local skin = o.skin or TF.Handle
	local m, root = Util.newModel("Fork", { anchored = true })
	local ok = o.mesh ~= false and Mesh.ready("Fork") and buildMesh(m, skin)
	if not ok then
		m:Destroy()
		m, root = Util.newModel("Fork", { anchored = true })
		buildFallback(m, skin)
	end
	local flash = Util.part(m, "TipFlash", "Ball", Vector3.one * 0.7, CFrame.identity, TF.TipFlash.Color, Enum.Material.Neon)
	flash.CastShadow = false
	Util.visible(m, "TipFlash", false)
	m:SetAttribute("Source", if ok then "mesh" else "fallback")
	Fork.setPose(m, o.length or 4, o.angle or 0)
	Util.finish(m, root, o.anchored)
	return m
end

return Fork
