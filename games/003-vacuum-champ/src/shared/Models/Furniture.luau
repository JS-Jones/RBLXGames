--!strict
--[[
	Models/Furniture: the den's scale-joke furniture and memorabilia (style.md "Model list"). Owner: world-builder.
	Every builder: pivot = base centre at y = 0, FRONT toward -Z; opts { scale?, anchored? (default false), cframe? }.
	Big pieces are solid (CanCollide + CanQuery) so players and Nozzle's steering casts bump them.

	Window(opts?)        22 x 34 x 3, 9 parts: Neon SunPane (T 0.35, no shadow, solid) + SurfaceLight "Sun" on its
	                     interior (-Z) face, Cream frame (4) + cross mullion (2), 2 Mustard curtains. Pivot = sill centre.
	Rug(opts?)           96 x 0.3 x 64, 10 parts: Cream border, RugNavy field, 2 burgundy bands, 4 corner squares,
	                     burgundy diamond medallion, gold inner diamond
	Armchair(opts?)      16 x 15 x 13, 11 parts. Skirt bottom 3.6 above the floor = the Small crawlspace (13 x 3.6 x 12)
	                     under it; "GateTrim" = the gold trim along the skirt's front edge (attr MaxSize "Small")
	Sofa(opts?)          36 x 12 x 15 (a low back: his rear-up shows over it), 15 parts, the same 3.6 crawlspace and GateTrim
	Fireplace(opts?)     36 x 60 x 10 (chimney breast to the ceiling), 15 parts: hearth slab, Brick jambs + header,
	                     Ink firebox, 3 Neon ember logs (PointLight "Fire", attr Flicker), Brass screen (solid),
	                     Walnut mantel at y 27-29, chimney breast, 2 gold mantel trophies
	TvCabinet(opts?)     30 x 26 x 8, 6 parts; the screen ("Screen") has a SurfaceGui "Replay" (two cartoon blob
	                     boxers in a ring: Frames "BoxerA"/"BoxerB" for the client to animate) + SurfaceLight "Tv"
	Ottoman(opts?)       12 x 6 x 12, 6 parts (solid to the floor: never a hiding spot)
	FloorLamp(opts?)     Ø8 x 30 (base Ø6), 4 parts; PointLight "Lamp" (Theme.Lights.FloorLamp, shadows) in the bulb
	PosterFrame(w, h, art, opts?)   3 parts: Ink frame, Cream mat, art plate with a SurfaceGui-drawn GENERIC boxing
	                     picture (art 1-8: Guard, Faceoff, Belt, Gloves, Ring, Standing8, SpeedBag, Trophy; "champ" =
	                     the K.O. Nozzle fight poster from Content.Signs.Poster) or ImageIds.Posters[art] when uploaded
	Trophy(kind, opts?)  5 parts: "cup" (base, stem, cup, 2 handles) or "figure" (base, legs, torso, head, raised glove)
	MountedGloves(opts?) 5 parts: Walnut plaque + 2 dark Oxblood vintage gloves + 2 cuffs (wall-mounted; pivot = plaque
	                     back centre, front -Z)
]]

local Theme = require(script.Parent.Parent.Theme)
local Content = require(script.Parent.Parent.Content)
local ImageIds = require(script.Parent.Parent.ImageIds)
local Util = require(script.Parent.Util)

local C = Theme.Colors
local D = Theme.Den
local MT = Theme.Materials
local L = Theme.Lights
local add = Util.add
local at = Util.at
local v = Vector3.new
local solid = Util.solid

local F = {}

local function model(name: string): Model
	local m = Instance.new("Model")
	m.Name = name
	return m
end

