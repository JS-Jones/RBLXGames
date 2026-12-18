--!strict
--[[
	Models/Plot: the core plot (owner: world-builder; style.md "Model list").

	Plot.build(opts?): Model "Plot"   WORLD-SCALE, built in place (pivot = the world origin): the Slate cliff body
	        under the core plot (x -90..90, z -200..0, y 0..249), a Marble / MarbleAlt tile floor (top y 250,
	        6 x 5 tiles), a 1-stud Gold inlay frame and inlay paths (spawn -> platform -> ledge, furnace -> platform),
	        a low Marble back wall with a Gold cap, 4 corner planters with pines and 8 lamp posts. Parts: ~95.
	Plot.railing(a, b, opts?): Model "Railing"   Metal posts every 8 studs (Cylinders d 0.8, 3.5 tall) and two
	        Steel rails from floor point a to floor point b. Pivot = a. Solid (it is an edge guard).
	Plot.spawn(opts?): Model "SpawnPad"   PrimaryPart = SpawnLocation "Spawn" (Marble Cylinder d 10, 1 tall,
	        Neutral, no force field) with a Gold rim child. Base at y 0.
	opts: { anchored: boolean? }
]]

local Mk = require(script.Parent.Mk)

type Opts = { anchored: boolean? }

local C, M = Mk.C, Mk.M
local R = Mk.Theme.Railing

local Plot = {}

function Plot.build(opts: Opts?): Model
	local m = Instance.new("Model")
	m.Name = "Plot"
	local body = Mk.block(m, "Body", Vector3.new(180, 249, 200), CFrame.new(0, 124.5, -100), C.Cliff, M.Rock)
	-- floor tiles: 6 x 5, alternating Marble / MarbleAlt
	local cols, rows = 6, 5
	local w, d = 180 / cols, 142 / rows
	for i = 0, cols - 1 do
		for j = 0, rows - 1 do
			local color = if (i + j) % 2 == 0 then C.Marble else C.MarbleAlt
			Mk.block(m, "Tile", Vector3.new(w, 1, d), CFrame.new(-90 + w * (i + 0.5), 249.5, -d * (j + 0.5)), color, M.Marble)
		end
	end
	-- Gold inlay frame (raised 0.1 so it never z-fights the tiles)
	local function inlay(size: Vector3, pos: Vector3)
		Mk.block(m, "Inlay", size, CFrame.new(pos), C.Gold, M.Default)
	end
	inlay(Vector3.new(180, 0.7, 1), Vector3.new(0, 249.75, -0.5))
	inlay(Vector3.new(180, 0.7, 1), Vector3.new(0, 249.75, -141.5))
	inlay(Vector3.new(1, 0.7, 140), Vector3.new(-89.5, 249.75, -71))
	inlay(Vector3.new(1, 0.7, 140), Vector3.new(89.5, 249.75, -71))
	-- Gold inlay paths: spawn -> platform -> ledge, and furnace -> platform along the belt (the carry path)
	inlay(Vector3.new(1, 0.7, 9), Vector3.new(0, 249.75, -52.5))
	inlay(Vector3.new(1, 0.7, 31), Vector3.new(0, 249.75, -16.5))
	inlay(Vector3.new(1, 0.7, 34), Vector3.new(56, 249.75, -63))
	inlay(Vector3.new(48, 0.7, 1), Vector3.new(32.5, 249.75, -46))
	-- a low Marble wall with a Gold cap along the back edge (gap for the Magma trail at x -48..-32)
	for _, seg in { { -88, -48 }, { -32, 88 } } do
		local sw = seg[2] - seg[1]
		local cx = (seg[1] + seg[2]) / 2
		Mk.block(m, "BackWall", Vector3.new(sw, 1.6, 1.2), CFrame.new(cx, 250.8, -140.8), C.Marble, M.Marble)
		Mk.block(m, "BackCap", Vector3.new(sw, 0.3, 1.5), CFrame.new(cx, 251.75, -140.8), C.Gold, M.Default)
	end
	-- Marble planters with a pine at the plot corners
	local Scenery = require(script.Parent.Scenery)
	for i, at in { Vector3.new(-83, 250, -134), Vector3.new(83, 250, -134), Vector3.new(-83, 250, -8), Vector3.new(83, 250, -8) } do
		Mk.block(m, "Planter", Vector3.new(6, 2, 6), CFrame.new(at + Vector3.new(0, 1, 0)), C.Marble, M.Marble)
		Mk.block(m, "Soil", Vector3.new(5, 0.3, 5), CFrame.new(at + Vector3.new(0, 2.05, 0)), C.GrassDark or C.Wood, M.Default, false)
		local tree = Scenery.pine(70 + i, { anchored = true, scale = 0.8 })
		tree:PivotTo(CFrame.new(at + Vector3.new(0, 2.1, 0)))
		tree.Parent = m
	end
	-- lamp posts (Metal post + Gold Neon cap) along the paths
	for _, at in { Vector3.new(-6, 250, -54), Vector3.new(6, 250, -54), Vector3.new(-6, 250, -22), Vector3.new(6, 250, -22), Vector3.new(56, 250, -67), Vector3.new(56, 250, -57), Vector3.new(40, 250, -48), Vector3.new(24, 250, -48) } do
		Mk.Util.cylinder(m, { Name = "LampPost", Height = 7, Diameter = 0.6, CFrame = CFrame.new(at + Vector3.new(0, 3.5, 0)), Color = C.Steel, Material = M.Metal }, true)
		local cap = Mk.neon(m, "LampCap", Vector3.new(1.2, 0.9, 1.2), CFrame.new(at + Vector3.new(0, 7.4, 0)), C.Gold)
		Mk.quiet(cap)
	end
	Mk.pivotAt(m, body, CFrame.new())
	return Mk.finish(m, body, opts)
