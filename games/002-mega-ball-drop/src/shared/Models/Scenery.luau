--!strict
--[[
	Models/Scenery: low-poly park pieces (owner: world-builder; adapted from 001's Models/Scenery seeded kit).
	Every model is built at the origin with its base at y = 0 and is deterministic per seed.

	buildTree(seed, opts?): Model "Tree"     Cylinder trunk + two stacked chunky crowns (Grass / GrassDark), ~8 x 14
	buildHill(seed, opts?): Model "Hill"     one big flat-shaded mound (two Wedges back to back) in the cool Hill tone
	buildCloud(seed, opts?): Model "Cloud"   3-4 white Blocks; pivot at the cloud's centre bottom
	buildLamp(opts?): Model "Lamp"           a metal post with a Neon Peg-cyan globe, 14 tall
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

return Scenery