---------------------------------------------------------------------------------------------------------------------
function F.Window(opts: Util.Opts?): Model
	local m = model("Window")
	local pane = solid(add(m, "Pane", "Block", v(20, 32, 0.4), at(0, 17, 0), D.WindowPane, MT.Neon, "WindowPane"))
	pane.Transparency = D.WindowPaneTransparency
	pane.CastShadow = false
	local sl = Instance.new("SurfaceLight")
	sl.Name = "Sun"
	sl.Face = Enum.NormalId.Front
	sl.Color = L.WindowSun.Color
	sl.Brightness = L.WindowSun.Brightness
	sl.Range = L.WindowSun.Range
	sl.Angle = L.WindowSun.Angle
	sl.Parent = pane
	for _, e in { { 0, 0.5, 22, 1 }, { 0, 33.5, 22, 1 } } do
		add(m, "Frame", "Block", v(e[3], e[4], 1.4), at(e[1], e[2], 0), D.WindowFrame, MT.Wood, "WindowFrame")
	end
	for _, sx in { -1, 1 } do
		add(m, "Frame", "Block", v(1, 32, 1.4), at(sx * 10.5, 17, 0), D.WindowFrame, MT.Wood, "WindowFrame")
		local c = add(m, "Curtain", "Block", v(4.5, 40, 1), at(sx * 13.6, 18, -2), D.Curtain, MT.Fabric, "Curtain")
		c.CastShadow = true
	end
	add(m, "Mullion", "Block", v(0.7, 32, 0.9), at(0, 17, 0), D.WindowFrame, MT.Wood, "WindowFrame")
	add(m, "Mullion", "Block", v(20, 0.7, 0.9), at(0, 19, 0), D.WindowFrame, MT.Wood, "WindowFrame")
	return Util.finish(m, pane, opts)
end

---------------------------------------------------------------------------------------------------------------------
function F.Rug(opts: Util.Opts?): Model
	local m = model("Rug")
	local function layer(name: string, size: Vector3, cf: CFrame, color: Color3, role: string): BasePart
		local p = solid(add(m, name, "Block", size, cf, color, MT.Fabric, role))
		p.CastShadow = false
		return p
	end
	local border = layer("Border", v(96, 0.2, 64), at(0, 0.1, 0), D.RugBorder, "RugBorder")
	layer("Field", v(90, 0.24, 58), at(0, 0.12, 0), D.RugField, "RugField")
	for i, z in { -23, 23 } do
		layer("Band" .. i, v(78, 0.26, 2.2), at(0, 0.13, z), D.RugMedallion, "RugAccent")
	end
	for _, c in { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } } do
		layer("Corner", v(6, 0.26, 6), at(c[1] * 41, 0.13, c[2] * 25), D.RugMedallion, "RugAccent")
	end
	layer("Medallion", v(26, 0.28, 26), at(0, 0.14, 0, 0, 45), D.RugMedallion, "RugAccent")
	layer("Diamond", v(11, 0.3, 11), at(0, 0.15, 0, 0, 45), D.RugAccent, "RugAccent")
	return Util.finish(m, border, opts)
end

---------------------------------------------------------------------------------------------------------------------
-- seat furniture: body on legs with a 3.6 crawlspace, a skirt with the gold gate trim
local SKIRT = 3.6

local function seat(m: Model, w: number, d: number, backTop: number, armTop: number, cushions: number, backCushions: number): BasePart
	local leather, dark = D.Leather, D.LeatherDark
	local body = solid(add(m, "Body", "Block", v(w, 4.4, d), at(0, SKIRT + 2.2, 0), leather, MT.Leather, "Furniture"))
	solid(add(m, "Skirt", "Block", v(w + 0.2, 2, 0.4), at(0, SKIRT + 1, -d / 2 - 0.2), dark, MT.Leather, "Furniture"))
	local trim = add(m, "GateTrim", "Block", v(w - 3, 0.4, 0.3), at(0, SKIRT + 0.25, -d / 2 - 0.45), C.ChampGold, MT.Metal, "GateTrim")
	trim:SetAttribute("MaxSize", "Small")
	local armW = 2.8
	local inner = w - 2 * armW
	local cw = inner / cushions
	for i = 1, cushions do
		solid(add(m, "Cushion", "Block", v(cw - 0.3, 2.4, d - 4.6), at(-inner / 2 + cw * (i - 0.5), SKIRT + 5.6, -1.2), leather, MT.Leather, "Furniture"))
	end
	solid(add(m, "Back", "Block", v(w, backTop - SKIRT - 4.4, 3.4), at(0, (backTop + SKIRT + 4.4) / 2, d / 2 - 1.7), leather, MT.Leather, "Furniture"))
	if backCushions > 0 then
		local bw = inner / backCushions
		for i = 1, backCushions do
			solid(add(m, "BackCushion", "Block", v(bw - 0.4, backTop - SKIRT - 5.6, 2), at(-inner / 2 + bw * (i - 0.5), (backTop + SKIRT + 5.6) / 2, d / 2 - 4.2, -8), leather, MT.Leather, "Furniture"))
		end
	end
	for _, sx in { -1, 1 } do
		solid(add(m, "Arm", "Block", v(armW, armTop - SKIRT - 4.4, d - 0.4), at(sx * (w / 2 - armW / 2), (armTop + SKIRT + 4.4) / 2, 0.2), leather, MT.Leather, "Furniture"))
	end
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			solid(add(m, "Leg", "Block", v(1.6, SKIRT, 1.6), at(sx * (w / 2 - 1.2), SKIRT / 2, sz * (d / 2 - 1.2)), C.Walnut, MT.Wood, "Furniture"))
		end
	end
	return body
