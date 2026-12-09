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
	Layout.laneX(lane): number                          ring lane 1..10 -> x (-45..45, the gaps above the ring)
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
	return Config.Ring.X0 + Config.Ring.Step * (lane - 1)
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

-- Slides: east side. ONE shared helix (Models/SlidePath, world-builder) that every deck joins at its west point,
-- then a ground-level run-out west along z -43 to the exit near the Pile. Points are the rider's HRP (the trough
-- floor is RiderHeight below).
Layout.SlideExit = require(script.Parent.Models.Anchors).SlideExit
Layout.Slides = require(script.Parent.Models.SlidePath).build(Layout.RiderHeight)

-- Plaza points (ground level). The climb-loop anchors mirror the world-builder's Models/Anchors (gdd rev 3, QA-03).
local Anchors = require(script.Parent.Models.Anchors)
Layout.Pile = { Center = Anchors.Pile.Center, Radius = Anchors.Pile.Radius }
Layout.UpgradeBooth = Anchors.UpgradeBooth
Layout.LiftBench = Vector3.new(-70, 0, -20)
Layout.Treadmill = Vector3.new(-70, 0, 0)
Layout.Spawn = Vector3.new(0, 3, 70)
Layout.Stairs = { XMin = Anchors.Stairs.XMin, XMax = Anchors.Stairs.XMax }

return Layout
