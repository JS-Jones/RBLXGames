--!strict
--[[
	Models/Field: the field ground and the perimeter fence (owner: world-builder). style.md model list + layout.

	Ground.build(): Model   anchored, ~23 parts, centred on the origin, ground top y 0. 4 Grass slabs (x -130..-12 and
		12..130, split at z 0), the Tarmac "Runway" (24 wide) with 12 Stencil dashes, 2 Tarmac "NestPad"s (d 60) at
		z +-260, the Tarmac "OpenZone" disc (r 40) round the tower, 3 Sand dirt patches. Every slab collides.
	Fence.segment(len?: number, sign?: boolean): Model   anchored, <= 7 parts, 8 tall, runs along local X centred on
		the origin; pivot = base centre. 2 SteelSlate posts, 2 Metal rails, a SteelSlate 0.5-transparent mesh panel,
		optional Stencil "RESTRICTED" board (Content.Signs.Fence) facing local -Z (into the field when placed so).
]]

local Theme = require(script.Parent.Parent.Theme)
local Content = require(script.Parent.Parent.Content)
local Util = require(script.Parent.Util)

local C = Theme.Colors
local M = Theme.Materials

local Ground = {}
local Fence = {}

local HALF_X, HALF_Z = 130, 290
local RUNWAY_W = 24

function Ground.build(): Model
	local m = Instance.new("Model")
	m.Name = "Ground"
	local add = Util.add
	local slabW = HALF_X - RUNWAY_W / 2
	local first: BasePart? = nil
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local p = Util.solid(add(m, "Grass", "Block", Vector3.new(slabW, 4, HALF_Z), CFrame.new(sx * (RUNWAY_W / 2 + slabW / 2), -2, sz * HALF_Z / 2), C.Grass, M.Grass))
			first = first or p
		end
	end
	Util.solid(add(m, "Runway", "Block", Vector3.new(RUNWAY_W, 4, HALF_Z * 2), CFrame.new(0, -2, 0), C.Tarmac, M.Concrete))
	for i = 0, 11 do
		local z = -220 + i * 40
		if math.abs(z) > 44 then
			add(m, "Dash", "Block", Vector3.new(1.6, 0.1, 14), CFrame.new(0, 0.05, z), C.Stencil, M.Concrete)
		end
	end
	for _, z in { 260, -260 } do
		Util.solid(add(m, "NestPad", "Cylinder", Vector3.new(0.3, 60, 60), Util.vcyl(0, 0.15, z), C.Tarmac, M.Concrete))
	end
	Util.solid(add(m, "OpenZone", "Cylinder", Vector3.new(0.3, 80, 80), Util.vcyl(0, 0.15, 0), C.Tarmac, M.Concrete))
	-- a hazard ring on the open-zone edge: "cover ends here"
	add(m, "OpenZoneEdge", "Cylinder", Vector3.new(0.32, 82, 82), Util.vcyl(0, 0.12, 0), C.OliveDark, M.Concrete)
	for _, d in { { -60, 150, 26 }, { 70, -170, 30 }, { -96, -40, 22 } } do
		add(m, "Dirt", "Cylinder", Vector3.new(0.12, d[3], d[3]), Util.vcyl(d[1], 0.06, d[2]), C.Sand, M.Concrete)
	end
	m.PrimaryPart = first
	return m
end

function Fence.segment(len: number?, sign: boolean?): Model
	local L = len or 40
	local m = Instance.new("Model")
	m.Name = "Fence"
	local add = Util.add
	local postA = Util.solid(add(m, "Post", "Block", Vector3.new(1, 8.5, 1), CFrame.new(-L / 2, 4.25, 0), C.SteelSlate, M.Metal))
	Util.solid(add(m, "Post", "Block", Vector3.new(1, 8.5, 1), CFrame.new(L / 2, 4.25, 0), C.SteelSlate, M.Metal))
	for _, y in { 2.2, 7.6 } do
		Util.solid(add(m, "Rail", "Cylinder", Vector3.new(L, 0.5, 0.5), CFrame.new(0, y, 0), C.SteelSlate, M.Metal))
	end
	local mesh = Util.solid(add(m, "Mesh", "Block", Vector3.new(L, 6.2, 0.2), CFrame.new(0, 4.9, 0), C.SteelSlate, M.Metal))
	mesh.Transparency = 0.5
	if sign then
		local b = add(m, "Sign", "Block", Vector3.new(9, 4.2, 0.3), CFrame.new(0, 4.9, -0.3), C.Stencil)
		Util.text(b, Enum.NormalId.Front, Content.Signs.Fence, C.OliveDark, { name = "Sign", stroke = false, font = Theme.UI.FontBody })
	end
	m.PrimaryPart = postA
	postA.PivotOffset = CFrame.new(L / 2, -4.25, 0)
	return m
end

return { Ground = Ground, Fence = Fence }