end

function F.Armchair(opts: Util.Opts?): Model
	local m = model("Armchair")
	local body = seat(m, 16, 13, 15, 13, 1, 0)
	return Util.finish(m, body, opts)
end

function F.Sofa(opts: Util.Opts?): Model
	local m = model("Sofa")
	local body = seat(m, 36, 15, 12, 11, 3, 2)
	return Util.finish(m, body, opts)
end

---------------------------------------------------------------------------------------------------------------------
function F.Fireplace(opts: Util.Opts?): Model
	local m = model("Fireplace")
	local hearth = solid(add(m, "Hearth", "Block", v(44, 1, 10), at(0, 0.5, -2), D.Hearth, MT.Brick, "Hearth"))
	for _, sx in { -1, 1 } do
		solid(add(m, "Jamb", "Block", v(10, 12, 6), at(sx * 13, 7, 0), D.Hearth, MT.Brick, "Hearth"))
	end
	solid(add(m, "Header", "Block", v(36, 14, 6), at(0, 20, 0), D.Hearth, MT.Brick, "Hearth"))
	solid(add(m, "Firebox", "Block", v(16, 12, 1), at(0, 7, 2.5), C.Ink, MT.Default, "Firebox"))
	local logs = {
		add(m, "Log", "Cylinder", v(10, 1.6, 1.6), at(0, 1.8, 1, 0, 8), D.Ember, MT.Neon, "Ember"),
		add(m, "Log", "Cylinder", v(10, 1.6, 1.6), at(0, 1.8, -0.6, 0, -6), D.Ember, MT.Neon, "Ember"),
		add(m, "Log", "Cylinder", v(8, 1.4, 1.4), at(0.5, 3.1, 0.2, 0, 15), D.Ember, MT.Neon, "Ember"),
	}
	local fire = Instance.new("PointLight")
	fire.Name = "Fire"
	fire.Color = L.Fireplace.Color
	fire.Brightness = L.Fireplace.Brightness
	fire.Range = L.Fireplace.Range
	fire.Shadows = true
	fire:SetAttribute("Flicker", L.Fireplace.Flicker)
	fire.Parent = logs[3]
	local screen = solid(add(m, "Screen", "Block", v(16.4, 9, 0.4), at(0, 5.5, -3.2), C.Brass, MT.Metal, "FireScreen"))
	screen.Transparency = 0.45
	solid(add(m, "Mantel", "Block", v(40, 2, 7), at(0, 28, -0.5), D.Mantel, MT.Wood, "Mantel"))
	solid(add(m, "Chimney", "Block", v(30, 31, 4), at(0, 44.5, 1), D.Hearth, MT.Brick, "Hearth"))
	for _, sx in { -1, 1 } do
		add(m, "TrophyBase", "Block", v(2.4, 1, 2.4), at(sx * 15, 29.5, -1.5), D.TrophyBase, MT.Wood, "Trophy")
		add(m, "TrophyCup", "Cylinder", v(3.4, 2.6, 2.6), Util.vcyl(sx * 15, 31.7, -1.5), D.Trophy, MT.Metal, "Trophy")
	end
	return Util.finish(m, hearth, opts)
end

