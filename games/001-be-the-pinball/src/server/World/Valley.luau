--!strict
--[[
	World/Valley: the canyon around the table (owner: environment-artist).
	Ground, the stepped side canyon walls (style.md "Cliffs, backdrop and the landmark"), the three far valley rings,
	dead trees, ferns, rocks, fossil arches and the moon. World-upright scenery; nothing here touches the playfield.

	Valley.Build(world: Model)
]]

local Util = require(script.Parent.Util)

local Theme = Util.Theme
local Layout = Util.Layout
local C = Theme.Colors
local M = Theme.Materials

local Valley = {}

local GROUND_Y = 0

-- Side wall steps. Each profile row is { yFrom, yTo, h } in table coordinates; h is the step top above the table
-- plane at that y (world-upright blocks, so the tops step with the tilt like strata).
type Step = { x0: number, x1: number, color: Color3, cap: boolean, prof: { { number } }, tops: { { number } }? }

local LEFT: { Step } = {
	{ x0 = -97, x1 = -113, color = C.StoneDark, cap = true, prof = { { -64, 100, 14 }, { 100, 215, 22 }, { 215, 272, 20 }, { 272, 344, 30 } } },
	{ x0 = -113, x1 = -137, color = C.Stone, cap = true, prof = { { -64, 100, 20 }, { 100, 215, 40 }, { 215, 272, 30 }, { 272, 344, 48 } } },
	{ x0 = -137, x1 = -178, color = C.Stone, cap = true, prof = { { -64, 100, 26 }, { 100, 215, 55 }, { 215, 272, 34 }, { 272, 344, 64 } } },
	{ x0 = -178, x1 = -250, color = C.StoneDark, cap = false, prof = { { -64, 100, 44 }, { 100, 344, 82 } } },
}

local RIGHT: { Step } = {
	{ x0 = 115, x1 = 129, color = C.StoneDark, cap = true, prof = { { -64, 120, 8 }, { 120, 344, 20 } } },
	{ x0 = 129, x1 = 151, color = C.Stone, cap = true, prof = { { -64, 120, 14 }, { 120, 344, 36 } } },
	{ x0 = 151, x1 = 188, color = C.Stone, cap = true, prof = { { -64, 120, 18 }, { 120, 344, 50 } } },
	{ x0 = 188, x1 = 255, color = C.StoneDark, cap = false, prof = { { -64, 120, 34 }, { 120, 344, 72 } } },
}

-- The top of a side step (table h) at table y, or nil when y is outside the profile.
local function stepTop(step: Step, y: number): number?
	for _, row in step.prof do
		if y >= row[1] and y < row[2] then
			return row[3]
		end
	end
	return nil
end

Valley.LEFT = LEFT
Valley.RIGHT = RIGHT
Valley.stepTop = stepTop

-- World point on top of a side step at table y (x is the middle of the step).
function Valley.ledgePoint(steps: { Step }, index: number, y: number, along: number?): Vector3
	local step = steps[index]
	local x = step.x0 + (step.x1 - step.x0) * (along or 0.5)
	local p = Layout.toWorld(x, y, 0)
	-- the real built top (bands are jittered), so props sit on the rock, never float
	if step.tops then
		for _, band in step.tops do
			if y >= band[1] and y < band[2] then
				return Vector3.new(x, band[3] - 0.3, p.Z)
			end
		end
	end
	local h = stepTop(step, y) or 20
	return Vector3.new(x, Layout.toWorld(x, y, h).Y, p.Z)
end

