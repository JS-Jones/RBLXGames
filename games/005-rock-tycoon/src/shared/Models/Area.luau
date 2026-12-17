--!strict
--[[
	Models/Area: the mining areas, their gates and trails (owner: world-builder; style.md "Layout notes").
	Area grounds are WORLD-SCALE models built in place from Shared/Anchors (pivot = world origin); each holds a child
	Model "Landmark" (> 20 tall, in the area's colour, visible from the core plot) that World files under
	Areas.<id>.Landmark. Veins are NOT part of these (World places Models/Mine veins from Anchors.Veins).

	Area.gate(area, text, opts?): Model "Gate"   a heap of 5 faceted boulders + 2 crossed Wood planks + a sign
	        (SurfaceGui on its +Z face, the side the player comes from) in the area colour. 16 W x 10 H, base y 0,
	        SOLID until World opens it (boulders tumble and fade). Parts: 8.
	Area.trail(points, accent, opts?): Model "Trail"   CliffLight Slate path strips (8 wide, non-colliding, laid
	        0.12 over the ground) along floor points, Wood lantern posts every 30 studs with a Neon cap in `accent`.
	Area.edge(opts?): Model "Edge"   the Edge shelf (x 90..172, z -142..0, top y 250) on its cliff body, rock
	        outcrops, 2 pines, Landmark = a Wood mine headframe 24 tall with a "THE EDGE" sign. Parts: ~30.
	Area.quarry(opts?): Model "Quarry"   3 terraces (y 232 / 226 / 220, x -90..-242, z -112..0) on their cliff
	        bodies, the ramp down from the plot (26 deg) and two terrace ramps, the north wall (with the cave
	        tunnel opening at x -179..-165), the west wall, an ore cart, Landmark = a Wood crane 26 tall.
	        Parts: ~35.
	Area.cave(opts?): Model "Cave"   the Crystal Cave SHELL behind the quarry wall: tunnel floor, an enclosed
	        chamber (x -206..-134, z -206..-142, floor y 226, roof y 258) and the rock mass around it; Landmark =
	        3 violet Neon crystal clusters with a glow. Veins come in M2. Parts: ~22.
	opts: { anchored: boolean? }
]]

local Mk = require(script.Parent.Mk)
local Scenery = require(script.Parent.Scenery)
local Shared = script.Parent.Parent
local Anchors = require(Shared:WaitForChild("Anchors") :: ModuleScript)

type Opts = { anchored: boolean? }

local C, M = Mk.C, Mk.M
local Theme = Mk.Theme
local TG = Theme.AreaGate
local TT = Theme.Trail

local Area = {}

local function landmarkModel(parent: Instance): Model
	local lm = Instance.new("Model")
	lm.Name = "Landmark"
	lm.Parent = parent
	return lm
end

local function finishWorld(m: Model, primary: BasePart, opts: Opts?): Model
	Mk.pivotAt(m, primary, CFrame.new())
	local lm = m:FindFirstChild("Landmark")
	if lm and lm:IsA("Model") and not lm.PrimaryPart then
		local first = lm:FindFirstChildWhichIsA("BasePart")
		if first then
			lm.PrimaryPart = first
		end
	end
	return Mk.finish(m, primary, opts)
end

function Area.gate(area: string, text: string, opts: Opts?): Model
	local look = Theme.Areas[area] or Theme.Areas.Quarry
	local m = Instance.new("Model")
	m.Name = "Gate"
	local rng = Random.new(#area * 7 + 3)
	local boulders = {
		{ s = Vector3.new(7, 6, 6), p = Vector3.new(-4.5, 3, 0) },
		{ s = Vector3.new(6, 7, 6), p = Vector3.new(4.5, 3.5, 0.5) },
		{ s = Vector3.new(5, 5, 5), p = Vector3.new(0, 2.5, 1) },
		{ s = Vector3.new(5, 4, 5), p = Vector3.new(-1.5, 7.5, 0) },
	}
	local first: BasePart? = nil
	for _, b in boulders do
		local part = Mk.block(m, "Boulder", b.s, CFrame.new(b.p) * CFrame.Angles(rng:NextNumber(-0.3, 0.3), rng:NextNumber(0, 6), rng:NextNumber(-0.3, 0.3)), TG.Boulder, M.Rock)
		first = first or part
	end
	Mk.cwedge(m, "Boulder", Vector3.new(5, 4, 5), CFrame.new(3, 8, -0.5) * CFrame.Angles(0, 2, 0), C.CliffLight, M.Rock)
	for _, a in { 0.5, -0.5 } do
		Mk.block(m, "Plank", Vector3.new(15, 1, 0.5), CFrame.new(0, 5, 3.6) * CFrame.Angles(0, 0, a), TG.Plank, M.Default)
	end
	local sign = Mk.block(m, "Sign", Vector3.new(10, 2.4, 0.4), CFrame.new(0, 5, 4.1), TG.SignFace, M.Default)
	local lines = string.split(text, "\n")
	Mk.surface(sign, Enum.NormalId.Back, lines, { look.Accent, Theme.Colors.Gold })
	m:SetAttribute("Area", area)
	local primary = first :: BasePart
	Mk.pivotAt(m, primary, CFrame.new())
	return Mk.finish(m, primary, opts)
end

function Area.trail(points: { Vector3 }, accent: Color3, opts: Opts?): Model
	local m = Instance.new("Model")
	m.Name = "Trail"
	local first: BasePart? = nil
	local carried = TT.LanternEvery / 2
	local lift = Vector3.new(0, 0.12, 0)
	for i = 2, #points do
		local a, b = points[i - 1], points[i]
		local seg = Mk.beam(m, "Path", a + lift, b + lift, 8, 0.2, TT.Path, M.Rock, false, 8)
		Mk.quiet(seg)
		first = first or seg
		local len = (b - a).Magnitude
		local flat = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
		local side = if flat.Magnitude > 0 then flat.Unit:Cross(Vector3.new(0, 1, 0)) else Vector3.new(1, 0, 0)
		local d = TT.LanternEvery - carried
		while d <= len do
			local p = a + (b - a) * (d / len) + side * 5.5
			local post = Mk.block(m, "Lantern", Vector3.new(0.6, 5, 0.6), CFrame.new(p + Vector3.new(0, 2.5, 0)), TT.Post, M.Default, false)
			Mk.quiet(post)
			Mk.quiet(Mk.neon(m, "LanternCap", Vector3.new(1.2, 1.2, 1.2), CFrame.new(p + Vector3.new(0, 5.4, 0)), accent))
			d += TT.LanternEvery
		end
		carried = (carried + len) % TT.LanternEvery
	end
	local primary = first :: BasePart
	Mk.pivotAt(m, primary, CFrame.new())
	return Mk.finish(m, primary, opts)
end

function Area.edge(opts: Opts?): Model
	local m = Instance.new("Model")
	m.Name = "Edge"
	local G = Anchors.Ground
	local ground = Mk.block(m, "Ground", Vector3.new(82, 1, 142), CFrame.new(131, G - 0.5, -71), C.CliffLight, M.Rock)
	Mk.block(m, "Body", Vector3.new(106, G - 1, 200), CFrame.new(143, (G - 1) / 2, -100), C.Cliff, M.Rock)
	-- rock outcrops along the shelf (non-blocking, at the edges)
	local rng = Random.new(11)
	for _, p in { Vector3.new(168, G, -40), Vector3.new(168, G, -100), Vector3.new(100, G, -132), Vector3.new(166, G, -136), Vector3.new(94, G, -60) } do
		local s = rng:NextNumber(5, 8)
		Mk.cwedge(m, "Outcrop", Vector3.new(s, s * 0.8, s), CFrame.new(p + Vector3.new(0, s * 0.4, 0)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), C.Cliff, M.Rock)
	end
	for i, p in { Vector3.new(164, G, -126), Vector3.new(102, G, -120) } do
		local tree = Scenery.pine(40 + i, { anchored = true })
		tree:PivotTo(CFrame.new(p))
		tree.Parent = m
	end
	-- landmark: a Wood mine headframe (A-frame legs, a wheel, a sign)
	local lm = landmarkModel(m)
	local at = Anchors.Areas.edge.landmark
	for _, s in { -1, 1 } do
		Mk.beam(lm, "Leg", at + Vector3.new(s * 6, 0, 0), at + Vector3.new(s * 1.2, 24, 0), 1.2, 1.2, C.Wood, M.Default, true)
		Mk.beam(lm, "Brace", at + Vector3.new(0, 0, 7), at + Vector3.new(0, 22, s * 0.6), 1, 1, C.Wood, M.Default, true)
	end
	Mk.block(lm, "Beam", Vector3.new(4, 1, 1.4), CFrame.new(at + Vector3.new(0, 23, 0)), C.Wood, M.Default)
	Mk.cyl(lm, "Wheel", 0.6, 6, CFrame.new(at + Vector3.new(0, 23, 1)) * CFrame.Angles(0, math.pi / 2, 0), C.Steel, M.Metal)
	local sign = Mk.block(lm, "Sign", Vector3.new(9, 2.6, 0.4), CFrame.new(at + Vector3.new(0, 15, 0.8)), C.Board, M.Default)
	Mk.surface(sign, Enum.NormalId.Back, { Theme.Areas.Edge.Name }, { Theme.Areas.Edge.Accent })
	return finishWorld(m, ground, opts)
end

function Area.quarry(opts: Opts?): Model
	local m = Instance.new("Model")
	m.Name = "Quarry"
	local G = Anchors.Ground
	local terraces = { { x0 = -150, x1 = -90, y = 232 }, { x0 = -196, x1 = -150, y = 226 }, { x0 = -242, x1 = -196, y = 220 } }
	local first: BasePart? = nil
	for i, t in terraces do
		local w = t.x1 - t.x0
		local cx = (t.x0 + t.x1) / 2
		local body = Mk.block(m, "Body", Vector3.new(w, t.y - 1, 200), CFrame.new(cx, (t.y - 1) / 2, -100), C.Cliff, M.Rock)
		Mk.block(m, "Terrace" .. i, Vector3.new(w, 1, 112), CFrame.new(cx, t.y - 0.5, -56), if i % 2 == 1 then C.CliffLight else C.Cliff, M.Rock)
		first = first or body
	end
	-- ramps: plot -> T1 (the trail), T1 -> T2 (north), T2 -> T3 (south)
	Mk.ramp(m, "Ramp", Vector3.new(-126, 232, -80), Vector3.new(-90, G, -80), 12, C.CliffLight, M.Rock)
	Mk.ramp(m, "Ramp", Vector3.new(-164, 226, -94), Vector3.new(-150, 232, -94), 12, C.CliffLight, M.Rock)
	Mk.ramp(m, "Ramp", Vector3.new(-210, 220, -30), Vector3.new(-196, 226, -30), 12, C.CliffLight, M.Rock)
	-- north wall (z -142..-112) with the cave tunnel opening at x -179..-165, and the west wall
	Mk.block(m, "NorthWall", Vector3.new(63, 111, 30), CFrame.new(-210.5, 274.5, -127), C.Cliff, M.Rock)
	Mk.block(m, "NorthWall", Vector3.new(75, 111, 30), CFrame.new(-127.5, 274.5, -127), C.Cliff, M.Rock)
	Mk.block(m, "Lintel", Vector3.new(14, 86, 30), CFrame.new(-172, 287, -127), C.Cliff, M.Rock)
	Mk.block(m, "TunnelFloor", Vector3.new(14, 226, 30), CFrame.new(-172, 113, -127), C.CliffLight, M.Rock)
	Mk.block(m, "WestWall", Vector3.new(20, 330, 116), CFrame.new(-252, 165, -54), C.Cliff, M.Rock)
	-- faceted wedges at the foot of the north wall
	local rng = Random.new(23)
	for _, x in { -100, -140, -200, -232 } do
		local y = if x > -150 then 232 elseif x > -196 then 226 else 220
		Mk.ramp(m, "Facet", Vector3.new(x, y, -112 + rng:NextNumber(3, 5)), Vector3.new(x, y + rng:NextNumber(14, 26), -112), rng:NextNumber(10, 16), C.CliffDark, M.Rock, false)
	end
	-- an ore cart on T1
	local cartAt = Vector3.new(-146, 232, -66)
	Mk.block(m, "Cart", Vector3.new(4, 2.4, 3), CFrame.new(cartAt + Vector3.new(0, 1.9, 0)), Theme.Scenery.Cart, M.Default)
	for _, sx in { -1.3, 1.3 } do
		for _, sz in { -1.6, 1.6 } do
			Mk.cyl(m, "Wheel", 0.4, 1.4, CFrame.new(cartAt + Vector3.new(sx, 0.7, sz)) * CFrame.Angles(0, math.pi / 2, 0), Theme.Scenery.CartWheel, M.Metal, false)
		end
	end
	Mk.cwedge(m, "CartRock", Vector3.new(2, 1.4, 2), CFrame.new(cartAt + Vector3.new(0.4, 3.7, 0)) * CFrame.Angles(0, 0.7, 0), Theme.Ores.Iron.Ore, M.Metal, false)
	-- landmark: a Wood crane with a pulley and a hanging hook
	local lm = landmarkModel(m)
	local at = Anchors.Areas.quarry.landmark
	Mk.block(lm, "Base", Vector3.new(5, 1, 5), CFrame.new(at + Vector3.new(0, 0.5, 0)), C.Wood, M.Default)
	Mk.block(lm, "Mast", Vector3.new(1.6, 26, 1.6), CFrame.new(at + Vector3.new(0, 13, 0)), C.Wood, M.Default)
	Mk.block(lm, "Jib", Vector3.new(1.2, 1.2, 22), CFrame.new(at + Vector3.new(0, 25.5, -8)), C.Wood, M.Default)
	Mk.block(lm, "Counterweight", Vector3.new(2.4, 2.4, 2.4), CFrame.new(at + Vector3.new(0, 24.5, 3)), C.CliffDark, M.Rock)
	Mk.cyl(lm, "Pulley", 0.6, 2.2, CFrame.new(at + Vector3.new(0, 24.6, -18)) * CFrame.Angles(0, math.pi / 2, 0), C.Steel, M.Metal)
	Mk.quiet(Mk.block(lm, "Rope", Vector3.new(0.2, 10, 0.2), CFrame.new(at + Vector3.new(0, 19, -18)), C.Wood, M.Default, false))
	Mk.block(lm, "Hook", Vector3.new(1.8, 1.8, 1.8), CFrame.new(at + Vector3.new(0, 13.4, -18)), Theme.Areas.Quarry.Accent, M.Metal, false)
	return finishWorld(m, first :: BasePart, opts)
end

function Area.cave(opts: Opts?): Model
	local m = Instance.new("Model")
	m.Name = "Cave"
	local floorY = 226
	-- chamber floor, roof and the rock mass around it (x -262..-90, z -260..-142)
	local floor = Mk.block(m, "Floor", Vector3.new(72, floorY, 64), CFrame.new(-170, floorY / 2, -174), Theme.Ores.Crystal.Rock, M.Rock)
	Mk.block(m, "Roof", Vector3.new(72, 72, 64), CFrame.new(-170, 294, -174), C.CliffDark, M.Rock)
	Mk.block(m, "MassWest", Vector3.new(56, 330, 64), CFrame.new(-234, 165, -174), C.Cliff, M.Rock)
	Mk.block(m, "MassEast", Vector3.new(44, 330, 64), CFrame.new(-112, 165, -174), C.Cliff, M.Rock)
	Mk.block(m, "MassNorth", Vector3.new(172, 330, 54), CFrame.new(-176, 165, -233), C.CliffDark, M.Rock)
	-- faceted inner walls (dark, so the crystals glow)
	local rng = Random.new(31)
	for _, p in { Vector3.new(-200, floorY, -160), Vector3.new(-140, floorY, -185), Vector3.new(-198, floorY, -200), Vector3.new(-150, floorY, -150) } do
		local s = rng:NextNumber(8, 12)
		Mk.cwedge(m, "Rock", Vector3.new(s, s * 1.2, s), CFrame.new(p + Vector3.new(0, s * 0.6, 0)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), C.CliffDark, M.Rock)
	end
	-- landmark: violet crystal clusters at the back of the chamber
	local lm = landmarkModel(m)
	local at = Anchors.Areas.cave.landmark
	local ore = Theme.Ores.Crystal
	for k, off in { Vector3.new(0, 0, 0), Vector3.new(-12, 0, 4), Vector3.new(13, 0, 3) } do
		local base = at + off
		local tall = if k == 1 then 22 else 12
		for j = 0, 2 do
			local h = tall * (1 - j * 0.25)
			local c = Mk.wedge(lm, "Crystal", Vector3.new(2.6, h, 2.6), CFrame.new(base + Vector3.new(0, h / 2, 0)) * CFrame.Angles(0, j * 2.1, (j - 1) * 0.25), ore.Ore, M.Neon)
			c.CastShadow = false
			if j == 0 then
				local l = Mk.Util.light(c, ore.Ore, 18, 1.2)
				l.Name = "Glow"
			end
		end
	end
	return finishWorld(m, floor, opts)
end

return Area