end

function Plot.railing(a: Vector3, b: Vector3, opts: Opts?): Model
	local m = Instance.new("Model")
	m.Name = "Railing"
	local dir = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
	local len = dir.Magnitude
	local unit = if len > 0 then dir.Unit else Vector3.new(1, 0, 0)
	local n = math.max(1, math.ceil(len / R.Every))
	local first: BasePart? = nil
	for i = 0, n do
		local p = a + unit * (len * i / n)
		local post = Mk.Util.cylinder(m, {
			Name = "Post",
			Height = R.Height,
			Diameter = 0.8,
			CFrame = CFrame.new(p + Vector3.new(0, R.Height / 2, 0)),
			Color = R.Post,
			Material = M.Metal,
		}, true)
		first = first or post
	end
	local look = CFrame.lookAt(a, a + unit)
	for _, h in { 1.6, R.Height - 0.2 } do
		Mk.block(m, "Rail", Vector3.new(0.4, 0.4, len + 0.8), look * CFrame.new(0, h, -len / 2), R.Rail, M.Metal)
	end
	local primary = first :: BasePart
	Mk.pivotAt(m, primary, CFrame.new(a))
	return Mk.finish(m, primary, opts)
end

function Plot.spawn(opts: Opts?): Model
	local m = Instance.new("Model")
	m.Name = "SpawnPad"
	local s = Instance.new("SpawnLocation")
	s.Name = "Spawn"
	s.Shape = Enum.PartType.Cylinder
	s.Size = Vector3.new(1, 10, 10)
	s.CFrame = CFrame.new(0, 0.6, 0) * CFrame.Angles(0, 0, math.pi / 2)
	s.Color = C.Marble
	s.Material = M.Marble
	s.TopSurface = Enum.SurfaceType.Smooth
	s.BottomSurface = Enum.SurfaceType.Smooth
	s.Anchored = true
	s.Neutral = true
	s.Duration = 0
	s.Parent = m
	local rim = Mk.cyl(s, "Rim", 0.6, 11, CFrame.new(0, 0.3, 0) * CFrame.Angles(0, 0, math.pi / 2), C.Gold, M.Default)
	rim.Anchored = true
	Mk.pivotAt(m, s, CFrame.new())
	return Mk.finish(m, s, opts)
end

return Plot