local function buildSide(parent: Instance, steps: { Step }, rng: Random)
	for si, step in steps do
		local tops: { { number } } = {}
		step.tops = tops
		for _, row in step.prof do
			local yFrom, yTo, h = row[1], row[2], row[3]
			local n = math.max(1, math.ceil((yTo - yFrom) / 34))
			local bandLen = (yTo - yFrom) / n
			for b = 0, n - 1 do
				local y0 = yFrom + b * bandLen - 1
				local y1 = yFrom + (b + 1) * bandLen + 1
				local xm = (step.x0 + step.x1) / 2
				local top = Layout.toWorld(xm, (y0 + y1) / 2, h).Y + rng:NextNumber(-2.5, 2.5)
				local zA = Layout.toWorld(xm, y0, 0).Z
				local zB = Layout.toWorld(xm, y1, 0).Z
				local jx = rng:NextNumber(-1.5, 1.5)
				local x0, x1 = step.x0 + jx, step.x1 + jx
				-- keep the inner face of the first step off the skirting line
				if si == 1 then
					x0 = step.x0
				end
				local yaw = if si == 1 then 0 else rng:NextNumber(-3, 3)
				Util.wbox(parent, x0, x1, GROUND_Y - 6, top, zA, zB, step.color, M.Stone, "Cliff", yaw)
				table.insert(tops, { y0 + 1, y1 - 1, if step.cap then top + 2.2 else top })
				if step.cap then
					local inset = 1.2
					local sgn = if x1 > x0 then 1 else -1
					Util.wbox(
						parent,
						x0 + inset * sgn,
						x1 - inset * sgn,
						top - 0.5,
						top + 2.2,
						zA - 0.6,
						zB + 0.6,
						if si == 1 then C.Stone else C.StoneLight,
						M.Stone,
						"Ledge",
						yaw + rng:NextNumber(-2, 2)
					)
				end
			end
		end
	end
end

-- The far valley: three rings of huge rock around the table. Each ring is stepped strata that taper upward, with a
-- peaked ridge caps and leaning crags for a jagged skyline, and each ring is tinted further toward Mist (aerial perspective on top
-- of the Atmosphere), so the depth reads even on a phone.
local function buildFarRings(parent: Instance, rng: Random)
	local centre = Vector2.new(10, -40)
	local rings = {
		{ rx = 340, rz = 430, hMin = 90, hMax = 135, w = 110, mist = 0.0 },
		{ rx = 500, rz = 590, hMin = 140, hMax = 200, w = 150, mist = 0.3 },
		{ rx = 660, rz = 760, hMin = 190, hMax = 275, w = 190, mist = 0.55 },
	}
	local shades = { C.StoneDark, C.Stone, C.StoneLight }
	for ri, ring in rings do
		local perim = 2 * math.pi * math.sqrt((ring.rx * ring.rx + ring.rz * ring.rz) / 2)
		local count = math.ceil(perim / (ring.w * 0.85))
		local offset = rng:NextNumber(0, 2 * math.pi)
		local function tint(c: Color3): Color3
			return c:Lerp(C.Mist, ring.mist)
		end
		for i = 0, count - 1 do
			local a = offset + i / count * 2 * math.pi
			local px = centre.X + math.cos(a) * ring.rx
			local pz = centre.Y + math.sin(a) * ring.rz
			-- lower to the south (behind the Overlook), tallest behind the Rim
			local northness = math.clamp(-math.sin(a), 0, 1)
			local southFactor = if pz > 120 then 0.55 else 0.85 + 0.25 * northness
			local hgt = rng:NextNumber(ring.hMin, ring.hMax) * southFactor
			local w = ring.w * rng:NextNumber(1.0, 1.3)
			local d = 70 + ri * 20
			local cf = CFrame.lookAt(Vector3.new(px, 0, pz), Vector3.new(centre.X, 0, centre.Y))
				* CFrame.Angles(0, math.rad(rng:NextNumber(-8, 8)), 0)
			-- 3 strata: a wide dark base, a narrower mid, a pale cap, each stepped back and turned a little
			local fr = { 0.55, 0.3, 0.15 }
			local y = -6
			local lw, ld = w, d
			local ox, oz = 0, 0
			for li = 1, 3 do
				local lh = hgt * fr[li]
				Util.part(parent, {
					Name = "FarCliff",
					Size = Vector3.new(lw, lh + 2, ld),
					CFrame = cf * CFrame.new(ox, y + lh / 2, oz) * CFrame.Angles(0, math.rad(rng:NextNumber(-6, 6)), 0),
					Color = tint(shades[li]),
					Material = M.Stone,
					CastShadow = false,
				})
				y += lh
				lw *= rng:NextNumber(0.55, 0.75)
				ld *= rng:NextNumber(0.6, 0.8)
				ox += rng:NextNumber(-w * 0.12, w * 0.12)
				oz += rng:NextNumber(0, d * 0.1)
			end
			-- a rolled ridge block on the cap gives a peaked, broken skyline instead of flat-topped boxes
			if (i + ri) % 2 == 0 then
				local rs = math.min(lw, ld) * 0.75
				Util.part(parent, {
					Name = "FarPeak",
					Size = Vector3.new(lw * 0.9, rs, rs),
					CFrame = cf * CFrame.new(ox, y - rs * 0.15, oz) * CFrame.Angles(math.rad(45), 0, math.rad(rng:NextNumber(-12, 12))),
					Color = tint(C.StoneLight),
					Material = M.Stone,
					CastShadow = false,
				})
			end
			-- every third chunk grows a leaning crag (a stocky stack topped by a diamond peak)
			if (i + ri) % 3 == 0 then
				local sh = hgt * rng:NextNumber(0.35, 0.6)
				local sw = w * rng:NextNumber(0.22, 0.3)
				local sx = rng:NextNumber(-w * 0.3, w * 0.3)
				local lean = CFrame.Angles(math.rad(rng:NextNumber(-7, 7)), math.rad(rng:NextNumber(0, 40)), math.rad(rng:NextNumber(-9, 9)))
				local base = cf * CFrame.new(sx, -6, d * 0.2) * lean
				local tall = hgt * 0.6 + sh
				Util.part(parent, {
					Name = "FarCrag",
					Size = Vector3.new(sw, tall, sw * 1.1),
					CFrame = base * CFrame.new(0, tall / 2, 0),
					Color = tint(C.Stone),
					Material = M.Stone,
					CastShadow = false,
				})
				Util.part(parent, {
					Name = "FarCrag",
					Size = Vector3.new(sw * 0.72, sw * 0.72, sw * 0.9),
					CFrame = base * CFrame.new(0, tall, 0) * CFrame.Angles(0, 0, math.rad(45)),
					Color = tint(C.StoneLight),
					Material = M.Stone,
					CastShadow = false,
				})
			end
		end
	end
