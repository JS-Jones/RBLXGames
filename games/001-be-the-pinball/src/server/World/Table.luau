--!strict
--[[
	World/Table: the tilted pinball table on the GDD 4.3 geometry (owner: environment-artist).
	Everything is read from Layout.Default and placed with Layout.toWorld / toWorldCFrame. Visual only: every part is
	anchored with CanCollide, CanQuery and CanTouch off (the 2D sim owns collisions).

	Table.Build(world: Model): Model   -- workspace.World.Table with the contract 9 named children
]]

local CollectionService = game:GetService("CollectionService")

local Util = require(script.Parent.Util)
local Signs = require(script.Parent.Signs)
local Valley = require(script.Parent.Valley)

local Theme = Util.Theme
local Layout = Util.Layout
local Content = Util.Content
local C = Theme.Colors
local M = Theme.Materials

local Table = {}

local SKIRT_H = 10 -- outer rail skirting height
local SKIRT_W = 8
local FENCE_H = 6

---------------------------------------------------------------------------------------------------------------------
-- Local-space part helper for fallbacks (table-local: +Y = table normal, +X = table +x, -Z = table +y)
---------------------------------------------------------------------------------------------------------------------
local function lp(
	model: Model,
	name: string,
	shape: string?,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material,
	transparency: number?
): Part
	return Util.part(model, {
		Name = name,
		Shape = shape or "Block",
		Size = size,
		CFrame = cf,
		Color = color,
		Material = material,
		Transparency = transparency or 0,
		CastShadow = material ~= M.Glow,
	})
end

-- a vertical cylinder (axis along local Y) centred at (x, h, -y)
local function vcyl(model: Model, name: string, d: number, height: number, x: number, h: number, z: number, color: Color3, material: Enum.Material): Part
	return lp(model, name, "Cylinder", Vector3.new(height, d, d), CFrame.new(x, h, z) * CFrame.Angles(0, 0, math.pi / 2), color, material)
end

local function newModel(name: string): Model
	local m = Instance.new("Model")
	m.Name = name
	return m
end

local function finish(m: Model, primary: BasePart?): Model
	if primary then
		m.PrimaryPart = primary
	end
	m.WorldPivot = CFrame.new()
	return m
end

---------------------------------------------------------------------------------------------------------------------
-- Fallbacks (only used while a Models builder is missing; plain Theme colours, never grey)
---------------------------------------------------------------------------------------------------------------------
local Fallback = {}

function Fallback.Flipper(side: string): Model
	local m = newModel("Flipper")
	local s = if side == "R" then -1 else 1
	local pivot = lp(m, "Pivot", "Ball", Vector3.one * 7, CFrame.new(0, 2.5, 0), C.Bone, M.Bone)
	lp(m, "Shaft", nil, Vector3.new(26, 5, 4), CFrame.new(13 * s, 2.5, 0), C.Bone, M.Bone)
	lp(m, "Tip", "Ball", Vector3.one * 4, CFrame.new(26 * s, 2, 0), C.Bone, M.Bone)
	lp(m, "Spine", nil, Vector3.new(22, 0.4, 1.1), CFrame.new(13 * s, 5.2, 0), C.FlipGlow, M.Glow)
	finish(m, pivot)
	pivot.PivotOffset = CFrame.new(0, -2.5, 0) -- the pivot is the axis on the playfield surface
	return m
end

function Fallback.SkullBumper(): Model
	local m = newModel("SkullBumper")
	local ring = vcyl(m, "KickRing", 18, 1.6, 0, 0.8, 0, C.Glow, M.Glow)
	vcyl(m, "Cranium", 17, 8, 0, 5.6, 0, C.Bone, M.Bone)
	lp(m, "Dome", "Ball", Vector3.one * 15, CFrame.new(0, 9.6, 0), C.Bone, M.Bone)
	lp(m, "EyeL", "Ball", Vector3.one * 1.6, CFrame.new(-2.6, 12, 6.4), C.Glow, M.Glow)
	lp(m, "EyeR", "Ball", Vector3.one * 1.6, CFrame.new(2.6, 12, 6.4), C.Glow, M.Glow)
	return finish(m, ring)
end

