--!strict
--[[
	Layout: the cliff board as data, built per board state (owner: gameplay-engineer; contract §2.3). Pure.
	World coordinates: board x = world X, board y = world Y, the ball plane is z = Layout.Board.Z.

	Layout.build(board: Board): BoardLayout   cached by Layout.key(board)
		Board = { rows: number (3..16), types: { [string]: boolean }, bins: number (3..15, odd) }
		BoardLayout = { Board, Pegs = { Slot }, PegById, Kickers, Walls, Bins = { { index, x, x0, x1, value } },
		                binAt(x): number, Rings = {} (none), rows, bins, key, PortalExit = { x, y }? (portals on),
		                cup = Config.Bins.Cup? and cupX(t)? (15 bins: the drifting x100 cup) }
		Slot = { id (row*100 + col), row, col, x, y, r, el, pts, shape ("circle" | "capsule"), dir, trig, exit, gone }
	Layout.key(board): string           "r8|b7|Bumper,GoldPeg"
	Layout.slots(): { Slot }            every slot of all 16 rows with its FIXED element (nil = a plain peg forever)
	Layout.rowY(k): number              Layout.Board   Layout.spawn(x): (x, y)
	Layout.cupX(t): number              the x100 cup centre at server time t (15 bins)   Layout.portalExit(): (x, y)
	Layout.Belt = { Length, GateS, Path }   (Anchors)    Layout.Ledge = { Zone = { min: Vector3, max: Vector3 } }
	Layout.onLedge(p: Vector3): boolean     Layout.walk(a: Vector3, b: Vector3): number (xz distance x 1.15 detour)
	Layout.areaWalk(area): number           Anchors.Areas[area].walk (tank -> the area's first vein)
	Rows: odd rows 11 pegs x -50..50; even rows 10 pegs x -45..45 + a side kicker on each wall (no resting ball).
	Elements (Config.Elements): the interior slots of rows >= ElementFrom (not the row ends) are dealt in a fixed hashed
	order to the types in Config.Elements.Order by Share of all rows-4..16 slots; the Portal entries (604, 807) and the
	Vortexes (1306, 1506) are fixed slots (the second of each picked from plain slots after the deal). A type shows only when owned (and the Portal only when its exit row is built).
]]

local Config = require(script.Parent.Config)
local Anchors = require(script.Parent.Anchors)

local Layout = {}

local B = Config.Board
local E = Config.Elements

Layout.Board = { XMin = -60, XMax = 60, YMin = 0, YMax = 252, Z = 9, BackZ = 5.5, FrontZ = 12.5 }

function Layout.rowY(k: number): number
	return B.TopY - B.RowGap * (k - 1)
end

function Layout.spawn(x: number): (number, number)
	return math.clamp(x, Config.Drop.XMin, Config.Drop.XMax), Config.Drop.SpawnY
end

-- every slot of all rows with its fixed element
local SLOTS: { any } = {}
local SLOT_BY_ID: { [number]: any } = {}
for k = 1, B.Rows do
	local odd = k % 2 == 1
	local n = if odd then 11 else 10
	local x0 = if odd then -50 else -45
	for c = 1, n do
		local s = { id = k * 100 + c, row = k, col = c, x = x0 + B.PegGap * (c - 1), y = Layout.rowY(k), r = B.PegRadius, edge = c == 1 or c == n }
		table.insert(SLOTS, s)
		SLOT_BY_ID[s.id] = s
	end
end
do
	local P, V = E.Portal, E.Vortex
	SLOT_BY_ID[P.Entry].fixed = "Portal"
	SLOT_BY_ID[P.Exit].fixed = "PortalExit"
	SLOT_BY_ID[V.Slot].fixed = "Vortex"
	local total, pool = 0, {}
	for _, s in SLOTS do
		if s.row >= B.ElementFrom then
			total += 1
			if not s.edge and not s.fixed then
				table.insert(pool, s)
			end
		end
	end
	-- a fixed hashed order spreads every type over every row
	table.sort(pool, function(a, b)
		local ha, hb = (a.id * 2654435761) % 4294967296, (b.id * 2654435761) % 4294967296
		return ha < hb
	end)
	local i = 1
	for _, el in E.Order do
		local n = math.floor(E[el].Share * total + 0.5)
		for _ = 1, n do
			local s = pool[i]
			if not s then
				break
			end
			s.fixed = el
			i += 1
		end
	end
	-- M2 (GDD rev 2): the second portal entry and the second vortex take PLAIN slots after the deal, so no dealt
	-- type ever moves (tests/13 means stay valid)
	for _, id in E.Portal.Entries do
		local s = SLOT_BY_ID[id]
		if not s.fixed then
			s.fixed = "Portal"
		end
		assert(s.fixed == "Portal", "portal entry slot taken: " .. id)
	end
	for _, id in E.Vortex.Slots do
		local s = SLOT_BY_ID[id]
		if not s.fixed then
			s.fixed = "Vortex"
		end
		assert(s.fixed == "Vortex", "vortex slot taken: " .. id)
	end
end

-- the drifting x100 cup (15 bins): ping-pong over Cup.XMin..XMax at Cup.Speed from XMin at server time 0
function Layout.cupX(t: number): number
	local C = Config.Bins.Cup
	local len = C.XMax - C.XMin
	local p = (C.Speed * math.max(0, t)) % (2 * len)
	if p <= len then
		return C.XMin + p
	end
	return C.XMin + 2 * len - p
end

-- the portals' shared exit: above the centre lane, ExitUp over row ExitRow (the sim places the ball R + 1.2 lower)
function Layout.portalExit(): (number, number)
	local P = E.Portal
	return P.ExitX, Layout.rowY(P.ExitRow) + P.ExitUp
end

function Layout.slots(): { any }
	return SLOTS
end

function Layout.key(board: any): string
	local t = {}
	for el, on in board.types or {} do
		if on then
			table.insert(t, el)
		end
	end
	table.sort(t)
	return ("r%d|b%d|%s"):format(board.rows, board.bins, table.concat(t, ","))
end

local function setEl(p: any, el: string)
	local d = E[el]
	p.el = el
	p.pts = d.pts
	p.r = d.r or p.r
	p.dir = if (p.row + p.col) % 2 == 0 then 1 else -1
	if el == "Spinner" then
		p.r = d.Half
	elseif el == "BouncePad" then
		p.shape = "capsule"
		p.ax, p.ay = p.x - d.Half, p.y + p.dir * d.Tilt
		p.bx, p.by = p.x + d.Half, p.y - p.dir * d.Tilt
	end
	if el == "Portal" or el == "Vortex" then
		p.trig = true
	end
end

local cache: { [string]: any } = {}

function Layout.build(board: any): any
	local rows = math.clamp(math.floor(board.rows or B.StartRows), 1, B.Rows)
	local nb = board.bins or 3
	assert(Config.Bins.Values[nb], "bad bin count " .. tostring(nb))
	local b = { rows = rows, bins = nb, types = board.types or {} }
	local key = Layout.key(b)
	local hit = cache[key]
	if hit then
		return hit
	end
	local types = b.types
	local portalOn = types.Portal == true and rows >= E.Portal.ExitRow
	local exX, exY = Layout.portalExit()
	local pegs, byId = {}, {}
	for _, s in SLOTS do
		if s.row > rows then
			continue
		end
		local p: any = { id = s.id, row = s.row, col = s.col, x = s.x, y = s.y, r = s.r, el = "Peg", pts = E.Peg.pts, shape = "circle", dir = 1 }
		local f = s.fixed
		if f == "Portal" then
			if portalOn then
				setEl(p, "Portal")
				p.exit = { x = exX, y = exY }
			end
		elseif f and f ~= "PortalExit" and types[f] then
			-- (rev 2: the portal exit is a point above the centre lane, L.PortalExit; the legacy exit slot stays a peg)
			setEl(p, f)
		end
		table.insert(pegs, p)
		byId[p.id] = p
	end
	local K = B.Kicker
	local kickers = {}
	for k = 2, rows, 2 do
		local y = Layout.rowY(k)
		table.insert(kickers, { id = 9000 + 2 * k - 1, ax = -K.Out, ay = y + K.Rise, bx = -K.Tip, by = y - K.Drop, r = K.R, kind = "Kicker" })
		table.insert(kickers, { id = 9000 + 2 * k, ax = K.Out, ay = y + K.Rise, bx = K.Tip, by = y - K.Drop, r = K.R, kind = "Kicker" })
	end
	local XB = Layout.Board
	local walls = {
		{ id = 9501, ax = XB.XMin, ay = -5, bx = XB.XMin, by = XB.YMax + 10, r = 0, kind = "Wall" },
		{ id = 9502, ax = XB.XMax, ay = -5, bx = XB.XMax, by = XB.YMax + 10, r = 0, kind = "Wall" },
		{ id = 9503, ax = XB.XMin, ay = 0, bx = XB.XMax, by = 0, r = 0, kind = "Floor" },
	}
	local w = (XB.XMax - XB.XMin) / nb
	for i = 1, nb - 1 do
		local x = XB.XMin + w * i
		table.insert(walls, { id = 9510 + i, ax = x, ay = 0, bx = x, by = Config.Bins.DividerHeight, r = 0.25, kind = "Divider" })
	end
	local values = Config.Bins.Values[nb]
	local bins = {}
	for i = 1, nb do
		local x0 = XB.XMin + w * (i - 1)
		table.insert(bins, { index = i, x = x0 + w / 2, x0 = x0, x1 = x0 + w, value = values[i] })
	end
	local L: any = {
		Board = XB,
		Pegs = pegs,
		PegById = byId,
		Kickers = kickers,
		Walls = walls,
		Bins = bins,
		Rings = {},
		rows = rows,
		LowY = Layout.rowY(rows),
		bins = nb,
		types = types,
		key = key,
		-- M2: the portals' exit point (nil when no portal is on) and the drifting cup (15 bins)
		PortalExit = if portalOn then { x = exX, y = exY } else nil,
		cup = if nb >= Config.Bins.Cup.From then Config.Bins.Cup else nil,
		cupX = if nb >= Config.Bins.Cup.From then Layout.cupX else nil,
	}
	function L.binAt(x: number): number
		return math.clamp(math.floor((x - XB.XMin) / w) + 1, 1, nb)
	end
	cache[key] = L
	return L
end

Layout.Belt = { Length = Anchors.BeltLength, GateS = Anchors.GateS, Path = Anchors.BeltPath }
do
	local L = Anchors.Ledge
	Layout.Ledge = { Zone = { min = Vector3.new(L.minX, L.y - 2, -6), max = Vector3.new(L.maxX, L.y + 10, L.lipZ + 1) } }
end

function Layout.onLedge(p: Vector3): boolean
	local z = Layout.Ledge.Zone
	return p.X >= z.min.X and p.X <= z.max.X and p.Y >= z.min.Y and p.Y <= z.max.Y and p.Z >= z.min.Z and p.Z <= z.max.Z
end

function Layout.walk(a: Vector3, b: Vector3): number
	local d = Vector3.new(b.X - a.X, 0, b.Z - a.Z).Magnitude
	return d * 1.15
end

function Layout.areaWalk(area: string): number
	local A = Anchors.Areas[area]
	return if A then A.walk else 0
end

return Layout
