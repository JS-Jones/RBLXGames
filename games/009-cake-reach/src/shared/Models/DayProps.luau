--!strict
--[[
	Models/DayProps: the props of the lazy day (design/acts.md, "Props"). Owner: world-builder. Part-built, visual only.

	DayProps.Kinds: { string }
	DayProps.Variants: { [string]: number }   Sock 4, Toy 4, Flag 5, Cup 2, Domino 5 (the rest have one)
	Offline: assets/room/dayprops.sh (mock build, dump, test) and dayprops.py (reviews/renders/day_props.png).
	DayProps.Build(kind: string, variant: number?): Model
		Every part Anchored, Massless, CanCollide / CanQuery / CanTouch false, no shadows from the tiny ones. The model's
		PrimaryPart is an invisible "Root" at the pivot named in acts.md, identity rotation (+Z faces the camera, +Y up),
		so PivotTo moves the whole thing rigidly. Unknown kinds error; an out-of-range variant wraps.
		Pivots worth knowing:
		  Mat, Chalk        the centre of the underside (they lie on the floor at y = 0)
		  Switch, Calendar  the centre of the back, flat on the wall (the plate sticks out toward +Z)
		  Nail              on the wall; the hook sticks out toward +Z and turns up
		  Door              the foot of the hinge; the slab spans z 0 .. 3.4 and x -0.25 .. 0, its face toward -X
		  Domino            the bottom right edge (x = 0 is the right cover, the book spans x -0.4 .. 0)
		Named parts: Rod.Tip, Blower.Nozzle, Bottle.Neck (the lip ring at the mouth), Switch.Lever (up = on; flip it
		about the pivot's X axis), Beanbag.Belly (scale it to breathe), Candlestick.Flame, PartyCake.Flame1..Flame5,
		Lighthouse.Lamp (grey glass: colour and Material.Neon it to light it), Boat.Lamp (lit), Flag.Label and
		Calendar.Header / Calendar.Page (the text surfaces), LaserDot.Dot.
	DayProps.PoseCat(model, state, t, dir)
		Biscuit only. state "sit" | "run" | "leap" | "nap" | "stare" (anything else: "sit"); t in seconds (drives the
		gallop, the tail and the breathing); dir -1 faces left (-X), 1 faces right. Sets every part's CFrame (and the
		eyes' and body's Size) about the model's current pivot. Call it every frame; it never moves the pivot.
	DayProps.Letter(model, text)          one cream letter on a Flag
	DayProps.Calendar(model, day, number) the calendar's text: the day on the red header, the date on the page
]]
local DayProps = {}

local rgb = Color3.fromRGB
local PI = math.pi
local rad = math.rad

-- the cottage palette
local SAGE, SAGE_DARK = rgb(138, 178, 148), rgb(98, 138, 110)
local HONEY, HONEY_DARK = rgb(214, 152, 78), rgb(168, 108, 52)
local MUSTARD, MUSTARD_DARK = rgb(236, 180, 52), rgb(204, 142, 30)
local BRICK, BRICK_DARK = rgb(188, 72, 54), rgb(140, 48, 38)
local NAVY, NAVY_DARK = rgb(48, 66, 116), rgb(32, 44, 80)
local CREAM, CREAM_OLD = rgb(246, 238, 220), rgb(226, 206, 160)
local BRASS, BRASS_DARK = rgb(214, 168, 80), rgb(160, 118, 50)
local WOOD, WOOD_DARK = rgb(176, 110, 60), rgb(112, 70, 42)
local WICKER, WICKER_DARK = rgb(206, 156, 92), rgb(160, 112, 62)
local PLUM, PLUM_DARK = rgb(124, 64, 112), rgb(88, 42, 80)
local INK = rgb(34, 30, 36)
local ORANGE = rgb(238, 126, 44)
local WHITE = rgb(250, 248, 242)

local F, M, W, G, N = Enum.Material.Fabric, Enum.Material.Metal, Enum.Material.Wood, Enum.Material.Glass, Enum.Material.Neon
local UP = CFrame.Angles(0, 0, PI / 2) -- a cylinder standing upright
local FACE = CFrame.Angles(0, PI / 2, 0) -- a cylinder facing the camera
local BALL, CYL = Enum.PartType.Ball, Enum.PartType.Cylinder

local cur: Model = nil :: any -- the model being built

