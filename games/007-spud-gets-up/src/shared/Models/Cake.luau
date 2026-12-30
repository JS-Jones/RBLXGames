--!strict
--[[
	Models/Cake: the goal (owner: world-builder). Mesh: assets/cakes/build.py (MeshIds.Cakes); part fallback per kind.
	Every cake fits the simulation's flat pill (two circles r 0.5 at x +-0.55: about 2.1 wide, 1.0 tall); frosting,
	cherry and candle may rise above it.

	FRAME: Root = the base centre on the surface (WorldPivot = Root: PivotTo(cf) sets the base on cf), camera at -Z.
	The sim's cake centre is Cake.CenterY = 0.5 above the base.

	Cake.build(kind, opts?): Model
		kind: one of Cake.Kinds = { "Sponge", "Choc", "Roll", "Cupcake", "Mouldy", "Tonight" } (Theme.Cake.Kinds)
		opts { anchored: boolean? (default false), mesh: boolean?, glow: boolean? (default true; the Mouldy cake has
		       no glow) }
		Nodes: Body (the cake), Flame (Tonight only: Neon), Glow (a CakePink Neon halo ring behind the cake, the
		"aim here" cue). Attributes: Source, Kind.
	Cake.setGlow(model, on)
	Cake.setGrey(model, t)   0..1: fades the cake toward RotGrey (the turn: cake 5 goes grey at the fork's touch);
	                         works on mesh (Color multiplies the texture) and fallback parts
]]

local Theme = require(script.Parent.Parent.Theme)
local MeshData = require(script.Parent.MeshData)
local Mesh = require(script.Parent.Mesh)
local Util = require(script.Parent.Util)

local Cake = {}

local D: any = MeshData.Nodes.Cakes
local TC = Theme.Cake
local C = Theme.Colors
local rad = math.rad

Cake.Kinds = { "Sponge", "Choc", "Roll", "Cupcake", "Mouldy", "Tonight" }
Cake.CenterY = 0.5

local CREAM = Color3.fromRGB(255, 250, 240)
local CANDLE = Vector3.new(0.12, 0.9, 0)

local function slice(m: Model, base: Color3, frost: Color3?, cherry: Color3)
	Util.part(m, "Body", "Block", Vector3.new(2.0, 0.78, 1.2), CFrame.new(0, 0.39, 0), base)
	Util.part(m, "Body", "Block", Vector3.new(2.02, 0.08, 1.22), CFrame.new(0, 0.3, 0), CREAM)
	if frost then
		Util.part(m, "Body", "Block", Vector3.new(2.08, 0.18, 1.28), CFrame.new(0, 0.86, 0), frost)
	end
	Util.part(m, "Body", "Ball", Vector3.one * 0.34, CFrame.new(-0.42, 1.12, 0.05), cherry)
end

local function buildFallback(m: Model, kind: string)
	local pink = TC.Frosting
	if kind == "Sponge" then
		slice(m, TC.Sponge, pink, TC.Cherry)
	elseif kind == "Choc" then
		slice(m, TC.Choc, TC.Choc:Lerp(C.Ink, 0.3), TC.Cherry)
		Util.part(m, "Body", "Block", Vector3.new(1.6, 0.05, 0.14), CFrame.new(0.1, 0.96, -0.2) * CFrame.Angles(0, rad(20), 0), pink)
		Util.part(m, "Body", "Block", Vector3.new(1.6, 0.05, 0.14), CFrame.new(0.1, 0.96, 0.25) * CFrame.Angles(0, rad(-20), 0), pink)
	elseif kind == "Tonight" then
		slice(m, TC.Sponge, pink, TC.Cherry)
		Util.part(m, "Body", "Cylinder", Vector3.new(0.62, 0.17, 0.17), CFrame.new(CANDLE + Vector3.new(0, 0.31, 0)) * CFrame.Angles(0, 0, rad(90)), TC.Candle.Wax)
		Util.part(m, "Flame", "Ball", Vector3.one * 0.2, CFrame.new(CANDLE + Vector3.new(0, 0.84, 0)), TC.Candle.Flame, Enum.Material.Neon)
	elseif kind == "Mouldy" then
		slice(m, TC.Sponge:Lerp(TC.Mouldy.Fuzz, 0.4), nil, TC.Mouldy.Cherry)
		for i = 0, 5 do
			local x = -0.85 + i * 0.34
			Util.part(m, "Body", "Ball", Vector3.one * (0.42 + (i % 2) * 0.1), CFrame.new(x, 0.86, (i % 3 - 1) * 0.2), TC.Mouldy.Fuzz, Enum.Material.Fabric)
		end
	elseif kind == "Roll" then
		local axis = CFrame.new(0, 0.5, 0) * CFrame.Angles(0, rad(32), 0)
		Util.part(m, "Body", "Cylinder", Vector3.new(1.9, 1.0, 1.0), axis, Color3.fromRGB(240, 196, 130))
		for _, s in { -1, 1 } do
			Util.part(m, "Body", "Cylinder", Vector3.new(0.04, 0.62, 0.62), axis * CFrame.new(s * 0.96, 0, 0), pink)
		end
		Util.part(m, "Body", "Ball", Vector3.one * 0.44, CFrame.new(0, 1.05, 0), CREAM)
		Util.part(m, "Body", "Ball", Vector3.one * 0.34, CFrame.new(0, 1.33, 0), TC.Cherry)
	else -- Cupcake
		Util.part(m, "Body", "Cylinder", Vector3.new(0.55, 1.5, 1.5), CFrame.new(0, 0.275, 0) * CFrame.Angles(0, 0, rad(90)), Color3.fromRGB(206, 196, 240))
		Util.part(m, "Body", "Ellipsoid", Vector3.new(1.9, 0.84, 1.9), CFrame.new(0, 0.6, 0), pink)
		Util.part(m, "Body", "Ellipsoid", Vector3.new(1.36, 0.6, 1.36), CFrame.new(0, 0.88, 0), pink)
		Util.part(m, "Body", "Ellipsoid", Vector3.new(0.8, 0.48, 0.8), CFrame.new(0, 1.12, 0), pink)
		Util.part(m, "Body", "Ball", Vector3.one * 0.34, CFrame.new(0.05, 1.42, 0), TC.Cherry)
	end
	local g = Util.part(m, "Glow", "Cylinder", Vector3.new(0.05, 2.7, 2.7), CFrame.new(0, 0.55, 0.9) * CFrame.Angles(0, rad(90), 0), TC.GlowRing.Color, Enum.Material.Neon)
	g.Transparency = 0.75
	g:SetAttribute("Alpha", 0.75)
	g.CastShadow = false
end

local function buildMesh(m: Model, kind: string): boolean
	local body = Util.mesh(m, "Cakes", kind)
	if not body then
		return false
	end
	body.Name = "Body"
	body:SetAttribute("Node", "Body")
	if kind == "Tonight" then
		local f = Util.mesh(m, "Cakes", "Flame")
		if f then
			f.Material = Enum.Material.Neon
			f.Color = TC.Candle.Flame
			f.CastShadow = false
		end
	end
	local g = Util.mesh(m, "Cakes", "Glow")
	if g then
		g.Material = Enum.Material.Neon
		g.Color = TC.GlowRing.Color
		g.Transparency = TC.GlowRing.Transparency
		g:SetAttribute("Alpha", TC.GlowRing.Transparency)
		g.CastShadow = false
	end
	return true
end

function Cake.setGlow(model: Model, on: boolean)
	Util.visible(model, "Glow", on)
end

function Cake.setGrey(model: Model, t: number)
	for _, p in Util.nodes(model).Body or {} do
		local base = p:GetAttribute("BaseColor")
		if typeof(base) ~= "Color3" then
			base = p.Color
			p:SetAttribute("BaseColor", base)
		end
		local grey = if p:IsA("MeshPart") then Color3.fromRGB(190, 196, 184) else TC.Mouldy.Fuzz
		p.Color = (base :: Color3):Lerp(grey, math.clamp(t, 0, 1))
	end
end

function Cake.build(kind: string, opts: { anchored: boolean?, mesh: boolean?, glow: boolean? }?): Model
	local o = opts or {}
	if not table.find(Cake.Kinds, kind) then
		kind = "Sponge"
	end
	local m, root = Util.newModel("Cake", { anchored = true })
	local ok = o.mesh ~= false and Mesh.ready("Cakes") and D[kind] ~= nil and buildMesh(m, kind)
	if not ok then
		m:Destroy()
		m, root = Util.newModel("Cake", { anchored = true })
		buildFallback(m, kind)
	end
	m:SetAttribute("Source", if ok then "mesh" else "fallback")
	m:SetAttribute("Kind", kind)
	Cake.setGlow(m, o.glow ~= false and kind ~= "Mouldy")
	Util.finish(m, root, o.anchored)
	return m
end

return Cake