function Fallback.NestSkull(): Model
	local m = newModel("NestSkull")
	local ring = vcyl(m, "KickRing", 26.4, 1, 0, 7, 0, C.Glow, M.Glow)
	vcyl(m, "Cranium", 26, 9, 0, 4.5, 0, C.Bone, M.Bone)
	lp(m, "Dome", "Ball", Vector3.one * 26, CFrame.new(0, 3, 0), C.Bone, M.Bone)
	for i, ang in { 232, 308 } do
		local a = math.rad(ang)
		local x, z = 13 * math.cos(a), -13 * math.sin(a)
		local cf = CFrame.lookAt(Vector3.new(x * 0.95, 3, z * 0.95), Vector3.new(x * 2, 3, z * 2))
		lp(m, if i == 1 then "EyeL" else "EyeR", nil, Vector3.new(7, 6, 1), cf, C.Shrink, M.Glow)
	end
	lp(m, "HornL", nil, Vector3.new(3, 14, 3), CFrame.new(-12, 22, 2) * CFrame.Angles(0, 0, math.rad(35)), C.Bone, M.Bone)
	lp(m, "HornR", nil, Vector3.new(3, 14, 3), CFrame.new(12, 22, 2) * CFrame.Angles(0, 0, math.rad(-35)), C.Bone, M.Bone)
	return finish(m, ring)
end

function Fallback.RibSlingshot(side: string): Model
	local m = newModel("RibSlingshot")
	local sl = Layout.Default.slings[side]
	local pts = { sl.a, sl.b, sl.c }
	for i, p in pts do
		vcyl(m, "Post" .. i, 4, 7, p.X, 3.5, -p.Y, C.Bone, M.Bone)
	end
	local a, c = sl.a, sl.c
	local mid = (a + c) / 2
	local len = (c - a).Magnitude
	local yaw = math.atan2(c.Y - a.Y, c.X - a.X)
	local band = lp(m, "Band", nil, Vector3.new(len, 5, 1), CFrame.new(mid.X, 2.5, -mid.Y) * CFrame.Angles(0, yaw, 0), C.Glow, M.Glow)
	return finish(m, band)
end

function Fallback.Catapult(): Model
	local m = newModel("Catapult")
	local paddle = lp(m, "Paddle", nil, Vector3.new(12, 7, 1.5), CFrame.new(0, 3.5, 4), C.Bone, M.Bone)
	lp(m, "Base", nil, Vector3.new(14, 2, 8), CFrame.new(0, 1, 9), C.StoneDark, M.Stone)
	for i = 1, 3 do
		vcyl(m, "Spring" .. i, 6, 2, 0, 3.5, 5.5 + i * 2, C.BoneShade, M.Bone).CFrame = CFrame.new(0, 3.5, 5.5 + i * 2)
			* CFrame.Angles(0, math.pi / 2, 0)
	end
	for i, y in { 60, 120, 180 } do
		lp(m, "Chevron" .. i, nil, Vector3.new(6, 0.15, 2), CFrame.new(0, 0.08, -(y - 14)), C.Glow, M.Glow)
	end
	return finish(m, paddle)
end

function Fallback.LanePlate(letter: string): Model
	local m = newModel("LanePlate")
	local plate = lp(m, "Plate", nil, Vector3.new(12, 0.3, 12), CFrame.new(0, 0.15, 0), C.Tar, M.Bone)
	lp(m, "Arrow", nil, Vector3.new(4, 0.1, 2), CFrame.new(0, 0.05, 10), C.Tar, M.Bone)
	Util.labelFace(plate, Enum.NormalId.Top, { letter }, { Color = C.BoneShade })
	return finish(m, plate)
end

function Fallback.Kickback(): Model
	local m = newModel("Kickback")
	local plate = lp(m, "Plate", nil, Vector3.new(10, 0.15, 14), CFrame.new(0, 0.08, 0), C.Tar, M.Bone)
	lp(m, "Arrow", nil, Vector3.new(3, 0.15, 5), CFrame.new(0, 0.12, -2), C.Tar, M.Bone)
	return finish(m, plate)
end

function Fallback.PotionPad(): Model
	local m = newModel("PotionPad")
	local disc = vcyl(m, "Pad", 10, 0.3, 0, 0.15, 0, C.Stone, M.Stone)
	vcyl(m, "Ring", 10.4, 0.1, 0, 0.1, 0, C.Mist, M.Glow)
	return finish(m, disc)
end

