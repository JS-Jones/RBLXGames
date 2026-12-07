--!strict
--[[
	Models/Pickups: potion pad, flasks, eggs, footprints and the crown. Pivot at the base centre (y = 0), upright.

	PotionPad(): Model         2 parts, flush (h 0-0.3). Named: Pad (Primary), Ring (Neon; Mist while empty)
	Flask(kind): Model         "Grow" | "Shrink"; 6 parts; pivot at the pad surface, the flask floats at h 3-11.
	                           Named: Bulb (Primary), Liquid (+ Neck, Cork, ChevronL/R); PointLight "Glow" in Liquid
	Egg(): Model               5 parts. Named: Bottom (Primary), Band, Top (flies off when cracked), Speckle1/2 on Bottom
	Footprint(color?): Model   4 Neon parts at h 0.06, toes point -Z (the walking direction). Default FootPlain
	Crown(scale | {scale}): Model  9 parts; pivot at the band's bottom centre. Named: Band (Primary)
]]

local Theme = require(script.Parent.Parent.Theme)
local Util = require(script.Parent.Util)

local P = Theme.Palette
local M = Theme.Materials
local add = Util.add
local rad = math.rad

local Pickups = {}

local function v(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end

function Pickups.PotionPad(): Model
	local m = Instance.new("Model")
	m.Name = "PotionPad"
	local pad = add(m, "Pad", "Cylinder", v(0.3, 9.2, 9.2), Util.vcyl(v(0, 0.15, 0)), Theme.Potions.PedestalBase, M.Stone)
	local ring = add(m, "Ring", "Cylinder", v(0.2, 10.4, 10.4), Util.vcyl(v(0, 0.12, 0)), Theme.Potions.PedestalEmpty, M.Glow)
	ring.CastShadow = false
	pad.CastShadow = false
	return Util.finish(m, pad)
end

function Pickups.Flask(kind: string): Model
	local grow = kind ~= "Shrink"
	local look = if grow then Theme.Potions.Grow else Theme.Potions.Shrink
	local m = Instance.new("Model")
	m.Name = if grow then "FlaskGrow" else "FlaskShrink"
	local bulb, liquid
	if grow then
		bulb = add(m, "Bulb", "Ball", v(5, 5, 5), CFrame.new(0, 5.5, 0), look.Glass, M.Glass)
		liquid = add(m, "Liquid", "Ball", v(3.8, 3.8, 3.8), CFrame.new(0, 5.3, 0), look.Liquid, M.Glow)
		add(m, "Neck", "Cylinder", v(1.8, 1.6, 1.6), Util.vcyl(v(0, 8.7, 0)), look.Glass, M.Glass)
		add(m, "Cork", "Block", v(1.4, 1.3, 1.4), CFrame.new(0, 10.2, 0), P.Bark)
	else
		bulb = add(m, "Bulb", "Cylinder", v(5, 2.6, 2.6), Util.vcyl(v(0, 5.5, 0)), look.Glass, M.Glass)
		liquid = add(m, "Liquid", "Cylinder", v(3.6, 2, 2), Util.vcyl(v(0, 5.0, 0)), look.Liquid, M.Glow)
		add(m, "Neck", "Cylinder", v(1.4, 1.2, 1.2), Util.vcyl(v(0, 8.7, 0)), look.Glass, M.Glass)
		add(m, "Cork", "Block", v(1.1, 1.6, 1.1), CFrame.new(0, 10.2, 0), P.Bark)
	end
	bulb.Transparency = look.GlassTransparency
	-- chevrons either side: up for GROW, down for SHRINK (flat triangles standing upright, facing +Z)
	local tilt = if grow then CFrame.Angles(rad(90), 0, 0) else CFrame.Angles(rad(-90), 0, 0)
	local dx = if grow then 4.1 else 2.9
	for i, sx in { -1, 1 } do
		local ch = Util.arrow(m, if i == 1 then "ChevronL" else "ChevronR", 1.1, 0.35, CFrame.new(sx * dx, 6.2, 0) * tilt, look.Liquid, M.Glow)
		ch.CastShadow = false
	end
	local light = Instance.new("PointLight")
	light.Name = "Glow"
	light.Color = look.Light
	light.Range = look.LightRange
	light.Brightness = 1.6
	light.Shadows = false
	light.Parent = liquid
	return Util.finish(m, bulb)
end

function Pickups.Egg(): Model
	local m = Instance.new("Model")
	m.Name = "Egg"
	local bottom = add(m, "Bottom", "Ball", v(4.5, 4.5, 4.5), CFrame.new(0, 2.25, 0), P.Bone)
	add(m, "Band", "Cylinder", v(1.2, 4.5, 4.5), Util.vcyl(v(0, 2.85, 0)), P.Bone)
	add(m, "Top", "Ball", v(3.8, 3.8, 3.8), CFrame.new(0, 3.6, 0), P.Bone)
	local s1 = add(m, "Speckle1", "Ball", v(0.8, 0.8, 0.8), CFrame.new(-1.1, 2.6, 1.85), P.Glow, M.Glow)
	local s2 = add(m, "Speckle2", "Ball", v(0.6, 0.6, 0.6), CFrame.new(1.3, 1.7, 1.75), P.Glow, M.Glow)
	s1.CastShadow = false
	s2.CastShadow = false
	return Util.finish(m, bottom)
end

function Pickups.Footprint(color: Color3?): Model
	local m = Instance.new("Model")
	m.Name = "Footprint"
	local col = color or Theme.Footprint.Plain
	local h = Theme.Footprint.Height + 0.075
	local heel = add(m, "Heel", "Cylinder", v(0.15, 2.4, 2.4), Util.vcyl(v(0, h, 1.1)), col, M.Glow)
	add(m, "ToeM", "Block", v(0.9, 0.15, 2.2), CFrame.new(0, h, -1.2), col, M.Glow)
	add(m, "ToeL", "Block", v(0.9, 0.15, 2.2), CFrame.new(-1.3, h, -0.9) * CFrame.Angles(0, rad(28), 0), col, M.Glow)
	add(m, "ToeR", "Block", v(0.9, 0.15, 2.2), CFrame.new(1.3, h, -0.9) * CFrame.Angles(0, rad(-28), 0), col, M.Glow)
	return Util.finish(m, heel)
end

function Pickups.Crown(opts: any?): Model
	local scale = 1
	if type(opts) == "number" then
		scale = opts
	elseif type(opts) == "table" and type(opts.scale) == "number" then
		scale = opts.scale
	end
	local m = Instance.new("Model")
	m.Name = "Crown"
	local band = add(m, "Band", "Cylinder", v(1.6, 4.8, 4.8), Util.vcyl(v(0, 0.8, 0)), Theme.Crown.Band)
	band.Reflectance = Theme.Crown.BandReflectance
	local jewels = Theme.Crown.Jewels
	for i = 1, 5 do
		local a = (i - 1) / 5 * math.pi * 2
		local pos = v(math.sin(a) * 2.15, 1.9, math.cos(a) * 2.15)
		local pt = add(m, "Point" .. i, "Block", v(1.3, 1.3, 0.5), CFrame.lookAt(pos, pos + v(math.sin(a), 0, math.cos(a))) * CFrame.Angles(0, 0, rad(45)), Theme.Crown.Band)
		pt.Reflectance = Theme.Crown.BandReflectance
		if i == 1 or i == 3 or i == 4 then
			local j = jewels[(if i == 1 then 1 elseif i == 3 then 2 else 3)]
			local jw = add(m, "Jewel" .. i, "Ball", v(0.7, 0.7, 0.7), CFrame.new(pos + v(math.sin(a), 0, math.cos(a)) * 0.35 + v(0, -0.6, 0)), j, M.Glow)
			jw.CastShadow = false
		end
	end
	Util.finish(m, band)
	if scale ~= 1 then
		m:ScaleTo(scale)
	end
	return m
end

return Pickups
