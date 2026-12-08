--!strict
--[[
	Layout: all table geometry as data (GDD 4.3 and 4.4; design/contract.md 3.2 and 9). One source of truth for the
	sim, World, the server validators, Hunt and the checks. Owner: gameplay-engineer (WP-Table).

	Units are studs in TABLE coordinates: (0, 0) = bottom centre of the playfield, +x right (looking up-table),
	+y up-table, h = height above the playfield surface. Every collider is a capsule segment (with radius r), a circle
	or an arc. Pure data plus pure functions: no services are touched at require time.

	Layout.Default: LayoutData
	Layout.Empty: LayoutData                      -- bounds only, no colliders (the fall-time check)
	Layout.tableCFrame(): CFrame                  -- Config.Table.Origin * CFrame.Angles(rad(TiltDeg), 0, 0)
	Layout.toWorld(x, y, h?): Vector3             -- tableCFrame() * Vector3.new(x, h or 0, -y)
	Layout.toWorldCFrame(x, y, h?, yawDeg?): CFrame
		-- yaw is in the table plane, CCW from table +x; a model whose local +X is "forward" points along yawDeg
	Layout.toTable(world: Vector3): (x, y, h)
	Layout.distanceToSolid(layout, x, y): number  -- signed distance from (x, y) to the nearest static collider SURFACE
	                                               -- (negative = inside a solid); flippers excluded
	Layout.computeEdges(layout): { { number } }   -- the GDD 4.4 waypoint linking rule, sorted pairs { a, b } with a < b
	Layout.rampPoint(u: number): Vector3          -- the ramp ride (Catmull-Rom through rampPath, chord-length paced),
	                                               -- u = 0..1, returns table (x, y, h) of the orb centre
	Layout.ArcRail = 1                            -- an Arc's solid face sits at r - ArcRail (the rail's half thickness)

	Engineer moves (GDD 4.3 allows +-4 studs; recorded here and reported to the game-designer). The headless M1 checks
	found a pocket: the flipper's pivot knuckle (r 3.5) stood 5.9 studs proud of the inlane guide SepL, so a ball rolling
	down the inlane stopped dead against it (touching a flipper, so the stuck kick never fired). Fixed by:
	- Flipper pivots (+-31, 46) -> (+-31, 43.5). Rest tips now about (+-8.0, 31.3), up tips about (+-9.0, 57.3).
	- SepL/R guide end (-+35, 44) -> (-+33.5, 47): the guide now runs flush onto the knuckle (bump -0.02, no gap).
	- SlingL/R corner C (-+40, 58) -> (-+39, 61.5): keeps the inlane exit between C and the guide at 8.2 studs (it
	  was 7.2: a normal ball wedged there, and the 3.4..8 clearance rule failed). Kick normal (0.896, 0.443).
	- Ramp channel cap (-74, 206) -> (-58, 206) became a shallow peak through (-66, 210) (RampCapL, RampCapR): balls
	  landed on the flat cap and rested there (the bot's only stuck kicks).
	- The plunger lane floor is the segment (90, 9.5) -> (106, 9.5) with r 0.5, so its top is y 10 (GDD) and the ball
	  rests at (98, 14).
	- Ramp mouth (round-1 F03, after T4 failed): RampWallR and RampPostR start at y 155 instead of 140, so the channel
	  is open on its right side between y 140 and 155. A left-flipper shot from the cradle crosses x = -58 at y 134-150
	  moving up-left; at 140 it hit RampPostR (delays 31-38). With the side opening and Ramp.MakeY 180 the cradle
	  window is 8 steps (33 ms; 2 at v47), the Competent bot makes the ramp on about 21% of balls (600 balls), and
	  the outlane share and ball life are unchanged within noise. RAMP_PATH starts at the make line (-66, 180).
	- GDD 26.6 (owner redesign): a 4th bumper BumperC (0, 165) r 8 (kind Bumper, bumpers.C). The shorter flippers and
	  the gate removal are held back (TableTuning Flipper.Length / OutlaneGate: the bot sweep put that table at about
	  27 s of ball life; DESIGN ISSUE). Producer ruling (round 2): Flipper.Length 25 with the gates kept, and the left
	  ramp wall and RampPostL move from x -74 to -72.5 (RAMP_WALL_L_X) so the left orbit passes a GIANT. Waypoint 9 (0, 160) -> (0, 140) (it was inside BumperC); the
	  edge 9-11 is now blocked by BumperC and 2-9, 4-9, 7-9 are new. Pedestal RP1 (-20, 170) -> (-22, 176): BumperC
	  left it 12.6 from geometry (>= 14 needed); it is now 16.1 from BumperC and BumperL.
]]

