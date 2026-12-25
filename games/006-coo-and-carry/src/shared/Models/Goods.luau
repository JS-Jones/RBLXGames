--!strict
--[[
	Models/Goods: crates and goods icons (owner: world-builder; style.md "Goods").

	Goods.crate(good, opts?): Model     ONE part, 1.6 x 1.2 x 1.6 (Theme.Tower.CrateSize). When the Gear pack is loaded
		(Scenery.crate) it is the textured crate MeshPart (bevelled planks, corner irons, glyph painted on all 4 sides,
		299 tris, no SurfaceGuis: cheap enough for 225 crates). Otherwise the fallback: a WoodPlanks Block tinted
		Theme.Goods[good].Crate with the glyph drawn (Frames) on the Front and Right faces; teacup crates add a white
		crack glyph. Pivot = base centre (y 0). PrimaryPart "Crate". CanCollide/CanQuery/CanTouch false.
		Unanchored by default (opts.anchored = true for pools moved with BulkMoveTo). Attributes "Good",
		"Source" ("mesh" | "fallback").
		opts { anchored: boolean?, scale: number?, cframe: CFrame?, glyph: boolean? (false = no SurfaceGuis),
		       mesh: boolean? (false = always the fallback) }
	Goods.icon(good, scale?, opts?): Model   the 3D goods icon (<= 5 parts; 2-4 studs at scale 1), pivot = base centre
	Goods.glyph(parent: GuiObject, good)     draws the glyph into parent (scale units, fills it); for UI too
	Goods.Order: { GoodId }                  Theme.GoodsOrder
]]

local Theme = require(script.Parent.Parent.Theme)
local Util = require(script.Parent.Util)
local Scenery = require(script.Parent.Scenery)

local Goods = {}
Goods.Order = Theme.GoodsOrder

local C = Theme.Colors
local G = Theme.Goods :: { [string]: any }
local rad = math.rad

function Goods.glyph(parent: GuiObject, good: string)
	local g = G[good] or G.Crusts
	local f = Util.frame
	local ink = C.Ink
	if good == "Crusts" then
		f(parent, { 0.5, 0.58 }, { 0.78, 0.46 }, g.Icon, { round = 0.45 })
		f(parent, { 0.5, 0.5 }, { 0.66, 0.3 }, g.IconLight, { round = 0.5, z = 2 })
		for i = -1, 1 do
			f(parent, { 0.5 + i * 0.18, 0.47 }, { 0.05, 0.2 }, g.Icon, { rot = 25, z = 3 })
		end
	elseif good == "Seeds" then
		f(parent, { 0.5, 0.6 }, { 0.62, 0.56 }, g.Icon, { round = 0.4 })
		f(parent, { 0.5, 0.32 }, { 0.3, 0.1 }, ink, { round = 0.5, z = 2 })
		f(parent, { 0.42, 0.18 }, { 0.12, 0.2 }, g.IconLight, { round = 0.5, rot = -30, z = 3 })
		f(parent, { 0.58, 0.18 }, { 0.12, 0.2 }, g.IconLight, { round = 0.5, rot = 30, z = 3 })
	elseif good == "Fish" then
		f(parent, { 0.45, 0.5 }, { 0.66, 0.4 }, g.Icon, { round = 0.5 })
		f(parent, { 0.45, 0.58 }, { 0.5, 0.16 }, g.IconLight, { round = 0.5, z = 2 })
		f(parent, { 0.84, 0.4 }, { 0.2, 0.14 }, g.Icon, { rot = 35 })
		f(parent, { 0.84, 0.6 }, { 0.2, 0.14 }, g.Icon, { rot = -35 })
		f(parent, { 0.27, 0.45 }, { 0.08, 0.08 }, ink, { round = 0.5, z = 3 })
	elseif good == "Teacups" then
		f(parent, { 0.46, 0.5 }, { 0.5, 0.42 }, g.Icon, { round = 0.25 })
		f(parent, { 0.46, 0.42 }, { 0.5, 0.08 }, g.IconLight, { z = 2 })
		f(parent, { 0.78, 0.5 }, { 0.14, 0.22 }, g.Icon, { round = 0.5 })
		f(parent, { 0.48, 0.78 }, { 0.74, 0.08 }, g.Icon, { round = 0.5 })
	else -- Cheese
		f(parent, { 0.5, 0.6 }, { 0.74, 0.4 }, g.Icon, { round = 0.08 })
		f(parent, { 0.42, 0.4 }, { 0.6, 0.16 }, g.Icon, { rot = -16 })
		f(parent, { 0.36, 0.62 }, { 0.14, 0.14 }, g.IconLight, { round = 0.5, z = 2 })
		f(parent, { 0.64, 0.68 }, { 0.1, 0.1 }, g.IconLight, { round = 0.5, z = 2 })
	end
end

local function face(part: BasePart, faceId: Enum.NormalId, good: string, fragile: boolean)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Glyph" .. faceId.Name
	gui.Face = faceId
	gui.LightInfluence = 0.4
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.Parent = part
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromScale(0.5, 0.5)
	holder.Size = UDim2.fromScale(0.8, 0.8)
	holder.Parent = gui
	local ar = Instance.new("UIAspectRatioConstraint")
	ar.AspectRatio = 1
	ar.Parent = holder
	Goods.glyph(holder, good)
	if fragile then
		Util.frame(holder, { 0.2, 0.2 }, { 0.04, 0.3 }, C.Cloud, { rot = 30, z = 5 })
		Util.frame(holder, { 0.27, 0.32 }, { 0.04, 0.18 }, C.Cloud, { rot = -40, z = 5 })
	end
