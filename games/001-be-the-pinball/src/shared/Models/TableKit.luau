--!strict
--[[
	Models/TableKit: the pinball table pieces, built in TABLE-LOCAL space:
	+Y = the table normal (up), +X = table +x, -Z = table +y (up-table). Place with Layout.toWorldCFrame(x, y, 0, yaw).

	Origin per builder (the model pivot):
	  Flipper(side, length?)   the flipper axis on the surface; "L" runs along +X, "R" along -X           10 parts
	                           length defaults to Config.Flipper.Length (pivot centre to tip centre)
	  SkullBumper(radius?)     the bumper centre; faces +Z (down-table); radius default 9 (BumperC: 8)      14
	  NestSkull()              the skull centre (0, 228); faces +Z                                          18
	  Post(radius)             the post centre                                                              2
	  LaneGuide()              the guide's centre (x, 280); runs along Z (28 long)                          3
	  LanePlate(letter)        the plate centre (lane cx, 280); the rollover arrow sits at z +10 (y 270)    2
	  TarPit()                 the pit centre, table (0, 5); 178 wide along X, 10 deep along Z              6
	  Catapult()               the ball rest point (98, 14); the lane runs up-table along -Z                10
	  Kickback()               the plate centre (-83.5, 26) (mirror it for the right outlane: yaw 180)      2
	  RampArrow()              the middle chevron; chevrons point along -Z, 8 apart                         3
	  PotionPad lives in Pickups.
	TABLE-COORDINATE builders (origin = table (0, 0, h 0): place with Layout.toWorldCFrame(0, 0) / Layout.tableCFrame()):
	  RibSlingshot(side, a?, b?, c?)  Vector2 corners in table coords for the LEFT sling; "R" mirrors x       10
	  Fence(a, b, radius, height?)    a, b = Vector2 (or Vector3, x/y used) in table coords                  3
	  SpineRamp(points)               points = Layout.rampPath ({ Vector3 } as (x, y, h)); last = the exit    <= 40
	  RexSkullGate()                  the stone skull at x -94..-50, y 245..268, jaws around (-60, 257, 32)   38

	Setters (anchored CFrame/colour changes):
	  SetCatapult(model, pull 0..1)            the paddle, handle and knob slide back up to 6 studs (+Z), springs squash
	  SetLanePlate(model, lit, white?)         lit: Neon Glow plate + Tar letter + Glow arrow; white = the skill blink
	  SetKickback(model, armed)                armed: Neon Glow; otherwise Tar
	Parts taller than h 12 over the playfield carry the CollectionService tag "CameraFade".
]]

local Theme = require(script.Parent.Parent.Theme)
local Content = require(script.Parent.Parent.Content)
local Config = require(script.Parent.Parent.Config) :: any
local Util = require(script.Parent.Util)

local P = Theme.Palette
local C = Theme.Colors
local M = Theme.Materials
local add = Util.add
local rad = math.rad

local TableKit = {}