local Config = require(script.Parent.Config)

export type Kind = "Wall" | "Post" | "Bumper" | "Sling" | "Gate" | "NestSkull" | "FlipperGuard"
export type Seg = {
	id: string,
	ax: number,
	ay: number,
	bx: number,
	by: number,
	r: number,
	kind: Kind,
	restitution: number,
	kickNX: number?,
	kickNY: number?,
}
export type Circle = { id: string, x: number, y: number, r: number, kind: Kind, restitution: number }
export type Arc = {
	id: string,
	cx: number,
	cy: number,
	r: number,
	fromDeg: number,
	toDeg: number,
	kind: Kind,
	restitution: number,
}
export type Box = { x0: number, x1: number, y0: number, y1: number }
export type FlipperDef = {
	side: "L" | "R",
	px: number,
	py: number,
	length: number,
	pivotR: number,
	tipR: number,
	restDeg: number,
	upDeg: number,
}
export type Lane = { id: "R1" | "O" | "A" | "R2", index: number, x0: number, x1: number, cx: number }
export type Eye = { index: number, x: number, y: number, angleDeg: number, halfWidthDeg: number }
export type Pedestal = { id: string, x: number, y: number, when: "Always" | "Crowd" | "Rampage" }
export type SlingDef = { a: Vector2, b: Vector2, c: Vector2, kickNormal: Vector2 }
export type LayoutData = {
	segments: { Seg },
	circles: { Circle },
	arcs: { Arc },
	flippers: { L: FlipperDef, R: FlipperDef },
	solidFlippers: boolean?, -- false only in Layout.Empty
	bumpers: { L: Circle, R: Circle, C: Circle, Nest: Circle },
	slings: { L: SlingDef, R: SlingDef },
	lanes: { Lane },
	rolloverY: number,
	guides: { Seg },
	rampChannel: Box,
	rampMakeY: number,
	rampExit: { pos: Vector2, vel: Vector2 },
	rampPath: { Vector3 },
	outlanes: { L: Box, R: Box },
	kickback: { L: Box, R: Box },
	inlanes: { L: Box, R: Box },
	eyes: { Eye },
	nestMouth: Vector2,
	plungerRest: Vector2,
	laneGate: Seg,
	launchLane: Box,
	drainY: number,
	bounds: Box,
	playHalfWidth: number,
	pedestals: { [string]: Pedestal },
	waypoints: { Vector2 },
	edges: { { number } },
	expectedEdges: { { number } },
	rexArea: Box,
}

local Layout = {}

Layout.ArcRail = 1

local P = Config.Physics
local WALL_E = P.WallRestitution
local POST_E = P.PostRestitution
local RAIL_R = 1

---------------------------------------------------------------------------------------------------------------------
-- Pure distance helpers (Sim/Collide has the fast versions with normals)
---------------------------------------------------------------------------------------------------------------------
local function segDistance(px: number, py: number, s: Seg): number
	local dx, dy = s.bx - s.ax, s.by - s.ay
	local len2 = dx * dx + dy * dy
	local t = 0
	if len2 > 0 then
		t = math.clamp(((px - s.ax) * dx + (py - s.ay) * dy) / len2, 0, 1)
	end
	local qx, qy = s.ax + dx * t - px, s.ay + dy * t - py
	return math.sqrt(qx * qx + qy * qy) - s.r
end

local function angleIn(deg: number, fromDeg: number, toDeg: number): boolean
	local span = (toDeg - fromDeg) % 360
	local rel = (deg - fromDeg) % 360
	return rel <= span
end

local function arcDistance(px: number, py: number, a: Arc): number
	local dx, dy = px - a.cx, py - a.cy
	local d = math.sqrt(dx * dx + dy * dy)
	local deg = math.deg(math.atan2(dy, dx))
	if angleIn(deg, a.fromDeg, a.toDeg) then
		return (a.r - Layout.ArcRail) - d
	end
	-- beyond the arc's ends: distance to the end caps
	local best = math.huge
	for _, ang in { a.fromDeg, a.toDeg } do
		local ex, ey = a.cx + a.r * math.cos(math.rad(ang)), a.cy + a.r * math.sin(math.rad(ang))
		local e = math.sqrt((px - ex) ^ 2 + (py - ey) ^ 2) - Layout.ArcRail
		if e < best then
			best = e
		end
	end
	return best