end

local function fallbackTree(height: number, seed: number): Model
	local rng = Random.new(seed)
	local m = Instance.new("Model")
	m.Name = "DeadTree"
	local trunk = Util.part(m, {
		Name = "Trunk",
		Size = Vector3.new(2.2, height, 2.2),
		CFrame = CFrame.new(0, height / 2, 0),
		Color = C.Bark,
		Material = M.Bone,
	})
	for i = 1, 3 do
		local len = height * rng:NextNumber(0.3, 0.45)
		local y = height * (0.45 + i * 0.15)
		local yaw = rng:NextNumber(0, 360)
		Util.part(m, {
			Name = "Branch",
			Size = Vector3.new(1.1, len, 1.1),
			CFrame = CFrame.new(0, y, 0)
				* CFrame.Angles(0, math.rad(yaw), 0)
				* CFrame.Angles(0, 0, math.rad(rng:NextNumber(35, 55)))
				* CFrame.new(0, len / 2, 0),
			Color = C.Bark,
			Material = M.Bone,
		})
	end
	m.PrimaryPart = trunk
	m.WorldPivot = CFrame.new()
	return m
end

function Valley.tree(parent: Instance, base: Vector3, height: number, seed: number, leanDeg: number): Model
	local m = Util.model("DeadTree", height, seed) or fallbackTree(height, seed)
	m.Name = "DeadTree"
	Util.placeLocal(
		m,
		CFrame.new(base - Vector3.new(0, 0.5, 0)) * CFrame.Angles(0, 0, math.rad(leanDeg)) * CFrame.Angles(0, math.rad((seed * 47) % 360), 0)
	)
	m.Parent = parent
	return m
end

function Valley.fern(parent: Instance, base: Vector3, size: number, yaw: number): Model
	local m = Util.model("Fern", size)
	if not m then
		local f = Instance.new("Model")
		for i = 1, 4 do
			Util.part(f, {
				Name = "Frond",
				Size = Vector3.new(0.4, 0.6, size * 0.55),
				CFrame = CFrame.Angles(0, math.rad(i * 90 + 20), 0)
					* CFrame.Angles(math.rad(30), 0, 0)
					* CFrame.new(0, 0.6, -size * 0.25),
				Color = C.Fern,
				Material = M.Bone,
			})
		end
		f.WorldPivot = CFrame.new()
		m = f
	end
	assert(m, "model")
	m.Name = "Fern"
	Util.placeLocal(m, CFrame.new(base) * CFrame.Angles(0, math.rad(yaw), 0))
	m.Parent = parent
	return m