function Fallback.TarPit(): Model
	local m = newModel("TarPit")
	local pool = lp(m, "Pool", nil, Vector3.new(178, 1, 10), CFrame.new(0, -0.8, -5), C.Tar, M.Bone)
	lp(m, "Glow", nil, Vector3.new(178, 0.3, 0.8), CFrame.new(0, -0.15, -10), C.TarGlow, M.Glow)
	return finish(m, pool)
end

function Fallback.RampArrow(): Model
	local m = newModel("RampArrow")
	local first: Part? = nil
	for i = 1, 3 do
		local p = lp(m, "Chevron" .. i, nil, Vector3.new(6, 0.12, 2), CFrame.new(-66, 0.06, -(150 + i * 7)), C.Glow, M.Glow)
		first = first or p
	end
	return finish(m, first)
end

function Fallback.SpineRamp(points: { Vector3 }): Model
	local m = newModel("SpineRamp")
	-- vertebrae every 6.5 studs along the ride, 4 studs under the orb path, up to the jaws point
	local total, jaws = 0, 0
	for i = 1, #points - 1 do
		local l = (points[i + 1] - points[i]).Magnitude
		total += l
		if i < #points - 1 then
			jaws += l
		end
	end
	local uMax = jaws / total
	local n = math.floor(jaws / 6.5)
	local first: Part? = nil
	for i = 0, n do
		local u = i / n * uMax
		local p = Layout.rampPoint(u)
		local q = Layout.rampPoint(math.min(u + 0.01, 1))
		local a = Vector3.new(p.X, p.Z - 4, -p.Y)
		local b = Vector3.new(q.X, q.Z - 4, -q.Y)
		local part = lp(m, "Vertebra" .. (i + 1), nil, Vector3.new(5, 3, 3), CFrame.lookAt(a, b), C.Bone, M.Bone)
		first = first or part
	end
	return finish(m, first)
end

function Fallback.RexSkullGate(): Model
	local m = newModel("RexSkullGate")
	local cran = lp(m, "Cranium", nil, Vector3.new(22, 14, 18), CFrame.new(-83, 42, -256.5), C.StoneLight, M.Stone)
	lp(m, "Snout", nil, Vector3.new(12, 8, 14), CFrame.new(-57, 44, -256.5), C.StoneLight, M.Stone)
	lp(m, "JawLower", nil, Vector3.new(18, 3, 14), CFrame.new(-62, 29, -256.5) * CFrame.Angles(0, 0, math.rad(-12)), C.Stone, M.Stone)
	lp(m, "EyeL", "Ball", Vector3.one * 2.5, CFrame.new(-70, 49, -250), C.Glow, M.Glow)
	lp(m, "EyeR", "Ball", Vector3.one * 2.5, CFrame.new(-70, 49, -263), C.Glow, M.Glow)
	return finish(m, cran)
end

function Fallback.Post(radius: number): Model
	local m = newModel("Post")
	local p = vcyl(m, "Post", radius * 2, 7, 0, 3.5, 0, C.Bone, M.Bone)
	vcyl(m, "Rubber", radius * 2 + 0.6, 1.5, 0, 3.75, 0, C.Tar, M.Bone)
	return finish(m, p)
end

---------------------------------------------------------------------------------------------------------------------
-- Pieces
---------------------------------------------------------------------------------------------------------------------
local function get(name: string, fb: () -> Model, ...: any): Model
	local m = Util.model(name, ...)
	if m then
		return m
	end
	return fb()
end

local function isOuter(s: any, bounds: any): boolean
	local function onBound(x: number, y: number): boolean
		return x == bounds.x0 or x == bounds.x1 or y == bounds.y0 or y == bounds.y1
	end
	if not (onBound(s.ax, s.ay) and onBound(s.bx, s.by)) then
		return false
	end
	-- both ends on the same bound edge
	return (s.ax == s.bx and (s.ax == bounds.x0 or s.ax == bounds.x1)) or (s.ay == s.by and (s.ay == bounds.y0 or s.ay == bounds.y1))
end