end

---------------------------------------------------------------------------------------------------------------------
-- Builders
---------------------------------------------------------------------------------------------------------------------
local function seg(id: string, ax: number, ay: number, bx: number, by: number, r: number, kind: Kind, e: number): Seg
	return { id = id, ax = ax, ay = ay, bx = bx, by = by, r = r, kind = kind, restitution = e }
end

local function circle(id: string, x: number, y: number, r: number, kind: Kind, e: number): Circle
	return { id = id, x = x, y = y, r = r, kind = kind, restitution = e }
end

local function box(x0: number, x1: number, y0: number, y1: number): Box
	return { x0 = x0, x1 = x1, y0 = y0, y1 = y1 }
end

-- bottom of the ramp channel's right wall (the left wall starts at 140); the side opening is the ramp mouth
-- Round 2 (Flipper.Length 25, RAMP_WALL_L_X -72.5): 168 and no RampPostR. The cradle shots for delays 36-37 cross
-- x = -58 at y 160-165 and clipped the r 2 post; the bare wall end (r 1) lets them in. Sweep (left window steps,
-- MakeY 176/180): side 155 with post 3/3; 160-166 4/4 (with or without post); 170 no post 6/3; 168 no post 6 at
-- 174-178. Bot (3 x 200): 168/178 ramp 24.2%, Competent 50.7 s; 170/176 25.8%; funnel variants 6-8 steps but 37%.
local RAMP_SIDE_Y = 168
-- the channel's left wall (GDD 4.3 had -74). Round-2 ruling: the left orbit between RailL (-90) and this wall must pass
-- a GIANT (r 7.2, 14.4 across): at -72.5 the orbit is 15.5 wide (14.5 at RampPostL), so it no longer wedges there
local RAMP_WALL_L_X = -72.5

local RAMP_PATH: { Vector3 } = {
	Vector3.new(-66, Config.Ramp.MakeY, 0), -- the make line, so the ride starts where the ball crossed it
	Vector3.new(-66, 194, 2),
	Vector3.new(-66, 204, 22),
	Vector3.new(-69, 211, 31),
	Vector3.new(-84, 226, 42),
	Vector3.new(-104, 240, 48),
	Vector3.new(-108, 256, 50),
	Vector3.new(-92, 263, 44),
	Vector3.new(-60, 257, 32),
	Vector3.new(-52, 256, 4),
}

local WAYPOINTS: { Vector2 } = {
	Vector2.new(-24, 88),
	Vector2.new(0, 96),
	Vector2.new(24, 88),
	Vector2.new(-48, 124),
	Vector2.new(-16, 124),
	Vector2.new(16, 124),
	Vector2.new(48, 124),
	Vector2.new(-36, 158),
	Vector2.new(0, 140),
	Vector2.new(36, 158),
	Vector2.new(0, 190),
	Vector2.new(66, 186),
	Vector2.new(-60, 236),
	Vector2.new(-18, 252),
	Vector2.new(18, 252),
	Vector2.new(60, 236),
	Vector2.new(-40, 224),
	Vector2.new(40, 224),
}

local EXPECTED_EDGES: { { number } } = {
	{ 1, 2 }, { 1, 3 }, { 1, 4 }, { 1, 5 }, { 1, 6 }, { 2, 3 }, { 2, 4 }, { 2, 5 }, { 2, 6 }, { 2, 7 },
	{ 2, 9 }, { 3, 5 }, { 3, 6 }, { 3, 7 }, { 4, 5 }, { 4, 8 }, { 4, 9 }, { 5, 6 }, { 5, 8 }, { 5, 9 },
	{ 6, 7 }, { 6, 9 }, { 6, 10 }, { 7, 9 }, { 7, 10 }, { 8, 9 }, { 8, 11 }, { 9, 10 }, { 10, 11 }, { 10, 12 },
	{ 11, 17 }, { 11, 18 }, { 12, 16 }, { 12, 18 }, { 13, 14 }, { 13, 17 }, { 14, 15 }, { 14, 17 }, { 15, 16 }, { 15, 18 },
	{ 16, 18 },
}

