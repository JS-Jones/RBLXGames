--!strict
--[[
	World/Lamps: lit table detail so the playfield never looks like flat green at rest (owner: environment-artist).
	All flush floor decals (h 0-0.08) or small lamps hugging the Spine Ramp vertebrae; no gameplay geometry, no
	collisions, nothing in the ghost zone that looks like a footprint.

	- Chevron lamps (Neon) along the left orbit, the launch lane and the top arch (Moonlight), and lamp pairs along the
	  Spine Ramp (Glow, it scores). Every lamp part is tagged "ChaseLamp" with attributes:
	    Group  "Ramp" | "OrbitL" | "Launch" | "Arch"
	    Order  1..n in the direction the ball travels (both parts of one chevron share an Order)
	  The client may chase them (light Order k, dim the rest); at rest they sit at their base Transparency
	  (attribute BaseTransparency).
	- Rim strips: thin Moonlight Neon lines at the foot of the left, right and top rails (rim light, not scoring).

	Lamps.Build(tbl: Model): Model   -- workspace.World.Table.Lamps
]]

local CollectionService = game:GetService("CollectionService")

local Util = require(script.Parent.Util)

local Theme = Util.Theme
local Layout = Util.Layout
local C = Theme.Colors
local M = Theme.Materials

local Lamps = {}

local TAG = "ChaseLamp"

local function lamp(p: BasePart, group: string, order: number, baseT: number)
	p.Transparency = baseT
	p.CastShadow = false
	p:SetAttribute("Group", group)
	p:SetAttribute("Order", order)
	p:SetAttribute("BaseTransparency", baseT)
	CollectionService:AddTag(p, TAG)
end

-- A flush chevron at table (x, y) pointing along table direction angle `dirDeg` (0 = +x, 90 = +y).
local function chevron(parent: Instance, x: number, y: number, dirDeg: number, size: number, color: Color3, group: string, order: number, baseT: number)
	local tip = Vector2.new(x, y)
	for _, s in { -1, 1 } do
		local back = math.rad(dirDeg + 180 + s * 38)
		local dir = Vector2.new(math.cos(back), math.sin(back))
		local c = tip + dir * (size / 2)
		local p = Util.part(parent, {
			Name = "Chevron",
			Size = Vector3.new(size, 0.08, size * 0.24),
			CFrame = Layout.toWorldCFrame(c.X, c.Y, 0.04, math.deg(back)),
			Color = color,
			Material = M.Glow,
		})
		lamp(p, group, order, baseT)
	end
end

function Lamps.Build(tbl: Model): Model
	local folder = Instance.new("Model")
	folder.Name = "Lamps"
	folder.Parent = tbl
	local L = Layout.Default

	-- Left orbit: up the corridor x (-90, -74), y (140, 206)
	local n = 0
	for y = 148, 200, 13 do
		n += 1
		chevron(folder, -82, y, 90, 4.2, C.Moonlight, "OrbitL", n, 0.35)
	end

	-- Launch lane: up the plunger lane x (90, 106)
	n = 0
	for y = 140, 266, 18 do
		n += 1
		chevron(folder, 98, y, 90, 4.6, C.Moonlight, "Launch", n, 0.35)
	end

	-- Top arch: from the launch lane over the lane strip to the left orbit (counter-clockwise)
	n = 0
	local cR, cL, r = Vector2.new(50, 280), Vector2.new(-50, 280), 28
	for _, a in { 10, 35, 60 } do
		n += 1
		local p = cR + Vector2.new(math.cos(math.rad(a)), math.sin(math.rad(a))) * r
		chevron(folder, p.X, p.Y, a + 90, 4.2, C.Moonlight, "Arch", n, 0.35)
	end
	for _, x in { 30, 10, -10, -30 } do
		n += 1
		chevron(folder, x, 308, 180, 4.2, C.Moonlight, "Arch", n, 0.35)
	end
	for _, a in { 120, 145, 170 } do
		n += 1
		local p = cL + Vector2.new(math.cos(math.rad(a)), math.sin(math.rad(a))) * r
		chevron(folder, p.X, p.Y, a + 90, 4.2, C.Moonlight, "Arch", n, 0.35)
	end

	-- Spine Ramp: lamp pairs beside the vertebrae (4 studs under the orb path), up to the jaws point
	local path: { Vector3 } = L.rampPath
	n = 0
	for i = 1, math.min(#path, 8) - 1 do
		local a, b = path[i], path[i + 1]
		for k = 0, 2 do
			local t = k / 3
			local q = a:Lerp(b, t)
			if q.Z < 10 then
				continue -- low in the channel: the floor arrows already cover it
			end
			n += 1
			local d = Vector2.new(b.X - a.X, b.Y - a.Y)
			local side = if d.Magnitude > 0.01 then Vector2.new(-d.Y, d.X).Unit else Vector2.new(1, 0)
			for _, s in { -1, 1 } do
				local o = Vector2.new(q.X, q.Y) + side * (s * 2.8)
				local p = Util.part(folder, {
					Name = "RampLamp",
					Shape = "Ball",
					Size = Vector3.one * 1.1,
					CFrame = Layout.toWorldCFrame(o.X, o.Y, q.Z - 3.6, 0),
					Color = C.Glow,
					Material = M.Glow,
				})
				lamp(p, "Ramp", n, 0.15)
			end
		end
	end

	-- Rim strips at the foot of the rails (Moonlight rim light)
	local function strip(x0: number, x1: number, y0: number, y1: number)
		local p = Util.tpart(folder, x0, x1, y0, y1, 0, 0.08, C.Moonlight, M.Glow, "RimStrip")
		p.Transparency = 0.45
		p.CastShadow = false
	end
	strip(-88.6, -88.1, 14, 280)
	strip(88.1, 88.6, 14, 280)
	strip(-50, 50, 318.1, 318.6)

	return folder
end

return Lamps