-- Outer rail skirting: a StoneDark block whose inner face sits on the collider surface (segment +- r).
local function skirt(parent: Instance, s: any, height: number, width: number, h0: number)
	local dx, dy = s.bx - s.ax, s.by - s.ay
	local len = math.sqrt(dx * dx + dy * dy)
	local ux, uy = dx / len, dy / len
	local nx, ny = -uy, ux
	local mx, my = (s.ax + s.bx) / 2, (s.ay + s.by) / 2
	-- the normal must point into the playfield
	if (8 - mx) * nx + (160 - my) * ny < 0 then
		nx, ny = -nx, -ny
	end
	local off = s.r - width / 2 -- centre offset along the inward normal
	local cx, cy = mx + nx * off, my + ny * off
	local ext = width -- close the corners
	Util.part(parent, {
		Name = "Skirt_" .. s.id,
		Size = Vector3.new(len + ext, height, width),
		CFrame = Layout.tableCFrame() * CFrame.new(cx, h0 + height / 2, -cy) * CFrame.Angles(0, math.atan2(uy, ux), 0),
		Color = C.StoneDark,
		Material = M.Stone,
	})
	-- a lighter cap strip catches the moonlight
	Util.part(parent, {
		Name = "SkirtCap",
		Size = Vector3.new(len + ext, 0.8, width - 1),
		CFrame = Layout.tableCFrame()
			* CFrame.new(cx - nx * 0.5, h0 + height + 0.3, -(cy - ny * 0.5))
			* CFrame.Angles(0, math.atan2(uy, ux), 0),
		Color = C.Stone,
		Material = M.Stone,
	})
end

local function skirtArc(parent: Instance, a: any)
	local chords = 8
	local inner = a.r - Layout.ArcRail
	local width = 18
	for i = 0, chords - 1 do
		local t0 = math.rad(a.fromDeg + (a.toDeg - a.fromDeg) * i / chords)
		local t1 = math.rad(a.fromDeg + (a.toDeg - a.fromDeg) * (i + 1) / chords)
		local p0 = Vector2.new(a.cx + inner * math.cos(t0), a.cy + inner * math.sin(t0))
		local p1 = Vector2.new(a.cx + inner * math.cos(t1), a.cy + inner * math.sin(t1))
		local mid = (p0 + p1) / 2
		local tm = (t0 + t1) / 2
		local out = Vector2.new(math.cos(tm), math.sin(tm))
		local centre = mid + out * (width / 2)
		local dir = p1 - p0
		local len = dir.Magnitude + 0.6
		local yaw = math.atan2(dir.Y, dir.X)
		Util.part(parent, {
			Name = "SkirtArc_" .. a.id,
			Size = Vector3.new(len, SKIRT_H, width),
			CFrame = Layout.tableCFrame() * CFrame.new(centre.X, SKIRT_H / 2, -centre.Y) * CFrame.Angles(0, yaw, 0),
			Color = C.StoneDark,
			Material = M.Stone,
		})
		local capC = mid + out * (width / 2 + 0.5)
		Util.part(parent, {
			Name = "SkirtCap",
			Size = Vector3.new(len, 0.8, width - 1),
			CFrame = Layout.tableCFrame() * CFrame.new(capC.X, SKIRT_H + 0.3, -capC.Y) * CFrame.Angles(0, yaw, 0),
			Color = C.Stone,
			Material = M.Stone,
		})
	end
end

local function fence(parent: Instance, s: any)
	local a, b = Vector2.new(s.ax, s.ay), Vector2.new(s.bx, s.by)
	local m = Util.model("Fence", a, b, s.r, FENCE_H)
	if m then
		m.Name = "Fence_" .. s.id
		-- built in table coordinates (contract 10)
		Util.placeLocal(m, Layout.tableCFrame())
		m.Parent = parent
		return
	end
	local f = newModel("Fence_" .. s.id)
	f.Parent = parent
	Util.tseg(f, s.ax, s.ay, s.bx, s.by, s.r * 2, 0, FENCE_H, C.BoneShade, M.Bone, "Rail")
	for _, p in { a, b } do
		Util.part(f, {
			Name = "Joint",
			Shape = "Cylinder",
			Size = Vector3.new(FENCE_H + 0.4, s.r * 2 + 0.4, s.r * 2 + 0.4),
			CFrame = Layout.toWorldCFrame(p.X, p.Y, (FENCE_H + 0.4) / 2) * CFrame.Angles(0, 0, math.pi / 2),
			Color = C.Bone,
			Material = M.Bone,
		})
	end
end