local function P(name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?, shape: Enum.PartType?, tr: number?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Shape = shape or Enum.PartType.Block
	p.CFrame = cf
	p.Color = color
	p.Material = mat or Enum.Material.SmoothPlastic
	p.Transparency = tr or 0
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = cur
	return p
end

-- an ellipsoid (a block with a sphere mesh): the soft shapes
local function O(name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?, tr: number?): Part
	local p = P(name, size, cf, color, mat, nil, tr)
	local sm = Instance.new("SpecialMesh")
	sm.MeshType = Enum.MeshType.Sphere
	sm.Parent = p
	return p
end

local function Ball(name: string, d: number, pos: Vector3, color: Color3, mat: Enum.Material?): Part
	return P(name, Vector3.one * d, CFrame.new(pos), color, mat, BALL)
end

-- a cylinder along cf's X axis
local function Cyl(name: string, len: number, d: number, cf: CFrame, color: Color3, mat: Enum.Material?): Part
	return P(name, Vector3.new(len, d, d), cf, color, mat, CYL)
end

-- an upright disc: diameter d, height h, its underside at y
local function Disc(name: string, d: number, h: number, x: number, y: number, z: number, color: Color3, mat: Enum.Material?): Part
	return Cyl(name, h, d, CFrame.new(x, y + h / 2, z) * UP, color, mat)
end

-- a round thing facing the camera (axis along Z)
local function Face(name: string, d: number, h: number, pos: Vector3, color: Color3, mat: Enum.Material?): Part
	return Cyl(name, h, d, CFrame.new(pos) * FACE, color, mat)
end

-- a cylinder from a to b
local function Stick(name: string, a: Vector3, b: Vector3, d: number, color: Color3, mat: Enum.Material?): Part
	local mid, v = (a + b) / 2, b - a
	local cf
	if math.abs(v.Unit.Y) > 0.999 then
		cf = CFrame.new(mid) * UP
	else
		cf = CFrame.lookAt(mid, b) * CFrame.Angles(0, PI / 2, 0)
	end
	return Cyl(name, v.Magnitude, d, cf, color, mat)
end

-- a right triangle in the XY plane: the right angle at `corner`, one leg lx along X, one leg ly along Y (signed), `thick` deep
local function Tri(name: string, corner: Vector3, lx: number, ly: number, thick: number, color: Color3, mat: Enum.Material?, base: CFrame?): BasePart
	local sy = if ly >= 0 then 1 else -1
	local sx = if lx >= 0 then 1 else -1
	local ay = Vector3.new(0, sy, 0)
	local az = Vector3.new(-sx, 0, 0)
	local ax = ay:Cross(az)
	local centre = corner + Vector3.new(lx / 2, ly / 2, 0)
	local cf = (base or CFrame.new()) * CFrame.fromMatrix(centre, ax, ay, az)
	local p = Instance.new("WedgePart")
	p.Name = name
	p.Size = Vector3.new(thick, math.abs(ly), math.abs(lx))
	p.CFrame = cf
	p.Color = color
	p.Material = mat or Enum.Material.SmoothPlastic
	p.Parent = cur
	return p
end

local function Wedge(name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?): WedgePart
	local p = Instance.new("WedgePart")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat or Enum.Material.SmoothPlastic
	p.Parent = cur
	return p
end

local function at(x: number, y: number, z: number): CFrame
	return CFrame.new(x, y, z)
end

local function v3(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end

-- a ring of n short sticks around `c` in the plane given by `frame` (its XY plane), radius r, thickness d
local function Ring(name: string, c: CFrame, r: number, d: number, n: number, color: Color3, mat: Enum.Material?, from: number?, to: number?)
	local a0, a1 = from or 0, to or 2 * PI
	local full = (to == nil)
	local steps = if full then n else n - 1
	local pts = {}
	for i = 0, steps do
		local a = a0 + (a1 - a0) * i / n * (if full then 1 else n / steps)
		table.insert(pts, (c * CFrame.new(math.cos(a) * r, math.sin(a) * r, 0)).Position)
	end
	for i = 1, #pts - 1 do
		local a, b = pts[i], pts[i + 1]
		local dir = (b - a).Unit
		Stick(name, a - dir * d * 0.3, b + dir * d * 0.3, d, color, mat)
	end
end

local build: { [string]: (v: number) -> () } = {}

---------------------------------------------------------------- the line scenes
build.Rod = function()
	Cyl("Grip", 0.62, 0.2, at(0, 0, 0), rgb(196, 150, 100), Enum.Material.Sand)
	Ball("Butt", 0.22, v3(0.33, 0, 0), BRASS, M)
	Cyl("Ferrule", 0.1, 0.17, at(-0.34, 0, 0), BRASS, M)
	-- the reel under the grip, facing the camera
	P("ReelFoot", v3(0.24, 0.12, 0.08), at(0.02, -0.14, 0), BRASS_DARK, M)
	Face("Reel", 0.42, 0.16, v3(0.02, -0.36, 0), BRASS, M)
	Face("Spool", 0.26, 0.18, v3(0.02, -0.36, 0), NAVY, F)
	Stick("Crank", v3(0.02, -0.36, 0.1), v3(0.16, -0.48, 0.14), 0.05, BRASS_DARK, M)
	Ball("Knob", 0.1, v3(0.17, -0.49, 0.15), CREAM)
	-- the wooden blank, tapering to the tip
	Cyl("Blank", 1.3, 0.13, at(-1.04, 0, 0), WOOD, W)
	Cyl("Joint", 0.1, 0.13, at(-1.72, 0, 0), BRASS, M)
	Cyl("Blank", 1.2, 0.09, at(-2.37, 0, 0), WOOD, W)
	for _, x in { -1.3, -2.2 } do
		Face("Guide", 0.13, 0.05, v3(x, -0.1, 0), BRASS, M)
	end
	Ball("Tip", 0.09, v3(-2.98, 0, 0), BRASS, M)
end

build.Hook = function()
	local gold = BRASS
	Ring("Eye", CFrame.new(0, 0, 0), 0.06, 0.035, 6, gold, M)
	Stick("Shank", v3(0, -0.06, 0), v3(0, -0.3, 0), 0.05, gold, M)
	Ring("Bend", CFrame.new(0.09, -0.3, 0), 0.09, 0.05, 5, gold, M, PI, 2 * PI)
	Stick("Point", v3(0.18, -0.3, 0), v3(0.17, -0.2, 0), 0.045, gold, M)
	Tri("Barb", v3(0.17, -0.22, 0), -0.06, 0.07, 0.04, gold, M)
end

build.PullRing = function()
	Ring("Ring", CFrame.new(), 0.5, 0.1, 14, BRASS, M)
	Ball("Tie", 0.16, v3(0, 0.52, 0), BRASS_DARK, M)
	-- the tassel hangs from the bottom of the ring
	Ball("Knot", 0.2, v3(0, -0.62, 0), MUSTARD_DARK, F)
	O("Tassel", v3(0.3, 0.5, 0.3), at(0, -0.9, 0), MUSTARD, F)
	Disc("Band", 0.22, 0.06, 0, -0.76, 0, BRICK, F)
end

build.Drape = function()
	P("Backing", v3(2.9, 3.7, 0.1), at(0, -2.0, -0.12), MUSTARD_DARK, F)
	for i = -2, 2 do
		local x = i * 0.56
		local tone = if i % 2 == 0 then MUSTARD else rgb(226, 166, 44)
		O("Fold", v3(0.8, 4.2, 0.44), at(x, -2.02, (i % 2) * -0.06), tone, F)
	end
	P("Heading", v3(3.0, 0.34, 0.4), at(0, -0.17, 0.02), MUSTARD_DARK, F)
	for i = -2, 2 do
		Face("Pleat", 0.14, 0.42, v3(i * 0.56, -0.17, 0.02), MUSTARD, F)
	end
end

build.LinenBasket = function()
	-- a round-ended wicker tub: woven bands that swell toward the rim, the back wall higher than the front
	O("Floor", v3(2.4, 0.2, 1.3), at(0, 0.1, 0), WICKER_DARK, W)
	O("Inside", v3(2.3, 0.1, 1.0), at(0, 0.2, -0.05), rgb(120, 82, 46), W)
	for i = 0, 3 do
		local w = 2.36 + i * 0.12
		O("Weave", v3(w, 0.3, 0.42), at(0, 0.16 + i * 0.24, 0.5), if i % 2 == 0 then WICKER else WICKER_DARK, W)
	end
	for i = 0, 6 do
		local w = 2.36 + math.min(i, 3) * 0.12
		O("Weave", v3(w, 0.32, 0.42), at(0, 0.16 + i * 0.27, -0.5), if i % 2 == 0 then WICKER_DARK else WICKER, W)
	end
	for _, sx in { -1, 1 } do
		O("End", v3(0.5, 1.0, 1.3), at(sx * 1.14, 0.52, 0), WICKER, W)
		Stick("Rim", v3(sx * 1.2, 1.0, 0.5), v3(sx * 1.24, 1.76, -0.5), 0.26, WICKER_DARK, W)
		Wedge("EndTop", v3(0.2, 0.74, 1.0), at(sx * 1.2, 1.36, 0) * CFrame.Angles(0, PI, 0), WICKER, W)
		-- a rope handle on each end
		Ring("Handle", CFrame.new(sx * 1.3, 1.12, 0) * CFrame.Angles(0, PI / 2, 0), 0.2, 0.08, 5, CREAM_OLD, F, 0, PI)
	end
	O("Rim", v3(2.8, 0.26, 0.44), at(0, 0.98, 0.5), WICKER_DARK, W)
	O("Rim", v3(2.8, 0.28, 0.44), at(0, 1.76, -0.5), WICKER_DARK, W)
	-- a cream sheet spilling over the back
	O("Linen", v3(1.1, 0.5, 0.2), at(-0.5, 1.6, -0.3) * CFrame.Angles(0, 0, rad(8)), CREAM, F)
end

---------------------------------------------------------------- socks
local SOCKS = { NAVY, BRICK, MUSTARD, SAGE_DARK }

local function sock(s: number, main: Color3, trim: Color3, stripes: { Color3 }?)
	O("Foot", v3(0.9, 0.38, 0.36) * s, at(-0.14 * s, 0.19 * s, 0), main, F)
	O("Leg", v3(0.46, 0.74, 0.38) * s, at(0.3 * s, 0.48 * s, 0) * CFrame.Angles(0, 0, rad(-8)), main, F)
	Ball("Heel", 0.36 * s, v3(0.36 * s, 0.19 * s, 0), trim, F)
	O("Toe", v3(0.34, 0.34, 0.38) * s, at(-0.44 * s, 0.18 * s, 0), trim, F)
	O("Cuff", v3(0.5, 0.2, 0.42) * s, at(0.33 * s, 0.8 * s, 0) * CFrame.Angles(0, 0, rad(-8)), trim, F)
	if stripes then
		for i, c in stripes do
			O("Stripe", v3(0.47, 0.1, 0.4) * s, at((0.3 + 0.01 * i) * s, (0.33 + i * 0.13) * s, 0) * CFrame.Angles(0, 0, rad(-8)), c, F)
		end
	else
		O("Stripe", v3(0.47, 0.09, 0.4) * s, at(0.31 * s, 0.64 * s, 0) * CFrame.Angles(0, 0, rad(-8)), trim, F)
	end
end

build.Sock = function(v)
	sock(1, SOCKS[v], CREAM)
end

build.TinySock = function()
	sock(0.56, ORANGE, INK, { INK, WHITE, INK })
end

---------------------------------------------------------------- the laser
build.LaserPen = function()
	Cyl("Body", 0.76, 0.16, at(-0.24, 0, 0), NAVY, M)
	Ball("Cap", 0.16, v3(0.14, 0, 0), BRASS, M)
	Cyl("Nose", 0.1, 0.12, at(-0.66, 0, 0), BRASS, M)
	Ball("Lens", 0.07, v3(-0.71, 0, 0), rgb(255, 40, 40), N)
	Ball("Button", 0.08, v3(-0.1, 0.07, 0), BRICK)
	P("Clip", v3(0.34, 0.04, 0.05), at(0.0, 0.0, 0.09), BRASS, M)
end

build.LaserDot = function()
	local halo = Ball("Halo", 0.35, v3(0, 0, 0), rgb(255, 90, 90), N)
	halo.Transparency = 0.55
	local dot = Ball("Dot", 0.22, v3(0, 0, 0), rgb(255, 30, 40), N)
	local l = Instance.new("PointLight")
	l.Color = rgb(255, 60, 60)
	l.Range = 3
	l.Brightness = 1.5
	l.Parent = dot
end

---------------------------------------------------------------- Biscuit, the ginger cat (awake)
local GINGER, GINGER_DARK, GINGER_PALE = rgb(234, 150, 66), rgb(196, 104, 40), rgb(252, 228, 196)
local NOSE = rgb(196, 110, 110)

-- the ellipsoids of the body and head (radii) so the eyes, stripes and legs sit on their surfaces
local BODY = v3(0.64, 0.35, 0.39)
local HEAD = v3(0.34, 0.31, 0.36)

type Pose = {
	body: CFrame, stretch: number, squash: number,
	head: CFrame, -- in body space
	legs: { { hip: Vector3, a: number, len: number, w: number? } }, -- front near, front far, back near, back far
	tail: { a0: number, curl: { number }, z: number? }, -- angles from +X toward +Y, model space
	eyes: number, -- 1 open, 0 shut, >1 wide
	tailFloor: boolean?,
}

local HIPS = { v3(-0.36, -0.1, 0.19), v3(-0.36, -0.1, -0.19), v3(0.36, -0.1, 0.19), v3(0.36, -0.1, -0.19) }

local function pose(state: string, t: number): Pose
	if state == "run" or state == "stand" then
		local w = if state == "stand" then 0 else t * 2 * PI * 3.2
		local s = math.sin(w)
		local bob = 0.06 * math.abs(math.cos(w))
		local sw = 0.8
		return {
			body = at(0.1, 0.66 + bob, 0) * CFrame.Angles(0, 0, 0.1 * s), stretch = 1.06 + 0.06 * s, squash = 1,
			head = at(-0.72, 0.28 + 0.03 * s, 0) * CFrame.Angles(0, rad(-24), rad(12)),
			legs = {
				{ hip = HIPS[1], a = -sw * s, len = 0.5 }, { hip = HIPS[2], a = -sw * math.sin(w - 0.5), len = 0.5 },
				{ hip = HIPS[3], a = sw * s, len = 0.5 }, { hip = HIPS[4], a = sw * math.sin(w - 0.5), len = 0.5 },
			},
			tail = if state == "stand"
				then { a0 = rad(72), curl = { rad(12), rad(18), rad(24), rad(30) } }
				else { a0 = rad(14), curl = {
					rad(10) * math.sin(w - 0.6), rad(16) * math.sin(w - 1.4), rad(20) * math.sin(w - 2.2), rad(22) * math.sin(w - 3.0),
				} },
			eyes = 1.1,
		}
	elseif state == "leap" then
		local k = 0.04 * math.sin(t * 9)
		return {
			body = at(0.05, 0.78, 0) * CFrame.Angles(0, 0, -0.32), stretch = 1.3 + k, squash = 0.88,
			head = at(-0.8, 0.22, 0) * CFrame.Angles(0, rad(-16), rad(-6)),
			legs = {
				{ hip = HIPS[1], a = -1.35, len = 0.6 }, { hip = HIPS[2], a = -1.15, len = 0.6 },
				{ hip = HIPS[3], a = 1.3, len = 0.62 }, { hip = HIPS[4], a = 1.1, len = 0.62 },
			},
			tail = { a0 = rad(-14), curl = { rad(4), rad(6), rad(8) + k, rad(10) + k } },
			eyes = 1.35,
		}
	elseif state == "nap" then
		local b = 1 + 0.035 * math.sin(t * 2.2)
		return {
			body = at(0.12, 0.38, 0), stretch = 1.02, squash = 0.86 * b,
			head = at(-0.64, 0.02, 0.08) * CFrame.Angles(rad(8), rad(-22), rad(-16)),
			legs = {
				{ hip = v3(-0.5, -0.12, 0.2), a = -PI / 2, len = 0.2 }, { hip = v3(-0.5, -0.12, -0.2), a = -PI / 2, len = 0.2 },
				{ hip = v3(0.3, -0.05, 0.24), a = 0, len = 0.06 }, { hip = v3(0.3, -0.05, -0.24), a = 0, len = 0.06 },
			},
			tail = { a0 = rad(190), curl = { rad(-6), rad(-8), rad(-10), rad(-12) }, z = 0.42 },
			tailFloor = true,
			eyes = 0,
		}
	end
	-- sit (and stare): the body tips up, the front legs stand straight, the haunches fold, the tail wraps round the paws
	local stare = state == "stare"
	local flick = if stare then 0 else rad(30) * math.max(0, math.sin(t * 1.7)) ^ 6
	local up = rad(60)
	return {
		body = at(0.3, 0.76, 0) * CFrame.Angles(0, 0, -up), stretch = 0.96, squash = 1.1,
		head = if stare
			then at(-0.68, 0.1, 0) * CFrame.Angles(0, 0, up + rad(8)) * CFrame.Angles(0, rad(128), 0) * CFrame.Angles(0, 0, rad(-30))
			else at(-0.68, 0.1, 0) * CFrame.Angles(0, 0, up) * CFrame.Angles(0, rad(-28), 0),
		legs = {
			{ hip = v3(-0.36, -0.1, 0.17), a = up, len = 0.9 }, { hip = v3(-0.36, -0.1, -0.17), a = up, len = 0.9 },
			{ hip = v3(0.36, -0.1, 0.26), a = rad(12), len = 0.42, w = 0.44 }, { hip = v3(0.36, -0.1, -0.26), a = rad(12), len = 0.42, w = 0.44 },
		},
		tail = { a0 = rad(196), curl = { rad(-12), rad(-14), rad(-10), rad(24) + flick }, z = 0.36 },
		tailFloor = true,
		eyes = if stare then 1.25 else 0.8,
	}
end

-- mirror a model-space CFrame in X (dir = 1: the cat faces right)
local function mirror(cf: CFrame): CFrame
	local x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 = cf:GetComponents()
	return CFrame.new(-x, y, z, r00, -r01, -r02, -r10, r11, r12, -r20, r21, r22)
end

-- a point on an ellipsoid (radii r) toward direction d
local function onSurface(r: Vector3, d: Vector3): Vector3
	local u = d.Unit
	local k = 1 / math.sqrt((u.X / r.X) ^ 2 + (u.Y / r.Y) ^ 2 + (u.Z / r.Z) ^ 2)
	return u * k
end

-- every part of the cat in model space (facing -X), with the sizes that change
local function catFrames(state: string, t: number): ({ [string]: CFrame }, { [string]: Vector3 })
	local p = pose(state, t)
	local out: { [string]: CFrame } = {}
	local size: { [string]: Vector3 } = {}
	local body = p.body
	local bs = v3(BODY.X * 2 * p.stretch, BODY.Y * 2 * p.squash, BODY.Z * 2 * (2 - p.squash) ^ 0.5)
	out.Body = body
	size.Body = bs
	out.Chest = body * at(-0.44 * p.stretch, -0.06, 0.08)
	for i, x in { -0.05, 0.18, 0.4 } do
		local k = math.sqrt(math.max(0.05, 1 - (x / BODY.X) ^ 2))
		out["Stripe" .. i] = body * at(x * p.stretch, 0.02, 0)
		size["Stripe" .. i] = v3(0.1, bs.Y * k + 0.03, bs.Z * k + 0.03)
	end
	-- the head and everything on it
	local head = body * p.head
	out.Head = head
	out.Muzzle = head * CFrame.new(onSurface(HEAD, v3(-1, -0.45, 0.35)) * 0.78)
	out.Nose = head * CFrame.new(onSurface(HEAD, v3(-1, -0.12, 0.4)) * 1.02)
	local eo = math.clamp(p.eyes, 0, 1.4)
	for i, sz in { 1, -1 } do
		local d = v3(-0.78, 0.25, 0.46 * sz + 0.16)
		local e = head * CFrame.lookAt(onSurface(HEAD, d) * 0.99, onSurface(HEAD, d) * 2)
		out["Eye" .. i] = e
		size["Eye" .. i] = if eo < 0.05 then v3(0.16, 0.05, 0.06) else v3(0.11 * (0.8 + eo * 0.2), 0.15 * eo, 0.07)
		out["Ear" .. i] = head * at(0.04, 0.2, 0.17 * sz) * CFrame.Angles(0, rad(-20 * sz), 0)
	end
	-- the legs swing about the hips, the paws at their ends
	local names = { "LegFN", "LegFF", "LegBN", "LegBF" }
	local paws = { "PawFN", "PawFF", "PawBN", "PawBF" }
	for i, l in p.legs do
		local hip = body * CFrame.new(l.hip.X * p.stretch, l.hip.Y, l.hip.Z) * CFrame.Angles(0, 0, l.a)
		out[names[i]] = hip * at(0, -l.len / 2, 0)
		local w = l.w or 0.26
		size[names[i]] = v3(w, l.len + 0.16, math.min(w, 0.34))
		out[paws[i]] = hip * at(-0.03, -l.len, 0)
	end
	-- the tail: a chain of balls from the rump
	local root = (body * CFrame.new(BODY.X * 0.88 * p.stretch, 0.06, 0)).Position
	if p.tailFloor then
		root = Vector3.new(root.X, math.min(root.Y, 0.3), root.Z)
	end
	local a = p.tail.a0
	local pos = root
	local step = 0.16
	for i = 1, 5 do
		local z = 0
		if p.tail.z then
			z = (p.tail.z :: number) * math.sin((i / 5) * PI / 2)
		end
		out["Tail" .. i] = CFrame.new(pos.X, pos.Y, z)
		if p.tailFloor then
			out["Tail" .. i] = CFrame.new(pos.X, math.max(pos.Y, 0.08), z)
		end
		if i < 5 then
			a += p.tail.curl[i]
			pos += v3(math.cos(a), math.sin(a), 0) * step
		end
	end
	return out, size
end

local CAT_SHAPES: { { name: string, size: Vector3, color: Color3, oval: boolean } } = {
	{ name = "Body", size = BODY * 2, color = GINGER, oval = true },
	{ name = "Chest", size = v3(0.5, 0.52, 0.62), color = GINGER_PALE, oval = true },
	{ name = "Stripe1", size = v3(0.1, 0.7, 0.8), color = GINGER_DARK, oval = true },
	{ name = "Stripe2", size = v3(0.1, 0.7, 0.8), color = GINGER_DARK, oval = true },
	{ name = "Stripe3", size = v3(0.1, 0.7, 0.8), color = GINGER_DARK, oval = true },
	{ name = "Head", size = HEAD * 2, color = GINGER, oval = true },
	{ name = "Muzzle", size = v3(0.3, 0.24, 0.34), color = GINGER_PALE, oval = true },
	{ name = "Nose", size = v3(0.1, 0.08, 0.1), color = NOSE, oval = true },
	{ name = "Eye1", size = v3(0.11, 0.15, 0.07), color = INK, oval = true },
	{ name = "Eye2", size = v3(0.11, 0.15, 0.07), color = INK, oval = true },
	{ name = "LegFN", size = v3(0.26, 0.6, 0.26), color = GINGER, oval = true },
	{ name = "LegFF", size = v3(0.26, 0.6, 0.26), color = GINGER_DARK, oval = true },
	{ name = "LegBN", size = v3(0.26, 0.6, 0.26), color = GINGER, oval = true },
	{ name = "LegBF", size = v3(0.26, 0.6, 0.26), color = GINGER_DARK, oval = true },
	{ name = "PawFN", size = v3(0.26, 0.2, 0.24), color = GINGER_PALE, oval = true },
	{ name = "PawFF", size = v3(0.26, 0.2, 0.24), color = GINGER_PALE, oval = true },
	{ name = "PawBN", size = v3(0.28, 0.2, 0.24), color = GINGER_PALE, oval = true },
	{ name = "PawBF", size = v3(0.28, 0.2, 0.24), color = GINGER_PALE, oval = true },
	{ name = "Tail1", size = Vector3.one * 0.21, color = GINGER, oval = false },
	{ name = "Tail2", size = Vector3.one * 0.2, color = GINGER, oval = false },
	{ name = "Tail3", size = Vector3.one * 0.19, color = GINGER_DARK, oval = false },
	{ name = "Tail4", size = Vector3.one * 0.18, color = GINGER, oval = false },
	{ name = "Tail5", size = Vector3.one * 0.17, color = GINGER_DARK, oval = false },
}

local function setCat(model: Model, state: string, t: number, dir: number)
	local frames, sizes = catFrames(state, t)
	local pv = model:GetPivot()
	for _, c in model:GetChildren() do
		if c:IsA("BasePart") then
			local cf = frames[c.Name]
			if cf then
				c.CFrame = pv * (if dir > 0 then mirror(cf) else cf)
				local s = sizes[c.Name]
				if s then
					c.Size = s
				end
			end
		end
	end
	-- the ears are wedges: their own frames keep the point up
	for i = 1, 2 do
		local e = model:FindFirstChild("Ear" .. i)
		if e and e:IsA("BasePart") then
			local cf = frames["Ear" .. i] * CFrame.fromMatrix(v3(0.02, 0.1, 0), v3(0, 0, -1), v3(0, 1, 0), v3(1, 0, 0))
			e.CFrame = pv * (if dir > 0 then mirror(cf) else cf)
		end
	end
end

build.Biscuit = function()
	for _, s in CAT_SHAPES do
		if s.oval then
			O(s.name, s.size, CFrame.new(), s.color, F)
		else
			P(s.name, s.size, CFrame.new(), s.color, F, BALL)
		end
	end
	for i = 1, 2 do
		local e = Wedge("Ear" .. i, v3(0.08, 0.22, 0.2), CFrame.new(), GINGER_DARK, F)
		e.Name = "Ear" .. i
	end
end

---------------------------------------------------------------- the toy box and the toys
build.ToyBox = function()
	-- a painted chest: sage, a mustard band, a folk flower; the left end is low, with a little ramp up to it
	local PAINT, BAND = SAGE, MUSTARD
	P("Floor", v3(2.1, 0.14, 1.3), at(0.45, 0.07, 0), SAGE_DARK, W)
	P("Back", v3(2.1, 1.5, 0.14), at(0.45, 0.75, -0.6), PAINT, W)
	P("Front", v3(2.1, 0.95, 0.14), at(0.45, 0.475, 0.6), PAINT, W)
	P("End", v3(0.14, 0.95, 1.34), at(1.43, 0.475, 0), PAINT, W)
	Wedge("End", v3(0.14, 0.55, 1.34), at(1.43, 1.225, 0) * CFrame.Angles(0, PI, 0), PAINT, W)
	P("Low", v3(0.14, 0.38, 1.34), at(-0.55, 0.19, 0), PAINT, W)
	for _, x in { -0.58, 1.46 } do
		Stick("Post", v3(x, 0.04, 0.62), v3(x, if x > 0 then 0.98 else 0.42, 0.62), 0.2, HONEY, W)
		Ball("Cap", 0.24, v3(x, if x > 0 then 1.0 else 0.44, 0.62), HONEY, W)
	end
	-- the lid thrown right back on its hinge
	local hinge = at(0.45, 1.5, -0.66) * CFrame.Angles(rad(-150), 0, 0)
	P("Lid", v3(2.2, 0.14, 1.3), hinge * at(0, -0.07, 0.65), SAGE_DARK, W)
	P("LidBand", v3(2.22, 0.16, 0.16), hinge * at(0, -0.07, 1.2), BAND, W)
	Cyl("Rim", 2.2, 0.16, at(0.45, 0.95, 0.62), BAND, W)
	P("Band", v3(2.12, 0.14, 0.18), at(0.45, 0.16, 0.6), BAND, W)
	-- the flower: a mustard heart, cream petals, two leaves
	for i = 0, 4 do
		local a = i / 5 * 2 * PI + PI / 2
		Face("Petal", 0.2, 0.04, v3(0.45 + math.cos(a) * 0.15, 0.52 + math.sin(a) * 0.15, 0.68), CREAM)
	end
	Face("Heart", 0.16, 0.06, v3(0.45, 0.52, 0.69), BRICK)
	for _, sx in { -1, 1 } do
		O("Leaf", v3(0.26, 0.1, 0.04), at(0.45 + sx * 0.33, 0.44, 0.68) * CFrame.Angles(0, 0, rad(sx * 25)), SAGE_DARK)
	end
	Wedge("Ramp", v3(1.2, 0.4, 0.92), at(-1.05, 0.2, 0) * CFrame.Angles(0, -PI / 2, 0), HONEY, W)
end

local WOOLS: { [number]: Color3 } = { [1] = BRICK, [4] = rgb(110, 160, 190) }

local function wool(c: Color3)
	Ball("Wool", 0.86, v3(0, 0.48, 0), c, F)
	local dark = c:Lerp(INK, 0.22)
	for i, a in { 20, -35, 80 } do
		Cyl("Strand" .. i, 0.06, 0.88, at(0, 0.48, 0) * CFrame.Angles(rad(a), rad(a * 1.6), rad(60 + i * 30)), dark, F)
	end
	Stick("End", v3(0.26, 0.06, 0.28), v3(0.5, 0.04, 0.32), 0.06, c, F)
	Stick("End", v3(0.5, 0.04, 0.32), v3(0.56, 0.04, 0.1), 0.06, c, F)
end

build.Toy = function(v)
	if v == 1 or v == 4 then
		wool(WOOLS[v])
	elseif v == 2 then
		P("Cover", v3(1.0, 0.06, 0.76), at(0, 0.03, 0), NAVY)
		P("Pages", v3(0.94, 0.2, 0.7), at(0.02, 0.16, 0), CREAM)
		P("Cover", v3(1.0, 0.06, 0.76), at(0, 0.29, 0), NAVY)
		Cyl("Spine", 0.76, 0.32, at(-0.48, 0.16, 0) * FACE, NAVY)
		P("Title", v3(0.44, 0.02, 0.12), at(0.06, 0.33, 0.12), BRASS, M)
	else
		P("Plank", v3(0.9, 0.08, 0.46), at(0, 0.32, 0), WOOD_DARK, W)
		for _, x in { -0.28, 0.28 } do
			for _, z in { -0.25, 0.25 } do
				Face("Wheel", 0.3, 0.07, v3(x, 0.15, z), BRICK, W)
			end
		end
		O("Body", v3(0.74, 0.44, 0.42), at(0.06, 0.56, 0), MUSTARD, W)
		O("Wing", v3(0.36, 0.2, 0.08), at(0.12, 0.6, 0.2) * CFrame.Angles(0, 0, rad(-14)), HONEY, W)
		Ball("Head", 0.34, v3(-0.26, 0.82, 0), MUSTARD, W)
		O("Beak", v3(0.2, 0.08, 0.14), at(-0.45, 0.8, 0), ORANGE, W)
		Ball("Eye", 0.06, v3(-0.32, 0.88, 0.15), INK)
	end
end

build.Photo = function()
	local SKY = rgb(150, 196, 222)
	P("Frame", v3(0.8, 0.9, 0.08), at(0, 0.45, 0), BRASS, M)
	P("Mount", v3(0.64, 0.74, 0.02), at(0, 0.45, 0.045), CREAM)
	P("Picture", v3(0.52, 0.62, 0.02), at(0, 0.45, 0.055), SKY)
	P("Sea", v3(0.52, 0.18, 0.02), at(0, 0.23, 0.06), rgb(84, 136, 170))
	-- Mortimer's bobble hat (left) and a little puffin (right), side by side
	O("Hat", v3(0.24, 0.2, 0.02), at(-0.12, 0.44, 0.07), MUSTARD)
	P("HatBand", v3(0.24, 0.05, 0.02), at(-0.12, 0.37, 0.075), NAVY)
	Ball("Bobble", 0.08, v3(-0.12, 0.56, 0.07), MUSTARD)
	O("Puffin", v3(0.15, 0.22, 0.02), at(0.12, 0.42, 0.07), INK)
	O("Cheek", v3(0.08, 0.08, 0.02), at(0.1, 0.48, 0.078), WHITE)
	O("Beak", v3(0.07, 0.05, 0.02), at(0.04, 0.47, 0.078), ORANGE)
	P("Strut", v3(0.1, 0.8, 0.06), at(0, 0.4, -0.16) * CFrame.Angles(rad(-18), 0, 0), WOOD_DARK, W)
end

---------------------------------------------------------------- the ride
build.Castors = function()
	for _, x in { -2, 2 } do
		for _, z in { -1.8, 1.8 } do
			Face("Wheel", 0.3, 0.16, v3(x, 0.15, z), BRASS_DARK, M)
			P("Fork", v3(0.08, 0.26, 0.26), at(x, 0.3, z), BRASS, M)
			Disc("Cup", 0.5, 0.1, x, 0.4, z, BRASS, M)
		end
	end
end

build.Blower = function()
	Cyl("Grip", 0.5, 0.2, at(0, 0, 0), INK)
	for _, x in { -0.22, 0.22 } do
		Stick("Post", v3(x, 0, 0), v3(x * 1.1, -0.32, 0), 0.12, BRICK_DARK)
	end
	O("Body", v3(0.96, 0.82, 0.78), at(0.16, -0.6, 0), BRICK)
	Cyl("Band", 0.14, 0.84, at(0.1, -0.6, 0), MUSTARD)
	Face("Intake", 0.44, 0.08, v3(0.2, -0.6, 0.38), CREAM)
	Face("Grille", 0.3, 0.1, v3(0.2, -0.6, 0.38), BRICK_DARK)
	Cyl("Tube", 1.0, 0.32, at(-0.78, -0.62, 0), BRICK)
	Cyl("Nozzle", 0.2, 0.4, at(-1.35, -0.62, 0), MUSTARD)
	Ball("Pull", 0.14, v3(0.66, -0.42, 0), BRASS, M)
end

build.Chalk = function()
	local rng = Random.new(9)
	local n = 22
	for i = 0, n - 1 do
		local a0, a1 = i / n * 2 * PI, (i + 1.15) / n * 2 * PI
		local r0, r1 = 1.88 + rng:NextNumber(-0.04, 0.04), 1.88 + rng:NextNumber(-0.04, 0.04)
		local a = v3(math.cos(a0) * r0, 0.025, math.sin(a0) * r0)
		local b = v3(math.cos(a1) * r1, 0.025, math.sin(a1) * r1)
		local d = b - a
		P("Chalk", v3(0.18, 0.05, d.Magnitude), CFrame.lookAt((a + b) / 2, b), WHITE, Enum.Material.Sand, nil, 0.12)
	end
end

build.Scuttle = function()
	local COPPER, COPPER_DARK = rgb(202, 118, 70), rgb(150, 80, 48)
	Disc("Foot", 1.0, 0.12, 0, 0, 0, BRASS_DARK, M)
	Disc("Body", 1.16, 0.86, 0, 0.1, 0, COPPER, M)
	Disc("Band", 1.2, 0.1, 0, 0.3, 0, BRASS, M)
	Disc("Lip", 1.24, 0.1, 0, 0.92, 0, BRASS, M)
	Disc("Inside", 1.04, 0.04, 0, 0.99, 0, COPPER_DARK, M)
	local rng = Random.new(4)
	for i, p in { v3(-0.26, 1.08, 0.12), v3(0.16, 1.12, 0.16), v3(0.0, 1.2, -0.12), v3(0.32, 1.04, -0.16), v3(-0.18, 1.06, -0.22), v3(0.05, 1.04, 0.32) } do
		Ball("Coal", 0.32 + rng:NextNumber(0, 0.12), p, if i % 3 == 0 then rgb(64, 60, 66) else rgb(36, 34, 40))
	end
	-- the bail handle, brass knobs at the sides
	Ring("Handle", CFrame.new(0, 0.95, 0), 0.62, 0.08, 8, BRASS, M, 0.08, PI - 0.08)
	for _, sx in { -1, 1 } do
		Ball("Lug", 0.16, v3(sx * 0.66, 0.95, 0), BRASS_DARK, M)
	end
end

---------------------------------------------------------------- the bunting
build.Loop = function()
	Ring("Loop", CFrame.new(), 0.24, 0.06, 8, CREAM_OLD, F)
	Stick("Tail", v3(0.12, -0.2, 0), v3(0.2, -0.32, 0), 0.05, CREAM_OLD, F)
	Tri("Flag", v3(0.18, -0.29, 0), 0.16, -0.06, 0.03, BRICK, F)
end

build.Nail = function()
	Face("Plate", 0.3, 0.05, v3(0, 0, 0.025), BRASS_DARK, M)
	Stick("Stem", v3(0, 0, 0.04), v3(0, -0.02, 0.2), 0.07, BRASS, M)
	Stick("Lift", v3(0, -0.02, 0.2), v3(0, 0.09, 0.24), 0.06, BRASS, M)
	Ball("Knob", 0.08, v3(0, 0.1, 0.24), BRASS, M)
end

local FLAGS = { SAGE, MUSTARD, BRICK, NAVY, rgb(214, 204, 178) }

build.Flag = function(v)
	local c = FLAGS[v]
	for _, sx in { -1, 1 } do
		Tri("Cloth", v3(0, -0.05, 0), sx * 0.4, -0.85, 0.05, c, F)
	end
	Cyl("Hem", 0.84, 0.08, at(0, -0.04, 0), if v == 5 then rgb(200, 190, 166) else CREAM_OLD, F)
	P("Label", v3(0.56, 0.5, 0.02), at(0, -0.32, 0.03), CREAM, nil, nil, 1)
	if v == 5 then
		-- the faded extra flag: a tiny puffin, no letter
		O("Puffin", v3(0.18, 0.24, 0.04), at(0, -0.3, 0.03), rgb(96, 96, 104), F)
		O("Belly", v3(0.1, 0.14, 0.04), at(0.02, -0.33, 0.04), rgb(236, 232, 220), F)
		O("Beak", v3(0.08, 0.06, 0.04), at(-0.1, -0.23, 0.04), rgb(222, 158, 110), F)
	end
end

---------------------------------------------------------------- the washing line
build.Hamper = function()
	Face("Wheel", 0.38, 0.1, v3(0, 0, 0), BRASS, M)
	Face("Hub", 0.14, 0.14, v3(0, 0, 0), BRASS_DARK, M)
	Stick("Hook", v3(0, 0, 0.08), v3(0, -0.32, 0.08), 0.06, BRASS_DARK, M)
	Ring("Handle", CFrame.new(0, -0.58, 0), 0.34, 0.09, 6, WICKER_DARK, W, 0.2, PI - 0.2)
	P("Body", v3(1.9, 0.62, 1.0), at(0, -0.93, 0), WICKER, W)
	Cyl("Rim", 1.92, 0.14, at(0, -0.62, 0.48), WICKER_DARK, W)
	for i = -3, 3 do
		P("Weave", v3(0.1, 0.5, 0.02), at(i * 0.26, -0.92, 0.5), WICKER_DARK, W)
	end
	P("Base", v3(1.9, 0.08, 1.0), at(0, -1.24, 0), WICKER_DARK, W)
	-- the gingham cloth and two sandwiches poking out under the open lids
	O("Cloth", v3(1.5, 0.22, 0.8), at(0, -0.6, 0), BRICK, F)
	for i, x in { -0.42, 0.3 } do
		Tri("Sandwich", v3(x, -0.66, 0.08), 0.36 * (if i == 1 then 1 else -1), 0.32, 0.22, CREAM, nil, CFrame.Angles(0, 0, rad(i * 8 - 12)))
		P("Lettuce", v3(0.34, 0.05, 0.24), at(x + 0.16 * (if i == 1 then 1 else -1), -0.6, 0.08), rgb(120, 180, 80))
	end
	for _, sx in { -1, 1 } do
		local hinge = at(sx * 0.47, -0.62, -0.5) * CFrame.Angles(rad(-62), 0, 0)
		P("Lid", v3(0.92, 0.08, 0.72), hinge * at(0, 0.04, 0.36), WICKER_DARK, W)
	end
end

---------------------------------------------------------------- tea
build.Tray = function()
	local T = HONEY
	P("Board", v3(3.0, 0.15, 1.6), at(0, -0.075, 0), T, W)
	for _, sx in { -1, 1 } do
		Disc("End", 1.6, 0.15, sx * 1.5, -0.15, 0, T, W)
		Ring("Rim", CFrame.new(sx * 1.5, 0.09, 0) * CFrame.Angles(PI / 2, 0, 0), 0.76, 0.12, 6, BRASS, M,
			if sx > 0 then -PI / 2 else PI / 2, if sx > 0 then PI / 2 else 3 * PI / 2)
	end
	for _, sz in { -1, 1 } do
		Cyl("Rim", 3.0, 0.12, at(0, 0.09, sz * 0.76), BRASS, M)
	end
	P("Inlay", v3(2.6, 0.02, 1.0), at(0, 0.0, 0), HONEY_DARK, W)
end

build.Cup = function(v)
	local old = v == 2
	local china = if old then rgb(232, 222, 196) else CREAM
	Disc("Foot", 0.32, 0.07, 0, 0, 0, china)
	-- a round bowl from thin slices, widest at the lip
	local rings = if old then { { 0.42, 0.06, 0.14 }, { 0.5, 0.2, 0.14 }, { 0.56, 0.34, 0.12 }, { 0.6, 0.46, 0.12 } }
		else { { 0.38, 0.06, 0.1 }, { 0.46, 0.16, 0.1 }, { 0.53, 0.26, 0.1 }, { 0.58, 0.36, 0.1 }, { 0.61, 0.46, 0.12 } }
	for i, r in rings do
		Disc("Bowl", r[1], r[3], 0, r[2], 0, if not old and i == 4 then NAVY else china)
	end
	Disc("Rim", 0.64, 0.05, 0, 0.58, 0, if old then rgb(200, 170, 110) else BRASS, if old then nil else M)
	O("Handle", v3(0.2, 0.26, 0.07), at(0.33, 0.38, 0), china)
	if old then
		Disc("Inside", 0.56, 0.02, 0, 0.6, 0, rgb(196, 184, 156))
		P("Chip", v3(0.12, 0.08, 0.06), at(-0.14, 0.6, 0.26) * CFrame.Angles(0, rad(-30), rad(20)), rgb(170, 160, 136))
		O("Puffin", v3(0.14, 0.18, 0.04), at(0.02, 0.36, 0.28), rgb(70, 70, 80))
		O("Beak", v3(0.08, 0.06, 0.04), at(-0.06, 0.41, 0.285), rgb(222, 140, 90))
	else
		Disc("Tea", 0.56, 0.03, 0, 0.56, 0, rgb(150, 92, 48))
	end
end

build.Engine = function()
	local RED = BRICK
	-- the wagon behind (-X), the engine heading +X
	P("Chassis", v3(2.9, 0.14, 0.72), at(0, 0.32, 0), WOOD_DARK, W)
	P("Wagon", v3(1.1, 0.5, 0.9), at(-0.86, 0.64, 0), NAVY, W)
	P("WagonRim", v3(1.16, 0.08, 0.96), at(-0.86, 0.9, 0), CREAM, W)
	P("Load", v3(0.9, 0.04, 0.7), at(-0.86, 0.87, 0), HONEY_DARK, W)
	P("Coupling", v3(0.3, 0.08, 0.08), at(-0.18, 0.4, 0), BRASS, M)
	Cyl("Boiler", 0.9, 0.62, at(0.88, 0.72, 0), RED, W)
	Cyl("Band", 0.08, 0.66, at(0.78, 0.72, 0), BRASS, M)
	Cyl("Smokebox", 0.12, 0.66, at(1.36, 0.72, 0), INK, W)
	Stick("Funnel", v3(1.12, 0.98, 0), v3(1.12, 1.4, 0), 0.2, INK, W)
	Disc("FunnelCap", 0.3, 0.08, 1.12, 1.38, 0, BRASS, M)
	Ball("Dome", 0.26, v3(0.74, 1.04, 0), BRASS, M)
	P("Cab", v3(0.5, 0.86, 0.86), at(0.2, 0.82, 0), RED, W)
	P("Window", v3(0.28, 0.26, 0.88), at(0.2, 1.0, 0), CREAM, W)
	P("Roof", v3(0.68, 0.1, 1.0), at(0.2, 1.3, 0), NAVY, W)
	Face("Key", 0.3, 0.06, v3(0.56, 0.72, 0.34), BRASS, M)
	Ball("Lamp", 0.14, v3(1.42, 0.98, 0), MUSTARD)
	for _, x in { -1.2, -0.52, 0.35, 1.05 } do
		for _, sz in { -1, 1 } do
			Face("Wheel", 0.42, 0.1, v3(x, 0.21, sz * 0.4), if x > 0 then RED else CREAM, W)
		end
		Face("Hub", 0.14, 0.12, v3(x, 0.21, 0.42), BRASS, M)
	end
	Ball("Buffer", 0.12, v3(1.44, 0.4, 0), BRASS, M)
end

---------------------------------------------------------------- Yuzu's nap
build.Beanbag = function()
	local FUR, MUZZLE, DARK = rgb(150, 100, 62), rgb(196, 146, 100), rgb(98, 62, 40)
	local TEAL, CHECK = rgb(48, 170, 162), rgb(150, 196, 170)
	O("Bag", v3(3.6, 1.5, 2.4), at(0, 0.72, 0), MUSTARD, F)
	O("Dent", v3(2.9, 0.6, 1.9), at(0, 1.3, 0), MUSTARD_DARK, F)
	O("Seam", v3(3.64, 0.14, 2.44), at(0, 0.5, 0), HONEY_DARK, F)
	-- Yuzu curled up asleep in her pyjamas: teal and white top (the Belly breathes), sage trousers, face to us
	O("Belly", v3(1.9, 1.02, 1.34), at(0.2, 1.74, 0), TEAL, F)
	for i, x in { -0.35, 0.2, 0.75 } do
		local k = math.sqrt(1 - ((x - 0.2) / 0.95) ^ 2)
		O("Stripe" .. i, v3(0.14, 1.02 * k + 0.02, 1.34 * k + 0.02), at(x, 1.74, 0), WHITE, F)
	end
	O("Belt", v3(0.12, 0.96, 1.28), at(0.95, 1.7, 0), rgb(240, 200, 50), F)
	O("Trousers", v3(1.0, 0.86, 1.16), at(1.14, 1.6, 0.05), CHECK, F)
	O("Sock", v3(0.34, 0.26, 0.32), at(0.78, 1.36, 0.62), CREAM, F)
	O("Head", v3(0.96, 0.86, 0.92), at(-0.92, 1.82, 0.14) * CFrame.Angles(0, 0, rad(-10)), FUR, F)
	O("Muzzle", v3(0.66, 0.58, 0.74), at(-1.34, 1.66, 0.24) * CFrame.Angles(0, 0, rad(-14)), MUZZLE, F)
	O("Nose", v3(0.1, 0.16, 0.44), at(-1.66, 1.7, 0.24), DARK, F)
	O("Ear", v3(0.24, 0.22, 0.14), at(-0.6, 2.18, 0.5), DARK, F)
	-- sleepy: heavy brows over shut eyes
	O("Brow", v3(0.34, 0.1, 0.1), at(-1.06, 2.0, 0.52) * CFrame.Angles(0, rad(-30), rad(-6)), DARK, F)
	P("Eye", v3(0.2, 0.05, 0.05), at(-1.08, 1.92, 0.56) * CFrame.Angles(0, rad(-30), rad(8)), DARK)
	O("Paw", v3(0.36, 0.22, 0.3), at(-1.02, 1.3, 0.58), DARK, F)
	Ball("Citrus", 0.42, v3(-0.86, 2.38, 0.2), rgb(246, 204, 48), F)
	O("Leaf", v3(0.26, 0.08, 0.14), at(-0.74, 2.6, 0.2) * CFrame.Angles(0, 0, rad(30)), rgb(86, 140, 60), F)
end

build.Mat = function()
	local TOP, PIPE = MUSTARD, BRICK
	Disc("Cushion", 3.8, 0.3, 0, 0, 0, TOP, F)
	Disc("Piping", 4.0, 0.12, 0, 0.1, 0, PIPE, F)
	O("Puff", v3(3.6, 0.2, 3.6), at(0, 0.3, 0), TOP, F)
	Disc("Ring", 2.2, 0.03, 0, 0.36, 0, rgb(224, 160, 36), F)
	Ball("Button", 0.2, v3(0, 0.4, 0), PIPE, F)
end

---------------------------------------------------------------- Dolores's present
build.Gift = function()
	local BOX, RIB = NAVY, MUSTARD
	Ring("Eye", CFrame.new(0, -0.16, 0), 0.13, 0.07, 6, rgb(176, 148, 104), F)
	-- the bow
	for _, sx in { -1, 1 } do
		O("Loop", v3(0.8, 0.44, 0.3), at(sx * 0.45, -0.52, 0) * CFrame.Angles(0, 0, rad(sx * 20)), RIB, F)
		O("Tail", v3(0.18, 0.5, 0.08), at(sx * 0.24, -0.78, 0.18) * CFrame.Angles(0, 0, rad(sx * 25)), MUSTARD_DARK, F)
	end
	Ball("Knot", 0.3, v3(0, -0.52, 0.02), MUSTARD_DARK, F)
	P("Box", v3(1.6, 1.36, 1.5), at(0, -1.52, 0), BOX)
	P("Lid", v3(1.72, 0.34, 1.62), at(0, -0.84, 0), BOX)
	P("Ribbon", v3(0.24, 1.72, 1.66), at(0, -1.34, 0), RIB, F)
	P("Ribbon", v3(1.74, 0.24, 1.55), at(0, -1.55, 0), RIB, F)
	for i, p in { v3(-0.5, -1.2, 0.76), v3(0.52, -1.9, 0.76), v3(-0.46, -1.95, 0.76), v3(0.48, -1.18, 0.76) } do
		Face("Spot" .. i, 0.22, 0.02, p, CREAM)
	end
end

build.Candlestick = function()
	Disc("Base", 0.8, 0.1, 0, 0, 0, BRASS, M)
	O("Foot", v3(0.6, 0.4, 0.6), at(0, 0.18, 0), BRASS, M)
	Disc("Stem", 0.18, 1.9, 0, 0.3, 0, BRASS, M)
	Ball("Knop", 0.34, v3(0, 0.9, 0), BRASS_DARK, M)
	Ball("Knop", 0.28, v3(0, 1.7, 0), BRASS_DARK, M)
	Disc("Pan", 0.6, 0.08, 0, 2.18, 0, BRASS, M)
	Disc("Candle", 0.26, 0.92, 0, 2.24, 0, CREAM)
	O("Drip", v3(0.1, 0.24, 0.06), at(0.06, 3.0, 0.12), CREAM_OLD)
	Disc("Wick", 0.05, 0.08, 0, 3.16, 0, INK)
	local flame = O("Flame", v3(0.18, 0.38, 0.18), at(0, 3.41, 0), rgb(255, 186, 70), N)
	local l = Instance.new("PointLight")
	l.Color = rgb(255, 180, 100)
	l.Range = 8
	l.Brightness = 1.2
	l.Parent = flame
end

---------------------------------------------------------------- Bartleby's crown, under the sofa
build.Sofa = function()
	local VELVET, VELVET_DARK = rgb(176, 84, 72), rgb(132, 58, 52)
	for _, x in { -3.0, 3.0 } do
		for _, z in { -0.9, 0.9 } do
			Stick("Leg", v3(x, 0.12, z), v3(x, 1.5, z), 0.2, WOOD_DARK, W)
			Ball("Toe", 0.26, v3(x, 0.13, z), BRASS, M)
		end
	end
	P("Frame", v3(6.3, 0.4, 2.2), at(0, 1.7, 0), VELVET_DARK, F)
	for i = -1, 1 do
		O("Seat", v3(2.2, 0.6, 2.2), at(i * 1.94, 2.12, 0.08), VELVET, F)
		O("Pillow", v3(2.1, 1.35, 0.7), at(i * 1.94, 2.64, -0.72) * CFrame.Angles(rad(-8), 0, 0), VELVET, F)
	end
	P("Back", v3(6.2, 1.5, 0.4), at(0, 2.6, -0.98), VELVET_DARK, F)
	Cyl("Crest", 6.2, 0.5, at(0, 3.15, -0.98), VELVET_DARK, F)
	for _, sx in { -1, 1 } do
		P("Arm", v3(0.7, 0.8, 2.3), at(sx * 3.1, 2.1, 0), VELVET_DARK, F)
		Cyl("Roll", 2.4, 0.9, at(sx * 3.05, 2.55, 0) * CFrame.Angles(0, PI / 2, 0), VELVET, F)
		Face("RollEnd", 0.6, 0.06, v3(sx * 3.05, 2.55, 1.2), BRASS, M)
	end
end

build.Crown = function()
	-- a big bottle cap worn as a crown: a fluted gold band, five points with pearls, velvet inside
	local GOLD = rgb(232, 184, 64)
	Disc("Flange", 1.0, 0.08, 0, 0, 0, BRASS_DARK, M)
	Disc("Band", 0.78, 0.3, 0, 0.06, 0, GOLD, M)
	for i = 0, 11 do
		local a = (i + 0.5) / 12 * 2 * PI
		Disc("Flute", 0.12, 0.28, math.cos(a) * 0.39, 0.07, math.sin(a) * 0.39, GOLD, M)
	end
	O("Velvet", v3(0.7, 0.2, 0.7), at(0, 0.34, 0), BRICK, F)
	for i = 0, 4 do
		local a = (i / 5) * 2 * PI + PI / 2
		local base = CFrame.new(math.cos(a) * 0.36, 0, math.sin(a) * 0.36) * CFrame.Angles(0, -a + PI / 2, 0)
		for _, sx in { -1, 1 } do
			Tri("Point", v3(0, 0.34, 0), sx * 0.12, 0.16, 0.05, GOLD, M, base)
		end
		Ball("Pearl", 0.09, (base * CFrame.new(0, 0.53, 0)).Position, CREAM)
	end
	Ball("Jewel", 0.14, v3(0, 0.2, 0.42), rgb(200, 40, 60), G)
end

build.Pouffe = function()
	-- a plump velvet drum: the sides bulge, the top is a soft dome, buttoned
	Disc("Drum", 1.5, 0.86, 0, 0.12, 0, PLUM, F)
	O("Bulge", v3(1.7, 0.78, 1.7), at(0, 0.55, 0), PLUM, F)
	O("Top", v3(1.62, 0.34, 1.62), at(0, 0.93, 0), PLUM, F)
	Disc("Piping", 1.58, 0.07, 0, 0.88, 0, PLUM_DARK, F)
	Disc("Piping", 1.56, 0.07, 0, 0.14, 0, PLUM_DARK, F)
	Ball("Button", 0.14, v3(0, 1.09, 0), MUSTARD, F)
	for i = 0, 4 do
		local a = rad(50 + i * 20)
		Ball("Tuft", 0.1, v3(math.cos(a) * 0.84, 0.58, math.sin(a) * 0.84), MUSTARD_DARK, F)
	end
	for i = 0, 3 do
		local a = i / 4 * 2 * PI + PI / 4
		Ball("Foot", 0.16, v3(math.cos(a) * 0.6, 0.07, math.sin(a) * 0.6), BRASS, M)
	end
end

---------------------------------------------------------------- lights down
build.Bottle = function()
	local GREEN = rgb(80, 160, 110)
	Cyl("Body", 0.55, 0.38, at(0.08, 0, 0), GREEN, G)
	Ball("Shoulder", 0.38, v3(-0.2, 0, 0), GREEN, G)
	Cyl("Label", 0.3, 0.4, at(0.1, 0, 0), CREAM)
	Face("Dot", 0.16, 0.02, v3(0.1, 0, 0.2), BRICK)
	Cyl("Throat", 0.3, 0.15, at(-0.45, 0, 0), GREEN, G)
	Cyl("Neck", 0.06, 0.2, at(-0.62, 0, 0), BRASS, M)
end

build.Cork = function()
	Cyl("Cork", 0.34, 0.24, at(0, 0, 0), rgb(196, 150, 100), Enum.Material.Sand)
	Cyl("Top", 0.04, 0.25, at(0.15, 0, 0), rgb(164, 118, 74), Enum.Material.Sand)
end

local BOOKS = { BRICK, NAVY, SAGE_DARK, MUSTARD_DARK, PLUM }

build.Domino = function(v)
	local c = BOOKS[v]
	P("Pages", v3(0.32, 1.84, 1.12), at(-0.2, 0.92, -0.02), CREAM)
	for _, x in { -0.375, -0.025 } do
		P("Cover", v3(0.05, 1.9, 1.2), at(x, 0.95, 0), c)
	end
	Cyl("Spine", 1.9, 0.4, at(-0.2, 0.95, 0.52) * UP, c)
	for _, y in { 0.3, 1.6 } do
		Cyl("Band", 0.08, 0.42, at(-0.2, y, 0.52) * UP, BRASS, M)
	end
	P("Title", v3(0.18, 0.6, 0.04), at(-0.2, 1.0, 0.72), CREAM_OLD)
end

build.Switch = function()
	P("Plate", v3(0.9, 1.2, 0.08), at(0, 0, 0.04), BRASS, M)
	P("Bevel", v3(0.78, 1.08, 0.04), at(0, 0, 0.09), rgb(226, 184, 100), M)
	Face("Boss", 0.3, 0.12, v3(0, 0, 0.16), BRASS_DARK, M)
	local lever = P("Lever", v3(0.12, 0.42, 0.12), at(0, 0.2, 0.2) * CFrame.Angles(rad(-20), 0, 0), CREAM)
	lever.Name = "Lever"
	for _, y in { -0.44, 0.44 } do
		Face("Screw", 0.08, 0.04, v3(0, y, 0.12), BRASS_DARK, M)
	end
end

build.PartyCake = function()
	local PINK, ICING, CHERRY = rgb(255, 128, 156), rgb(255, 246, 232), rgb(230, 30, 64)
	Disc("Plate", 2.2, 0.08, 0, 0, 0, CREAM)
	Disc("Tier1", 1.86, 0.66, 0, 0.08, 0, PINK)
	Disc("Icing1", 1.9, 0.12, 0, 0.7, 0, ICING)
	Disc("Tier2", 1.24, 0.46, 0, 0.78, 0, PINK)
	Disc("Icing2", 1.28, 0.1, 0, 1.2, 0, ICING)
	for i = 0, 7 do
		local a = i / 8 * 2 * PI
		O("Drip", v3(0.22, 0.32, 0.22), at(math.cos(a) * 0.9, 0.62, math.sin(a) * 0.9), ICING)
	end
	local COLS = { NAVY, MUSTARD, SAGE, BRICK, NAVY }
	for i = 1, 5 do
		local a = (i - 1) / 5 * 2 * PI + PI / 2
		local x, z = math.cos(a) * 0.4, math.sin(a) * 0.4
		Disc("Candle" .. i, 0.1, 0.42, x, 1.28, z, COLS[i])
		O("Flame" .. i, v3(0.12, 0.24, 0.12), at(x, 1.84, z), rgb(255, 190, 70), N)
	end
	Ball("Cherry", 0.22, v3(0, 1.36, 0), CHERRY)
	local l = Instance.new("PointLight")
	l.Color = rgb(255, 180, 100)
	l.Range = 9
	l.Brightness = 1.2
	l.Parent = cur:FindFirstChild("Flame1")
end

build.Calendar = function()
	P("Under", v3(1.04, 1.4, 0.03), at(0.05, -0.12, 0.015) * CFrame.Angles(0, 0, rad(-3)), rgb(228, 206, 150))
	P("Page", v3(1.1, 1.24, 0.04), at(0, -0.08, 0.05), CREAM)
	P("Header", v3(1.1, 0.36, 0.06), at(0, 0.57, 0.06), BRICK)
	for _, x in { -0.3, 0.3 } do
		Stick("Ring", v3(x, 0.66, 0.05), v3(x, 0.8, 0.11), 0.06, BRASS, M)
	end
	Ball("Nail", 0.1, v3(0, 0.74, 0.05), BRASS_DARK, M)
	-- a little grid of days under the date, no words
	P("Grid", v3(0.8, 0.02, 0.01), at(0, -0.42, 0.075), CREAM_OLD)
	P("Grid", v3(0.8, 0.02, 0.01), at(0, -0.54, 0.075), CREAM_OLD)
end

---------------------------------------------------------------- under the sofa, beyond the window
build.Feather = function()
	local base = CFrame.Angles(0, 0, rad(12))
	Stick("Quill", (base * v3(-0.34, 0.04, 0)), (base * v3(0.34, 0.04, 0)), 0.05, WHITE)
	O("Vane", v3(0.44, 0.06, 0.2), base * at(-0.08, 0.05, 0.04) * CFrame.Angles(0, rad(-6), 0), INK, F)
	O("Down", v3(0.24, 0.06, 0.16), base * at(0.2, 0.05, 0.02), WHITE, F)
	O("Tip", v3(0.14, 0.05, 0.1), base * at(-0.3, 0.05, 0.03), rgb(70, 70, 78), F)
end

build.Logbook = function()
	P("Cover", v3(1.0, 0.05, 0.78), at(0, 0.025, 0), NAVY)
	P("Pages", v3(0.94, 0.18, 0.72), at(0.02, 0.14, 0), CREAM_OLD)
	P("Cover", v3(1.0, 0.05, 0.78), at(0, 0.255, 0), NAVY)
	Cyl("Spine", 0.78, 0.28, at(-0.48, 0.14, 0) * FACE, NAVY_DARK)
	-- a brass lighthouse on the cover, standing toward the back
	P("Tower", v3(0.12, 0.02, 0.34), at(0.1, 0.29, 0.02), BRASS, M)
	P("Gallery", v3(0.2, 0.02, 0.04), at(0.1, 0.29, -0.16), BRASS, M)
	Ball("Light", 0.08, v3(0.1, 0.29, -0.2), BRASS, M)
	P("Ribbon", v3(0.06, 0.02, 0.24), at(0.3, 0.03, 0.46), BRICK, F)
end

build.Lighthouse = function()
	local MIST, BAND, ROCK = rgb(224, 222, 214), rgb(170, 96, 86), rgb(122, 128, 132)
	O("Rock", v3(1.1, 0.5, 0.8), at(0, 0.2, 0), ROCK)
	O("Rock", v3(0.6, 0.4, 0.5), at(0.32, 0.2, 0.18), rgb(104, 110, 116))
	Disc("Tower1", 0.56, 0.6, 0, 0.36, 0, MIST)
	Disc("Tower2", 0.5, 0.5, 0, 0.96, 0, BAND)
	Disc("Tower3", 0.44, 0.5, 0, 1.46, 0, MIST)
	Disc("Gallery", 0.62, 0.06, 0, 1.96, 0, rgb(70, 72, 80))
	Disc("Lamp", 0.32, 0.3, 0, 2.02, 0, rgb(150, 156, 160), G)
	O("Roof", v3(0.44, 0.34, 0.44), at(0, 2.34, 0), BAND)
	Ball("Finial", 0.1, v3(0, 2.52, 0), rgb(70, 72, 80))
end

build.FogBank = function()
	local FOG = rgb(232, 236, 238)
	for i, o in {
		{ v3(3.6, 2.8, 1.0), v3(-1.7, -0.4, 0) },
		{ v3(3.4, 3.0, 1.0), v3(1.8, 0.2, -0.1) },
		{ v3(4.0, 2.4, 1.0), v3(0, -1.1, 0.1) },
		{ v3(2.6, 2.2, 1.0), v3(0.2, 1.2, -0.2) },
	} do
		local p = O("Fog" .. i, o[1], CFrame.new(o[2]), FOG, nil, 0.5)
		p.CastShadow = false
	end
end

build.Boat = function()
	O("Hull", v3(0.7, 0.26, 0.3), at(0, 0.13, 0), rgb(120, 70, 60), W)
	P("Cabin", v3(0.2, 0.14, 0.18), at(0.12, 0.3, 0), CREAM, W)
	Stick("Mast", v3(-0.04, 0.22, 0), v3(-0.04, 0.64, 0), 0.04, WOOD_DARK, W)
	Tri("Sail", v3(-0.02, 0.26, 0), 0.26, 0.34, 0.02, CREAM_OLD, F)
	Ball("Lamp", 0.08, v3(-0.04, 0.66, 0), rgb(255, 210, 120), N)
end

build.Marigold = function()
	-- a small round puffin, a little faded, turned a touch to her right so the bill shows its shape
	local FADE = 0.12
	local BLACK, BELLY = rgb(54, 56, 66):Lerp(CREAM, FADE), rgb(246, 242, 232)
	local BILL, BILL_DARK = rgb(236, 110, 46):Lerp(CREAM, FADE), rgb(120, 126, 138)
	local HAT = rgb(246, 200, 56):Lerp(CREAM, FADE)
	for _, sx in { -1, 1 } do
		O("Foot", v3(0.36, 0.1, 0.42), at(sx * 0.24, 0.05, 0.14), BILL, F)
		O("Wing", v3(0.26, 0.66, 0.5), at(sx * 0.62, 0.68, -0.04) * CFrame.Angles(0, 0, rad(sx * 16)), BLACK, F)
	end
	O("Body", v3(1.16, 1.2, 0.98), at(0, 0.7, 0), BLACK, F)
	O("Belly", v3(0.84, 0.94, 0.5), at(0, 0.6, 0.28), BELLY, F)
	local head = at(0, 1.42, 0.02) * CFrame.Angles(0, rad(-32), 0)
	local function h(name: string, size: Vector3, x: number, y: number, z: number, c: Color3)
		O(name, size, head * at(x, y, z), c, F)
	end
	h("Head", v3(0.84, 0.8, 0.78), 0, 0, 0, BLACK)
	h("Face", v3(0.68, 0.52, 0.42), 0, -0.02, 0.22, BELLY)
	-- the bill: tall and narrow, grey at the base, orange, a yellow tip band
	h("BillBase", v3(0.2, 0.4, 0.12), 0, -0.08, 0.38, BILL_DARK)
	h("Bill", v3(0.18, 0.42, 0.5), 0, -0.1, 0.56, BILL)
	h("BillBand", v3(0.19, 0.3, 0.06), 0, -0.1, 0.64, rgb(246, 196, 80):Lerp(CREAM, FADE))
	for _, sx in { -1, 1 } do
		h("Eye", v3(0.1, 0.13, 0.06), sx * 0.19, 0.08, 0.38, INK)
		h("Cheek", v3(0.12, 0.08, 0.05), sx * 0.27, -0.08, 0.37, rgb(240, 160, 150):Lerp(CREAM, FADE))
	end
	-- the yellow sou'wester, brim turned down at the back
	local hat = head * at(0, 0.3, -0.04) * CFrame.Angles(rad(-8), 0, 0)
	Cyl("Brim", 0.06, 1.0, hat * UP, HAT)
	O("Crown", v3(0.66, 0.48, 0.64), hat * at(0, 0.12, 0), HAT, F)
	Cyl("HatBand", 0.08, 0.62, hat * at(0, 0.06, 0) * UP, rgb(214, 160, 40):Lerp(CREAM, FADE))
end

build.Door = function()
	local DOOR, DOOR_DARK = SAGE, SAGE_DARK
	P("Slab", v3(0.2, 7.0, 3.4), at(-0.1, 3.5, 1.7), DOOR, W)
	for _, y in { 1.5, 4.5 } do
		for _, z in { 0.95, 2.45 } do
			P("Panel", v3(0.06, if y < 3 then 2.2 else 2.6, 1.1), at(-0.23, y + (if y < 3 then 0 else 0.4), z), DOOR_DARK, W)
		end
	end
	P("Letterbox", v3(0.08, 0.24, 1.0), at(-0.26, 3.2, 1.7), BRASS, M)
	P("Slot", v3(0.04, 0.06, 0.8), at(-0.3, 3.2, 1.7), INK)
	Ball("Knob", 0.3, v3(-0.34, 3.6, 2.95), BRASS, M)
	Ring("Knocker", CFrame.new(-0.27, 5.0, 1.7) * CFrame.Angles(0, PI / 2, 0), 0.22, 0.07, 6, BRASS, M)
	for _, y in { 0.9, 3.5, 6.1 } do
		P("Hinge", v3(0.06, 0.3, 0.34), at(-0.23, y, 0.17), BRASS_DARK, M)
	end
end

DayProps.Kinds = {
	"Rod", "Hook", "PullRing", "Drape", "LinenBasket", "Sock", "TinySock", "LaserPen", "LaserDot", "Biscuit", "ToyBox",
	"Toy", "Photo", "Castors", "Blower", "Chalk", "Scuttle", "Loop", "Nail", "Flag", "Hamper", "Tray", "Cup", "Engine",
	"Beanbag", "Mat", "Gift", "Candlestick", "Sofa", "Crown", "Pouffe", "Bottle", "Cork", "Domino", "Switch",
	"PartyCake", "Calendar", "Feather", "Logbook", "Lighthouse", "FogBank", "Boat", "Marigold", "Door",
}

-- how many variants each kind has (the rest have one)
DayProps.Variants = { Sock = 4, Toy = 4, Flag = 5, Cup = 2, Domino = 5 } :: { [string]: number }

function DayProps.Build(kind: string, variant: number?): Model
	local fn = build[kind]
	assert(fn, "DayProps: no kind " .. tostring(kind))
	local n = DayProps.Variants[kind] or 1
	local v = ((math.floor(variant or 1) - 1) % n) + 1
	local m = Instance.new("Model")
	m.Name = kind
	cur = m
	local root = P("Root", Vector3.one * 0.1, CFrame.new(), CREAM, nil, nil, 1)
	m.PrimaryPart = root
	fn(v)
	if kind == "Biscuit" then
		setCat(m, "stand", 0, -1)
	end
	local small = kind == "Hook" or kind == "Loop" or kind == "Nail" or kind == "Cork" or kind == "LaserDot" or kind == "Feather"
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = true
			p.Massless = true
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			if small or p.Transparency > 0.3 or p.Material == N then
				p.CastShadow = false
			end
		end
	end
	m:SetAttribute("Variant", v)
	cur = nil :: any
	return m
end

function DayProps.PoseCat(model: Model, state: string, t: number, dir: number)
	local s = state
	if s ~= "run" and s ~= "leap" and s ~= "nap" and s ~= "stare" then
		s = "sit"
	end
	setCat(model, s, if t == t then t else 0, if dir and dir > 0 then 1 else -1)
end

local function text(part: Instance?, s: string, color: Color3, scale: number?)
	if not (part and part:IsA("BasePart")) then
		return
	end
	local gui = part:FindFirstChild("Text") :: SurfaceGui?
	if not gui then
		local g = Instance.new("SurfaceGui")
		g.Name = "Text"
		g.Face = Enum.NormalId.Back
		g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		g.PixelsPerStud = 100
		g.LightInfluence = 1
		g.Parent = part
		local l = Instance.new("TextLabel")
		l.Name = "Label"
		l.BackgroundTransparency = 1
		l.Size = UDim2.fromScale(1, scale or 1)
		l.Position = UDim2.fromScale(0, (1 - (scale or 1)) / 2)
		l.Font = Enum.Font.FredokaOne
		l.TextScaled = true
		l.Parent = g
		gui = g
	end
	local label = (gui :: SurfaceGui):FindFirstChild("Label") :: TextLabel
	label.Text = s
	label.TextColor3 = color
end

function DayProps.Letter(model: Model, s: string)
	text(model:FindFirstChild("Label"), s, CREAM)
end

function DayProps.Calendar(model: Model, day: string, number: string)
	text(model:FindFirstChild("Header"), day, CREAM, 0.8)
	text(model:FindFirstChild("Page"), number, NAVY, 0.7)
end

return DayProps
