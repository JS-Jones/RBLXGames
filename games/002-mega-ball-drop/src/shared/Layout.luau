--!strict
--[[
	Layout: all machine and plaza geometry as data (owner: gameplay-engineer; contract §5-§6). Pure; every agent reads it.
	Coordinates are WORLD space. The board is the plane z = Board.Z; board x = world X, board y = world Y.
	2D colliders (for Shared/Sim) are in board (x, y).

	Layout.Board        { XMin, XMax, YMin, YMax, Z, ZBack, ZGlass }
	Layout.Pegs         { { id, row, col, x, y, r } }   124 pegs, id = row * 100 + col
	Layout.PegById      { [id]: peg }
	Layout.Kickers      { { id, ax, ay, bx, by, r } }   12 capsules, ids 9001-9012 (scored like pegs)
	Layout.Walls        { { id, ax, ay, bx, by, r, kind } }   side walls, floor, bin dividers (kind "Wall"|"Floor"|"Divider")
	Layout.Bins         { { index, x, x0, x1 } }        11 bins (floor y 0, dividers 6 tall at x = +-5 .. +-45)
	Layout.binAt(x): number                             the bin index under board x
	Layout.laneX(lane): number                          ring lane 1..11 -> x
	Layout.Decks        { { index, y, zone = { min: Vector3, max: Vector3 }, Bounce: Vector3, Entry: Vector3,
	                        SlideEntry: Vector3 } }     deck top y; the zone is where a standing HRP counts as "on deck"
	Layout.railPos(deck, x): Vector3                    the rider's HumanoidRootPart position on that deck's rail
	Layout.Slides       { { Vector3 } } per deck        the rider's HRP path (the trough floor is 3 studs below)
	Layout.SlideExit    Vector3 (ground point; the server pivots the HRP to SlideExit + (0, 3, 0))
	Layout.Pile         { Center: Vector3, Radius }     Layout.UpgradeBooth / LiftBench / Treadmill / Spawn: Vector3
	Layout.Ring / Layout.Cup   heights and sizes (mirrors Config)
]]

local Config = require(script.Parent.Config)

local Layout = {}

Layout.Board = { XMin = -55, XMax = 55, YMin = 0, YMax = 121, Z = -60, ZBack = -63, ZGlass = -57 }

export type Peg = { id: number, row: number, col: number, x: number, y: number, r: number }
export type Capsule = { id: number, ax: number, ay: number, bx: number, by: number, r: number, kind: string }

-- Pegs: 13 rows at y = 110 - 8 (r - 1); odd rows x = -45..45 (10 pegs), even rows x = -40..40 (9 pegs).
local pegs: { Peg } = {}
local pegById: { [number]: Peg } = {}
for row = 1, 13 do
	local y = 110 - 8 * (row - 1)
	local odd = row % 2 == 1
	local n = if odd then 10 else 9
	local x0 = if odd then -45 else -40
	for col = 1, n do
		local p = { id = row * 100 + col, row = row, col = col, x = x0 + 10 * (col - 1), y = y, r = 0.8 }
		table.insert(pegs, p)
		pegById[p.id] = p
	end
end
Layout.Pegs = pegs
Layout.PegById = pegById
Layout.PegRows = 13
Layout.PegLength = 6

-- Kickers: on each even row, a capsule from (+-55, y + 3) to (+-47, y - 1), radius 0.6. Left = odd id, right = even.
local kickers: { Capsule } = {}
do
	local k = 0
	for row = 2, 12, 2 do
		local y = 110 - 8 * (row - 1)
		k += 1
		table.insert(kickers, { id = 9000 + 2 * k - 1, ax = -55, ay = y + 3, bx = -47, by = y - 1, r = 0.6, kind = "Kicker" })
		table.insert(kickers, { id = 9000 + 2 * k, ax = 55, ay = y + 3, bx = 47, by = y - 1, r = 0.6, kind = "Kicker" })
	end
end
Layout.Kickers = kickers

-- Walls, floor and bin dividers (ids 9500+; they never score).
local walls: { Capsule } = {
	{ id = 9501, ax = -55, ay = -5, bx = -55, by = 130, r = 0, kind = "Wall" },
	{ id = 9502, ax = 55, ay = -5, bx = 55, by = 130, r = 0, kind = "Wall" },
	{ id = 9503, ax = -55, ay = 0, bx = 55, by = 0, r = 0, kind = "Floor" },
}
for i = 1, 10 do
	local x = -45 + 10 * (i - 1)
	table.insert(walls, { id = 9510 + i, ax = x, ay = 0, bx = x, by = 6, r = 0.25, kind = "Divider" })
end
Layout.Walls = walls
Layout.DividerHeight = 6

local bins = {}
for i = 1, 11 do
	local x = -50 + 10 * (i - 1)
	table.insert(bins, { index = i, x = x, x0 = x - 5, x1 = x + 5 })