-- Tags every part that rises above h 12 over the playfield, plus the whole Spine Ramp and Rex skull gate.
local function tagCameraFade(tbl: Model)
	local always: { [Instance]: boolean } = {}
	for _, name in { "SpineRamp", "RexSkullGate" } do
		local m = tbl:FindFirstChild(name)
		if m then
			always[m] = true
		end
	end
	local tableCF = Layout.tableCFrame()
	for _, d in tbl:GetDescendants() do
		if d:IsA("BasePart") then
			local tag = false
			local anc = d.Parent
			while anc and anc ~= tbl do
				if always[anc] then
					tag = true
					break
				end
				anc = anc.Parent
			end
			if not tag then
				local loc = tableCF:PointToObjectSpace(d.Position)
				local x, y = loc.X, -loc.Z
				local half = d.Size.Magnitude / 2
				if loc.Y + half > 12 and x > -90 and x < 106 and y > 0 and y < 320 then
					-- the corner of the part that is highest above the table plane
					local top = -math.huge
					for _, sx in { -0.5, 0.5 } do
						for _, sy in { -0.5, 0.5 } do
							for _, sz in { -0.5, 0.5 } do
								local w = d.CFrame * (d.Size * Vector3.new(sx, sy, sz))
								top = math.max(top, tableCF:PointToObjectSpace(w).Y)
							end
						end
					end
					tag = top > 12
				end
			end
			if tag then
				CollectionService:AddTag(d, "CameraFade")
			end
		end
	end
end