local function buildDefault(): LayoutData
	local segments: { Seg } = {}
	local circles: { Circle } = {}
	local function addSeg(s: Seg): Seg
		table.insert(segments, s)
		return s
	end
	local function addCircle(c: Circle): Circle
		table.insert(circles, c)
		return c
	end

	-- Outline (not mirrored)
	addSeg(seg("RailL", -90, 0, -90, 280, RAIL_R, "Wall", WALL_E))
	addSeg(seg("RailTop", -50, 320, 66, 320, RAIL_R, "Wall", WALL_E))
	addSeg(seg("LaneOuter", 106, 280, 106, 0, RAIL_R, "Wall", WALL_E))
	addSeg(seg("RailR", 90, 8, 90, 272, RAIL_R, "Wall", WALL_E))
	addSeg(seg("Bottom", -90, 0, 106, 0, RAIL_R, "Wall", WALL_E))
	addSeg(seg("LaneFloor", 90, 9.5, 106, 9.5, 0.5, "Wall", WALL_E))
	local gate = addSeg(seg("LaneGate", 106, 280, 90, 272, RAIL_R, "Gate", WALL_E))

	local arcs: { Arc } = {
		{ id = "ArcTL", cx = -50, cy = 280, r = 40, fromDeg = 90, toDeg = 180, kind = "Wall", restitution = WALL_E },
		{ id = "ArcTR", cx = 66, cy = 280, r = 40, fromDeg = 0, toDeg = 90, kind = "Wall", restitution = WALL_E },
	}

	-- Mirrored pieces: s = -1 for the left side, +1 for the right side
	local slings: { [string]: SlingDef } = {}
	for _, side in { "L", "R" } do
		local s = if side == "L" then -1 else 1
		-- Outlane/inlane separator: capsule polyline r 1.2 plus a rubber post r 2.5
		addSeg(seg("Sep" .. side .. "1", 76 * s, 112, 76 * s, 64, 1.2, "Wall", WALL_E))
		addSeg(seg("Sep" .. side .. "2", 76 * s, 64, 33.5 * s, 47, 1.2, "Wall", WALL_E))
		addCircle(circle("SepPost" .. side, 76 * s, 112, 2.5, "Post", POST_E))
		-- Rib slingshot: triangle A, B, C (C moved, see the header)
		local ax, ay, bx, by, cx, cy = 60 * s, 104, 60 * s, 70, 39 * s, 61.5
		local fx, fy = cx - ax, cy - ay
		local flen = math.sqrt(fx * fx + fy * fy)
		-- outward normal of A->C: perpendicular, pointing away from B
		local nx, ny = -fy / flen, fx / flen
		if (bx - ax) * nx + (by - ay) * ny > 0 then
			nx, ny = -nx, -ny
		end
		local kick = seg("Sling" .. side .. "Kick", ax, ay, cx, cy, 2, "Sling", POST_E)
		kick.kickNX, kick.kickNY = nx, ny
		addSeg(kick)
		addSeg(seg("Sling" .. side .. "AB", ax, ay, bx, by, 2, "Wall", WALL_E))
		addSeg(seg("Sling" .. side .. "BC", bx, by, cx, cy, 2, "Wall", WALL_E))
		addCircle(circle("Sling" .. side .. "PostA", ax, ay, 2, "Post", POST_E))
		addCircle(circle("Sling" .. side .. "PostB", bx, by, 2, "Post", POST_E))
		addCircle(circle("Sling" .. side .. "PostC", cx, cy, 2, "Post", POST_E))
		slings[side] = {
			a = Vector2.new(ax, ay),
			b = Vector2.new(bx, by),
			c = Vector2.new(cx, cy),
			kickNormal = Vector2.new(nx, ny),
		}
	end

	-- One-way outlane gates (GDD 24.3 T2, QA-04): solid only for a ball coming down onto them (the LaneGate rule), so a
	-- rail-hugging ball is turned into the inlane while kickback shots pass up through them. GDD 26.6 removes them; they
	-- stay until the designer rules on the T1 sweep (Config.OutlaneGate notes)
	local OG = Config.OutlaneGate
	addSeg(seg("OutlaneGateL", -90, OG.TopY, -OG.TipX, OG.TipY, 1, "Gate", WALL_E))
	addSeg(seg("OutlaneGateR", 90, OG.TopY, OG.TipX, OG.TipY, 1, "Gate", WALL_E))

	-- Spine Ramp channel (left only)
	addSeg(seg("RampWallL", RAMP_WALL_L_X, 140, RAMP_WALL_L_X, 206, RAIL_R, "Wall", WALL_E))
	-- the right wall starts at RAMP_SIDE_Y with no post: a shot from the left cradle enters the mouth from the right
	addSeg(seg("RampWallR", -58, RAMP_SIDE_Y, -58, 206, RAIL_R, "Wall", WALL_E))
	addSeg(seg("RampCapL", RAMP_WALL_L_X, 206, -66, 210, RAIL_R, "Wall", WALL_E))
	addSeg(seg("RampCapR", -66, 210, -58, 206, RAIL_R, "Wall", WALL_E))
	addCircle(circle("RampPostL", RAMP_WALL_L_X, 140, 2, "Post", POST_E))

	-- R-O-A-R lane guides
	local guides: { Seg } = {}
	for i, gx in { -48, -24, 0, 24, 48 } do
		table.insert(guides, addSeg(seg("Guide" .. i, gx, 266, gx, 294, 1.5, "Wall", WALL_E)))
	end

	-- Bumpers
	local bumperE = Config.Bumper.SoftRestitution
	local bumperL = addCircle(circle("BumperL", -34, 198, 9, "Bumper", bumperE))
	local bumperR = addCircle(circle("BumperR", 34, 198, 9, "Bumper", bumperE))
	-- GDD 26.6: the small fossil skull below the triangle; it sends balls back down the middle
	local bumperC = addCircle(circle("BumperC", 0, 165, 8, "Bumper", bumperE))
	local nest = addCircle(circle("NestSkull", 0, 228, 13, "NestSkull", bumperE))

	local eyes: { Eye } = {}
	for i, ang in Config.Nest.EyeAnglesDeg do
		table.insert(eyes, {
			index = i,
			x = nest.x + nest.r * math.cos(math.rad(ang)),
			y = nest.y + nest.r * math.sin(math.rad(ang)),
			angleDeg = ang,
			halfWidthDeg = Config.Nest.EyeHalfWidthDeg,
		})
	end

	local F = Config.Flipper
	local flippers = {
		L = {
			side = "L" :: "L",
			px = -31,
			py = 43.5,
			length = F.Length,
			pivotR = F.PivotRadius,
			tipR = F.TipRadius,
			restDeg = F.RestDeg,
			upDeg = F.UpDeg,
		},
		R = {
			side = "R" :: "R",
			px = 31,
			py = 43.5,
			length = F.Length,
			pivotR = F.PivotRadius,
			tipR = F.TipRadius,
			restDeg = 180 - F.RestDeg,
			upDeg = 180 - F.UpDeg,
		},
	}

	local lanes: { Lane } = {
		{ id = "R1", index = 1, x0 = -48, x1 = -24, cx = -36 },
		{ id = "O", index = 2, x0 = -24, x1 = 0, cx = -12 },
		{ id = "A", index = 3, x0 = 0, x1 = 24, cx = 12 },
		{ id = "R2", index = 4, x0 = 24, x1 = 48, cx = 36 },
	}

	local data: LayoutData = {
		segments = segments,
		circles = circles,
		arcs = arcs,
		flippers = flippers,
		solidFlippers = true,
		bumpers = { L = bumperL, R = bumperR, C = bumperC, Nest = nest },
		slings = { L = slings.L, R = slings.R },
		lanes = lanes,
		rolloverY = 280,
		guides = guides,
		rampChannel = box(RAMP_WALL_L_X, -58, 140, 206),
		rampMakeY = Config.Ramp.MakeY,
		rampExit = { pos = Config.Ramp.ExitPos, vel = Config.Ramp.ExitVel },
		rampPath = RAMP_PATH,
		outlanes = { L = box(-90, -76, 0, 112), R = box(76, 90, 0, 112) },
		kickback = { L = box(-90, -77, 18, 34), R = box(77, 90, 18, 34) },
		inlanes = { L = box(-76, -60, 44, 112), R = box(60, 76, 44, 112) },
		eyes = eyes,
		nestMouth = Config.Nest.ExitPos,
		plungerRest = Config.Plunger.RestPos,
		laneGate = gate,
		launchLane = box(90, 106, 0, 280),
		drainY = Config.Game.DrainY,
		bounds = box(Config.Table.MinX, Config.Table.MaxX, Config.Table.MinY, Config.Table.MaxY),
		playHalfWidth = Config.Table.PlayHalfWidth,
		pedestals = {
			P1 = { id = "P1", x = -40, y = 130, when = "Always" },
			P2 = { id = "P2", x = 44, y = 150, when = "Always" },
			P3 = { id = "P3", x = 0, y = 120, when = "Crowd" },
			RP1 = { id = "RP1", x = -22, y = 176, when = "Rampage" },
			RP2 = { id = "RP2", x = 60, y = 236, when = "Rampage" },
			RP3 = { id = "RP3", x = -62, y = 240, when = "Rampage" },
		},
		waypoints = WAYPOINTS,
		edges = {},
		expectedEdges = EXPECTED_EDGES,
		rexArea = box(-70, 70, 60, 260),
	}
	data.edges = Layout.computeEdges(data)
	return data
