--!strict
--[[
	Models/Intro: Windy Hill's release point (owner: world-builder; style.md "Windy Hill + Gus's cart").
	The hill itself is Layout terrain ("WindyHill"); these are the props on its top.

	Intro.build(opts?): Model   <= 40 parts, pivot = the basket's base centre, front = -Z (toward Pip's window):
		the wicker basket "Basket" with its lid "Lid" (the client pops it: hinge at the lid's back edge, attribute
		"Hinge" = Vector3 offset), Gus's cart (WoodPlanks, 4 wheels, shafts) behind it, and the Windy Hill sign
		(Content.Places.WindyHill).
	Intro.ring(opts?): Model    one DashCyan Neon ring (12 thin Blocks, Ø Theme.World.IntroRing.Diameter); pivot = the
		ring centre, the ring's opening faces -Z (pivot it to Layout.Intro.rings[i]).
]]

local Theme = require(script.Parent.Parent.Theme)
local Content = require(script.Parent.Parent.Content)
local Util = require(script.Parent.Util)

local Intro = {}

local C = Theme.Colors
local M = Theme.Materials
local rad = math.rad
local add = Util.add

function Intro.build(opts: { [string]: any }?): Model
	local o = opts or {}
	local m = Instance.new("Model")
	m.Name = "WindyHillProps"
	-- the basket (wicker: Straw WoodPlanks with Bark bands) and its lid
	local basket = add(m, "Basket", "Cylinder", Vector3.new(4.6, 7, 7), Util.vcyl(0, 2.3, 0), C.Straw, M.Wood)
	add(m, "BandLow", "Cylinder", Vector3.new(0.6, 7.3, 7.3), Util.vcyl(0, 1.0, 0), C.Bark, M.Wood)
	add(m, "BandHigh", "Cylinder", Vector3.new(0.6, 7.3, 7.3), Util.vcyl(0, 3.9, 0), C.Bark, M.Wood)
	local lid = add(m, "Lid", "Cylinder", Vector3.new(0.8, 7.6, 7.6), Util.vcyl(0, 5.0, 0), C.Straw, M.Wood)
	lid:SetAttribute("Hinge", Vector3.new(0, 0, 3.8))
	add(m, "LidKnob", "Ball", Vector3.one * 1.4, CFrame.new(0, 5.8, 0), C.Bark, M.Wood)
	add(m, "Tag", "Block", Vector3.new(2, 1.4, 0.2), CFrame.new(2.4, 3.2, -2.6) * CFrame.Angles(0, rad(-40), 0), C.PostBlue)
	-- Gus's cart behind the basket
	local cz = 9
	add(m, "CartBed", "Block", Vector3.new(9, 1, 12), CFrame.new(0, 3.2, cz), C.Bark, M.Wood)
	add(m, "CartSideL", "Block", Vector3.new(0.6, 2.4, 12), CFrame.new(-4.5, 4.9, cz), C.Leather, M.Wood)
	add(m, "CartSideR", "Block", Vector3.new(0.6, 2.4, 12), CFrame.new(4.5, 4.9, cz), C.Leather, M.Wood)
	add(m, "CartBack", "Block", Vector3.new(9, 2.4, 0.6), CFrame.new(0, 4.9, cz + 6), C.Leather, M.Wood)
	for _, s in { -1, 1 } do
		for _, zz in { -3.6, 3.6 } do
			add(m, "Wheel", "Cylinder", Vector3.new(0.8, 4.4, 4.4), CFrame.new(s * 5.1, 2.2, cz + zz), C.Bark, M.Wood)
			add(m, "Hub", "Cylinder", Vector3.new(1, 1.2, 1.2), CFrame.new(s * 5.6, 2.2, cz + zz), C.Brass, M.Brass)
		end
		add(m, "Shaft", "Block", Vector3.new(0.5, 0.5, 9), CFrame.new(s * 3, 3.0, cz + 10) * CFrame.Angles(rad(8), 0, 0), C.Bark, M.Wood)
	end
	-- spare post sacks in the cart (PostBlue mail sacks)
	Util.ellipsoid(m, "Sack", Vector3.new(3.4, 3, 3), CFrame.new(-2, 5.2, cz + 2), C.PostBlue)
	Util.ellipsoid(m, "Sack", Vector3.new(3, 2.6, 3), CFrame.new(1.8, 5, cz + 3.5), C.PostBlue)
	-- the sign
	local sign = Content.Places.WindyHill.Sign
	local board = add(m, "Sign", "Block", Vector3.new(10, 4.6, 0.6), CFrame.new(-9, 6, -1) * CFrame.Angles(0, rad(20), 0), C.Cream, M.Wood)
	add(m, "SignPost", "Block", Vector3.new(0.8, 6, 0.8), CFrame.new(-9, 3, -0.7), C.Bark, M.Wood)
	Util.text(board, Enum.NormalId.Front, sign[1] .. "\n" .. sign[2], C.Ink, { stroke = false, ppu = 24 })
	return Util.finish(m, basket, { anchored = o.anchored, scale = o.scale, cframe = o.cframe })
end

function Intro.ring(opts: { [string]: any }?): Model
	local o = opts or {}
	local R = Theme.World.IntroRing
	local m = Instance.new("Model")
	m.Name = "Ring"
	local r = R.Diameter / 2
	local n = R.Segments
	local seg = 2 * r * math.tan(math.pi / n) + 0.3
	local first: BasePart? = nil
	for i = 0, n - 1 do
		local a = 2 * math.pi * i / n
		local p = add(m, "Segment", "Block", Vector3.new(seg, 1.2, 1.2), CFrame.new(math.sin(a) * r, math.cos(a) * r, 0) * CFrame.Angles(0, 0, -a), R.Color, R.Material)
		first = first or p
	end
	local mdl = m
	mdl.PrimaryPart = first
	;(first :: BasePart).PivotOffset = (first :: BasePart).CFrame:Inverse()
	return Util.finish(mdl, first :: BasePart, { anchored = o.anchored, scale = o.scale, cframe = o.cframe })
end

return Intro
