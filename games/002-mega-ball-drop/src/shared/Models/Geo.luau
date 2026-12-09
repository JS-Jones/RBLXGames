--!strict
--[[
	Models/Geo: the world geometry every model builder reads (owner: world-builder).
	Reads Shared.Layout (gameplay-engineer) when it exists, by dotted path with a fallback to the numbers locked in
	design/contract.md §5-§6, so the world never drifts from the sim. World space: +Z = south (the plaza), the machine
	faces +Z, the board plane is z = Geo.BoardZ.

	Geo.lay(path, default): any          a Layout value by dotted path ("Pile.Center"), or default
	Geo.BoardZ, Geo.BackZ, Geo.GlassZ    board plane / back wall surface / glass inner surface
	Geo.HalfW                            playfield half width (55)
	Geo.pegs(): { { id, x, y } }         124 pegs (Layout.Pegs or the §6 grid)
	Geo.kickers(): { { id, ax, ay, bx, by, r } }   12 side kickers
	Geo.bins(): { { i, x, mult } }       11 bins, left to right
	Geo.dividers(): { number }           divider x positions
	Geo.deckY(d): number                 deck top (40 / 71.5 / 115)
	Geo.DeckZ0, Geo.DeckZ1               deck z range (-57..-49)
	Geo.slide(d): { Vector3 }            the slide floor polyline for deck d (Layout.Slides[d] if present)
	Geo.SlideExit: Vector3               the run-out end
	Geo.PileCenter, Geo.PileRadius
	Geo.Booth: Vector3                   the Upgrade booth position
	Geo.Stairs                           { x0, x1, zNorth, zSouth, ... } stair footprint (west side)
]]

local Shared = script.Parent.Parent

local Config: any = require(Shared:WaitForChild("Config") :: ModuleScript)

local function optional(name: string): any
	local m = Shared:FindFirstChild(name)
	if m and m:IsA("ModuleScript") then
		local ok, v = pcall(require, m)
		if ok then
			return v
		end
	end
	return nil
end

local Layout: any = optional("Layout") or {}

local Geo = {}

function Geo.lay(path: string, default: any): any
	local node: any = Layout
	for key in string.gmatch(path, "[^%.]+") do
		if type(node) ~= "table" then
			return default
		end
		local n = tonumber(key)
		node = if n then node[n] else node[key]
	end
	if node == nil then
		return default
	end
	return node
end

local function num(e: any, ...: string): number?
	if type(e) ~= "table" then
		return nil
	end
	for _, k in { ... } do
		local v = e[k]
		if type(v) == "number" then
			return v
		end
	end
	return nil
end

-- x, y of a table entry that is either { x =, y = } or { pos = Vector2/Vector3 } or { Vector }
local function xy(e: any): (number?, number?)
	if typeof(e) == "Vector2" or typeof(e) == "Vector3" then
		return e.X, e.Y
	end
	if type(e) ~= "table" then
		return nil, nil
	end
	local x, y = num(e, "x", "X"), num(e, "y", "Y")
	if x and y then
		return x, y
	end
	for _, k in { "pos", "Pos", "p", "P", "c", "C", "center", "Center" } do
		local v = e[k]
		if typeof(v) == "Vector2" or typeof(v) == "Vector3" then
			return v.X, v.Y
		end
	end
	if type(e[1]) == "number" and type(e[2]) == "number" then
		return e[1], e[2]
	end
	return nil, nil
end

Geo.BoardZ = Geo.lay("Board.Z", -60) :: number
Geo.BackZ = Geo.BoardZ - 3 -- the channel's back wall surface
Geo.GlassZ = Geo.BoardZ + 3 -- the glass's inner surface
Geo.HalfW = Geo.lay("Board.HalfWidth", 55) :: number
Geo.Top = Geo.lay("Board.Top", 121) :: number
Geo.PegDiameter = 1.6

function Geo.pegs(): { { id: number, x: number, y: number } }
	local out = {}
	local src = Geo.lay("Pegs", nil)
	if type(src) == "table" then
		for key, e in src do
			local x, y = xy(e)
			local id = num(e, "id", "Id", "ID") or (if type(key) == "number" and key > 100 then key else nil)
			if x and y and id then
				table.insert(out, { id = id, x = x, y = y })
			end
		end
	end
	if #out >= 100 then
		return out
	end
	out = {}
	for r = 1, 13 do
		local y = 110 - 8 * (r - 1)
		local odd = r % 2 == 1
		local count = if odd then 10 else 9
		local x0 = if odd then -45 else -40
		for c = 1, count do
			table.insert(out, { id = r * 100 + c, x = x0 + 10 * (c - 1), y = y })
		end
	end
	return out
end