end

---------------------------------------------------------------------------------------------------------------------
-- Functions
---------------------------------------------------------------------------------------------------------------------
function Layout.tableCFrame(): CFrame
	return Config.Table.Origin * CFrame.Angles(math.rad(Config.Table.TiltDeg), 0, 0)
end

function Layout.toWorld(x: number, y: number, h: number?): Vector3
	return Layout.tableCFrame() * Vector3.new(x, h or 0, -y)
end

function Layout.toWorldCFrame(x: number, y: number, h: number?, yawDeg: number?): CFrame
	return Layout.tableCFrame() * CFrame.new(x, h or 0, -y) * CFrame.Angles(0, math.rad(yawDeg or 0), 0)
end

function Layout.toTable(world: Vector3): (number, number, number)
	local l = Layout.tableCFrame():PointToObjectSpace(world)
	return l.X, -l.Z, l.Y
end

function Layout.distanceToSolid(layout: LayoutData, x: number, y: number): number
	local best = math.huge
	for _, s in layout.segments do
		local d = segDistance(x, y, s)
		if d < best then
			best = d
		end
	end
	for _, c in layout.circles do
		local d = math.sqrt((x - c.x) ^ 2 + (y - c.y) ^ 2) - c.r
		if d < best then
			best = d
		end
	end
	for _, a in layout.arcs do
		local d = arcDistance(x, y, a)
		if d < best then
			best = d
		end
	end
	return best
