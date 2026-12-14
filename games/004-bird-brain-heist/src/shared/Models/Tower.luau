--!strict
--[[
	Models/Tower: the turret tower (owner: world-builder). style.md "Turret Tower"; re-dressed from the approved preview.

	Tower.build(opts?: { height: number?, cframe: CFrame? }): Model    anchored, 18 parts, pivot = base centre (y 0).
		height = the platform TOP (default Tower.Height = 33.8, so the turret's aim pivot, 6.2 above the deck, sits at
		y 40). Children: "Base" (Concrete), "Shaft" (Metal Cylinder d 10), 4 "Buttress" Wedges, "Collar", "Platform"
		(OliveDark Cylinder d 16, its top = height), "Stripe" (Stencil hazard band), ladder ("Rail" x2, "Rung" x6) and
		two "TowerLight" Neon balls under the platform (+Z and -Z sides; Models.Turret.setLight drives them).
		Collidable structure (Base, Shaft, Buttress, Platform) has CanCollide + CanQuery; the World puts it in Solid.
	Tower.Height = 33.8
]]

local Theme = require(script.Parent.Parent.Theme)
local Util = require(script.Parent.Util)

local Tower = {}
Tower.Height = Theme.Turret.Tower.SightY - 6.2

local T = Theme.Turret.Tower
local C = Theme.Colors

function Tower.build(opts: { height: number?, cframe: CFrame? }?): Model
	local o = opts or {}
	local h = o.height or Tower.Height
	local m = Instance.new("Model")
	m.Name = "Tower"
	local add = Util.add
	local base = Util.solid(add(m, "Base", "Block", Vector3.new(18, 4, 18), CFrame.new(0, 2, 0), T.Base, T.BaseMaterial))
	local shaftH = h - 2.8 - 4
	Util.solid(add(m, "Shaft", "Cylinder", Vector3.new(shaftH, 10, 10), Util.vcyl(0, 4 + shaftH / 2, 0), T.Shaft, T.ShaftMaterial))
	for i = 0, 3 do
		local a = i * math.pi / 2 + math.pi / 4
		local d = Vector3.new(math.cos(a), 0, math.sin(a))
		local pos = Vector3.new(0, 4 + 5, 0) + d * 6.5
		Util.solid(add(m, "Buttress", "Wedge", Vector3.new(3, 10, 4), CFrame.lookAt(pos, pos + d), T.Buttress))
	end
	add(m, "Collar", "Cylinder", Vector3.new(1.4, 11.2, 11.2), Util.vcyl(0, h - 9, 0), C.OliveDark)
	Util.solid(add(m, "Platform", "Cylinder", Vector3.new(2.8, 16, 16), Util.vcyl(0, h - 1.4, 0), T.Platform))
	add(m, "Stripe", "Cylinder", Vector3.new(0.8, 16.4, 16.4), Util.vcyl(0, h - 1.4, 0), T.Stripe)
	-- ladder on the +X side
	for _, z in { -1.3, 1.3 } do
		add(m, "Rail", "Block", Vector3.new(0.4, h - 6, 0.4), CFrame.new(5.4, 4 + (h - 6) / 2, z), C.OliveDark)
	end
	for i = 1, 6 do
		add(m, "Rung", "Block", Vector3.new(0.3, 0.3, 2.6), CFrame.new(5.4, 4 + i * (h - 8) / 6.5, 0), C.OliveDark)
	end
	-- the second shot-ready light, under the platform, seen from both nests
	local L = Theme.Turret.StatusLight
	for _, z in { 7.2, -7.2 } do
		local light = add(m, "TowerLight", "Ball", Vector3.one * 1.6, CFrame.new(0, h - 3.2, z), L.Reloading, L.Material)
		light.CastShadow = false
		local pl = Instance.new("PointLight")
		pl.Color = L.Ready
		pl.Range = 16
		pl.Brightness = 2
		pl.Shadows = false
		pl.Enabled = false
		pl.Parent = light
	end
	m.PrimaryPart = base
	base.PivotOffset = CFrame.new(0, -2, 0)
	if o.cframe then
		m:PivotTo(o.cframe)
	end
	return m
end

return Tower
