--!strict
--[[
	World/Den: the golden-hour den (arena) + the hall (owner: world-builder). style.md "Layout notes", contract 6.1.
	Den-local coordinates: origin = den floor centre, north = -Z, floor top y = 0. Den interior x -75..75, z -55..55,
	walls 60 tall, ceiling at 60. Hall (dead end in M1): x 77..117, z 22..46 through an 18-wide east doorway (z 25-43).

	Den.Build(world: Instance, origin: Vector3): Model "Den"   attributes Origin (Vector3), FloorY (number)
	Anchors (exact names): DenSpawn, NozzleStart, NozzleRoot (CFrame = Nozzle pivot, the floor point), Bounds, Nav,
		Gloves.Glove1 { Spring, Zone (Part), ZoneRing, Crank.CrankPoint, CrankSign; attr Gate "" },
		Gaps.{ Sofa, ArmchairA, ArmchairB } (attr MaxSize "Small"), PopcornSpots.Spot01..10 (attr Gate;
		Spot10 is in the M2 Trophy Room: attr M2 = true, skip it in M1), Solid (every wall + furniture piece the
		Nozzle collides with, incl. invisible blockers for the glove and crank).
	Changes vs style.md (advisor item 11): the armchairs are 13 deep and stand at z -32.5 (fronts on the rug's north
	edge), so the strip behind them is a 16-wide Nozzle lane (no Normal camp); the 8-wide gap between them is a
	players-only shortcut into that lane. The floor lamp sits in the NW corner (-71, -51). Spot09 (under armchair B)
	moved with the chair to (-16, 0, -32.5); Spot06 (by the lamp) is at (-62, 0, -42).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Theme = require(Shared:WaitForChild("Theme") :: ModuleScript)
local Content = require(Shared:WaitForChild("Content") :: ModuleScript)
local Models = require(Shared:WaitForChild("Models") :: ModuleScript)
local NeonSign = require(ReplicatedStorage:WaitForChild("Lib"):WaitForChild("Kit"):WaitForChild("World"):WaitForChild("NeonSign") :: ModuleScript)
local Nav = require(script.Parent.Nav)

local C = Theme.Colors
local D = Theme.Den
local MT = Theme.Materials
local v = Vector3.new
local rad = math.rad

local Den = {}

Den.Spots = {
	{ 8, 6.6, -2, "" }, -- 01 ottoman top
	{ 25, 0, -15, "" }, -- 02 tipped bucket
	{ -20, 0, 25, "" }, -- 03 tipped bucket
	{ 40, 0, 30, "" }, -- 04 tipped bucket
	{ -68, 0, -30, "" }, -- 05 window nook
	{ -62, 0, -42, "" }, -- 06 by the lamp
	{ 25, 0, 45, "" }, -- 07 fireplace side
	{ -40, 0, 5, "Small" }, -- 08 under the sofa
	{ -16, 0, -32.5, "Small" }, -- 09 under armchair B
	{ 104, 0, 14, "Tiny" }, -- 10 Trophy Room (M2)
}

function Den.Build(world: Instance, originPos: Vector3): Model
	local existing = world:FindFirstChild("Den")
	if existing and existing:IsA("Model") then
		return existing
	end
	local O = CFrame.new(originPos)
	local function at(x: number, y: number, z: number, ry: number?): CFrame
		return O * CFrame.new(x, y, z) * CFrame.Angles(0, rad(ry or 0), 0)
	end

	local den = Instance.new("Model")
	den.Name = "Den"
	den:SetAttribute("Origin", originPos)
	den:SetAttribute("FloorY", originPos.Y)
	local function folder(name: string, parent: Instance?): Folder
		local f = Instance.new("Folder")
		f.Name = name
		f.Parent = parent or den
		return f
	end
	local solid = folder("Solid")
	local shell = folder("Shell")
	local decor = folder("Decor")

	local function block(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?, collide: boolean?): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = cf
		p.Color = color
		p.Material = mat or MT.Default
		p.Anchored = true
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.CanCollide = collide ~= false
		p.CanQuery = collide ~= false
		p.CanTouch = false
		p.Parent = parent
		return p
	end
	local function hidden(parent: Instance, name: string, size: Vector3, cf: CFrame, collide: boolean?): Part
		local p = block(parent, name, size, cf, C.Ink, MT.Default, collide)
		p.Transparency = 1
		p.CastShadow = false
		return p
	end
	local function place(m: Model, cf: CFrame, parent: Instance): Model
		m:PivotTo(cf)
		m.Parent = parent
		return m
	end

	-- floor, ceiling --------------------------------------------------------------------------------------------
	block(shell, "Floor", v(152, 2, 112), at(0, -1, 0), D.Floor, MT.Wood)
	block(shell, "HallFloor", v(42, 2, 26), at(97, -1, 34), D.FloorAlt, MT.Wood)
	block(shell, "Ceiling", v(152, 2, 112), at(0, 61, 0), D.Ceiling, MT.Default, false)
	for _, x in { -45, -15, 15, 45 } do
		block(shell, "Beam", v(3, 2.5, 110), at(x, 58.75, 0), C.Walnut, MT.Wood, false)
	end

	-- walls (Solid) ---------------------------------------------------------------------------------------------
	local W, WD = D.Wall, D.HallWall
	block(solid, "WallN", v(154, 60, 2), at(0, 30, -56), W)
	block(solid, "WallS", v(154, 60, 2), at(0, 30, 56), W)
	block(solid, "WallE", v(2, 60, 82), at(76, 30, -16), W)
	block(solid, "WallE", v(2, 60, 14), at(76, 30, 50), W)
	block(solid, "Lintel", v(2, 38, 18), at(76, 41, 34), W)
	-- west wall with three window openings (z -46..-24, -11..11, 24..46; sill 8, head 42)
	block(solid, "WallW", v(2, 8, 114), at(-76, 4, 0), W)
	block(solid, "WallW", v(2, 18, 114), at(-76, 51, 0), W)
	for _, e in { { -57, -46 }, { -24, -11 }, { 11, 24 }, { 46, 57 } } do
		block(solid, "WallW", v(2, 34, e[2] - e[1]), at(-76, 25, (e[1] + e[2]) / 2), W)
	end
	-- wainscot (Walnut, 14 tall) with a Cream cap rail; under the windows only up to the sill
	local function wain(name: string, size: Vector3, cf: CFrame, capSize: Vector3, capCf: CFrame)
		block(solid, name, size, cf, D.Wainscot, MT.Wood)
		block(shell, "CapRail", capSize, capCf, C.Cream, MT.Wood, false)
	end
	wain("Wainscot", v(150, 14, 0.6), at(0, 7, -54.7), v(150, 0.6, 1), at(0, 14.3, -54.5))
	wain("Wainscot", v(150, 14, 0.6), at(0, 7, 54.7), v(150, 0.6, 1), at(0, 14.3, 54.5))
	wain("Wainscot", v(0.6, 14, 80), at(74.7, 7, -15), v(1, 0.6, 80), at(74.5, 14.3, -15))
	wain("Wainscot", v(0.6, 14, 12), at(74.7, 7, 49), v(1, 0.6, 12), at(74.5, 14.3, 49))
	wain("Wainscot", v(0.6, 8, 110), at(-74.7, 4, 0), v(1, 0.6, 110), at(-74.5, 8.3, 0))
	-- hall (darker teal: deeper, riskier)
	block(solid, "HallWallN", v(44, 24, 2), at(97, 12, 21), WD)
	block(solid, "HallWallS", v(44, 24, 2), at(97, 12, 47), WD)
	block(solid, "HallWallE", v(2, 24, 28), at(118, 12, 34), WD)
	block(shell, "HallCeiling", v(42, 2, 28), at(97, 25, 34), D.Ceiling, MT.Default, false)
	block(decor, "HallRunner", v(32, 0.2, 9), at(99, 0.1, 34), D.RugMedallion, MT.Fabric).CastShadow = false
	do
		local sconce = block(decor, "Sconce", v(0.6, 2, 4), at(116.7, 14, 34), C.Cream, MT.Neon, false)
		sconce.CastShadow = false
		local l = Instance.new("PointLight")
		l.Color = Theme.Lights.FloorLamp.Color
		l.Range = 34
		l.Brightness = 1.4
		l.Parent = sconce
	end

	-- windows (west), rug, furniture ----------------------------------------------------------------------------
	for _, z in { -35, 0, 35 } do
		place(Models.Window({ anchored = true }), at(-76, 8, z, -90), solid)
	end
	place(Models.Rug({ anchored = true }), at(0, 0, 0), decor)
	place(Models.Sofa({ anchored = true }), at(-40, 0, 5, -90), solid).Name = "Sofa"
	place(Models.Armchair({ anchored = true }), at(-40, 0, -32.5, 180), solid).Name = "ArmchairA"
	place(Models.Armchair({ anchored = true }), at(-16, 0, -32.5, 180), solid).Name = "ArmchairB"
	place(Models.Ottoman({ anchored = true }), at(8, 0, -2), solid)
	place(Models.Fireplace({ anchored = true }), at(-10, 0, 52), solid)
	place(Models.TvCabinet({ anchored = true }), at(71, 0, -10, 90), solid)
	place(Models.FloorLamp({ anchored = true }), at(-71, 0, -51), solid)
	-- the champ's fight poster over the mantel (the landmark), our own text art
	place(Models.PosterFrame(16, 11, "champ", { anchored = true }), at(-10, 33, 50.6), decor)
	-- tipped popcorn buckets, mouths toward their popcorn spot
	local function bucket(sx: number, sz: number, ox: number, oz: number, y: number?, s: number?)
		local pos = O * CFrame.new(sx + ox, y or 0, sz + oz)
		local look = (O * CFrame.new(sx, y or 0, sz)).Position
		local m = Models.PopcornBucket({ anchored = true, scale = s })
		m:PivotTo(CFrame.lookAt(pos.Position, v(look.X, pos.Y, look.Z)))
		m.Parent = decor
	end
	bucket(25, -15, 5, -4)
	bucket(-20, 25, -5, 3)
	bucket(40, 30, 5, 3)
	bucket(8, -2, 3.5, 3, 6.6, 0.6)

	-- memorabilia wall (north): a salon grid of generic B&W boxing art, a trophy shelf, vintage gloves ----------
	local posters = {
		{ 12, 16, 2, 22, 1 },
		{ 10, 12, 16, 32, 2 },
		{ 14, 10, 17, 18, 3 },
		{ 10, 14, 31, 28, 4 },
		{ 12, 9, 32, 16.5, 5 },
		{ 10, 12, 45, 24, 6 },
		{ 8, 10, -12, 24, 7 },
		{ 10, 8, -26, 30, 8 },
	}
	for _, p in posters do
		place(Models.PosterFrame(p[1], p[2], p[5], { anchored = true }), at(p[3], p[4], -54.6, 180), decor)
	end
	block(decor, "TrophyShelf", v(30, 1, 3), at(18, 13.5, -53.5), C.Walnut, MT.Wood, false)
	for i, x in { 9, 18, 27 } do
		place(Models.Trophy(if i == 2 then "figure" else "cup", { anchored = true, scale = 1.3 }), at(x, 14, -53.5, 180), decor)
	end
	place(Models.MountedGloves({ anchored = true }), at(-12, 19, -54.4, 180), decor)
	do
		local bar = block(decor, "PictureLight", v(14, 0.8, 1.2), at(18, 46, -54.2), C.Brass, MT.Metal, false)
		local sl = Instance.new("SpotLight")
		local T = Theme.Lights.TrophySpot
		sl.Face = Enum.NormalId.Bottom
		sl.Color = T.Color
		sl.Brightness = T.Brightness
		sl.Range = T.Range
		sl.Angle = T.Angle
		sl.Parent = bar
	end

	-- glove 1: fireplace (M1) ------------------------------------------------------------------------------------
	local gloves = folder("Gloves")
	do
		local g = Instance.new("Model")
		g.Name = "Glove1"
		g:SetAttribute("Gate", "")
		local spring = Models.SpringGlove({ anchored = true })
		spring.Name = "Spring"
		place(spring, at(-10, 0, 37), g)
		local ring = Models.StrikeZone({ anchored = true })
		place(ring, at(-10, 0.31, 27), g)
		local pad = ring.PrimaryPart :: BasePart
		ring.PrimaryPart = ring:FindFirstChild("Post") :: BasePart
		pad.Parent = g
		local glow = Instance.new("PointLight")
		glow.Name = "ZoneGlow"
		glow.Enabled = false
		glow.Color = Theme.Lights.ZoneArmed.Color
		glow.Brightness = Theme.Lights.ZoneArmed.Brightness
		glow.Range = Theme.Lights.ZoneArmed.Range
		glow.Parent = pad
		ring.Name = "ZoneRing"
		local crank = Models.Crank(4, { anchored = true })
		place(crank, at(14, 0, 46), g)
		local sign = NeonSign.new(g, at(14, 10.5, 50.5, 180) * CFrame.Angles(0, math.pi, 0), Content.Signs.CrankHere, {
			name = "CrankSign",
			width = 8,
			height = 3.2,
			color = C.ChampGold,
			arrow = "Down",
			lit = true,
		}, Theme)
		sign.model.Name = "CrankSign"
		g.Parent = gloves
		-- invisible blockers so his steering casts see the glove base and the crank post
		hidden(solid, "GloveBlock1", v(6, 9, 9), at(-10, 4.5, 38.5))
		hidden(solid, "CrankBlock1", v(2, 6, 2), at(14, 3, 46))
	end

	-- gap volumes (players-only crawlspaces) ---------------------------------------------------------------------
	local gaps = folder("Gaps")
	for _, e in { { "Sofa", v(15, 3.6, 36), -40, 5 }, { "ArmchairA", v(16, 3.6, 13), -40, -32.5 }, { "ArmchairB", v(16, 3.6, 13), -16, -32.5 } } do
		local p = hidden(gaps, e[1] :: string, e[2] :: Vector3, at(e[3] :: number, 1.8, e[4] :: number), false)
		p:SetAttribute("MaxSize", "Small")
	end
	place(Models.GapSign("Small", { anchored = true }), at(-31, 0, -9, -90), decor)
	place(Models.GapSign("Small", { anchored = true }), at(-46, 0, -24.6, 180), decor)
	place(Models.GapSign("Small", { anchored = true }), at(-10, 0, -24.6, 180), decor)

	-- popcorn spots ----------------------------------------------------------------------------------------------
	local spots = folder("PopcornSpots")
	for i, s in Den.Spots do
		local p = hidden(spots, string.format("Spot%02d", i), v(2, 1, 2), at(s[1] :: number, (s[2] :: number) + 0.5, s[3] :: number), false)
		p:SetAttribute("Gate", s[4])
		if i == 10 then
			p:SetAttribute("M2", true)
		end
	end

	-- anchors ----------------------------------------------------------------------------------------------------
	hidden(den, "DenSpawn", v(6, 1, 6), at(60, 0.5, -10, 90), false)
	hidden(den, "NozzleStart", v(6, 1, 6), at(-60, 0.5, 5, -90), false)
	local root = hidden(den, "NozzleRoot", v(6, 7, 15), at(-60, 0, 5, -90), false)
	root.CanQuery = false
	hidden(den, "Bounds", v(192, 60, 110), at(21, 30, 0), false).CanQuery = false
	Nav.Build(den, O)

	den.Parent = world
	return den
end

return Den