end

function Valley.rock(parent: Instance, base: Vector3, size: number, yaw: number): Model
	local m = Util.model("Rock", size)
	if not m then
		local r = Instance.new("Model")
		Util.part(r, {
			Name = "Rock",
			Size = Vector3.new(size, size * 0.6, size * 0.8),
			CFrame = CFrame.new(0, size * 0.25, 0) * CFrame.Angles(0.2, 0.4, 0.1),
			Color = C.Stone,
			Material = M.Stone,
		})
		Util.part(r, {
			Name = "Rock",
			Size = Vector3.new(size * 0.6, size * 0.45, size * 0.6),
			CFrame = CFrame.new(size * 0.3, size * 0.2, size * 0.2) * CFrame.Angles(-0.2, 1.1, 0.15),
			Color = C.StoneDark,
			Material = M.Stone,
		})
		r.WorldPivot = CFrame.new()
		m = r
	end
	assert(m, "model")
	m.Name = "Rock"
	Util.placeLocal(m, CFrame.new(base) * CFrame.Angles(0, math.rad(yaw), 0))
	m.Parent = parent
	return m
end

function Valley.arch(parent: Instance, base: CFrame, span: number): Model
	local m = Util.model("FossilArch", span)
	if not m then
		local a = Instance.new("Model")
		local ribs = 5
		for i = 1, ribs do
			local z = (i - (ribs + 1) / 2) * 5
			for _, s in { -1, 1 } do
				Util.part(a, {
					Name = "Rib",
					Size = Vector3.new(2, span * 0.62, 2),
					CFrame = CFrame.new(s * span * 0.3, span * 0.27, z) * CFrame.Angles(0, 0, math.rad(-s * 28)),
					Color = C.Bone,
					Material = M.Bone,
				})
			end
		end
		Util.part(a, {
			Name = "Spine",
			Size = Vector3.new(3, 3, ribs * 5 + 4),
			CFrame = CFrame.new(0, span * 0.55, 0),
			Color = C.BoneShade,
			Material = M.Bone,
		})
		a.WorldPivot = CFrame.new()
		m = a
	end
	assert(m, "model")
	m.Name = "FossilArch"
	Util.placeLocal(m, base)
	m.Parent = parent
	return m
end

-- The moon: a Neon Ball sized for about 7 degrees from the table centre.
function Valley.moon(parent: Instance, pos: Vector3, diameter: number): Model
	local m = Util.model("Moon", diameter)
	if not m then
		local mm = Instance.new("Model")
		local core = Util.part(mm, {
			Name = "Moon",
			Shape = "Ball",
			Size = Vector3.one * diameter,
			CFrame = CFrame.new(),
			Color = C.Moonlight,
			Material = M.Glow,
			CastShadow = false,
		})
		Util.part(mm, {
			Name = "Halo",
			Shape = "Ball",
			Size = Vector3.one * diameter * 1.4,
			CFrame = CFrame.new(),
			Color = C.Moonlight,
			Material = M.Glow,
			Transparency = 0.88,
			CastShadow = false,
		})
		mm.PrimaryPart = core
		m = mm
	end
	assert(m, "model")
	m.Name = "Moon"
	-- scale the model so its biggest opaque ball has the wanted diameter
	local biggest = 0
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 0.5 then
			biggest = math.max(biggest, d.Size.X)
		end
	end
	if biggest > 0 and math.abs(biggest - diameter) > 0.5 then
		m:ScaleTo(m:GetScale() * diameter / biggest)
	end
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.CastShadow = false
		end
	end
	local box = m:GetBoundingBox()
	m:PivotTo(CFrame.new(pos) * box:ToObjectSpace(m:GetPivot()))
	m.Parent = parent
	return m
end

