--!strict
--[[
	Layout rev 4: all machine and plaza geometry as data (owner: gameplay-engineer; contract §5-§6). Pure.
	FROZEN again for rev 8 (2026-12-10, after the step-2 measurements): the world-builder builds the tower, the dense
	shaft rows and the element slots against these numbers.
	Coordinates are WORLD space. The board is the plane z = Board.Z; board x = world X, board y = world Y.

	Layout.Board        { XMin, XMax, YMin, YMax, Z, ZBack, ZGlass }
	Layout.Pegs         { Slot }  rev 8: 31 rows every 8 studs (bottom 1-8 at y 14..70, then 80, 88, then Y_j + 1/9/17 for
	                    j = 3..9), id = row * 100 + col, rows numbered FROM THE BOTTOM. A slot holds a peg or an element:
	                    Slot = { id, row, col, x, y, r, el ("Peg" | "Bumper" | "Spinner" | "BouncePad" | "GoldPeg" |
	                    "Splitter" | "Portal" | "CometPeg" | "Vortex"), pts, shaft (floor whose shaft it is in; 0 = bottom),
	                    shape ("circle" | "capsule": ax, ay, bx, by), dir (+-1: Spinner / BouncePad kick side), trig (Portal,
	                    Vortex: no collision), exit ({ x, y } Portal exit), gone (a slot cleared around a Vortex: skip) }
	Layout.PegById      { [id]: slot }   Layout.PegRows   Layout.RowY   Layout.ShaftRows { [floor]: { row } }
	Layout.Elements     { [el]: { slot } } (every non-peg slot, by element)
	Layout.Kickers      { { id, ax, ay, bx, by, r } }   side capsules on every 9-peg row, ids 9001+ (scored like pegs)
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

export type Peg = {
	id: number,
	row: number,
	col: number,
	x: number,
	y: number,
	r: number,
	el: string?,
	pts: number?,
	shaft: number?,
	shape: string?,
	ax: number?,
	ay: number?,
	bx: number?,
	by: number?,
	dir: number?,
	trig: boolean?,
	exit: { x: number, y: number }?,
	gone: boolean?,
}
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
-- shafts (rev 8, same density as the bottom board): rows every 8 studs, clear of each ring band (+-4) and of every
-- spawn (>= 4 from Floors[k].SpawnY)
local SH = Config.Shaft
local shaftRows: { [number]: { number } } = {}
local nRow = 8
local function shaftRow(floor: number, y: number)
	nRow += 1
	local odd = nRow % 2 == 1
	addRow(nRow, y, if odd then -45 else -40, 10, if odd then 10 else 9)
	shaftRows[floor] = shaftRows[floor] or {}
	table.insert(shaftRows[floor], nRow)
end
for _, y in SH.Low do
	shaftRow(3, y)
end
for j = 3, Config.FloorCount - 1 do
	for _, dy in SH.Rows do
		shaftRow(j + 1, Config.Floors[j].Y + dy)
	end
end
Layout.ShaftRows = shaftRows

-- Elements (gdd §8): deterministic slot patterns (no RNG). Floor k's shaft: Share of its slots hold its New element,
-- MixShare hold earlier elements (not Portal / Vortex). Portals: 2 pairs per portal shaft, entry in the middle row,
-- exit in the lowest row (below the entry, above nothing that matters: rings sit above the middle row). Vortex: one,
-- in the lowest row's centre of floor 10's shaft; the slots within 6 studs are cleared.
local E = Config.Elements
local ORDER = { "Bumper", "Spinner", "BouncePad", "GoldPeg", "Splitter", "Portal", "CometPeg", "Vortex" }
local newAt: { [number]: string } = {}
for _, el in ORDER do
	newAt[E[el].New] = el
end
local elements: { [string]: { any } } = {}
local function setEl(p: any, el: string, k: number, i: number)
	local d = E[el]
	p.el = el
	p.pts = d.pts
	p.r = d.r or p.r
	p.dir = if (i + k) % 2 == 0 then 1 else -1
	if el == "Spinner" then
		p.shape = "capsule"
		p.ax, p.ay, p.bx, p.by = p.x - d.Half, p.y, p.x + d.Half, p.y
	elseif el == "BouncePad" then
		p.shape = "capsule"
		-- the wedge tilts so its low end faces the kick side
		p.ax, p.ay = p.x - d.Half, p.y + p.dir * d.Tilt
		p.bx, p.by = p.x + d.Half, p.y - p.dir * d.Tilt
	end
	if el == "Portal" or el == "Vortex" then
		p.trig = true
	end
	elements[el] = elements[el] or {}
	table.insert(elements[el], p)
end
for k = 3, Config.FloorCount do
	local rows = shaftRows[k]
	if not rows then
		continue
	end
	local new = newAt[k]
	local slots = {}
	for _, row in rows do
		for _, p in pegs do
			if p.row == row then
				table.insert(slots, p)
			end
		end
	end
	if new == "Portal" then
		local mid, low = rows[#rows - 1], rows[1]
		local pairs = { { 3, 7 }, { 8, 3 } } -- (entry col in the middle row, exit col in the lowest row)
		for i, pr in pairs do
			local a, b = pegById[mid * 100 + pr[1]], pegById[low * 100 + pr[2]]
			if a and b then
				setEl(a, "Portal", k, i)
				a.exit = { x = b.x, y = b.y }
				b.gone = true -- the exit is a blue ring, not a collider
				b.el = "PortalExit"
			end
		end
	elseif new == "Vortex" then
		local low = rows[1]
		local c: any = nil
		for _, p in slots do
			if p.row == low and (c == nil or math.abs(p.x) < math.abs(c.x)) then
				c = p
			end
		end
		if c then
			for _, p in slots do
				if p ~= c and (p.x - c.x) ^ 2 + (p.y - c.y) ^ 2 < 36 then
					p.gone = true
				end
			end
			setEl(c, "Vortex", k, 0)
		end
	end
	local mixFrom = {}
	for f = 3, k - 1 do
		local el = newAt[f]
		if el and el ~= "Portal" and el ~= "Vortex" then
			table.insert(mixFrom, el)
		end
	end
	local placeNew = new ~= nil and new ~= "Portal" and new ~= "Vortex"
	-- an element never overlaps a ball spawning on any floor (rails reach x +-50)
	local function fits(p: any, el: string): boolean
		local r = E[el].r or 0.8
		local tilt = if el == "BouncePad" then E.BouncePad.Tilt else 0
		for _, f in Config.Floors do
			if math.abs(f.SpawnY - p.y) < Config.Ball.Radius + r + tilt + 0.3 then
				return false
			end
		end
		return true
	end
	for i, p in slots do
		-- never at a row end (next to the walls / kickers) or right beside another element in its row (no traps)
		local left = pegById[p.row * 100 + p.col - 1]
		if p.el ~= nil or p.gone or math.abs(p.x) >= 40 or (left and left.el ~= nil) then
			continue
		end
		local u = (i * 7 + k * 3) % 20
		if placeNew and u < 20 * ((E.ShareAt :: any)[k] or E.Share) then
			if fits(p, new :: string) then
				setEl(p, new :: string, k, i)
			end
		elseif #mixFrom > 0 and (i * 11 + k * 5) % 20 < 20 * E.MixShare then
			local el = mixFrom[(i + k) % #mixFrom + 1]
			if fits(p, el) then
				setEl(p, el, k, i)
			end
		end
	end
end
for _, p in pegs :: { any } do
	p.el = p.el or "Peg"
	p.pts = p.pts or E.Peg.pts
	p.shape = p.shape or "circle"
	local shaft = 0
	for f, rows in shaftRows do
		if table.find(rows, p.row) then
			shaft = f
		end
	end
	p.shaft = shaft
end
Layout.Elements = elements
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
	-- shafts: every 9-peg row (x -40..40) that is >= 7 studs from every spawn height (the rail reaches x +-50)
	for row = 9, #rowY do
		if row % 2 == 0 then
			local y = rowY[row]
			local clear = true
			for _, f in Config.Floors do
				if math.abs(f.SpawnY - y) < 7 then
					clear = false
				end
			end
			if clear then
				pair(y, 47)
			end
		end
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
	local reach = Config.Landing.Reach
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