end

function Goods.crate(good: string, opts: { [string]: any }?): Model
	local o = opts or {}
	local g = G[good] or G.Crusts
	local size = Theme.Tower.CrateSize
	local m = Instance.new("Model")
	m.Name = "Crate"
	local mp = if o.mesh ~= false then Scenery.crate(good) else nil
	if mp then
		mp.Size = size
		mp.CFrame = CFrame.new(0, size.Y / 2, 0)
		mp.CanCollide = false
		mp.CanQuery = false
		mp.CanTouch = false
		mp.Massless = true
		mp.Parent = m
		m:SetAttribute("Good", good)
		m:SetAttribute("Source", "mesh")
		return Util.finish(m, mp, { anchored = o.anchored, scale = o.scale, cframe = o.cframe })
	end
	local p = Util.add(m, "Crate", "Block", size, CFrame.new(0, size.Y / 2, 0), g.Crate, Theme.Tower.Material)
	if o.glyph ~= false then
		face(p, Enum.NormalId.Front, good, g.Fragile == true)
		face(p, Enum.NormalId.Right, good, g.Fragile == true)
	end
	m:SetAttribute("Good", good)
	m:SetAttribute("Source", "fallback")
	return Util.finish(m, p, { anchored = o.anchored, scale = o.scale, cframe = o.cframe })
end

-- 3D icons (style.md Goods table), base at y 0, about 3 studs across at scale 1
function Goods.icon(good: string, scale: number?, opts: { [string]: any }?): Model
	local o = opts or {}
	local g = G[good] or G.Crusts
	local m = Instance.new("Model")
	m.Name = "Icon" .. good
	local add = Util.add
	local root: BasePart
	if good == "Crusts" then
		root = Util.ellipsoid(m, "Loaf", Vector3.new(3.4, 1.8, 2.2), CFrame.new(0, 0.9, 0), g.Icon)
		Util.ellipsoid(m, "Top", Vector3.new(3.0, 1.2, 1.8), CFrame.new(0, 1.4, 0), g.IconLight)
	elseif good == "Seeds" then
		root = Util.ellipsoid(m, "Sack", Vector3.new(2.6, 2.8, 2.4), CFrame.new(0, 1.4, 0), g.Icon)
		add(m, "Tie", "Cylinder", Vector3.new(0.5, 1.1, 1.1), Util.vcyl(0, 2.85, 0), C.Bark)
		add(m, "SproutL", "Wedge", Vector3.new(0.2, 0.9, 0.6), Util.at(-0.25, 3.5, 0, 0, 90, 20), g.IconLight)
		add(m, "SproutR", "Wedge", Vector3.new(0.2, 0.9, 0.6), Util.at(0.25, 3.5, 0, 0, -90, -20), g.IconLight)
	elseif good == "Fish" then
		root = Util.ellipsoid(m, "Fish", Vector3.new(3.4, 1.6, 1.0), CFrame.new(0, 1.2, 0), g.Icon)
		add(m, "TailA", "Wedge", Vector3.new(0.3, 0.8, 1.0), Util.at(2.0, 1.55, 0, 0, 90, 0) * CFrame.Angles(rad(-30), 0, 0), g.Icon)
		add(m, "TailB", "Wedge", Vector3.new(0.3, 0.8, 1.0), Util.at(2.0, 0.85, 0, 0, 90, 0) * CFrame.Angles(rad(210), 0, 0), g.Icon)
		add(m, "Eye", "Ball", Vector3.one * 0.35, CFrame.new(-1.15, 1.4, -0.45), C.Ink)
	elseif good == "Teacups" then
		root = add(m, "Saucer", "Cylinder", Vector3.new(0.25, 3.2, 3.2), Util.vcyl(0, 0.13, 0), g.Icon)
		add(m, "Cup", "Cylinder", Vector3.new(1.6, 2.2, 2.2), Util.vcyl(0, 1.05, 0), g.Icon)
		add(m, "Band", "Cylinder", Vector3.new(0.35, 2.3, 2.3), Util.vcyl(0, 1.5, 0), g.IconLight)
		add(m, "Handle", "Block", Vector3.new(0.6, 1.0, 0.3), CFrame.new(1.35, 1.1, 0), g.Icon)
	else
		root = add(m, "Wedge", "Wedge", Vector3.new(2.0, 2.0, 3.2), Util.at(0, 1.0, 0, 0, 0, 0), g.Icon)
		add(m, "HoleA", "Cylinder", Vector3.new(0.2, 0.7, 0.7), Util.at(-1.02, 0.8, 0.6, 0, 0, 0), g.IconLight)
		add(m, "HoleB", "Cylinder", Vector3.new(0.2, 0.5, 0.5), Util.at(-1.02, 1.3, 1.1, 0, 0, 0), g.IconLight)
	end
	m:SetAttribute("Good", good)
	return Util.finish(m, root, { anchored = o.anchored, scale = scale, cframe = o.cframe })
end

return Goods
