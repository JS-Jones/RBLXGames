--!strict
--[[
	Models/Scenery: round cartoon trees and backdrop hills (owner: world-builder; adapted from 002's Scenery trees).

	Scenery.tree(h?: number, seed?: number): Model   anchored, 3-4 parts, h 12-20 (default 16): a Bark trunk + 2-3
		overlapping LeafGreen balls. Pivot = base centre. Trunk + crown collide (cover inside the field).
	Scenery.hill(size: Vector3, color?): Model       a grass Ball of d max(size.X, size.Z), sunk so it rises
		size.Y / 2 above the ground (no collision); backdrop only.
]]

local Theme = require(script.Parent.Parent.Theme)
local Util = require(script.Parent.Util)

local C = Theme.Colors

local Scenery = {}

function Scenery.tree(h: number?, seed: number?): Model
	local H = h or 16
	local rng = Random.new(seed or 1)
	local m = Instance.new("Model")
	m.Name = "Tree"
	local trunkH = H * 0.45
	local trunk = Util.solid(Util.add(m, "Trunk", "Cylinder", Vector3.new(trunkH, H * 0.12, H * 0.12), Util.vcyl(0, trunkH / 2, 0), C.Bark))
	local r = H * 0.3
	Util.solid(Util.add(m, "Crown", "Ball", Vector3.one * r * 2, CFrame.new(0, H - r, 0), C.LeafGreen))
	local n = rng:NextInteger(1, 3)
	for i = 1, n do
		local a = rng:NextNumber(0, math.pi * 2)
		local rr = r * rng:NextNumber(0.6, 0.75)
		local c = Util.add(m, "Crown", "Ball", Vector3.one * rr * 2, CFrame.new(math.cos(a) * r * 0.6, H - r * (0.9 + i * 0.25), math.sin(a) * r * 0.6), C.LeafGreen:Lerp(C.Grass, 0.25))
		Util.solid(c)
	end
	m.PrimaryPart = trunk
	trunk.PivotOffset = trunk.CFrame:Inverse()
	return m
end

function Scenery.hill(size: Vector3, color: Color3?): Model
	local m = Instance.new("Model")
	m.Name = "Hill"
	-- a big half-sunk Ball: round in every view; visible height = size.Y / 2 above y 0
	local r = math.max(size.X, size.Z) / 2
	local p = Util.add(m, "Hill", "Ball", Vector3.one * r * 2, CFrame.new(0, size.Y / 2 - r, 0), color or C.Grass, Theme.Materials.Grass)
	p.CastShadow = false
	m.PrimaryPart = p
	return m
end

return Scenery
