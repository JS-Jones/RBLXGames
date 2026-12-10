--!strict
--[[
	Models/Scenery: low-poly park pieces (owner: world-builder; adapted from 001's Models/Scenery seeded kit).
	Every model is built at the origin with its base at y = 0 and is deterministic per seed.

	buildTree(seed, opts?): Model "Tree"     Cylinder trunk + two stacked chunky crowns (Grass / GrassDark), ~8 x 14
	buildHill(seed, opts?): Model "Hill"     one big flat-shaded mound (two Wedges back to back) in the cool Hill tone
	buildCloud(seed, opts?): Model "Cloud"   3-4 white Blocks; pivot at the cloud's centre bottom
	buildLamp(opts?): Model "Lamp"           a metal post with a Neon Peg-cyan globe, 14 tall
	buildBuilding(seed, opts?): Model "Building"     rev 8 Rooftop Rush town: body + gable or flat roof + lit window
	        band; opts.height (default 30-70)
	buildWaterTower(seed, opts?): Model "WaterTower" 4 legs, Cylinder tank, Wedge roof; opts.height = leg height
	opts: { anchored: boolean?, scale: number? }
]]

local Mk = require(script.Parent.Mk)

type Opts = { anchored: boolean?, scale: number? }

local C, M = Mk.C, Mk.M

local Scenery = {}

function Scenery.buildTree(seed: number, opts: Opts?): Model
	local rng = Random.new(seed)
	local s = ((opts and opts.scale) or 1) * rng:NextNumber(0.85, 1.25)
	local m = Instance.new("Model")
	m.Name = "Tree"
	local trunkH = 5 * s
	local trunk = Mk.Util.cylinder(m, {
		Name = "Trunk",
		Height = trunkH,
		Diameter = 1.6 * s,
		CFrame = CFrame.new(0, trunkH / 2, 0),
		Color = C.TreeTrunk,
		Material = M.Default,
	}, true)
	local spin = CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
	local w1 = 8 * s
	Mk.block(m, "Crown", Vector3.new(w1, 5 * s, w1), spin * CFrame.new(0, trunkH + 2.2 * s, 0), C.GrassDark, M.Default, false)
	local w2 = 5.4 * s
	Mk.block(
		m,
		"Crown",
		Vector3.new(w2, 4 * s, w2),
		spin * CFrame.new(0, trunkH + 6.4 * s, 0) * CFrame.Angles(0, math.rad(45), 0),
		C.Grass,
		M.Default,
		false
	)
	trunk.PivotOffset = trunk.CFrame:ToObjectSpace(CFrame.new())
	return Mk.finish(m, trunk, opts)
end

function Scenery.buildHill(seed: number, opts: Opts?): Model
	local rng = Random.new(seed)
	local s = (opts and opts.scale) or 1
	local w = rng:NextNumber(80, 150) * s
	local h = rng:NextNumber(18, 40) * s
	local d = rng:NextNumber(50, 90) * s
	local m = Instance.new("Model")
	m.Name = "Hill"
	-- two wedges back to back make a ridge; their slopes face +Z and -Z
	local front = Mk.wedge(m, "Slope", Vector3.new(w, h, d / 2), CFrame.new(0, h / 2, d / 4) * CFrame.Angles(0, math.pi, 0), C.Hill, M.Default, false)
	Mk.wedge(m, "Slope", Vector3.new(w, h, d / 2), CFrame.new(0, h / 2, -d / 4), C.Hill, M.Default, false)
	front.PivotOffset = front.CFrame:ToObjectSpace(CFrame.new())
	return Mk.finish(m, front, opts)
end

function Scenery.buildCloud(seed: number, opts: Opts?): Model
	local rng = Random.new(seed)
	local s = (opts and opts.scale) or 1
	local m = Instance.new("Model")
	m.Name = "Cloud"
	local core = Mk.block(m, "Puff", Vector3.new(22 * s, 6 * s, 12 * s), CFrame.new(0, 3 * s, 0), C.Cloud, M.Default, false)
	core.CastShadow = false
	for _ = 1, rng:NextInteger(2, 3) do
		local w = rng:NextNumber(8, 13) * s
		local h = rng:NextNumber(4, 7) * s
		local p = Mk.block(
			m,
			"Puff",
			Vector3.new(w, h, w * 0.8),
			CFrame.new(rng:NextNumber(-8, 8) * s, (4 + h / 2) * s * 0.9, rng:NextNumber(-3, 3) * s),
			C.Cloud,
			M.Default,
			false
		)
		p.CastShadow = false
	end
	core.PivotOffset = core.CFrame:ToObjectSpace(CFrame.new())
	return Mk.finish(m, core, opts)
end

function Scenery.buildLamp(opts: Opts?): Model
	local m = Instance.new("Model")
	m.Name = "Lamp"
	local post = Mk.Util.cylinder(m, {
		Name = "Post",
		Height = 12,
		Diameter = 0.9,
		CFrame = CFrame.new(0, 6, 0),
		Color = C.Metal,
		Material = M.Metal,
	}, true)
	local globe = Mk.ball(m, "Globe", 2.4, CFrame.new(0, 13, 0), C.Peg, M.Neon, false)
	globe.CastShadow = false
	Mk.Util.light(globe, C.Peg, 16, 0.8)
	post.PivotOffset = post.CFrame:ToObjectSpace(CFrame.new())
	return Mk.finish(m, post, opts)
end

-- rev 8 climb scenery (style.md "The immersive climb": world-side pieces) -------------------------------------------

-- A low-poly town building: a body Block, a Wedge gable (or a flat roof with a stair hut) and a door strip.
-- Height h (studs) sets the silhouette; base at y = 0, front = -Z.
function Scenery.buildBuilding(seed: number, opts: (Opts & { height: number? })?): Model
	local rng = Random.new(seed)
	local h = (opts and opts.height) or rng:NextNumber(30, 70)
	local w = rng:NextNumber(14, 24)
	local d = rng:NextNumber(12, 20)
	local m = Instance.new("Model")
	m.Name = "Building"
	local body = Mk.block(m, "Body", Vector3.new(w, h, d), CFrame.new(0, h / 2, 0), if rng:NextNumber() < 0.5 then C.Hill else C.PlazaAlt, M.Default, false)
	body.CanCollide = false
	if rng:NextNumber() < 0.5 then
		local rh = math.min(w, d) * 0.45
		for _, s in { -1, 1 } do
			Mk.wedge(m, "Roof", Vector3.new(w + 1, rh, d / 2 + 0.5), CFrame.new(0, h + rh / 2, s * (d / 4 + 0.25)) * CFrame.Angles(0, if s > 0 then 0 else math.pi, 0), C.Cabinet, M.Default, false)
		end
	else
		Mk.block(m, "Roof", Vector3.new(w + 1, 1.2, d + 1), CFrame.new(0, h + 0.6, 0), C.Cabinet, M.Default, false)
		Mk.block(m, "Hut", Vector3.new(w * 0.3, 4, d * 0.3), CFrame.new(w * 0.2, h + 3.2, -d * 0.15), C.PlazaAlt, M.Default, false)
	end
	-- a band of lit windows near the top (one Neon strip on the front and back)
	for _, s in { -1, 1 } do
		local win = Mk.neon(m, "Windows", Vector3.new(w * 0.8, 1.6, 0.3), CFrame.new(0, h * 0.75, s * (d / 2 + 0.1)), C.Gold)
		win.CastShadow = false
	end
	body.PivotOffset = body.CFrame:ToObjectSpace(CFrame.new())
	return Mk.finish(m, body, opts)
end

-- A water tower: 4 Metal legs, a Cylinder tank and a Wedge-pair roof; total height ~ legs + 14.
function Scenery.buildWaterTower(seed: number, opts: (Opts & { height: number? })?): Model
	local rng = Random.new(seed)
	local legs = (opts and opts.height) or rng:NextNumber(30, 50)
	local m = Instance.new("Model")
	m.Name = "WaterTower"
	local tank = Mk.Util.cylinder(m, {
		Name = "Tank",
		Height = 10,
		Diameter = 12,
		CFrame = CFrame.new(0, legs + 5, 0),
		Color = C.Stairs,
		Material = M.Default,
	}, false)
	for i = 0, 3 do
		local a = i / 4 * math.pi * 2 + math.pi / 4
		Mk.block(m, "Leg", Vector3.new(1, legs, 1), CFrame.new(math.cos(a) * 4.5, legs / 2, math.sin(a) * 4.5), C.Metal, M.Metal, false)
	end
	for _, s in { -1, 1 } do
		Mk.wedge(m, "Roof", Vector3.new(12, 5, 6), CFrame.new(0, legs + 12.5, s * 3) * CFrame.Angles(0, if s > 0 then 0 else math.pi, 0), C.Cabinet, M.Default, false)
	end
	tank.PivotOffset = tank.CFrame:ToObjectSpace(CFrame.new())
	return Mk.finish(m, tank, opts)
end

return Scenery