---------------------------------------------------------------------------------------------------------------------
function F.TvCabinet(opts: Util.Opts?): Model
	local m = model("TvCabinet")
	local cab = solid(add(m, "Cabinet", "Block", v(30, 10, 8), at(0, 5, 0), C.Walnut, MT.Wood, "Furniture"))
	for i, sx in { -1, 1 } do
		local door = add(m, "Door" .. i, "Block", v(13.6, 7.6, 0.3), at(sx * 7.1, 5, -4.1), C.HoneyOakAlt, MT.Wood, "Furniture")
		if i == 1 then
			Util.text(door, Enum.NormalId.Front, Content.Signs.TVCabinet, C.Cream, { size = UDim2.fromScale(0.8, 0.4), pos = UDim2.fromScale(0.1, 0.3) })
		end
	end
	add(m, "Stand", "Block", v(8, 0.6, 4), at(0, 10.3, 0.5), C.Ink, MT.Default, "Furniture")
	solid(add(m, "Tv", "Block", v(26, 15, 2), at(0, 18.1, 1), D.TvBody, MT.Default, "Furniture"))
	local screen = add(m, "Screen", "Block", v(24, 13, 0.2), at(0, 18.1, -0.05), D.TvScreen, MT.Default, "TvScreen")
	local sl = Instance.new("SurfaceLight")
	sl.Name = "Tv"
	sl.Face = Enum.NormalId.Front
	sl.Color = L.Tv.Color
	sl.Brightness = L.Tv.Brightness
	sl.Range = L.Tv.Range
	sl.Angle = L.Tv.Angle
	sl.Parent = screen
	-- the cartoon replay: a canvas, ring ropes, two blob boxers trading jabs
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Replay"
	gui.Face = Enum.NormalId.Front
	gui.LightInfluence = 0
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 20
	gui.Parent = screen
	local fr = Util.frame
	fr(gui, { 0.5, 0.5 }, { 1, 1 }, D.TvScreen)
	fr(gui, { 0.5, 0.84 }, { 1, 0.32 }, C.Cream, { z = 2 })
	for i, y in { 0.42, 0.55 } do
		local r = fr(gui, { 0.5, y }, { 0.9, 0.02 }, C.Cream, { z = 3 })
		r.Name = "Rope" .. i
	end
	for i, e in { { 0.36, C.ChampGold, C.Mustard }, { 0.64, C.Cream, C.Walnut } } do
		local b = fr(gui, { e[1], 0.6 }, { 0.16, 0.36 }, e[2], { z = 4, round = 0.5 })
		b.Name = if i == 1 then "BoxerA" else "BoxerB"
		local dir = if i == 1 then 1 else -1
		fr(b, { 0.5 + 0.12 * dir, 0.28 }, { 0.14, 0.08 }, C.Ink, { z = 5, round = 1 })
		local glove = fr(b, { 0.5 + 0.55 * dir, 0.45 }, { 0.55, 0.26 }, e[3], { z = 6, round = 1 })
		glove.Name = "Glove"
	end
	return Util.finish(m, cab, opts)
end

---------------------------------------------------------------------------------------------------------------------
function F.Ottoman(opts: Util.Opts?): Model
	local m = model("Ottoman")
	local body = solid(add(m, "Body", "Block", v(12, 4.6, 12), at(0, 3.1, 0), D.Leather, MT.Leather, "Furniture"))
	solid(add(m, "Cushion", "Block", v(11.4, 1.2, 11.4), at(0, 6, 0), D.LeatherDark, MT.Leather, "Furniture"))
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			solid(add(m, "Foot", "Block", v(1.4, 0.8, 1.4), at(sx * 5.2, 0.4, sz * 5.2), C.Walnut, MT.Wood, "Furniture"))
		end
	end
	return Util.finish(m, body, opts)
end

---------------------------------------------------------------------------------------------------------------------
function F.FloorLamp(opts: Util.Opts?): Model
	local m = model("FloorLamp")
	local base = solid(add(m, "Base", "Cylinder", v(1, 6, 6), Util.vcyl(0, 0.5, 0), D.LampPole, MT.Metal, "Furniture"))
	solid(add(m, "Pole", "Cylinder", v(23.5, 0.8, 0.8), Util.vcyl(0, 12.75, 0), D.LampPole, MT.Metal, "Furniture"))
	local bulb = add(m, "Bulb", "Ball", v(2.2, 2.2, 2.2), at(0, 25.6, 0), C.Cream, MT.Neon, "Bulb")
	local shade = add(m, "Shade", "Cylinder", v(6, 8, 8), Util.vcyl(0, 27, 0), D.LampShade, MT.Fabric, "LampShade")
	shade.Transparency = 0.1
	local l = Instance.new("PointLight")
	l.Name = "Lamp"
	l.Color = L.FloorLamp.Color
	l.Brightness = L.FloorLamp.Brightness
	l.Range = L.FloorLamp.Range
	l.Shadows = L.FloorLamp.Shadows == true
	l.Parent = bulb
	return Util.finish(m, base, opts)
end

---------------------------------------------------------------------------------------------------------------------
-- memorabilia: generic black-and-white boxing art, drawn with Frames (our own; never a real fighter or photo)
local ART = { "Guard", "Faceoff", "Belt", "Gloves", "Ring", "Standing8", "SpeedBag", "Trophy" }