function Geo.kickers(): { { id: number, ax: number, ay: number, bx: number, by: number, r: number } }
	local out = {}
	local src = Geo.lay("Kickers", nil)
	if type(src) == "table" then
		for _, e in src do
			if type(e) == "table" then
				local id = num(e, "id", "Id", "ID")
				local a, b = e.a or e.A or e.p0 or e.from, e.b or e.B or e.p1 or e.to
				local ax, ay = xy(a)
				local bx, by = xy(b)
				if id and ax and ay and bx and by then
					table.insert(out, { id = id, ax = ax, ay = ay, bx = bx, by = by, r = num(e, "r", "R", "radius") or 0.6 })
				end
			end
		end
	end
	if #out >= 12 then
		return out
	end
	out = {}
	local n = 0
	for r = 2, 12, 2 do
		local y = 110 - 8 * (r - 1)
		for _, s in { -1, 1 } do
			n += 1
			table.insert(out, { id = 9000 + n, ax = s * 55, ay = y + 3, bx = s * 47, by = y - 1, r = 0.6 })
		end
	end
	return out
end

function Geo.bins(): { { i: number, x: number, mult: number } }
	local mult: { number } = Config.Bins and Config.Bins.Mult or { 0.5, 1, 2, 3, 6, 25, 6, 3, 2, 1, 0.5 }
	local out = {}
	for i = 1, 11 do
		table.insert(out, { i = i, x = -60 + 10 * i, mult = mult[i] or 1 })
	end
	return out
end

function Geo.dividers(): { number }
	local out = {}
	for i = 1, 10 do
		table.insert(out, -55 + 10 * i)
	end
	return out
end

local DECK_Y = { 40, 71.5, 115 }
function Geo.deckY(d: number): number
	local decks = Config.Decks
	if type(decks) == "table" and type(decks[d]) == "table" and type(decks[d].Y) == "number" then
		return decks[d].Y
	end
	return DECK_Y[d]
end
Geo.DeckZ0 = Geo.BoardZ + 3 -- -57
Geo.DeckZ1 = Geo.BoardZ + 11 -- -49
Geo.DeckZ = (Geo.DeckZ0 + Geo.DeckZ1) / 2 -- -53

Geo.PileCenter = Geo.lay("Pile.Center", Vector3.new(-40, 0, -35)) :: Vector3
Geo.PileRadius = Geo.lay("Pile.Radius", 8) :: number
Geo.SlideExit = Geo.lay("SlideExit", Vector3.new(-28, 0, -30)) :: Vector3
Geo.Booth = Vector3.new(-18, 0, -22)

-- Stairs (west): two 10-wide lanes, flights run along Z between the north landing (by the decks) and the south one.
Geo.Stairs = {
	x0 = -87,
	x1 = -67,
	laneSplit = -77,
	northZ0 = -61, -- north landing z range (holds the deck bridges at z -57..-49)
	northZ1 = -46,
	southZ0 = -26, -- south landing z range
	southZ1 = -20,
}

-- The slide helix (east): a square spiral round a column, one loop per deck gap, then the ground run-out.
Geo.Helix = { west = 71, east = 91, north = -63, south = -43, entryZ = Geo.BoardZ + 7, width = 8 }
Geo.RunOutZ = -44
Geo.SlideFloorY = 0.5 -- the run-out floor top

local function defaultSlide(d: number): { Vector3 }
	local h = Geo.Helix
	local z0 = h.entryZ
	local pts: { Vector3 } = {}
	local y = Geo.deckY(d)
	table.insert(pts, Vector3.new(60, y, z0))
	table.insert(pts, Vector3.new(h.west, y, z0))
	-- one clockwise-from-above loop per deck gap, each ending back at (west, z0) one deck lower
	local floors = { Geo.SlideFloorY, Geo.deckY(1), Geo.deckY(2), Geo.deckY(3) }
	for level = d, 1, -1 do
		local yTop, yBot = floors[level + 1], floors[level]
		local corners = {
			Vector2.new(h.west, h.south),
			Vector2.new(h.east, h.south),
			Vector2.new(h.east, h.north),
			Vector2.new(h.west, h.north),
			Vector2.new(h.west, z0),
		}
		local total = 0
		local prev = Vector2.new(h.west, z0)
		local lens = {}
		for i, c in corners do
			lens[i] = (c - prev).Magnitude
			total += lens[i]
			prev = c
		end
		local acc = 0
		for i, c in corners do
			acc += lens[i]
			table.insert(pts, Vector3.new(c.X, yTop + (yBot - yTop) * acc / total, c.Y))
		end
	end
	local fy = Geo.SlideFloorY
	table.insert(pts, Vector3.new(h.west, fy, Geo.RunOutZ))
	table.insert(pts, Vector3.new(-18, fy, Geo.RunOutZ))
	table.insert(pts, Vector3.new(Geo.SlideExit.X, fy, Geo.SlideExit.Z))
	return pts
end

function Geo.slide(d: number): { Vector3 }
	local src = Geo.lay("Slides", nil)
	if type(src) == "table" then
		local path = src[d]
		if type(path) == "table" and type(path.points) == "table" then
			path = path.points
		end
		if type(path) == "table" and #path >= 2 and typeof(path[1]) == "Vector3" then
			return path
		end
	end
	return defaultSlide(d)
end

Geo.defaultSlide = defaultSlide

return Geo