local function v(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end

local function at(x: number, y: number, z: number, rx: number?, ry: number?, rz: number?): CFrame
	return CFrame.new(x, y, z) * CFrame.Angles(rad(rx or 0), rad(ry or 0), rad(rz or 0))
end

-- a Block running from a to b (any direction), w wide (local X) and h tall (local Y)
local function beam(model: Instance, name: string, a: Vector3, b: Vector3, w: number, h: number, color: Color3, mat: Enum.Material?): BasePart
	local mid = (a + b) / 2
	local dir = b - a
	local up = if math.abs(dir.Unit.Y) > 0.95 then Vector3.new(0, 0, 1) else Vector3.new(0, 1, 0)
	return add(model, name, "Block", v(w, h, dir.Magnitude), CFrame.lookAt(mid, b, up), color, mat)
end

-- table (x, y) -> local (x, h, -y)
local function T(x: number, y: number, h: number?): Vector3
	return Vector3.new(x, h or 0, -y)
end

---------------------------------------------------------------------------------------------------------------------
-- Bone Flipper
---------------------------------------------------------------------------------------------------------------------
local FLIP_LEN_DEFAULT = 24

-- length (pivot centre to tip centre) defaults to Config.Flipper.Length, so a tuning change re-cuts the model
function TableKit.Flipper(side: string, length: number?): Model
	local cfgLen = Config.Flipper and Config.Flipper.Length
	local L: number = length or (if type(cfgLen) == "number" then cfgLen else FLIP_LEN_DEFAULT)
	local mid = L / 2
	local s = if side == "R" then -1 else 1
	local m = Instance.new("Model")
	m.Name = "Flipper" .. (if s == 1 then "L" else "R")
	local pivot = add(m, "Pivot", "Ball", v(7, 7, 7), at(0, 2.5, 0), P.Bone)
	add(m, "Tip", "Ball", v(4, 4, 4), at(L * s, 2, 0), P.Bone)
	-- the top line falls from h 5.5 at the pivot to h 4 at the tip
	local slope = math.atan2(1.5, L)
	local function topH(x: number): number
		return 5.5 - 1.5 * x / L
	end
	local roll = CFrame.Angles(0, 0, -slope * s)
	add(m, "Shaft", "Block", v(L, 6, 4), CFrame.new(mid * s, topH(mid) - 3, 0) * roll, P.Bone)
	for _, zs in { 1, -1 } do
		-- outer face from z +-3.5 (pivot tangent) to +-2 (tip tangent)
		local dir = Vector3.new(L * s, -1.5, -1.5 * zs).Unit
		local up = (Vector3.yAxis - dir * Vector3.yAxis:Dot(dir)).Unit
		local centre = v(mid * s, topH(mid) - 3, (2.75 - 0.75) * zs)
		add(m, if zs == 1 then "TaperB" else "TaperF", "Block", v(L + 0.1, 6, 1.5), CFrame.fromMatrix(centre, dir, up), P.Bone)
	end
	local spine = add(m, "Spine", "Block", v(L - 4, 0.4, 1.1), CFrame.new(mid * s, topH(mid) + 0.15, 0) * roll, C.FlipGlow, M.Glow)
	spine.CastShadow = false
	for i, f in { 5 / 26, 12 / 26, 19 / 26 } do
		local x = L * f
		local width = ({ 6.2, 5.4, 4.6 })[i]
		add(m, "Ridge" .. i, "Block", v(1.2, 0.8, width), CFrame.new(x * s, topH(x) + 0.2, 0) * roll, C.BoneShade)
	end
	add(m, "Cap", "Cylinder", v(0.2, 3, 3), Util.vcyl(v(0, 5.95, 0)), P.Glow, M.Glow)
	return Util.finish(m, pivot)
end

---------------------------------------------------------------------------------------------------------------------
-- Skull Bumper (r 9 below h 24)
---------------------------------------------------------------------------------------------------------------------
-- radius = the collision footprint (default 9); BumperC uses SkullBumper(8): the same skull, uniformly scaled
function TableKit.SkullBumper(radius: number?): Model
	local m = Instance.new("Model")
	m.Name = "SkullBumper"
	add(m, "KickRing", "Cylinder", v(1.6, 18, 18), Util.vcyl(v(0, 0.8, 0)), P.Glow, M.Glow)
	local cranium = add(m, "Cranium", "Cylinder", v(8, 17, 17), Util.vcyl(v(0, 5.6, 0)), P.Bone)
	local dome = add(m, "Dome", "Ball", v(15, 15, 15), at(0, 9.6, 0), P.Bone)
	Util.fade(dome)
	add(m, "Snout", "Block", v(6, 3.6, 6), at(0, 9.4, 5), P.Bone)
	add(m, "SnoutTop", "Wedge", v(6, 1.6, 6), at(0, 12.0, 4.6), P.Bone)
	local domeC = v(0, 9.6, 0)
	for i, sx in { -1, 1 } do
		local raw = v(2.9 * sx, 4.3, 0)
		local z = math.sqrt(7.5 ^ 2 - raw.X ^ 2 - raw.Y ^ 2)
		local n = v(raw.X, raw.Y, z).Unit
		local surf = domeC + n * 7.5
		add(m, "Socket" .. i, "Block", v(3, 3, 1.6), CFrame.lookAt(surf - n * 0.4, surf + n), P.Bark)
		local eye = add(m, if sx < 0 then "EyeL" else "EyeR", "Ball", v(1.6, 1.6, 1.6), CFrame.new(surf + n * 0.25), P.Glow, M.Glow)
		eye.CastShadow = false
		local brow = add(m, "Brow" .. i, "Block", v(4.2, 1.2, 1.8), at(3.1 * sx, 16.9, 3.4, 25, 0, -14 * sx), C.BoneDark)
		Util.fade(brow)
	end
	for i, x in { -1.8, 0, 1.8 } do
		add(m, "Tooth" .. i, "Wedge", v(1.3, 1.2, 1), at(x, 7.0, 8.3, 0, 0, 180), P.Bone)
	end
	Util.finish(m, cranium)
	if radius and radius > 0 and radius ~= 9 then
		m:ScaleTo(radius / 9)
	end
	return m
end

---------------------------------------------------------------------------------------------------------------------
-- Nest Skull (the landmark; r 13 below h 24)
---------------------------------------------------------------------------------------------------------------------
local function radial(deg: number, r: number, h: number): (Vector3, Vector3)
	local d = Vector3.new(math.cos(rad(deg)), 0, -math.sin(rad(deg)))
	return d * r + Vector3.new(0, h, 0), d
end

function TableKit.NestSkull(): Model
	local m = Instance.new("Model")
	m.Name = "NestSkull"
	local cranium = add(m, "Cranium", "Cylinder", v(9, 26, 26), Util.vcyl(v(0, 4.5, 0)), P.Bone)
	local dome = add(m, "Dome", "Ball", v(26, 26, 26), at(0, 3, 0), P.Bone)
	Util.fade(dome)
	add(m, "KickRing", "Cylinder", v(1.2, 27, 27), Util.vcyl(v(0, 7.6, 0)), P.Glow, M.Glow)
	for _, e in { { "EyeL", 232 }, { "EyeR", 308 } } do
		local name, deg = e[1] :: string, e[2] :: number
		local pos, dir = radial(deg, 12.9, 3)
		local frame = add(m, name, "Block", v(7, 6, 1), CFrame.lookAt(pos, pos + dir), C.Shrink, M.Glow)
		local light = Instance.new("PointLight")
		light.Color = C.Shrink
		light.Range = 12
		light.Brightness = 1.5
		light.Shadows = false
		light.Parent = frame
		local hpos = pos + dir * 0.25 + Vector3.new(0, -0.6, 0)
		add(m, name .. "Hole", "Block", v(5.9, 4.8, 1.2), CFrame.lookAt(hpos, hpos + dir), C.Tar)
		local bpos, bdir = radial(deg, 11.6, 9.0)
		add(m, "Brow" .. name, "Block", v(8.5, 2.4, 3), CFrame.lookAt(bpos, bpos + bdir) * CFrame.Angles(rad(-20), 0, 0), C.BoneDark)
	end
	-- the mouth slot at 270 deg (the Nest exit) with two blunt fangs
	add(m, "Mouth", "Block", v(7, 3, 1), at(0, 1.5, 12.75), C.Tar)
	for i, x in { -2.6, 2.6 } do
		add(m, "Fang" .. i, "Wedge", v(1.4, 1.6, 1.2), at(x, 3.0, 12.6, 0, 0, 180), P.Bone)
	end
	-- the carving ("Tiny visitors only.") on a bone plaque between the eye tunnels
	local plaque = add(m, "Plaque", "Block", v(8, 2.6, 0.6), Util.faceZ(v(0, 5.0, 12.2)) * CFrame.Angles(rad(20), 0, 0), P.Bone)
	local lines: { Util.Line } = {}
	for _, line in Content.Signs.NestSkull do
		table.insert(lines, { text = line, color = C.BoneDark })
	end
	Util.text(plaque, Enum.NormalId.Front, lines, { stroke = P.Bone, padding = 0.08 })
	-- 2 swept horns: steep inside r 13.5 up to h 24, then flaring out to x +-19, h 32, sweeping up-table (-Z)
	for _, sx in { -1, 1 } do
		local side = if sx < 0 then "L" else "R"
		local a = v(9.4 * sx, 11.5, 0.5)
		local b = v(11.7 * sx, 24.5, -1)
		local c = v(19 * sx, 32, -3.5)
		local h1 = beam(m, "Horn" .. side, a, b, 3.2, 3.2, P.Bone)
		local h2 = beam(m, "HornTip" .. side, b, c, 2.4, 2.4, C.BoneShade)
		Util.fade(h1)
		Util.fade(h2)
	end
	local crest = add(m, "Crest", "Block", v(3, 3, 12), at(0, 15, -1), C.BoneShade)
	Util.fade(crest)
	return Util.finish(m, cranium)
end

---------------------------------------------------------------------------------------------------------------------
-- Rib Slingshot (table coordinates)
---------------------------------------------------------------------------------------------------------------------
local SLING_A = Vector2.new(-60, 104)
local SLING_B = Vector2.new(-60, 70)
local SLING_C = Vector2.new(-40, 58)

function TableKit.RibSlingshot(side: string, a: Vector2?, b: Vector2?, c: Vector2?): Model
	local s = if side == "R" then -1 else 1
	local m = Instance.new("Model")
	m.Name = "RibSlingshot" .. (if s == 1 then "L" else "R")
	local function L(p: Vector2, h: number?): Vector3
		return T(p.X * s, p.Y, h)
	end
	local A, B, Cc = a or SLING_A, b or SLING_B, c or SLING_C
	for i, p in { A, B, Cc } do
		add(m, "Post" .. i, "Cylinder", v(7, 4, 4), Util.vcyl(L(p, 3.5)), P.Bone)
	end
	-- the kick band sits on the kicking face (offset 1.5 toward the playfield, away from B)
	local la, lb, lc = L(A), L(B), L(Cc)
	local ac = (lc - la).Unit
	local n = Vector3.new(-ac.Z, 0, ac.X)
	if n:Dot(lb - la) > 0 then
		n = -n
	end
	local band = Util.seg(m, "Band", la + n * 1.5, lc + n * 1.5, 1, 5, P.Glow, M.Glow, 1)
	band.CastShadow = false
	Util.seg(m, "Spine", la, lb, 4, 5, C.BoneShade, nil, 0)
	Util.seg(m, "Base", lb, lc, 4, 5, C.BoneShade, nil, 0)
	for i = 1, 4 do
		local t = i * 0.19
		local p1 = la:Lerp(lb, t)
		local p2 = lc:Lerp(lb, t)
		local d = (p2 - p1).Unit
		Util.seg(m, "Rib" .. i, p1 + d * 2 + n * 0.5, p2 - d * 2 + n * 0.5, 1.5, 4 - i * 0.4, P.Bone, nil, 0)
	end
	return Util.finish(m, band)
end

---------------------------------------------------------------------------------------------------------------------
-- Fence, Post, Lane guide
---------------------------------------------------------------------------------------------------------------------
local function to2(p: any): Vector2
	if typeof(p) == "Vector3" then
		return Vector2.new(p.X, p.Y)
	end
	return p :: Vector2
end

function TableKit.Fence(a: any, b: any, radius: number, height: number?): Model
	local h = height or 6
	local pa, pb = to2(a), to2(b)
	local m = Instance.new("Model")
	m.Name = "Fence"
	local rail = Util.seg(m, "Rail", T(pa.X, pa.Y), T(pb.X, pb.Y), radius * 2, h, C.BoneShade)
	for i, p in { pa, pb } do
		add(m, "Joint" .. i, "Cylinder", v(h + 0.6, radius * 2 + 0.6, radius * 2 + 0.6), Util.vcyl(T(p.X, p.Y, (h + 0.6) / 2)), P.Bone)
	end
	return Util.finish(m, rail)
end

function TableKit.Post(radius: number?): Model
	local r = radius or 2
	local m = Instance.new("Model")
	m.Name = "Post"
	local post = add(m, "Post", "Cylinder", v(7, r * 2, r * 2), Util.vcyl(v(0, 3.5, 0)), P.Bone)
	add(m, "Rubber", "Cylinder", v(1.5, r * 2 + 0.6, r * 2 + 0.6), Util.vcyl(v(0, 3.75, 0)), C.Tar)
	return Util.finish(m, post)
end

function TableKit.LaneGuide(): Model
	local m = Instance.new("Model")
	m.Name = "LaneGuide"
	local g = add(m, "Guide", "Block", v(3, 5, 28), at(0, 2.5, 0), C.BoneShade)
	add(m, "CapTop", "Cylinder", v(5.6, 3.4, 3.4), Util.vcyl(v(0, 2.8, -14)), P.Bone)
	add(m, "CapBottom", "Cylinder", v(5.6, 3.4, 3.4), Util.vcyl(v(0, 2.8, 14)), P.Bone)
	return Util.finish(m, g)
end

---------------------------------------------------------------------------------------------------------------------
-- Lane plate (flush), kickback (flush), ramp arrow (flush)
---------------------------------------------------------------------------------------------------------------------
function TableKit.LanePlate(letter: string): Model
	local m = Instance.new("Model")
	m.Name = "LanePlate"
	local plate = add(m, "Plate", "Block", v(12, 12, 0.3), Util.flatFront(v(0, 0.15, 0)), C.Tar)
	local gui = Util.text(plate, Enum.NormalId.Front, { { text = letter, color = C.BoneShade } }, { stroke = C.Tar, padding = 0.075 })
	gui.Name = "Letter"
	local arrow = Util.arrow(m, "Arrow", 2, 0.12, CFrame.new(0, 0.06, 10), C.BoneShade)
	arrow.CastShadow = false
	plate.CastShadow = false
	return Util.finish(m, plate)
end

function TableKit.SetLanePlate(model: Model, lit: boolean, white: boolean?)
	local plate = model:FindFirstChild("Plate") :: BasePart?
	local arrow = model:FindFirstChild("Arrow") :: BasePart?
	local color = if white then C.White else P.Glow
	if plate then
		plate.Color = if lit then color else C.Tar
		plate.Material = if lit then M.Glow else M.Bone
		local gui = plate:FindFirstChild("Letter")
		local label = gui and gui:FindFirstChild("Line1", true)
		if label and label:IsA("TextLabel") then
			label.TextColor3 = if lit then C.Tar else C.BoneShade
		end
	end
	if arrow then
		arrow.Color = if lit then color else C.BoneShade
		arrow.Material = if lit then M.Glow else M.Bone
	end
end

function TableKit.Kickback(): Model
	local m = Instance.new("Model")
	m.Name = "Kickback"
	local plate = add(m, "Plate", "Block", v(10, 0.15, 14), at(0, 0.075, 0), C.Tar)
	plate.CastShadow = false
	local arrow = Util.arrow(m, "Arrow", 3, 0.1, CFrame.new(0, 0.17, 0), C.BoneDark)
	arrow.CastShadow = false
	return Util.finish(m, plate)
end

function TableKit.SetKickback(model: Model, armed: boolean)
	local plate = model:FindFirstChild("Plate") :: BasePart?
	local arrow = model:FindFirstChild("Arrow") :: BasePart?
	if plate then
		plate.Color = if armed then P.Glow else C.Tar
		plate.Material = if armed then M.Glow else M.Bone
	end
	if arrow then
		arrow.Color = if armed then C.White else C.BoneDark
		arrow.Material = if armed then M.Glow else M.Bone
	end
end

function TableKit.RampArrow(): Model
	local m = Instance.new("Model")
	m.Name = "RampArrow"
	local first: BasePart? = nil
	for i = 1, 3 do
		local a = Util.arrow(m, "Chevron" .. i, 3, 0.12, CFrame.new(0, 0.06, 8 - (i - 1) * 8), P.Glow, M.Glow)
		first = first or a
	end
	return Util.finish(m, first :: BasePart)
end

---------------------------------------------------------------------------------------------------------------------
-- Tar Pit
---------------------------------------------------------------------------------------------------------------------
function TableKit.TarPit(): Model
	local m = Instance.new("Model")
	m.Name = "TarPit"
	local pool = add(m, "Pool", "Block", v(178, 1, 10), at(0, -0.8, 0), C.Tar)
	pool.Reflectance = 0.15
	local glow = add(m, "Glow", "Block", v(178, 0.3, 0.8), at(0, 0, -5), P.TarGlow, M.Glow)
	glow.CastShadow = false
	add(m, "LipL", "Block", v(2, 2, 10), at(-90, -0.2, 0), P.Stone, M.Stone)
	add(m, "LipR", "Block", v(2, 2, 10), at(90, -0.2, 0), P.Stone, M.Stone)
	add(m, "Rib1", "Block", v(1.2, 6.4, 1.2), at(-46, 0, 2.6, 0, 0, 62), C.BoneShade)
	add(m, "Rib2", "Block", v(1.2, 6.4, 1.2), at(51, 0, 3.0, 0, 0, -58), C.BoneShade)
	local fx = Instance.new("ParticleEmitter")
	fx.Name = "Bubbles"
	fx.Color = ColorSequence.new(Theme.Fx.TarBubbles.Color)
	fx.LightEmission = 1
	fx.Rate = Theme.Fx.TarBubbles.Rate
	fx.EmissionDirection = Enum.NormalId.Top
	fx.Speed = NumberRange.new(1.5, 2.5)
	fx.Lifetime = NumberRange.new(0.8, 1.1)
	fx.Size = NumberSequence.new(0.6, 1.1)
	fx.Transparency = NumberSequence.new(0.2, 1)
	fx.Parent = pool
	return Util.finish(m, pool)
end

---------------------------------------------------------------------------------------------------------------------
-- Bone catapult (plunger)
---------------------------------------------------------------------------------------------------------------------
local PADDLE_Z = 4.75
local WALL_Z = 14
local PULL_MAX = 6

local function placeCatapult(m: Model, pull: number)
	local base = m.PrimaryPart
	if not base then
		return
	end
	local s = m:GetScale()
	local root = base.CFrame * (base.PivotOffset)
	local d = PULL_MAX * math.clamp(pull, 0, 1)
	local function put(name: string, cf: CFrame)
		local p = m:FindFirstChild(name)
		if p and p:IsA("BasePart") then
			p.CFrame = root * (cf - cf.Position + cf.Position * s)
		end
	end
	put("Paddle", CFrame.new(0, 3.5, PADDLE_Z + d))
	put("Handle", CFrame.new(0, 3.5, 11.25 + d) * CFrame.Angles(0, rad(90), 0))
	put("Knob", CFrame.new(0, 3.5, 17.5 + d))
	local back = PADDLE_Z + 0.75 + d
	local gap = (WALL_Z - back) / 3
	for i = 1, 3 do
		local p = m:FindFirstChild("Spring" .. i)
		if p and p:IsA("BasePart") then
			local thick = math.clamp(gap * 0.7, 0.5, 2)
			p.Size = Vector3.new(thick, 6, 6) * s
			put("Spring" .. i, CFrame.new(0, 3.5, back + gap * (i - 0.5)) * CFrame.Angles(0, rad(90), 0))
		end
	end
end

function TableKit.Catapult(): Model
	local m = Instance.new("Model")
	m.Name = "Catapult"
	local base = add(m, "Base", "Block", v(14, 2, 8), at(0, 0, 10), C.StoneDark, M.Stone)
	add(m, "Paddle", "Block", v(12, 7, 1.5), at(0, 3.5, PADDLE_Z), P.Bone)
	add(m, "Handle", "Cylinder", v(11.5, 1.6, 1.6), at(0, 3.5, 11.25, 0, 90), P.Bone)
	add(m, "Knob", "Ball", v(3, 3, 3), at(0, 3.5, 17.5), P.Bone)
	for i = 1, 3 do
		add(m, "Spring" .. i, "Cylinder", v(2, 6, 6), at(0, 3.5, 7 + i * 2.2, 0, 90), C.BoneShade)
	end
	for i, y in { 60, 120, 180 } do
		local ch = Util.arrow(m, "Chevron" .. i, 3, 0.12, CFrame.new(0, 0.06, -(y - 14)), P.Glow, M.Glow)
		ch.CastShadow = false
	end
	Util.finish(m, base)
	placeCatapult(m, 0)
	return m
end

function TableKit.SetCatapult(model: Model, pull: number)
	placeCatapult(model, pull)
end

---------------------------------------------------------------------------------------------------------------------
-- Spine Ramp (table coordinates; follows Layout.rampPath)
---------------------------------------------------------------------------------------------------------------------
local function catmull(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: number): Vector3
	local t2, t3 = t * t, t * t * t
	return 0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 + (-p0 + 3 * p1 - 3 * p2 + p3) * t3)