end

function Layout.computeEdges(layout: LayoutData): { { number } }
	local edges: { { number } } = {}
	local wps = layout.waypoints
	local linkDist = 56
	local bumpers = { layout.bumpers.L, layout.bumpers.R, layout.bumpers.C, layout.bumpers.Nest }
	for i = 1, #wps do
		for j = i + 1, #wps do
			local a, b = wps[i], wps[j]
			if (b - a).Magnitude <= linkDist then
				local clear = true
				for _, bm in bumpers do
					local probe = seg("", a.X, a.Y, b.X, b.Y, 0, "Wall", 0)
					if segDistance(bm.x, bm.y, probe) <= bm.r + 4 then
						clear = false
						break
					end
				end
				if clear then
					table.insert(edges, { i, j })
				end
			end
		end
	end
	return edges
end

-- Ramp ride: Catmull-Rom through RAMP_PATH, paced by chord length so the orb moves at an even speed.
local rampLengths: { number } = {}
local rampTotal = 0
do
	for i = 1, #RAMP_PATH - 1 do
		local l = (RAMP_PATH[i + 1] - RAMP_PATH[i]).Magnitude
		rampLengths[i] = l
		rampTotal += l
	end
end

local function catmull(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: number): Vector3
	local t2, t3 = t * t, t * t * t
	return (p1 * 2 + (p2 - p0) * t + (p0 * 2 - p1 * 5 + p2 * 4 - p3) * t2 + (p1 * 3 - p0 - p2 * 3 + p3) * t3) * 0.5
end

function Layout.rampPoint(u: number): Vector3
	local n = #RAMP_PATH
	local target = math.clamp(u, 0, 1) * rampTotal
	local i = 1
	while i < n - 1 and target > rampLengths[i] do
		target -= rampLengths[i]
		i += 1
	end
	local t = if rampLengths[i] > 0 then math.clamp(target / rampLengths[i], 0, 1) else 0
	local p0 = RAMP_PATH[math.max(i - 1, 1)]
	local p1 = RAMP_PATH[i]
	local p2 = RAMP_PATH[i + 1]
	local p3 = RAMP_PATH[math.min(i + 2, n)]
	return catmull(p0, p1, p2, p3, t)
end

Layout.Default = buildDefault()

local function buildEmpty(): LayoutData
	local d = buildDefault()
	d.segments = {}
	d.circles = {}
	d.arcs = {}
	d.guides = {}
	d.solidFlippers = false
	return d
end

Layout.Empty = buildEmpty()

return Layout
