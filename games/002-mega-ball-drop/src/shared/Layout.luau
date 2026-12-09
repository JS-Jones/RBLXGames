--!strict
--[[
	Layout rev 4: all machine and plaza geometry as data (owner: gameplay-engineer; contract §5-§6). Pure.
	FROZEN for 4B (contract §12 step 1): the world-builder builds the tower against these numbers.
	Coordinates are WORLD space. The board is the plane z = Board.Z; board x = world X, board y = world Y.

	Layout.Board        { XMin, XMax, YMin, YMax, Z, ZBack, ZGlass }
	Layout.Pegs         { { id, row, col, x, y, r } }   148 pegs, id = row * 100 + col, rows numbered FROM THE BOTTOM:
	                    rows 1-8 the bottom board (y 14..70), rows 9-24 the shafts (floor k: rows 2k+3 / 2k+4)
	Layout.PegById      { [id]: peg }                  Layout.PegRows = 24
	Layout.Kickers      { { id, ax, ay, bx, by, r } }   24 capsules, ids 9001+ (scored like pegs)
	Layout.Walls        side walls, floor and bin dividers (ids 9500+, never score)
	Layout.Bins         { { index, x, x0, x1 } }        Layout.binAt(x): number
	Layout.Rings        { { k, y } }                    ring centre heights (Golden 34, Emerald 58, then Y - 11)
	Layout.Cup          heights and sizes (mirrors Config.Cup)
	Layout.Decks        { { index, y, zone = { min, max }, Bounce = { W, E }, Entry = { W, E } } }  (deck = floor)
	Layout.railPos(floor, x): Vector3     Layout.inZone(floor, p): boolean
	Layout.Pile         { Center, Radius, Home }      (Home = where the teleport puts the HRP, facing the stairs)
	Layout.Pads         { W = { [0..10]: Vector3 }, E = { ... } }   Jump Pad tops (0 = the stair foot)
	Layout.padPos(side: -1 | 1, floor): Vector3       Layout.padAt(p): (side?, floor?)
	Layout.Stations     { { id, kind = "Run" | "Lift" | "Jacks", pos } }   12 AFK stations (Stand points)
	Layout.UpgradeBooth / Spawn: Vector3              Layout.Stairs (lanes; from the world-builder's Anchors)
	Layout.slide(deck): { Vector3 }?    rider HRP points from the deck's entry down the east-tower spiral to the exit
	                    by the Pile (Models/SlidePath.build, world-builder); nil until that module exists (then: teleport)
	Stairs, pads, stations and the pile come from Models/Anchors (world-builder) when it defines them; else defaults.
]]

local Config = require(script.Parent.Config)
local Anchors: any = require(script.Parent.Models.Anchors)

local Layout = {}

Layout.Board = { XMin = -55, XMax = 55, YMin = 0, YMax = 272, Z = -60, ZBack = -63, ZGlass = -57 }

export type Peg = { id: number, row: number, col: number, x: number, y: number, r: number }
export type Capsule = { id: number, ax: number, ay: number, bx: number, by: number, r: number, kind: string }

local pegs: { Peg } = {}
local pegById: { [number]: Peg } = {}
local rowY: { number } = {}
local function addRow(row: number, y: number, x0: number, step: number, n: number)
	rowY[row] = y
	for col = 1, n do
		local p = { id = row * 100 + col, row = row, col = col, x = x0 + step * (col - 1), y = y, r = 0.8 }
		table.insert(pegs, p)
		pegById[p.id] = p
	end
end
-- bottom board: rows 1-8 at y 14..70; odd rows x -45..45 (10 pegs), even rows x -40..40 (9 pegs)
for row = 1, 8 do
	local odd = row % 2 == 1
	addRow(row, 14 + 8 * (row - 1), if odd then -45 else -40, 10, if odd then 10 else 9)
end
-- shafts: floor k (3..10): lower row Y - 17 (x -40..40 step 20, 5 pegs), upper row Y - 5 (x -30..30, 4 pegs)
local SH = Config.Shaft
for k = 3, Config.FloorCount do
	local y = Config.Floors[k].Y
	addRow(2 * k + 3, y - SH.Lower, -40, SH.Step, 5)
	addRow(2 * k + 4, y - SH.Upper, -30, SH.Step, 4)
end
Layout.Pegs = pegs
Layout.PegById = pegById
Layout.PegRows = #rowY
Layout.RowY = rowY
Layout.PegLength = 6

-- Kickers: bottom even rows (+-55, y + 3) -> (+-47, y - 1); each shaft's upper row (+-55, y + 3) -> (+-49, y - 1).
local kickers: { Capsule } = {}
do
	local n = 0
	local function pair(y: number, tip: number)
		n += 1
		table.insert(kickers, { id = 9000 + 2 * n - 1, ax = -55, ay = y + 3, bx = -tip, by = y - 1, r = 0.6, kind = "Kicker" })
		table.insert(kickers, { id = 9000 + 2 * n, ax = 55, ay = y + 3, bx = tip, by = y - 1, r = 0.6, kind = "Kicker" })
	end
	for row = 2, 8, 2 do
		pair(rowY[row], 47)
	end
	for k = 3, Config.FloorCount do
		pair(rowY[2 * k + 4], 49)
	end
end
Layout.Kickers = kickers

local walls: { Capsule } = {
	{ id = 9501, ax = -55, ay = -5, bx = -55, by = Layout.Board.YMax + 10, r = 0, kind = "Wall" },
	{ id = 9502, ax = 55, ay = -5, bx = 55, by = Layout.Board.YMax + 10, r = 0, kind = "Wall" },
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

-- Rings: mid-gap heights (contract §6; the gdd's Y - 12 would sit on peg rows).
local rings = {}
for k = 1, Config.FloorCount do
	local y = if k == 1 then 34 elseif k == 2 then 58 else Config.Floors[k].Y - SH.Ring
	table.insert(rings, { k = k, y = y })
end
Layout.Rings = rings
Layout.RingDraw = { Width = 9, Height = 5, Tube = 0.6 }

Layout.Cup = {
	Y = Config.Cup.Y,
	Opening = Config.Cup.Opening,
	Outer = Config.Cup.Outer,
	WallBottom = Config.Cup.WallBottom,
	WallTop = Config.Cup.WallTop,
}

-- Decks: x -55..55, z -57..-49, 1 thick, tops at Floors[k].Y. The rider's HRP stands 3 above the top at z -53.
-- Entered from either end (both staircases). Bounce = the landing on that side (a locked floor pushes you back there).
Layout.RailZ = -53
Layout.RiderHeight = 3
local decks = {}
for i, f in Config.Floors do
	local y = f.Y
	table.insert(decks, {
		index = i,
		y = y,
		zone = { min = Vector3.new(-57, y - 1, -58), max = Vector3.new(57, y + 9, -48) },
		Bounce = { W = Vector3.new(-66, y + Layout.RiderHeight, -53), E = Vector3.new(66, y + Layout.RiderHeight, -53) },
		Entry = { W = Vector3.new(-60, y, -53), E = Vector3.new(60, y, -53) },
	})
end
Layout.Decks = decks

function Layout.railPos(floor: number, x: number): Vector3
	return Vector3.new(x, Config.Floors[floor].Y + Layout.RiderHeight, Layout.RailZ)
end

function Layout.inZone(floor: number, p: Vector3): boolean
	local z = decks[floor].zone
	return p.X >= z.min.X and p.X <= z.max.X and p.Y >= z.min.Y and p.Y <= z.max.Y and p.Z >= z.min.Z and p.Z <= z.max.Z
end

-- Plaza points (ground level) mirror the world-builder's Models/Anchors.
local pileC: Vector3 = Anchors.Pile.Center
local pileR: number = Anchors.Pile.Radius
Layout.Pile = {
	Center = pileC,
	Radius = pileR,
	Home = Anchors.Pile.Home or (pileC + Vector3.new(pileR + Config.Pile.Reach - 6, 3, 0)),
}
Layout.UpgradeBooth = Anchors.UpgradeBooth
Layout.Spawn = Vector3.new(0, 3, 70)
Layout.Stairs = Anchors.Stairs
Layout.route = Anchors.route -- (side, floor): the stair walking line (QA, Test.session)
Layout.walk = Anchors.walk -- (side, floor): its horizontal length

-- Jump Pads: Anchors.Pads[side][floor] if the world-builder defines them, else on each deck landing (x +-72, z -53)
-- and at each stair foot (floor 0).
local pads = { W = {} :: { [number]: Vector3 }, E = {} :: { [number]: Vector3 } }
for _, side in { "W", "E" } do
	local sx = if side == "W" then -1 else 1
	local given = Anchors.Pads and Anchors.Pads[side]
	for f = 0, Config.FloorCount do
		local p: Vector3? = given and given[f]
		if p == nil then
			if f == 0 then
				p = Vector3.new(sx * math.abs(Anchors.FootX or 62), 0, (Anchors.FootZ or 17) + 5)
			else
				p = Vector3.new(sx * 72, Config.Floors[f].Y, -53)
			end
		end
		pads[side][f] = p :: Vector3
	end
end
Layout.Pads = pads

function Layout.padPos(side: number, floor: number): Vector3
	return (if side < 0 then pads.W else pads.E)[floor]
end

-- (side, floor) of the pad under an HRP position, or nil
function Layout.padAt(p: Vector3): (number?, number?)
	local reach = Config.Jump.PadReach
	for _, side in { -1, 1 } do
		for f = 0, Config.FloorCount do
			local q = Layout.padPos(side, f)
			local dx, dz = p.X - q.X, p.Z - q.Z
			if dx * dx + dz * dz <= reach * reach and p.Y >= q.Y - 1 and p.Y <= q.Y + 8 then
				return side, f
			end
		end
	end
	return nil, nil
end

-- AFK stations (12): Anchors.Stations if defined, else a 3 x 4 yard on the front-west plaza.
local stations = {}
if Anchors.Stations then
	for i, s in Anchors.Stations do
		table.insert(stations, { id = i, kind = s.kind, pos = s.pos })
	end
else
	local kinds = { "Run", "Lift", "Jacks" }
	for r, kind in kinds do
		for c = 1, 4 do
			table.insert(stations, { id = (r - 1) * 4 + c, kind = kind, pos = Vector3.new(-52 + 8 * (c - 1), 0, 40 + 8 * (r - 1)) })
		end
	end
end
Layout.Stations = stations

-- The slide (Models/SlidePath, world-builder): SlidePath.build(riderHeight) -> { [deck]: { Vector3 } } (rider HRP points)
local slides: { [number]: { Vector3 } }? = nil
local slidesTried = false
function Layout.slide(deck: number): { Vector3 }?
	if not slidesTried then
		slidesTried = true
		local mod = script.Parent:FindFirstChild("Models") and script.Parent.Models:FindFirstChild("SlidePath")
		if mod and mod:IsA("ModuleScript") then
			local ok, res = pcall(function()
				return (require(mod) :: any).build(Layout.RiderHeight)
			end)
			if ok and type(res) == "table" then
				slides = res
			end
		end
	end
	local s = slides and slides[deck]
	if s and #s >= 2 then
		return s
	end
	return nil
end

return Layout
