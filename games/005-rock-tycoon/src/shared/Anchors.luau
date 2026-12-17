--!strict
--[[
	Anchors: every world spot as pure data (owner: world-builder; contract §7). Read by Shared/Layout, the server
	systems and the client. No instances; safe to require anywhere (offline tests too).

	Axes: +Z = south = out over the cliff. The cliff edge runs along z 0. The plot floor is y 250, the valley y 0.

	Anchors.Ground                      250 (plot floor top)
	Anchors.Spawn                       CFrame on the spawn pad top, facing south
	Anchors.Platform                    { center: Vector3 (floor), radius 8, top 251.5 }  the Ball Platform dais
	Anchors.Ledge                       { cframe (deck top centre), size (124, 0, 6), y 250, lipZ 6, minX -62, maxX 62 }
	Anchors.Board                       { Z 9, Panel 5.5, Pane 12.5, Left -60, Right 60, Top 252, Rows 16, Row1Y 236, RowStep 13, BinTop 8 }
	Anchors.rowY(k): number             y of peg row k (236 - 13 (k - 1))
	Anchors.Tank                        Vector3 (floor centre of the tank)
	Anchors.TankPad                     { center: Vector3 (floor), radius 3.5 }  step here to load rocks
	Anchors.Furnace                     CFrame (floor centre, mouth facing +Z)
	Anchors.BeltPath                    { Vector3 } BALL-CENTRE points: furnace mouth -> platform dais (length Anchors.BeltLength)
	Anchors.BeltLength                  polyline length of BeltPath (studs)
	Anchors.BeltTop                     y of the belt surface (ball centre = BeltTop + 2.5)
	Anchors.GateS                       { number } x8 gate slot positions along the belt (s, studs from the start)
	Anchors.beltAt(s): (Vector3, Vector3)   ball-centre point and unit direction at s (clamped to [0, BeltLength])
	Anchors.Gates                       { CFrame } x8 gate floor centres, look vector = belt direction
	Anchors.Pads                        { [padId]: CFrame }  pad floor centres (every GDD §7 id + "rebirth")
	Anchors.PadChain                    { [padId]: "Gear" | "Factory" | "Belt" | "Board" | "Bins" | "Area" | "Elemental" | "Rebirth" }
	Anchors.PadArea                     { area1 = "quarry", area2 = "cave", area3 = "magma", area4 = "diamond", area5 = "elemental" }
	Anchors.Veins                       { [area]: { { id: string, pos: Vector3 (floor), big: boolean } } }  ids APPEND-ONLY;
	                                    entry i matches Config.Areas[area].veins[i] (tier, rocks)
	Anchors.vein(id): (entry?, area?)   lookup by id
	Anchors.Areas                       { [area]: { theme, gate: CFrame?, trailhead: Vector3, route: { Vector3 }, walk: number,
	                                    zone: { cf: CFrame, size: Vector3 }, landmark: Vector3 } }
	                                    route = tank -> first vein, as walked; walk = its length (studs)
	Anchors.Core                        { zone = { cf, size } }  the core plot ZoneVolume ("Core")
	Anchors.Rack                        CFrame (pickaxe rack floor centre, facing south)
	Anchors.Elementals                  { [water|fire|lightning|void]: CFrame }  bays (M2)
	Anchors.AutoBelt                    { Vector3 } Cliff Belt path (M2)
	Anchors.Altar                       CFrame Rebirth altar (M2)
	Anchors.HeroEye, Anchors.HeroTarget Vector3 (store thumbnail camera)
]]

local V = Vector3.new
local G = 250

local Anchors = {}

Anchors.Ground = G
Anchors.Spawn = CFrame.lookAt(V(0, G, -115), V(0, G, -100))
Anchors.Platform = { center = V(0, G, -40), radius = 8, top = G + 1.5 }
Anchors.Ledge = { cframe = CFrame.new(0, G, 3), size = V(124, 0, 6), y = G, lipZ = 6, minX = -62, maxX = 62 }
Anchors.Board = { Z = 9, Panel = 5.5, Pane = 12.5, Left = -60, Right = 60, Top = 252, Rows = 16, Row1Y = 236, RowStep = 13, BinTop = 8 }

function Anchors.rowY(k: number): number
	return Anchors.Board.Row1Y - Anchors.Board.RowStep * (k - 1)
end

-- Factory -----------------------------------------------------------------------------------------------------------
Anchors.Tank = V(62, G, -112)
Anchors.TankPad = { center = V(75, G, -112), radius = 3.5 }
Anchors.Furnace = CFrame.lookAt(V(62, G, -88), V(62, G, -80))
Anchors.BeltTop = G + 3
local BY = Anchors.BeltTop + 2.5
Anchors.BeltPath = { V(62, BY, -80), V(62, BY, -40), V(9, BY, -40), V(4, Anchors.Platform.top + 2.5, -40) }
Anchors.GateS = { 8, 18, 28, 50, 60, 70, 80, 89 }