local function boxer(g: Instance, x: number, y: number, k: number, facing: number, color: Color3, raised: boolean?)
	local fr = Util.frame
	fr(g, { x, y - 0.26 * k }, { 0.1 * k, 0.13 * k }, color, { round = 1, z = 3 })
	fr(g, { x, y - 0.06 * k }, { 0.16 * k, 0.26 * k }, color, { round = 0.3, z = 3 })
	fr(g, { x - 0.035 * k, y + 0.22 * k }, { 0.05 * k, 0.3 * k }, color, { z = 3, rot = 8 })
	fr(g, { x + 0.035 * k, y + 0.22 * k }, { 0.05 * k, 0.3 * k }, color, { z = 3, rot = -8 })
	if raised then
		fr(g, { x + 0.1 * k * facing, y - 0.3 * k }, { 0.05 * k, 0.22 * k }, color, { z = 3, rot = 20 * facing })
		fr(g, { x + 0.13 * k * facing, y - 0.43 * k }, { 0.09 * k, 0.1 * k }, color, { round = 1, z = 4 })
	else
		fr(g, { x + 0.1 * k * facing, y - 0.14 * k }, { 0.09 * k, 0.1 * k }, color, { round = 1, z = 4 })
		fr(g, { x + 0.16 * k * facing, y - 0.2 * k }, { 0.09 * k, 0.1 * k }, color, { round = 1, z = 4 })
	end
end

local function drawArt(gui: SurfaceGui, art: string)
	local fr = Util.frame
	local ink, cream, mid = C.Ink, C.Cream, C.TextDim
	fr(gui, { 0.5, 0.5 }, { 1, 1 }, cream)
	if art == "Guard" then
		fr(gui, { 0.5, 0.85 }, { 1, 0.3 }, mid, { z = 2 })
		boxer(gui, 0.5, 0.55, 1.3, 1, ink)
	elseif art == "Faceoff" then
		fr(gui, { 0.5, 0.88 }, { 1, 0.24 }, mid, { z = 2 })
		boxer(gui, 0.3, 0.58, 1.1, 1, ink)
		boxer(gui, 0.7, 0.58, 1.1, -1, ink)
	elseif art == "Belt" then
		fr(gui, { 0.5, 0.5 }, { 0.86, 0.24 }, ink, { round = 0.4, z = 2 })
		fr(gui, { 0.5, 0.5 }, { 0.36, 0.42 }, mid, { round = 0.5, z = 3 })
		fr(gui, { 0.5, 0.5 }, { 0.2, 0.24 }, ink, { round = 1, z = 4 })
	elseif art == "Gloves" then
		fr(gui, { 0.5, 0.1 }, { 0.04, 0.2 }, ink, { z = 2 })
		for _, x in { 0.36, 0.64 } do
			fr(gui, { x, 0.55 }, { 0.3, 0.38 }, ink, { round = 0.5, z = 3 })
			fr(gui, { x, 0.8 }, { 0.2, 0.1 }, mid, { z = 4 })
		end
	elseif art == "Ring" then
		for _, y in { 0.48, 0.6, 0.72 } do
			fr(gui, { 0.5, y }, { 0.9, 0.025 }, mid, { z = 2 })
		end
		fr(gui, { 0.06, 0.62 }, { 0.05, 0.5 }, ink, { z = 3 })
		fr(gui, { 0.94, 0.62 }, { 0.05, 0.5 }, ink, { z = 3 })
		boxer(gui, 0.5, 0.52, 1.0, 1, ink, true)
	elseif art == "Standing8" then
		fr(gui, { 0.5, 0.9 }, { 1, 0.2 }, mid, { z = 2 })
		boxer(gui, 0.66, 0.55, 1.0, -1, ink, true)
		fr(gui, { 0.3, 0.8 }, { 0.36, 0.07 }, ink, { round = 0.5, z = 3 })
		fr(gui, { 0.1, 0.78 }, { 0.09, 0.1 }, ink, { round = 1, z = 3 })
	elseif art == "SpeedBag" then
		fr(gui, { 0.5, 0.14 }, { 0.7, 0.07 }, ink, { z = 2 })
		fr(gui, { 0.5, 0.42 }, { 0.3, 0.42 }, ink, { round = 0.5, z = 3 })
		fr(gui, { 0.5, 0.21 }, { 0.06, 0.08 }, mid, { z = 3 })
	elseif art == "Trophy" then
		fr(gui, { 0.5, 0.38 }, { 0.42, 0.34 }, ink, { round = 0.3, z = 2 })
		fr(gui, { 0.5, 0.62 }, { 0.08, 0.16 }, ink, { z = 2 })
		fr(gui, { 0.5, 0.74 }, { 0.36, 0.08 }, ink, { z = 2 })
		fr(gui, { 0.27, 0.36 }, { 0.12, 0.16 }, mid, { round = 1, z = 1 })
		fr(gui, { 0.73, 0.36 }, { 0.12, 0.16 }, mid, { round = 1, z = 1 })
	end
