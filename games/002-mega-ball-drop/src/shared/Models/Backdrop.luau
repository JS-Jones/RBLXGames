--!strict
--[[
	Models/Backdrop: the height scenery, sky -> clouds -> moon -> space (owner: world-builder; style.md "Height bands").
	Every piece is non-colliding, non-queryable and casts no shadow, and stays out of the strip in front of the board
	(|x| < 90, z > -70) and south of z 20, so the fall camera never looks through it.

	buildCloudDeck(seed?, opts?): Model "Clouds"   ~22 flat low-poly clusters (Block + Wedge) in a ring 150-400 out
	                                               round the machine at y ~ 140. Built in place (world space).
	buildMoon(opts?): Model "Moon"                 a 60-stud Ball + 5 crater Balls. Built at the origin, pivot = centre.
	buildPlanet(seed, opts?): Model "Planet"       a Ball + a flat tilted ring Cylinder (Theme.Backdrop.Planets).
	                                               Built at the origin, pivot = centre.
	buildStars(seed?, opts?): Model "Stars"        45 Neon Balls on a dome 300-500 out above y 220. Built in place.
	buildSummit(opts?): Model "Summit"            rev 8: crown arch (Pillars, Lintel) + the TOP "Beacon" (Neon Gold
	                                               Cylinder 4 x 60 through the Halo, BeaconCap). In place, ghosted.
	buildHalo(opts?): Model "Halo"                 16 Gold Neon Blocks in a ring O40 floating over the crown. In place.
	opts: { anchored: boolean?, scale: number? }
]]

local Mk = require(script.Parent.Mk)
local Geo = require(script.Parent.Geo)

type Opts = { anchored: boolean?, scale: number? }

local C, M = Mk.C, Mk.M
local Theme = Mk.Theme
local B = Theme.Backdrop

local Backdrop = {}

local CENTER = Vector3.new(0, 0, Geo.BoardZ)

local function model(name: string): Model
	local m = Instance.new("Model")
	m.Name = name
	return m
end

local function ghost(p: BasePart)
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
end