local function polyLength(pts: { Vector3 }): number
	local n = 0
	for i = 2, #pts do
		n += (pts[i] - pts[i - 1]).Magnitude
	end
	return n
end
Anchors.BeltLength = polyLength(Anchors.BeltPath)

function Anchors.beltAt(s: number): (Vector3, Vector3)
	local pts = Anchors.BeltPath
	local left = math.clamp(s, 0, Anchors.BeltLength)
	for i = 2, #pts do
		local a, b = pts[i - 1], pts[i]
		local len = (b - a).Magnitude
		if left <= len or i == #pts then
			local dir = (b - a).Unit
			return a + dir * math.min(left, len), dir
		end
		left -= len
	end
	return pts[#pts], V(1, 0, 0)
end

Anchors.Gates = {}
for i, s in Anchors.GateS do
	local p, dir = Anchors.beltAt(s)
	local floor = V(p.X, G, p.Z)
	Anchors.Gates[i] = CFrame.lookAt(floor, floor + V(dir.X, 0, dir.Z))
end

-- Pads (floor centres). A chain shows one pad at a time, so a chain's levels share a spot. -----------------------
local P: { [string]: CFrame } = {}
local Chain: { [string]: string } = {}
local function put(ids: { string }, pos: Vector3, chain: string)
	for _, id in ids do
		P[id] = CFrame.new(pos)
		Chain[id] = chain
	end
end
put({ "pick1", "pick2", "pick3", "pick4", "pick5", "pick6" }, V(-14, G, -95), "Gear")
put({ "pack5", "pack8", "pack12", "pack18", "pack25", "pack35", "pack50", "pack70" }, V(-28, G, -95), "Gear")
put({ "boots1", "boots2", "boots3", "boots4" }, V(-42, G, -95), "Gear")
put({ "tank", "tank25", "tank60", "tank150" }, V(46, G, -114), "Factory")
put({ "furnace", "smelt2", "smelt3", "smelt4", "smelt5", "mold2" }, V(46, G, -90), "Factory")
put({ "platform2", "platform3" }, V(-18, G, -44), "Factory")
put({ "autobelt" }, V(-18, G, -58), "Factory")
put({ "row4", "row5", "row6", "row7", "row8", "row9", "row10", "row11", "row12", "row13", "row14", "row15", "row16" }, V(-22, G, -16), "Board")
put({ "pegv1", "bumpers", "goldpegs", "spinners", "bounce", "splitters", "portals", "comets", "vortex" }, V(-36, G, -16), "Board")
put({ "split5", "split7", "split9", "split11", "split13", "split15" }, V(22, G, -16), "Bins")
put({ "boost1", "boost2", "boost3", "boost4", "boost5" }, V(36, G, -16), "Bins")
-- belt gates: beside their slot, on the walkable side
for i = 1, 8 do
	local g = Anchors.Gates[i]
	local dir = g.LookVector
	local side = if math.abs(dir.Z) > 0.5 then V(-12, 0, 0) else V(0, 0, 11)
	P["gate" .. i] = CFrame.new(g.Position + side)
	Chain["gate" .. i] = "Belt"
end
put({ "water" }, V(10, G, -124), "Elemental")
put({ "fire" }, V(24, G, -124), "Elemental")
put({ "lightning" }, V(38, G, -124), "Elemental")
put({ "void" }, V(52, G, -124), "Elemental")
put({ "area1" }, V(-78, G, -80), "Area")
put({ "area2" }, V(-172, 226, -98), "Area")
put({ "area3" }, V(-40, G, -128), "Area")
put({ "area4" }, V(140, G, -128), "Area")
put({ "area5" }, V(-50, G, -112), "Area")
put({ "rebirth" }, V(-70, G, -104), "Rebirth")
Anchors.Pads = P
Anchors.PadChain = Chain
Anchors.PadArea = { area1 = "quarry", area2 = "cave", area3 = "magma", area4 = "diamond", area5 = "elemental" }

-- Veins (floor positions). APPEND-ONLY ids. Order = Config.Areas[area].veins order. -----------------------------
local function list(area: string, pts: { { number } }, y: number, big: boolean): { any }
	local out = {}
	for i, p in pts do
		local yy = p[3] or y
		table.insert(out, { id = string.format("%s_%02d", area, i), pos = V(p[1], yy, p[2]), big = big })
	end
	return out
end
Anchors.Veins = {
	-- The Edge: 15 small Stone veins in loose clusters (edge_01 = the first, ~70 walked from the tank)
	edge = list("edge", {
		{ 120, -74 }, { 130, -84 }, { 132, -68 },
		{ 148, -80 }, { 158, -72 }, { 150, -62 }, { 160, -88 },
		{ 116, -46 }, { 128, -40 }, { 112, -32 },
		{ 150, -40 }, { 160, -30 }, { 146, -26 },
		{ 126, -16 }, { 138, -12 },
	}, G, false),
	-- Quarry Ledge: 01-08 Stone (T1, by the ramp), 09-14 Iron on T1 (y 232), 15-26 T2 (y 226), 27-40 T3 (y 220)
	quarry = list("quarry", {
		{ -136, -70, 232 }, { -132, -104, 232 }, { -116, -100, 232 }, { -102, -104, 232 },
		{ -110, -62, 232 }, { -124, -56, 232 }, { -98, -52, 232 }, { -144, -52, 232 },
		{ -134, -38, 232 }, { -112, -36, 232 }, { -98, -24, 232 }, { -124, -20, 232 }, { -142, -24, 232 }, { -110, -8, 232 },
		{ -158, -78, 226 }, { -184, -88, 226 }, { -188, -102, 226 }, { -170, -64, 226 }, { -188, -70, 226 }, { -158, -48, 226 },
		{ -176, -44, 226 }, { -190, -52, 226 }, { -164, -28, 226 }, { -182, -26, 226 }, { -170, -10, 226 }, { -190, -8, 226 },
		{ -206, -100, 220 }, { -220, -106, 220 }, { -234, -96, 220 }, { -214, -86, 220 }, { -230, -78, 220 }, { -204, -72, 220 },
		{ -218, -64, 220 }, { -234, -56, 220 }, { -206, -52, 220 }, { -222, -42, 220 }, { -236, -30, 220 }, { -224, -16, 220 },
		{ -208, -10, 220 }, { -236, -8, 220 },
	}, 232, false),
}

function Anchors.vein(id: string): (any, string?)
	for area, entries in Anchors.Veins do
		for _, e in entries do
			if e.id == id then
				return e, area
			end
		end
	end
	return nil, nil
end

-- Areas ---------------------------------------------------------------------------------------------------------------
local TANK = V(62, G, -112)
local function area(t: { [string]: any }): { [string]: any }
	t.walk = polyLength(t.route)
	return t
end
Anchors.Areas = {
	edge = area({
		theme = "Edge",
		gate = nil,
		trailhead = V(76, G, -100),
		route = { TANK, V(76, G, -100), V(100, G, -90), V(120, G, -74) },
		zone = { cf = CFrame.new(131, G + 20, -71), size = V(82, 80, 142) },
		landmark = V(152, G, -118),
	}),
	quarry = area({
		theme = "Quarry",
		gate = CFrame.lookAt(V(-92, G, -80), V(-100, G, -80)),
		trailhead = V(-78, G, -80),
		route = { TANK, V(40, G, -100), V(-90, G, -80), V(-126, 232, -80), V(-136, 232, -70) },
		zone = { cf = CFrame.new(-166, 245, -56), size = V(152, 90, 112) },
		landmark = V(-146, 232, -6),
	}),
	cave = area({
		theme = "Crystal",
		gate = CFrame.lookAt(V(-172, 226, -112), V(-172, 226, -130)),
		trailhead = V(-172, 226, -98),
		route = { TANK, V(40, G, -100), V(-90, G, -80), V(-126, 232, -80), V(-150, 232, -94), V(-164, 226, -94), V(-172, 226, -104), V(-172, 226, -142), V(-160, 226, -165) },
		zone = { cf = CFrame.new(-170, 245, -170), size = V(72, 50, 70) },
		landmark = V(-170, 226, -190),
	}),
	magma = area({
		theme = "Magma",
		gate = CFrame.lookAt(V(-40, G, -142), V(-40, G, -160)),
		trailhead = V(-40, G, -128),
		route = { TANK, V(-40, G, -128), V(-40, G, -300), V(-20, 270, -320) },
		zone = { cf = CFrame.new(5, 280, -345), size = V(110, 80, 90) },
		landmark = V(0, 270, -360),
	}),
	diamond = area({
		theme = "Diamond",
		gate = CFrame.lookAt(V(140, G, -142), V(140, G, -160)),
		trailhead = V(140, G, -128),
		route = { TANK, V(140, G, -128), V(150, G, -300), V(150, 200, -360) },
		zone = { cf = CFrame.new(150, 220, -370), size = V(100, 80, 100) },
		landmark = V(150, 200, -370),
	}),
}
Anchors.Core = { zone = { cf = CFrame.new(0, G + 20, -71), size = V(180, 80, 142) } }

Anchors.Rack = CFrame.lookAt(V(-14, G, -105), V(-14, G, -95))
Anchors.Elementals = {
	water = CFrame.lookAt(V(10, G, -134), V(10, G, -120)),
	fire = CFrame.lookAt(V(24, G, -134), V(24, G, -120)),
	lightning = CFrame.lookAt(V(38, G, -134), V(38, G, -120)),
	void = CFrame.lookAt(V(52, G, -134), V(52, G, -120)),
}
Anchors.AutoBelt = { V(-8, BY, -40), V(-8, BY, -8), V(-56, BY, -2) }
Anchors.Altar = CFrame.lookAt(V(-70, G, -122), V(-70, G, -100))

Anchors.HeroEye = V(150, 330, 230)
Anchors.HeroTarget = V(-10, 205, -50)

return Anchors