end

function F.PosterFrame(w: number, h: number, art: string | number, opts: Util.Opts?): Model
	local m = model("PosterFrame")
	local frame = add(m, "Frame", "Block", v(w, h, 0.6), at(0, h / 2, 0), D.FrameWood, MT.Wood, "PosterFrame")
	add(m, "Mat", "Block", v(w - 1.2, h - 1.2, 0.2), at(0, h / 2, -0.32), D.PosterMat, MT.Default, "PosterMat")
	local plate = add(m, "Art", "Block", v(w - 3, h - 3, 0.2), at(0, h / 2, -0.45), C.Cream, MT.Default, "PosterArt")
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Art"
	gui.Face = Enum.NormalId.Front
	gui.LightInfluence = 0.6
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 16
	gui.Parent = plate
	local index = if type(art) == "number" then art else table.find(ART, art)
	local id = if index then ImageIds.Posters[index] else nil
	if art == "champ" then
		Util.frame(gui, { 0.5, 0.5 }, { 1, 1 }, C.Ink)
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Size = UDim2.fromScale(0.9, 0.86)
		t.Position = UDim2.fromScale(0.05, 0.07)
		t.Font = Theme.UI.Font
		t.TextScaled = true
		t.TextColor3 = C.ChampGold
		t.Text = Content.Signs.Poster
		t.ZIndex = 3
		t.Parent = gui
	elseif id and id ~= 0 then
		local img = Instance.new("ImageLabel")
		img.BackgroundTransparency = 1
		img.Size = UDim2.fromScale(1, 1)
		img.Image = "rbxassetid://" .. id
		img.Parent = gui
	else
		drawArt(gui, ART[((index or 1) - 1) % #ART + 1])
	end
	m:SetAttribute("Art", tostring(art))
	return Util.finish(m, frame, opts)
end

function F.Trophy(kind: string?, opts: Util.Opts?): Model
	local m = model("Trophy")
	local base = add(m, "Base", "Block", v(2.4, 1, 2.4), at(0, 0.5, 0), D.TrophyBase, MT.Wood, "Trophy")
	local gold = D.Trophy
	if kind == "figure" then
		add(m, "Legs", "Block", v(0.9, 1.4, 0.6), at(0, 1.7, 0), gold, MT.Metal, "Trophy")
		add(m, "Torso", "Block", v(1.2, 1.3, 0.7), at(0, 3.05, 0), gold, MT.Metal, "Trophy")
		add(m, "Head", "Ball", v(0.8, 0.8, 0.8), at(0, 4.1, 0), gold, MT.Metal, "Trophy")
		add(m, "Glove", "Ball", v(0.7, 0.7, 0.7), at(0.7, 4.4, 0), gold, MT.Metal, "Trophy")
	else
		add(m, "Stem", "Cylinder", v(1, 0.8, 0.8), Util.vcyl(0, 1.5, 0), gold, MT.Metal, "Trophy")
		add(m, "Cup", "Cylinder", v(2.4, 2.4, 2.4), Util.vcyl(0, 3.2, 0), gold, MT.Metal, "Trophy")
		for _, sx in { -1, 1 } do
			add(m, "Handle", "Ball", v(1, 1, 1), at(sx * 1.4, 3.4, 0), gold, MT.Metal, "Trophy")
		end
	end
	return Util.finish(m, base, opts)
end

function F.MountedGloves(opts: Util.Opts?): Model
	local m = model("MountedGloves")
	local plaque = add(m, "Plaque", "Block", v(6, 4, 0.5), at(0, 0, -0.25), C.Walnut, MT.Wood, "Plaque")
	for i, sx in { -1, 1 } do
		add(m, "Glove" .. i, "Ball", v(2.4, 2.4, 2.4), at(sx * 1.4, -0.5 - i * 0.3, -1.5), C.OxbloodDark, MT.Leather, "VintageGlove")
		add(m, "Cuff" .. i, "Cylinder", v(1, 1.5, 1.5), Util.vcyl(sx * 1.4, 1.0 - i * 0.3, -1.5), C.Cream, MT.Default, "VintageGlove")
	end
	return Util.finish(m, plaque, opts)
end

return F