function Valley.Build(world: Model)
	local folder = Instance.new("Model")
	folder.Name = "Valley"
	folder.Parent = world
	local rng = Random.new(1977)

	-- Valley floor (one big plate; the Nest room and the character park sit below it, sealed)
	Util.part(folder, {
		Name = "Ground",
		Size = Vector3.new(2048, 6, 2048),
		CFrame = CFrame.new(0, GROUND_Y - 3, -150),
		Color = C.MossDeep,
		Material = M.Bone,
	})

	local cliffs = Instance.new("Model")
	cliffs.Name = "Cliffs"
	cliffs.Parent = folder
	buildSide(cliffs, LEFT, rng)
	buildSide(cliffs, RIGHT, rng)

	local far = Instance.new("Model")
	far.Name = "FarValley"
	far.Parent = folder
	buildFarRings(far, rng)

	-- Dead trees on the side ledges, leaning outward (never over the table)
	local trees = Instance.new("Model")
	trees.Name = "Trees"
	trees.Parent = folder
	local leftTrees = {
		{ 3, -30, 22 },
		{ 2, 118, 30 },
		{ 3, 150, 34 },
		{ 2, 190, 28 },
		{ 3, 232, 26 },
		{ 2, 300, 32 },
		{ 3, 330, 36 },
	}
	for i, t in leftTrees do
		local base = Valley.ledgePoint(LEFT, t[1], t[2], rng:NextNumber(0.35, 0.75))
		Valley.tree(trees, base, t[3], 100 + i, rng:NextNumber(5, 10))
	end
	local rightTrees = {
		{ 3, -20, 20 },
		{ 3, 60, 24 },
		{ 2, 140, 28 },
		{ 3, 175, 34 },
		{ 2, 225, 30 },
		{ 3, 262, 36 },
		{ 2, 315, 30 },
	}
	for i, t in rightTrees do
		local base = Valley.ledgePoint(RIGHT, t[1], t[2], rng:NextNumber(0.35, 0.75))
		Valley.tree(trees, base, t[3], 200 + i, -rng:NextNumber(5, 10))
	end

	-- Ferns on the ledges
	local ferns = Instance.new("Model")
	ferns.Name = "Ferns"
	ferns.Parent = folder
	for i = 1, 22 do
		local steps = if i % 2 == 0 then LEFT else RIGHT
		local idx = rng:NextInteger(1, 3)
		local y = rng:NextNumber(-50, 330)
		Valley.fern(ferns, Valley.ledgePoint(steps, idx, y, rng:NextNumber(0.15, 0.85)), rng:NextNumber(4, 9), rng:NextNumber(0, 360))
	end

	-- Rocks: a few on the ledges, more on the open valley floor south of the table and behind the Rim
	local rocks = Instance.new("Model")
	rocks.Name = "Rocks"
	rocks.Parent = folder
	for i = 1, 14 do
		local steps = if i % 2 == 0 then LEFT else RIGHT
		local idx = rng:NextInteger(2, 3)
		local y = rng:NextNumber(-50, 330)
		Valley.rock(rocks, Valley.ledgePoint(steps, idx, y, rng:NextNumber(0.2, 0.8)), rng:NextNumber(4, 10), rng:NextNumber(0, 360))
	end
	for _ = 1, 26 do
		local x = rng:NextNumber(-240, 240)
		local z = rng:NextNumber(235, 380)
		Valley.rock(rocks, Vector3.new(x, GROUND_Y, z), rng:NextNumber(5, 14), rng:NextNumber(0, 360))
	end
	for i = 1, 10 do
		local x = rng:NextNumber(-260, 260)
		local z = rng:NextNumber(240, 420)
		if math.abs(x) > 50 then
			Valley.tree(trees, Vector3.new(x, GROUND_Y, z), rng:NextNumber(22, 38), 300 + i, rng:NextNumber(-8, 8))
		end
	end

	-- Fossil arches on the side cliff tops
	local arches = Instance.new("Model")
	arches.Name = "Arches"
	arches.Parent = folder
	local la = Valley.ledgePoint(LEFT, 3, 160, 0.55)
	Valley.arch(arches, CFrame.new(la - Vector3.new(0, 3, 0)) * CFrame.Angles(0, math.rad(90), 0), 40)
	local ra = Valley.ledgePoint(RIGHT, 3, 200, 0.5)
	Valley.arch(arches, CFrame.new(ra - Vector3.new(0, 3, 0)) * CFrame.Angles(0, math.rad(90), 0), 44)

	-- Half-buried fossil bones: BoneDark/BoneShade so they say "fossil valley" without competing with the table bones
	local bones = Instance.new("Model")
	bones.Name = "BoneScatter"
	bones.Parent = folder
	local function boneAt(base: Vector3, len: number, yaw: number)
		local tilt = rng:NextNumber(10, 35)
		local cf = CFrame.new(base) * CFrame.Angles(0, math.rad(yaw), 0) * CFrame.Angles(math.rad(tilt), 0, 0)
		local w = math.max(len * 0.14, 0.8)
		Util.part(bones, {
			Name = "Bone",
			Size = Vector3.new(w, w, len),
			CFrame = cf,
			Color = if rng:NextNumber() < 0.5 then C.BoneShade else C.BoneDark,
			Material = M.Bone,
		})
		Util.part(bones, {
			Name = "BoneKnob",
			Size = Vector3.new(w * 1.9, w * 1.5, w * 1.5),
			CFrame = cf * CFrame.new(0, 0, -len / 2),
			Color = C.BoneDark,
			Material = M.Bone,
		})
	end
	-- the open valley floor around the Overlook and to the sides
	for _ = 1, 22 do
		local x = rng:NextNumber(-270, 270)
		local z = rng:NextNumber(225, 420)
		if math.abs(x) > 40 or z > 300 then
			boneAt(Vector3.new(x, GROUND_Y + 0.5, z), rng:NextNumber(6, 16), rng:NextNumber(0, 360))
		end
	end
	-- ledges on both side walls (steps 2 and 3, clear of the table)
	for i = 1, 16 do
		local steps = if i % 2 == 0 then LEFT else RIGHT
		local p = Valley.ledgePoint(steps, rng:NextInteger(2, 3), rng:NextNumber(-40, 330), rng:NextNumber(0.25, 0.75))
		boneAt(p + Vector3.new(0, 0.4, 0), rng:NextNumber(4, 9), rng:NextNumber(0, 360))
	end

	-- Tall rock needles just outside the side walls: they give the canyon a jagged middle layer between the ledges
	-- and the far rings (world-upright, well clear of the play cameras' low side views)
	for i, spec in { { -300, -40 }, { -285, -190 }, { -320, 90 }, { 300, -60 }, { 290, -200 }, { 330, 80 } } do
		local x, z = spec[1], spec[2]
		local hgt = rng:NextNumber(130, 175)
		local w = rng:NextNumber(26, 36)
		local yaw = rng:NextNumber(0, 45)
		Util.part(rocks, { Name = "Needle", Size = Vector3.new(w, hgt * 0.6, w * 1.1), CFrame = CFrame.new(x, hgt * 0.3 - 4, z) * CFrame.Angles(0, math.rad(yaw), 0), Color = C.StoneDark, Material = M.Stone })
		Util.part(rocks, { Name = "Needle", Size = Vector3.new(w * 0.72, hgt * 0.3, w * 0.8), CFrame = CFrame.new(x + rng:NextNumber(-3, 3), hgt * 0.75 - 6, z) * CFrame.Angles(0, math.rad(yaw + 12), 0), Color = C.Stone, Material = M.Stone })
		Util.part(rocks, { Name = "Needle", Size = Vector3.new(w * 0.45, hgt * 0.14, w * 0.5), CFrame = CFrame.new(x + rng:NextNumber(-3, 3), hgt * 0.96 - 8, z) * CFrame.Angles(0, math.rad(yaw + 25), 0), Color = C.StoneLight, Material = M.Stone })
		if i % 2 == 1 then
			Valley.tree(trees, Vector3.new(x, hgt * 1.03 - 8, z), rng:NextNumber(18, 26), 500 + i, if x < 0 then -8 else 8)
		end
	end

	-- The moon: behind the Rim, up and to the left
	Valley.moon(folder, Vector3.new(-330, 205, -380), 64)
end

return Valley
