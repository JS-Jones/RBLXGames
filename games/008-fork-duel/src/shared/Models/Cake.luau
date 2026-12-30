--!strict
--[[
	Models/Cake: the prize (owner: world-builder). Mesh: assets/cake/build.py (MeshIds.Cake); part fallback with the
	same nodes.

	FRAME: Root = the centre of the cake's BASE (PivotTo(cf) sets the base on cf), +Y up. A whole cake is a round
	two-tier-look layer cake about Cake.Radius wide, Cake.Height tall (the cherry rises above it).

	Cake.build(kind): Model          ANCHORED (Root anchored, parts welded)
		kind: "Strawberry" (default) | "Choc" | "Lemon" (Theme.Cake.Kinds), or "Splat" / "Splat:<flavour>" for the
		splatted version (a flat creamy puddle with crumbs, Cake.SplatRadius wide). Unknown kinds = Strawberry.
		Nodes: Body (the cake), Topping (cherry / mint leaf), Glow (a CakePink Neon ring on the table under it, the
		"go here" cue). Attributes: Source, Kind, Flavour, Splat (boolean).
	Cake.setGlow(model, on)
	Cake.Kinds = { "Strawberry", "Choc", "Lemon" };  Cake.Radius, Cake.Height, Cake.SplatRadius
]]

local Theme = require(script.Parent.Parent.Theme)
local Mesh = require(script.Parent.Mesh)
local Util = require(script.Parent.Util)

local Cake = {}

Cake.Kinds = { "Strawberry", "Choc", "Lemon" }
Cake.Radius = 1.2
Cake.Height = 1.5
Cake.SplatRadius = 2.4

local C = Theme.Colors
local rad = math.rad

local function upright(y0: number, y1: number): CFrame
	return CFrame.new(0, (y0 + y1) / 2, 0) * CFrame.Angles(0, 0, rad(90))
end

local function glow(m: Model, r: number)
	local g = Util.part(m, "Glow", "Cylinder", Vector3.new(0.04, r * 2 + 0.9, r * 2 + 0.9), upright(0.01, 0.05), Theme.Cake.Glow, Enum.Material.Neon)
	g.Transparency = 0.55
	g:SetAttribute("Alpha", 0.55)
	g.CastShadow = false
end

local function wholeFallback(m: Model, k: any)
	local R = Cake.Radius
	Util.part(m, "Body", "Cylinder", Vector3.new(0.5, R * 2, R * 2), upright(0, 0.5), k.Sponge)
	Util.part(m, "Body", "Cylinder", Vector3.new(0.14, R * 2 - 0.04, R * 2 - 0.04), upright(0.5, 0.64), C.Cream2)
	Util.part(m, "Body", "Cylinder", Vector3.new(0.5, R * 2, R * 2), upright(0.64, 1.14), k.Sponge)
	Util.part(m, "Body", "Cylinder", Vector3.new(0.26, R * 2 + 0.12, R * 2 + 0.12), upright(1.06, 1.32), k.Frosting)
	for i = 0, 9 do
		local a = rad(i * 36 + 10)
		local len = 0.3 + (i % 3) * 0.14
		Util.part(m, "Body", "Cylinder", Vector3.new(len, 0.2, 0.2), CFrame.new(math.cos(a) * (R + 0.03), 1.2 - len / 2, math.sin(a) * (R + 0.03)) * CFrame.Angles(0, 0, rad(90)), k.Drip)
	end
	for i = 0, 7 do
		local a = rad(i * 45)
		Util.part(m, "Body", "Ball", Vector3.one * 0.42, CFrame.new(math.cos(a) * (R - 0.32), 1.38, math.sin(a) * (R - 0.32)), C.Cream2)
	end
	Util.part(m, "Topping", "Ball", Vector3.one * 0.55, CFrame.new(0, 1.52, 0), k.Topping)
	Util.part(m, "Topping", "Cylinder", Vector3.new(0.4, 0.06, 0.06), CFrame.new(0.06, 1.9, 0) * CFrame.Angles(0, 0, rad(70)), C.WoodDark)
end

local function splatFallback(m: Model, k: any)
	local R = Cake.SplatRadius
	Util.part(m, "Body", "Cylinder", Vector3.new(0.12, R * 2, R * 1.7), upright(0, 0.12), k.Frosting)
	Util.part(m, "Body", "Cylinder", Vector3.new(0.1, R * 1.2, R * 1.1), CFrame.new(0.4, 0.15, -0.2) * CFrame.Angles(0, 0, rad(90)), C.Cream2)
	for i = 0, 6 do
		local a = rad(i * 51 + 20)
		local d = 0.6 + (i % 3) * 0.45
		Util.part(m, "Body", "Ball", Vector3.one * (0.35 + (i % 2) * 0.2), CFrame.new(math.cos(a) * d, 0.18, math.sin(a) * d), k.Sponge)
	end
	Util.part(m, "Topping", "Ball", Vector3.one * 0.5, CFrame.new(-0.9, 0.25, 0.7), k.Topping)
end

local function buildMesh(m: Model, flavour: string, splat: boolean): boolean
	local node = (if splat then "Splat_" else "Whole_") .. flavour
	local body = Mesh.template("Cake", node)
	if not body then
		return false
	end
	local p = Util.mesh(m, "Cake", node) :: MeshPart
	p.Name = "Body"
	p:SetAttribute("Node", "Body")
	local g = if splat then nil else Util.mesh(m, "Cake", "Glow")
	if g then
		g.Material = Enum.Material.Neon
		g.Color = Theme.Cake.Glow
		g.Transparency = 0.55
		g:SetAttribute("Alpha", 0.55)
		g.CastShadow = false
	end
	return true
end

function Cake.setGlow(model: Model, on: boolean)
	Util.visible(model, "Glow", on)
end

function Cake.build(kind: string?): Model
	local k = kind or "Strawberry"
	local splat = false
	if string.sub(k, 1, 5) == "Splat" then
		splat = true
		k = string.sub(k, 7)
	end
	if not Theme.Cake.Kinds[k] then
		k = "Strawberry"
	end
	local spec = Theme.Cake.Kinds[k]
	local m, root = Util.newModel("Cake", { anchored = true })
	local ok = Mesh.ready("Cake") and buildMesh(m, k, splat)
	if not ok then
		m:Destroy()
		m, root = Util.newModel("Cake", { anchored = true })
		if splat then
			splatFallback(m, spec)
		else
			wholeFallback(m, spec)
			glow(m, Cake.Radius)
		end
	end
	m:SetAttribute("Source", if ok then "mesh" else "fallback")
	m:SetAttribute("Kind", if splat then "Splat" else k)
	m:SetAttribute("Flavour", k)
	m:SetAttribute("Splat", splat)
	Util.finish(m, root, true)
	return m
end

return Cake