function Table.Build(world: Model): Model
	local L = Layout.Default
	local tbl = Instance.new("Model")
	tbl.Name = "Table"
	tbl.Parent = world

	local struct = Instance.new("Model")
	struct.Name = "Structure"
	struct.Parent = tbl

	-- Table bed and the stone support down to the valley floor
	Util.tpart(struct, -100, 118, -9, 334, -7.5, -1.5, C.MossDeep, M.Bone, "Bed")
	Util.tpart(struct, -100, 118, -9, 334, -90, -7.5, C.StoneDark, M.Stone, "Support")

	-- Floor zones (flush, top exactly at h 0)
	local floors = Instance.new("Model")
	floors.Name = "Floor"
	floors.Parent = tbl
	local x0, x1 = -90, 90
	Util.tpart(floors, x0, x1, 10, 100, -1.5, 0, C.MossLight, M.Bone, "FlipperZone")
	Util.tpart(floors, x0, x1, 100, 262, -1.5, 0, C.Moss, M.Bone, "GhostZone")
	Util.tpart(floors, x0, x1, 262, 300, -1.5, 0, C.MossLight, M.Bone, "LaneStrip")
	Util.tpart(floors, x0, x1, 300, 322, -1.5, 0, C.Moss, M.Bone, "TopArch")
	Util.tpart(floors, 90, 106, 0, 322, -1.5, 0, C.StoneDark, M.Stone, "LaunchLane")

	-- Outer rails: cliff skirting on the collider surface; inner rails: bone fences
	local rails = Instance.new("Model")
	rails.Name = "Rails"
	rails.Parent = tbl
	for _, s in L.segments do
		if s.id == "Bottom" then
			skirt(rails, s, 4, 7, -1)
		elseif isOuter(s, L.bounds) then
			skirt(rails, s, SKIRT_H, SKIRT_W, 0)
		elseif s.kind ~= "Sling" and string.sub(s.id, 1, 5) ~= "Guide" and string.sub(s.id, 1, 5) ~= "Sling" and s.id ~= "LaneFloor" then
			fence(rails, s)
		end
	end
	for _, a in L.arcs do
		skirtArc(rails, a)
	end
	for _, c in L.circles do
		if c.kind == "Post" and string.sub(c.id, 1, 5) ~= "Sling" then
			local m = get("Post", function()
				return Fallback.Post(c.r)
			end, c.r)
			m.Name = "Post_" .. c.id
			Util.placeLocal(m, Layout.toWorldCFrame(c.x, c.y, 0, 0))
			m.Parent = rails
		end
	end
	for i, g in L.guides do
		local m = Util.model("LaneGuide")
		if m then
			m.Name = "LaneGuide" .. i
			Util.placeFit(m, (g.ax + g.bx) / 2, (g.ay + g.by) / 2)
			m.Parent = rails
		else
			local f = newModel("LaneGuide" .. i)
			f.Parent = rails
			Util.tseg(f, g.ax, g.ay, g.bx, g.by, g.r * 2, 0, 5, C.BoneShade, M.Bone, "Guide")
		end
	end

	-- Flippers at rest
	local FL, FR = L.flippers.L, L.flippers.R
	local flL = get("Flipper", function()
		return Fallback.Flipper("L")
	end, "L")
	flL.Name = "FlipperL"
	-- PivotTo, exactly as Table/Flippers moves them (the model's pivot is the flipper axis on the surface)
	flL:PivotTo(Layout.toWorldCFrame(FL.px, FL.py, 0, FL.restDeg))
	flL.Parent = tbl
	local flR = get("Flipper", function()
		return Fallback.Flipper("R")
	end, "R")
	flR.Name = "FlipperR"
	-- the "R" model points along local -X, so its yaw is the mirrored rest angle (contract 9: -RestDeg of L)
	local yawR = if FR.restDeg > 90 then FR.restDeg - 180 else -FR.restDeg
	flR:PivotTo(Layout.toWorldCFrame(FR.px, FR.py, 0, yawR))
	flR.Parent = tbl

	-- Skull bumpers and the Nest Skull (face local +Z = down-table)
	for key, name in { L = "BumperL", R = "BumperR" } do
		local b = L.bumpers[key]
		local m = get("SkullBumper", Fallback.SkullBumper)
		m.Name = name
		Util.placeLocal(m, Layout.toWorldCFrame(b.x, b.y, 0, 0))
		m.Parent = tbl
	end
	-- BumperC (GDD 26.6): the 4th, smaller skull bumper; Layout's bumpers.C when WP-Table adds it, else (0, 165)
	do
		local bc = (L.bumpers :: any).C
		local bx, by = if bc then bc.x else 0, if bc then bc.y else 165
		local m = get("SkullBumper", Fallback.SkullBumper, if bc and bc.r then bc.r else 8)
		m.Name = "BumperC"
		Util.placeLocal(m, Layout.toWorldCFrame(bx, by, 0, 0))
		m.Parent = tbl
	end
	local nest = get("NestSkull", Fallback.NestSkull)
	nest.Name = "NestSkull"
	Util.placeLocal(nest, Layout.toWorldCFrame(L.bumpers.Nest.x, L.bumpers.Nest.y, 0, 0))
	nest.Parent = tbl

	-- Rib slingshots (built in table coordinates)
	for _, side in { "L", "R" } do
		-- corners from Layout (the engineer moved C to (-40, 61)); the builder takes the LEFT corners and mirrors "R"
		local SL = L.slings.L
		local m = get("RibSlingshot", function()
			return Fallback.RibSlingshot(side)
		end, side, SL.a, SL.b, SL.c)
		m.Name = "Sling" .. side
		Util.placeLocal(m, Layout.tableCFrame())
		m.Parent = tbl
	end

	-- The bone catapult (pivot = the ball rest point)
	local plunger = get("Catapult", Fallback.Catapult)
	plunger.Name = "Plunger"
	Util.placeLocal(plunger, Layout.toWorldCFrame(L.plungerRest.X, L.plungerRest.Y, 0, 0))
	plunger.Parent = tbl

	-- R-O-A-R lane plates
	local letters = Content.Signs.RoarLanes
	for i, lane in L.lanes do
		local m = get("LanePlate", function()
			return Fallback.LanePlate(letters[i])
		end, letters[i])
		m.Name = "Lane" .. lane.id
		Util.placeLocal(m, Layout.toWorldCFrame(lane.cx, L.rolloverY, 0, 0))
		m.Parent = tbl
	end

	-- Kickbacks (flush, in the outlanes)
	for _, side in { "L", "R" } do
		local bx = L.kickback[side]
		local m = get("Kickback", Fallback.Kickback)
		m.Name = "Kickback" .. side
		Util.placeLocal(m, Layout.toWorldCFrame((bx.x0 + bx.x1) / 2, (bx.y0 + bx.y1) / 2, 0, 0))
		m.Parent = tbl
	end

	-- Potion pads (flush rings at the pedestals)
	for id, ped in L.pedestals do
		local m = get("PotionPad", Fallback.PotionPad)
		m.Name = "PotionPad_" .. id
		Util.placeLocal(m, Layout.toWorldCFrame(ped.x, ped.y, 0, 0))
		-- empty pads stay dark so they never compete with footprints; only filled pads glow (round-1 F07)
		local ring = m:FindFirstChild("Ring", true)
		if ring and ring:IsA("BasePart") then
			ring.Color = C.Tar
			ring.Transparency = 0.3
		end
		m.Parent = tbl
	end

	-- Tar Pit (x -89..89, y 0..10)
	local tar = get("TarPit", Fallback.TarPit)
	tar.Name = "TarPit"
	if Util.Models and Util.Models.TarPit then
		Util.placeFit(tar, 0, 5)
	else
		Util.placeLocal(tar, Layout.tableCFrame())
	end
	-- Make it read as a pool, not a line (round-1 F06): the surface sits just under the floor (top at h -0.05),
	-- an emerald lip glows along both long edges, and the bubbles emit at Rate 8.
	local pool = tar:FindFirstChild("Pool", true)
	if pool and pool:IsA("BasePart") then
		local tc = Layout.tableCFrame()
		local localCf = tc:ToObjectSpace(pool.CFrame)
		local topH = localCf.Position.Y + pool.Size.Y / 2
		pool.CFrame = tc * CFrame.new(0, -0.05 - topH, 0) * localCf
		local bubbles = pool:FindFirstChildWhichIsA("ParticleEmitter", true)
		if bubbles then
			bubbles.Rate = 8
		end
		local glowParts: { BasePart } = {}
		for _, d in tar:GetDescendants() do
			if d:IsA("BasePart") and d.Material == M.Glow then
				table.insert(glowParts, d)
			end
		end
		for _, edgeY in { 0.15, 9.85 } do
			local has = false
			for _, g in glowParts do
				local gy = -tc:ToObjectSpace(g.CFrame).Position.Z
				if math.abs(gy - edgeY) < 1 then
					has = true
				end
			end
			if not has then
				local strip = Util.tpart(tar, -88.5, 88.5, edgeY - 0.3, edgeY + 0.3, -0.2, 0.1, C.TarGlow, M.Glow, "Glow")
				strip.CastShadow = false
			end
		end
	end
	tar.Parent = tbl

	-- Spine Ramp, its arrows and the stone Rex skull gate
	local ramp = get("SpineRamp", function()
		return Fallback.SpineRamp(L.rampPath)
	end, L.rampPath)
	ramp.Name = "SpineRamp"
	Util.placeLocal(ramp, Layout.tableCFrame())
	ramp.Parent = tbl

	local arrows = get("RampArrow", Fallback.RampArrow)
	arrows.Name = "RampArrow"
	if Util.Models and Util.Models.RampArrow then
		local ch = L.rampChannel
		Util.placeFit(arrows, (ch.x0 + ch.x1) / 2, 162.5)
	else
		Util.placeLocal(arrows, Layout.tableCFrame())
	end
	arrows.Parent = tbl

	local gate = get("RexSkullGate", Fallback.RexSkullGate)
	gate.Name = "RexSkullGate"
	Util.placeLocal(gate, Layout.tableCFrame()) -- built in table coordinates
	gate.Parent = tbl
	-- the rock the skull juts out of (its back merges into the cliff; the face stays on the rail line)
	Util.tpart(struct, -114, -89.4, 241, 272, 0, 30, C.StoneDark, M.Stone, "SkullRock")
	Util.tpart(struct, -112, -92, 243, 270, 30, 33, C.Stone, M.Stone, "SkullRockCap")

	-- Signs by the table (flavour; outside the ball's space)
	local signs = Instance.new("Model")
	signs.Name = "Signs"
	signs.Parent = tbl
	-- on the first cliff step, clear of the rails (nothing solid-looking in the ball's space)
	local camPoint = Layout.toWorld(0, -60, 70)
	local function ledgeSign(name: string, key: string, steps: any, y: number, w: number)
		local base = Valley.ledgePoint(steps, 1, y, 0.5)
		Signs.make(signs, name, key, w, 7, "Ranger", CFrame.lookAt(base, Vector3.new(camPoint.X, base.Y, camPoint.Z)), camPoint)
	end
	ledgeSign("TarPitSign", "TarPit", Valley.LEFT, 16, 12)
	ledgeSign("SpineRampSign", "SpineRamp", Valley.LEFT, 128, 12)
	ledgeSign("CatapultSign", "Catapult", Valley.RIGHT, 36, 12)

	tagCameraFade(tbl)
	return tbl
end

return Table