-- true where backdrop must not go: the strip in front of the board, and the sky over and south of the plaza
-- (that's where the store cameras stand)
local function blocked(x: number, z: number): boolean
	return (math.abs(x) < 90 and z > -70) or z > 20
end

function Backdrop.buildCloudDeck(seed: number?, opts: Opts?): Model
	local rng = Random.new(seed or 140)
	local m = model("Clouds")
	local first: BasePart? = nil
	local placed, tries = 0, 0
	local r0, r1 = B.CloudDeckRadius[1], B.CloudDeckRadius[2]
	while placed < 22 and tries < 500 do
		tries += 1
		local a = rng:NextNumber(0, math.pi * 2)
		local r = rng:NextNumber(r0, r1)
		local x, z = CENTER.X + math.cos(a) * r, CENTER.Z + math.sin(a) * r
		if not blocked(x, z) then
			placed += 1
			local y = B.CloudDeckY + rng:NextNumber(-8, 8)
			local s = rng:NextNumber(0.8, 1.5)
			local spin = CFrame.new(x, y, z) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
			local w, d = rng:NextNumber(40, 64) * s, rng:NextNumber(22, 34) * s
			local core = Mk.block(m, "Puff", Vector3.new(w, 6 * s, d), spin, C.Cloud, M.Default, false)
			ghost(core)
			local top = Mk.block(m, "Puff", Vector3.new(w * 0.55, 5 * s, d * 0.7), spin * CFrame.new(rng:NextNumber(-6, 6) * s, 5 * s, 0), C.Cloud, M.Default, false)
			ghost(top)
			local edge = Mk.wedge(m, "Puff", Vector3.new(d * 0.8, 4 * s, 9 * s), spin * CFrame.new(w / 2 + 4.5 * s, -1 * s, 0) * CFrame.Angles(0, math.pi / 2, 0), C.Cloud, M.Default, false)
			ghost(edge)
			first = first or core
		end
	end
	assert(first, "no clouds")
	local f = first :: BasePart
	f.PivotOffset = f.CFrame:ToObjectSpace(CFrame.new(CENTER.X, B.CloudDeckY, CENTER.Z))
	return Mk.finish(m, f, opts)
end

function Backdrop.buildMoon(opts: Opts?): Model
	local s = (opts and opts.scale) or 1
	local d = B.Moon.Diameter * s
	local m = model("Moon")
	local body = Mk.ball(m, "Body", d, CFrame.new(), B.Moon.Color, M.Default, false)
	ghost(body)
	-- craters pressed into the side that faces the plaza (south-west, -X +Z)
	local spots = { { -0.35, 0.25, 9 }, { -0.1, -0.2, 13 }, { 0.2, 0.3, 7 }, { -0.45, -0.1, 6 }, { 0.05, 0.05, 10 } }
	for _, c in spots do
		local dir = Vector3.new(-0.7 + c[1], c[2], 0.7 + c[1] * 0.5).Unit
		local cd = c[3] * s
		local p = Mk.ball(m, "Crater", cd, CFrame.new(dir * (d / 2 - cd * 0.3)), B.Moon.Shade, M.Default, false)
		ghost(p)
	end
	return Mk.finish(m, body, opts)
end

function Backdrop.buildPlanet(seed: number, opts: Opts?): Model
	local rng = Random.new(seed)
	local s = (opts and opts.scale) or 1
	local d = rng:NextNumber(26, 34) * s
	local color = B.Planets[(seed % #B.Planets) + 1]
	local m = model("Planet")
	local body = Mk.ball(m, "Body", d, CFrame.new(), color, M.Default, false)
	ghost(body)
	-- a flat ring: a thin, wide Cylinder (axis = X) laid near-horizontal and tilted
	local tilt = CFrame.Angles(rng:NextNumber(-0.4, 0.4), 0, math.pi / 2 + rng:NextNumber(0.25, 0.45))
	local ring = Mk.cyl(m, "Ring", 0.6, d * 1.9, tilt, C.Flash, M.Neon, false)
	ring.Transparency = 0.35
	ghost(ring)
	return Mk.finish(m, body, opts)
end

function Backdrop.buildStars(seed: number?, opts: Opts?): Model
	local rng = Random.new(seed or 500)
	local m = model("Stars")
	local first: BasePart? = nil
	local placed, tries = 0, 0
	local r0, r1 = B.StarRadius[1], B.StarRadius[2]
	while placed < 45 and tries < 600 do
		tries += 1
		local a = rng:NextNumber(0, math.pi * 2)
		local r = rng:NextNumber(r0, r1)
		local x, z = CENTER.X + math.cos(a) * r, CENTER.Z + math.sin(a) * r
		if not blocked(x, z) then
			placed += 1
			local y = rng:NextNumber(230, 520)
			local dd = rng:NextNumber(2.5, 4.5)
			local color = B.Stars[rng:NextInteger(1, #B.Stars)]
			local p = Mk.ball(m, "Star", dd, CFrame.new(x, y, z), color, M.Neon, false)
			ghost(p)
			first = first or p
		end
	end
	assert(first, "no stars")
	local f = first :: BasePart
	f.PivotOffset = f.CFrame:ToObjectSpace(CFrame.new(CENTER))
	return Mk.finish(m, f, opts)
end

function Backdrop.buildHalo(opts: Opts?): Model
	local m = model("Halo")
	local y = Geo.Top + 36
	local c = Vector3.new(0, y, Geo.BoardZ - 4)
	local r = 20
	local n = 16
	local first: BasePart? = nil
	for i = 0, n - 1 do
		local a = i / n * math.pi * 2
		local p = c + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
		local seg = 2 * math.pi * r / n
		local part = Mk.neon(m, "HaloSeg", Vector3.new(seg + 0.6, 1.4, 1.4), CFrame.lookAt(p, c), B.Halo)
		ghost(part)
		first = first or part
	end
	assert(first, "empty model")
	local f = first :: BasePart
	f.PivotOffset = f.CFrame:ToObjectSpace(CFrame.new(c))
	return Mk.finish(m, f, opts)
end

-- rev 8: the crown arch over Star Summit and the golden TOP beacon (style.md "The immersive climb", floor 10).
-- Two Cabinet pillars and a lintel behind the title sign, a Gold Neon strip on the lintel, and the "Beacon": a 4 x 60
-- Neon Gold Cylinder rising from the crown roof through the Halo, with a Ball cap. The client pulses Beacon.
-- Built in place; non-colliding (nobody reaches the crown). Pivot = the crown roof centre.
function Backdrop.buildSummit(opts: Opts?): Model
	local m = model("Summit")
	local top = Geo.Top -- 272: the crown starts here
	local z = Geo.BoardZ - 12
	local y0, y1 = top + 8, top + 50
	for _, s in { -1, 1 } do
		ghost(Mk.block(m, "Pillar", Vector3.new(5, y1 - y0, 5), CFrame.new(s * 36, (y0 + y1) / 2, z), C.Cabinet))
		local cap = Mk.neon(m, "PillarCap", Vector3.new(6, 1.2, 6), CFrame.new(s * 36, y1 + 0.6, z), C.Gold)
		ghost(cap)
	end
	local lintel = Mk.block(m, "Lintel", Vector3.new(80, 5, 5), CFrame.new(0, y1 + 3.7, z), C.Cabinet)
	ghost(lintel)
	ghost(Mk.neon(m, "LintelStrip", Vector3.new(80, 1, 5.4), CFrame.new(0, y1 + 1.6, z), C.Gold))
	local c = Vector3.new(0, 0, Geo.BoardZ - 4) -- the Halo's axis
	local beaconY0 = top + 12
	local beacon = Mk.Util.cylinder(m, {
		Name = "Beacon",
		Height = 60,
		Diameter = 4,
		CFrame = CFrame.new(c.X, beaconY0 + 30, c.Z),
		Color = Theme.Environment.Beacon,
		Material = M.Neon,
	}, false)
	ghost(beacon)
	ghost(Mk.ball(m, "BeaconCap", 7, CFrame.new(c.X, beaconY0 + 62, c.Z), Theme.Environment.Beacon, M.Neon, false))
	lintel.PivotOffset = lintel.CFrame:ToObjectSpace(CFrame.new(0, top, Geo.BoardZ))
	return Mk.finish(m, lintel, opts)
end

return Backdrop