end

function TableKit.SpineRamp(points: { Vector3 }): Model
	local m = Instance.new("Model")
	m.Name = "SpineRamp"
	local pts: { Vector3 } = {}
	for _, p in points do
		table.insert(pts, Vector3.new(p.X, p.Z, -p.Y)) -- (x, y, h) -> local (x, h, -y)
	end
	local n = #pts
	-- sample the Catmull-Rom spline up to the jaws point (the second-last point); nothing toward the exit
	local samples: { Vector3 } = {}
	local lastSeg = math.max(n - 2, 1)
	for i = 1, lastSeg do
		local p0 = pts[math.max(i - 1, 1)]
		local p1, p2 = pts[i], pts[math.min(i + 1, n)]
		local p3 = pts[math.min(i + 2, n)]
		for k = 0, 23 do
			table.insert(samples, catmull(p0, p1, p2, p3, k / 24))
		end
	end
	table.insert(samples, pts[math.min(lastSeg + 1, n)])
	local total = 0
	for i = 2, #samples do
		total += (samples[i] - samples[i - 1]).Magnitude
	end
	local spacing = math.max(6.5, total / 25)
	local count = 0
	local nextAt = spacing * 0.5
	local acc = 0
	local first: BasePart? = nil
	for i = 2, #samples do
		local a, b = samples[i - 1], samples[i]
		local len = (b - a).Magnitude
		while len > 0 and acc + len >= nextAt do
			local t = (nextAt - acc) / len
			local p = a:Lerp(b, t) - Vector3.new(0, 4, 0)
			nextAt += spacing
			if p.Y + 1.5 > 0.3 then
				count += 1
				local dir = (b - a).Unit
				local cf = CFrame.lookAt(p, p + dir)
				local vert = add(m, "Vertebra" .. count, "Block", v(5, 3, 3), cf, P.Bone)
				Util.fade(vert)
				first = first or vert
				if count % 2 == 0 then
					local spike = add(m, "Spike" .. count, "Wedge", v(1.4, 2.2, 2.6), cf * CFrame.new(0, 2.5, 0) * CFrame.Angles(0, math.pi, 0), C.BoneShade)
					Util.fade(spike)
				end
			end
		end
		acc += len
	end
	for _, idx in { 5, 7 } do
		local p = pts[idx]
		if p then
			local top = p.Y - 5.5
			local bottom = -30
			add(m, "Pillar" .. idx, "Block", v(3.5, top - bottom, 3.5), CFrame.new(p.X, (top + bottom) / 2, p.Z), P.Stone, M.Stone)
		end
	end
	assert(first, "SpineRamp: no vertebrae (path too short or below the floor)")
	return Util.finish(m, first)
