--!strict
--[[
	Models/Landmark: the skyline owners (owner: world-builder; style.md "World props", "Model list").
	Pivot = base centre at y 0, front = -Z; unanchored + welded by default (opts.anchored = true anchors).

	Landmark.clockTower(opts?): Model   Crumbsby, <= 60 parts, 32 x 119 x 32: Cream shaft with Toast-dark pilasters,
		4 white clock faces with Ink rims and brass hands (parts "HandH<i>"/"HandM<i>"), a belfry, a Toast pyramid roof
		with a brass finial, a town banner. Pip's window is on the FRONT face (z = -13), 54 up: the window inset only;
		the Townsfolk spot goes at base * (0, 54, -13) facing -Z.
	Landmark.scarecrow(opts?): Model    the Giant Scarecrow, <= 70 parts, ~150 x 206 x 40: Bark post and crossbar,
		PostBlue patchwork coat (one patch per town colour), Straw tufts, a Sand sack head with Ink button eyes and a
		stitched smile, a floppy Bark hat, a pocket with a brass button. Parts "ArmL"/"ArmR" are the perch spots.
	Landmark.cheeseMountain(): Model    WORLD SPACE (pivot = Rindleford's centre on the ground): the Layout.Terrain tiers
		Foothill / RockTier / Plateau (parts named so, CanCollide), hole discs, the cheese peak wedges on the back rim
		(Layout.Towns.Rindleford.landmark), the Big Wheel's empty plinth with a chalk ring. Anchored. <= 70 parts.
]]

local Theme = require(script.Parent.Parent.Theme)
local Content = require(script.Parent.Parent.Content)
local Layout = require(script.Parent.Parent.Layout)
local Util = require(script.Parent.Util)
local Town = require(script.Parent.Town)

local Landmark = {}

local C = Theme.Colors
local M = Theme.Materials
local rad = math.rad
local add = Util.add

-- clock face (a disc + rim + 2 hands) on a face whose outward normal is `n` (unit, horizontal), centre p
local function clockFace(m: Model, i: number, p: Vector3, n: Vector3)
	local L = Theme.Landmarks.ClockTower
	local axis = CFrame.lookAt(p, p + n) * CFrame.Angles(0, rad(90), 0) -- cylinder axis (X) along n
	add(m, "Rim", "Cylinder", Vector3.new(0.6, 19.5, 19.5), axis, C.Ink)
	add(m, "Face", "Cylinder", Vector3.new(0.6, 17.6, 17.6), axis * CFrame.new(0.3, 0, 0), L.Face)
	local f = CFrame.lookAt(p + n * 0.75, p + n * 2)
	add(m, "HandH" .. i, "Block", Vector3.new(1, 5.5, 0.3), f * CFrame.Angles(0, 0, rad(-60)) * CFrame.new(0, 2.4, 0), L.Hands, L.HandsMaterial)
	add(m, "HandM" .. i, "Block", Vector3.new(0.8, 7.5, 0.3), f * CFrame.new(0, 3.4, -0.05), L.Hands, L.HandsMaterial)
end

function Landmark.clockTower(opts: { [string]: any }?): Model
	local o = opts or {}
	local t = Theme.Towns.Crumbsby
	local m = Instance.new("Model")
	m.Name = "ClockTower"
	local plinth = add(m, "Plinth", "Block", Vector3.new(30, 4, 30), CFrame.new(0, 2, 0), t.Trim)
	add(m, "Shaft", "Block", Vector3.new(26, 60, 26), CFrame.new(0, 34, 0), t.Wall)
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			add(m, "Pilaster", "Block", Vector3.new(2.4, 60, 2.4), CFrame.new(sx * 12.6, 34, sz * 12.6), t.Trim)
		end
	end
	add(m, "Band", "Block", Vector3.new(27.6, 2, 27.6), CFrame.new(0, 40, 0), t.Trim)
	add(m, "Door", "Block", Vector3.new(7, 11, 0.6), CFrame.new(0, 9.5, -13.1), t.Door, M.Wood)
	add(m, "PipWindow", "Block", Vector3.new(6, 7, 0.4), CFrame.new(0, 57.5, -13.05), t.Window)
	add(m, "Cornice", "Block", Vector3.new(31, 2, 31), CFrame.new(0, 64, 0), t.Trim)
	add(m, "Clock", "Block", Vector3.new(28, 26, 28), CFrame.new(0, 78, 0), t.Wall)
	add(m, "Cornice", "Block", Vector3.new(31, 2, 31), CFrame.new(0, 92, 0), t.Trim)
	for i, n in { Vector3.new(0, 0, -1), Vector3.new(1, 0, 0), Vector3.new(0, 0, 1), Vector3.new(-1, 0, 0) } do
		clockFace(m, i, Vector3.new(0, 78, 0) + n * 14, n)
	end
	add(m, "Belfry", "Block", Vector3.new(24, 6, 24), CFrame.new(0, 96, 0), t.Trim)
	for _, n in { Vector3.new(0, 0, -1), Vector3.new(1, 0, 0), Vector3.new(0, 0, 1), Vector3.new(-1, 0, 0) } do
		add(m, "Arch", "Block", Vector3.new(if n.X == 0 then 10 else 0.4, 4.4, if n.X == 0 then 0.4 else 10), CFrame.new(n * 12.05 + Vector3.new(0, 96, 0)), t.Window)
	end
	add(m, "Eave", "Block", Vector3.new(29, 1.4, 29), CFrame.new(0, 99.7, 0), t.Trim)
	Town.pyramid(m, 28, 19, CFrame.new(0, 100.4, 0), t.Roof, "Roof")
	add(m, "Spire", "Cylinder", Vector3.new(6, 0.8, 0.8), Util.vcyl(0, 121, 0), C.Brass, M.Brass)
	add(m, "Finial", "Ball", Vector3.one * 2.4, CFrame.new(0, 124.5, 0), C.Brass, M.Brass)
	-- the town banner (Toast with a Cream clock glyph) hangs on the front below the band
	local banner = add(m, "Banner", "Block", Vector3.new(11, 20, 0.4), CFrame.new(0, 26, -13.4), t.Banner)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Emblem"
	gui.Face = Enum.NormalId.Front
	gui.LightInfluence = 0.5
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 12
	gui.Parent = banner
	local f = Util.frame(gui, { 0.5, 0.4 }, { 0.8, 0.44 }, t.BannerEmblem, { round = 0.5 })
	local ar = Instance.new("UIAspectRatioConstraint")
	ar.Parent = f
	Util.frame(f, { 0.5, 0.3 }, { 0.08, 0.42 }, C.Ink, { z = 2 })
	Util.frame(f, { 0.66, 0.5 }, { 0.34, 0.07 }, C.Ink, { z = 2 })
	return Util.finish(m, plinth, { anchored = o.anchored, scale = o.scale, cframe = o.cframe })
end

function Landmark.scarecrow(opts: { [string]: any }?): Model
	local o = opts or {}
	local S = Theme.Landmarks.Scarecrow
	local m = Instance.new("Model")
	m.Name = "Scarecrow"
	local base = add(m, "Bale", "Cylinder", Vector3.new(7, 34, 34), Util.vcyl(0, 3.5, 0), S.Straw)
	add(m, "Post", "Cylinder", Vector3.new(150, 8, 8), Util.vcyl(0, 75, 0), S.Post, M.Wood)
	-- coat: torso + skirt flaps
	add(m, "Coat", "Block", Vector3.new(50, 58, 24), CFrame.new(0, 112, 0), S.Coat)
	add(m, "FlapL", "Block", Vector3.new(23, 18, 22), CFrame.new(-13, 78, 0) * CFrame.Angles(0, 0, rad(-8)), S.Coat)
	add(m, "FlapR", "Block", Vector3.new(23, 18, 22), CFrame.new(13, 78, 0) * CFrame.Angles(0, 0, rad(8)), S.Coat)
	for i, col in S.Patches do
		local px = ({ -14, 12, -10, 15, 2 })[i]
		local py = ({ 124, 118, 98, 92, 104 })[i]
		add(m, "Patch", "Block", Vector3.new(10, 10, 1), CFrame.new(px, py, -12.3) * CFrame.Angles(0, 0, rad(i * 13 - 30)), col)
	end
	add(m, "Pocket", "Block", Vector3.new(14, 12, 1.2), CFrame.new(-12, 104, -12.4), S.Post, M.Wood)
	add(m, "Button", "Cylinder", Vector3.new(1, 4, 4), CFrame.new(-12, 109, -13.2) * CFrame.Angles(0, rad(90), 0), S.PocketButton, M.Brass)
	-- crossbar + sleeves + straw tufts
	add(m, "Crossbar", "Cylinder", Vector3.new(150, 5, 5), CFrame.new(0, 130, 0), S.Post, M.Wood)
	for _, s in { -1, 1 } do
		add(m, if s < 0 then "ArmL" else "ArmR", "Block", Vector3.new(42, 16, 16), CFrame.new(s * 45, 130, 0) * CFrame.Angles(0, 0, rad(s * -4)), S.Coat)
		for k = -1, 1 do
			add(m, "Tuft", "Wedge", Vector3.new(4, 7, 10), CFrame.new(s * 70, 130 + k * 5, 0) * CFrame.Angles(rad(k * 25), rad(s * -90), 0), S.Straw)
		end
	end
	for k = 0, 4 do
		local a = rad(k * 72)
		add(m, "Collar", "Wedge", Vector3.new(6, 9, 8), CFrame.new(math.sin(a) * 9, 143, math.cos(a) * 9) * CFrame.Angles(0, a + math.pi, 0), S.Straw)
	end
	-- sack head with button eyes and a stitched smile (facing -Z)
	add(m, "Head", "Ball", Vector3.one * 44, CFrame.new(0, 164, 0), S.Head)
	add(m, "Tie", "Cylinder", Vector3.new(4, 26, 26), Util.vcyl(0, 145, 0), S.Straw)
	for _, s in { -1, 1 } do
		add(m, "Eye", "Cylinder", Vector3.new(2, 8, 8), CFrame.new(s * 8, 170, -19.8) * CFrame.Angles(0, rad(90), 0), S.Stitches)
	end
	for k = -2, 2 do
		local x = k * 4.4
		local y = 156 + (k * k) * 0.7
		local z = -math.sqrt(484 - (y - 164) ^ 2 - x * x) + 0.2
		add(m, "Stitch", "Block", Vector3.new(4.4, 1.3, 1), CFrame.new(x, y, z) * CFrame.Angles(0, 0, rad(k * 8)), S.Stitches)
		add(m, "Cross", "Block", Vector3.new(0.9, 3.4, 1), CFrame.new(x, y, z - 0.1), S.Stitches)
	end
	add(m, "Nose", "Ball", Vector3.one * 5, CFrame.new(0, 163, -21.5), S.Patches[1])
	-- floppy wide hat
	add(m, "Brim", "Cylinder", Vector3.new(3, 72, 72), CFrame.new(0, 183, 0) * CFrame.Angles(rad(-7), 0, rad(90)), S.Hat)
	add(m, "Crown", "Cylinder", Vector3.new(20, 34, 34), CFrame.new(0, 194, 1.5) * CFrame.Angles(rad(-7), 0, rad(90)), S.Hat)
	add(m, "HatBand", "Cylinder", Vector3.new(4, 35, 35), CFrame.new(0, 187, 0.7) * CFrame.Angles(rad(-7), 0, rad(90)), S.Patches[5])
	add(m, "Flop", "Wedge", Vector3.new(26, 8, 16), CFrame.new(0, 206, 6) * CFrame.Angles(rad(-25), 0, 0), S.Hat)
	-- the sign at its feet (Content.Places.Scarecrow)
	local sign = Content.Places.Scarecrow.Sign
	local board = add(m, "Sign", "Block", Vector3.new(26, 9, 1), CFrame.new(0, 10, -26), C.Cream, M.Wood)
	add(m, "SignPost", "Block", Vector3.new(1.4, 6, 1.4), CFrame.new(-9, 3, -26), C.Bark, M.Wood)
	add(m, "SignPost", "Block", Vector3.new(1.4, 6, 1.4), CFrame.new(9, 3, -26), C.Bark, M.Wood)
	Util.text(board, Enum.NormalId.Front, sign[1] .. "\n" .. sign[2], C.Ink, { stroke = false, ppu = 20 })
	return Util.finish(m, base, { anchored = o.anchored, scale = o.scale, cframe = o.cframe })
end

function Landmark.cheeseMountain(): Model
	local L = Theme.Landmarks.CheeseMountain
	local town = Layout.Towns.Rindleford
	local c = town.center
	local m = Instance.new("Model")
	m.Name = "CheeseMountain"
	local looks = { rock = C.Rock, rockdark = C.RockDark, cheese = L.Cheese }
	local mats = { rock = M.Rock, rockdark = M.Rock, cheese = M.Default }
	local root: BasePart? = nil
	for _, s in Layout.Terrain do
		if s.name == "Foothill" or s.name == "RockTier" or s.name == "Plateau" then
			local top = s.c :: Vector3
			local h = s.h :: number
			local look = s.look or "rock"
			local p = add(m, s.name, "Cylinder", Vector3.new(h, (s.r :: number) * 2, (s.r :: number) * 2), Util.vcyl(top.X, top.Y - h / 2, top.Z), looks[look], mats[look])
			Util.solid(p)
			root = root or p
		end
	end
	-- holes in the cheese wheel's side
	local rng = Random.new(230)
	for i = 0, 11 do
		local a = rad(i * 30 + rng:NextNumber() * 14)
		local d = 14 + rng:NextNumber() * 16
		local y = 140 + rng:NextNumber() * 70
		local p = Vector3.new(c.X + math.sin(a) * 175, y, c.Z + math.cos(a) * 175)
		local out = Vector3.new(math.sin(a), 0, math.cos(a))
		add(m, "Hole", "Cylinder", Vector3.new(2, d, d), CFrame.lookAt(p, p + out) * CFrame.Angles(0, rad(90), 0), L.Holes)
	end
	-- the peak: a giant cheese wedge on the back rim (slope faces the town), a second leaning chunk beside it
	local lm = town.landmark
	local peak = add(m, "Peak", "Wedge", Vector3.new(190, 130, 140), lm * CFrame.new(0, 65, -10), L.Cheese)
	Util.solid(peak)
	local chunk = add(m, "Chunk", "Wedge", Vector3.new(80, 64, 70), lm * CFrame.new(-92, 32, -10) * CFrame.Angles(0, rad(150), 0), L.Cheese)
	Util.solid(chunk)
	-- holes on the peak's slope (slope normal in wedge space: (0, depth, -height))
	for k, uv in { Vector2.new(-40, 0.3), Vector2.new(30, 0.45), Vector2.new(-8, 0.68), Vector2.new(45, 0.2), Vector2.new(-50, 0.62) } do
		local wcf = peak.CFrame
		local zl = -70 + uv.Y * 140
		local yl = -65 + uv.Y * 130
		local p = wcf:PointToWorldSpace(Vector3.new(uv.X, yl, zl))
		local n = wcf:VectorToWorldSpace(Vector3.new(0, 140, -130).Unit)
		local d = 10 + k * 2.5
		add(m, "Hole", "Cylinder", Vector3.new(1.6, d, d), CFrame.lookAt(p, p + n) * CFrame.Angles(0, rad(90), 0), L.Holes)
	end
	-- the Big Wheel's empty plinth (the whodunnit) with its chalk outline
	local pl = town.frame * CFrame.new(-62, 0, 60)
	local plinth = add(m, "Plinth", "Cylinder", Vector3.new(4, 22, 22), pl * CFrame.new(0, 2, 0) * CFrame.Angles(0, 0, rad(90)), C.Rock, M.Rock)
	Util.solid(plinth)
	add(m, "Chalk", "Cylinder", Vector3.new(0.2, 17, 17), pl * CFrame.new(0, 4.05, 0) * CFrame.Angles(0, 0, rad(90)), C.Cloud)
	add(m, "ChalkInner", "Cylinder", Vector3.new(0.22, 15.6, 15.6), pl * CFrame.new(0, 4.06, 0) * CFrame.Angles(0, 0, rad(90)), C.Rock, M.Rock)
	local mdl = m
	mdl.PrimaryPart = root
	mdl.WorldPivot = CFrame.new(c.X, 0, c.Z)
	return mdl
end

return Landmark