end
Layout.Bins = bins

function Layout.binAt(x: number): number
	local i = math.floor((x + 55) / 10) + 1
	return math.clamp(i, 1, 11)
end

function Layout.laneX(lane: number): number
	return -50 + 10 * (lane - 1)
end

-- Ring and cup (mirrors Config, for builders).
Layout.Ring = { Y = Config.Ring.Y, Width = Config.Ring.Width, Height = 5, Tube = 0.6 }
Layout.Cup = {
	Y = Config.Cup.Y,
	Opening = Config.Cup.Opening,
	Outer = Config.Cup.Outer,
	WallBottom = Config.Cup.WallBottom,
	WallTop = Config.Cup.WallTop,
}

-- Decks: x -55..55, z -57..-49, 1 thick, tops at y 40 / 71.5 / 115. The rider's HRP stands 3 above the top at z -53.
Layout.RailZ = -53
Layout.RiderHeight = 3
local decks = {}
for i, d in Config.Decks do
	local y = d.Y
	table.insert(decks, {
		index = i,
		y = y,
		zone = { min = Vector3.new(-57, y - 1, -58), max = Vector3.new(57, y + 9, -48) },
		Bounce = Vector3.new(-64, y + Layout.RiderHeight, -53), -- the stair landing west of the deck
		Entry = Vector3.new(-60, y, -53), -- where the stairs' bridge meets the deck (west end)
		SlideEntry = Vector3.new(60, y, -53), -- the slide entrance (east end)
	})
end
Layout.Decks = decks

function Layout.railPos(deck: number, x: number): Vector3
	return Vector3.new(x, Config.Decks[deck].Y + Layout.RiderHeight, Layout.RailZ)
end

function Layout.inZone(deck: number, p: Vector3): boolean
	local z = decks[deck].zone
	return p.X >= z.min.X and p.X <= z.max.X and p.Y >= z.min.Y and p.Y <= z.max.Y and p.Z >= z.min.Z and p.Z <= z.max.Z
end

-- Slides: east side. Each deck's path: off the deck's east end -> a helix down outside the east tower (centre
-- x 76, z -50, radius 8) -> a ground-level run-out west along z -43 -> the exit near the Pile. Points are the
-- rider's HRP (the trough floor is RiderHeight below).
Layout.SlideExit = Vector3.new(-28, 0, -30)
Layout.SlideHelix = { Center = Vector3.new(76, 0, -50), Radius = 8, StudsPerTurn = 30 }
local slides = {}
for i, d in Config.Decks do
	local pts: { Vector3 } = {}
	local top = d.Y + Layout.RiderHeight
	table.insert(pts, Vector3.new(56, top, -53))
	table.insert(pts, Vector3.new(62, top - 0.5, -53))
	local hc = Layout.SlideHelix
	local yEnd = 3.5
	local drop = (top - 1) - yEnd
	local turns = math.max(0.75, drop / hc.StudsPerTurn)
	-- start angle: pointing west (-x) from the centre, so the first point sits at x 68, z -50; finish pointing south (+z)
	local a0 = math.pi
	local total = turns * 2 * math.pi
	-- round the turn count so the helix ends facing south (+z): angle = pi/2 (mod 2pi), going clockwise seen from above
	local endA = a0 - total
	local k = math.floor((endA - math.pi / 2) / (2 * math.pi) + 0.5)
	endA = math.pi / 2 + k * 2 * math.pi
	if endA > a0 - 1.2 then
		endA -= 2 * math.pi
	end
	total = a0 - endA
	local n = math.max(8, math.ceil(total / (math.pi / 8)))
	for s = 0, n do
		local f = s / n
		local a = a0 - total * f
		local y = (top - 1) - drop * f
		table.insert(pts, Vector3.new(hc.Center.X + math.cos(a) * hc.Radius, y, hc.Center.Z + math.sin(a) * hc.Radius))
	end
	-- the last helix point is (76, 3.5, -42); run-out west along z -43
	table.insert(pts, Vector3.new(66, 3.4, -43))
	table.insert(pts, Vector3.new(-14, 3.2, -43))
	table.insert(pts, Vector3.new(-22, 3.1, -40))
	table.insert(pts, Vector3.new(-27, 3, -34))
	table.insert(pts, Layout.SlideExit + Vector3.new(0, Layout.RiderHeight, 0))
	slides[i] = pts
end
Layout.Slides = slides

-- Plaza points (ground level).
Layout.Pile = { Center = Vector3.new(-40, 0, -35), Radius = 8 }
Layout.UpgradeBooth = Vector3.new(-18, 0, -22)
Layout.LiftBench = Vector3.new(-70, 0, -20)
Layout.Treadmill = Vector3.new(-70, 0, 0)
Layout.Spawn = Vector3.new(0, 3, 70)
Layout.Stairs = { XMin = -87, XMax = -67 }

return Layout