end

---------------------------------------------------------------------------------------------------------------------
-- Stone Rex skull at the ramp exit (table coordinates; faces table +x)
---------------------------------------------------------------------------------------------------------------------
function TableKit.RexSkullGate(): Model
	local m = Instance.new("Model")
	m.Name = "RexSkullGate"
	local zc = -256.5
	-- fossil bone so it pops off the night cliffs: Bone faces, BoneShade steps, BoneDark recesses
	local SL, ST, SD = P.Bone, C.BoneShade, C.BoneDark
	local slate = M.Bone
	local function blk(name: string, size: Vector3, x: number, h: number, dz: number, col: Color3, mat: Enum.Material?): BasePart
		return add(m, name, "Block", size, CFrame.new(x, h, zc + dz), col, mat or slate)
	end
	-- skull mass: the back merges into the cliff; the cranium steps up 1.5 studs twice (light on dark so steps read)
	blk("Back", v(12, 20, 20), -88, 41, 0, SD).CFrame = CFrame.new(-88, 41, zc) * CFrame.Angles(0, 0, rad(-6))
	local cranium = blk("Cranium", v(22, 14, 18), -72, 45, 0, ST)
	blk("CraniumStep", v(18, 1.5, 14), -73, 52.75, 0, SL)
	blk("Crest", v(12, 1.5, 6), -75, 54.25, 0, SD)
	for i, dz in { -9.75, 9.75 } do
		blk("Cheek" .. i, v(8, 4, 1.5), -66, 42, dz, SL)
	end
	-- snout: three 1.5-stud steps rising toward the brow, dark nostrils on the front
	blk("Snout", v(12, 8, 14), -56, 42, 0, SL)
	blk("SnoutStep", v(9, 1.5, 11), -57.5, 46.75, 0, ST)
	blk("Nose", v(5, 1.5, 5), -58.5, 48.25, 0, SL)
	for i, dz in { -2.5, 2.5 } do
		blk("Nostril" .. i, v(0.4, 1.2, 1.6), -49.9, 44.4, dz, C.Tar, M.Bone)
	end
	-- eyes: a Tar rim and Tar socket (doubly dark), the Glow eye in front; a stepped brow overhangs each
	for i, dz in { -4.6, 4.6 } do
		blk("SocketRim" .. i, v(0.3, 6, 6.2), -60.85, 49.4, dz, C.Tar, M.Bone)
		blk("Socket" .. i, v(0.4, 4.6, 4.8), -60.6, 49.2, dz, C.Tar, M.Bone)
		local eye = add(m, if i == 1 then "EyeR" else "EyeL", "Ball", v(2.5, 2.5, 2.5), CFrame.new(-60.1, 49.2, zc + dz), P.Glow, M.Glow)
		eye.CastShadow = false
		blk("Brow" .. i, v(6, 1.5, 6.4), -62.5, 52.6, dz, SL)
		blk("BrowStep" .. i, v(4, 1.5, 4.6), -64, 54.1, dz, ST)
	end
	-- upper teeth: 4 BoneShade blocks along the snout's front edge (the orb drops out behind them)
	for i, dz in { -5.25, -1.75, 1.75, 5.25 } do
		blk("ToothTop" .. i, v(1.4, 2.2, 1.4), -51, 36.9, dz, C.BoneShade, M.Bone)
	end
	-- the lower jaw, hinged at (x -80, h 37), opened 30 deg; its lowest point stays above h 26
	local hinge = CFrame.new(-80, 37, zc) * CFrame.Angles(0, rad(-90), 0) * CFrame.Angles(rad(-30), 0, 0)
	add(m, "JawLower", "Wedge", v(14, 3, 18), hinge * CFrame.new(0, -1.5, -9) * CFrame.Angles(0, 0, math.pi), ST, slate)
	add(m, "JawRim", "Block", v(15, 1.5, 3), hinge * CFrame.new(0, -0.75, -2), SD, slate)
	-- lower teeth: 4 BoneShade blocks along the jaw's side edges, clear of the orb's path down the middle
	local k = 0
	for _, zf in { -15, -10.5 } do
		for _, xs in { -5.6, 5.6 } do
			k += 1
			add(m, "ToothBottom" .. k, "Block", v(1.6, 2.6, 1.6), hinge * CFrame.new(xs, 1.3, zf), C.BoneShade, M.Bone)
		end
	end
	blk("Throat", v(1.5, 6, 12), -79.5, 36.5, 0, C.Tar, M.Bone)
	for _, d in m:GetChildren() do
		Util.fade(d)
	end
	return Util.finish(m, cranium)
end

return TableKit
