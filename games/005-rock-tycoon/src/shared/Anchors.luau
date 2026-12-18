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
	Anchors.Areas                       { [area]: { theme, gate: CFrame?, trailhead: Vector3, arch: CFrame, trail: { Vector3 },
	                                    route: { Vector3 }, walk: number, zone: { cf: CFrame, size: Vector3 }, landmark: Vector3 } }
	                                    route = tank -> first vein, as walked; walk = its length (studs); arch looks home
	Anchors.Core                        { zone = { cf, size } }  the core plot ZoneVolume ("Core")
	Anchors.Rack                        CFrame (pickaxe rack floor centre, facing south)
	Anchors.Elementals                  { [water|fire|lightning|void]: CFrame }  bays (M2)
	Anchors.Feeder                      { Vector3 } overhead elemental feeder (ball-centre points) -> the belt head
	Anchors.AutoBelt                    { Vector3 } Cliff Belt path (ball-centre points; overhead), Anchors.Chute { y, z, minX, maxX }
	Anchors.Altar                       CFrame Rebirth altar (M2); Anchors.BoardWall, Pebble, PassStand, CashSign, StarterSign
	Anchors.HeroEye/HeroTarget, HeroAltEye/HeroAltTarget   Vector3 (store thumbnail cameras)
]]

local V = Vector3.new
local G = 250

local Anchors = {}

Anchors.Ground = G
Anchors.Spawn = CFrame.lookAt(V(0, G, -62), V(0, G, -50)) -- 22 studs from the dais (M1 gate #7)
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
put({ "area2" }, V(-128, 232, -100), "Area")
put({ "area3" }, V(-40, G, -128), "Area")
put({ "area4" }, V(140, G, -128), "Area")
put({ "area5" }, V(-50, G, -112), "Area")
put({ "rebirth" }, V(-66, G, -106), "Rebirth")
Anchors.Pads = P
Anchors.PadChain = Chain
Anchors.PadArea = { area1 = "quarry", area2 = "cave", area3 = "magma", area4 = "diamond", area5 = "elemental" }


-- Veins (floor positions). Ids are explicit ("quarry_07"); order = Config.Areas[area].veins order.
-- Economy rev 3 (2026-12-18): cave / magma / diamond re-laid (pre-launch, so ids were renumbered: magma_01..24,
-- diamond_01..20); edge, quarry and cave keep their counts. Veins sit in loose clusters with walkable gaps.
local function list(area: string, pts: { { number } }, y: number, big: boolean): { any }
	local out = {}
	for i, p in pts do
		local yy = p[3] or y
		table.insert(out, { id = string.format("%s_%02d", area, i), pos = V(p[1], yy, p[2]), big = big })
	end
	return out
end
-- Diamond Core: two rings round the floating diamond (outer 12 at r 33 = diamond_01..12, inner 8 at r 18)
local DC = V(150, 200, -290)
local function ring(n: number, r: number, a0: number): { { number } }
	local out = {}
	for i = 0, n - 1 do
		local a = a0 + i * 2 * math.pi / n
		table.insert(out, { math.floor((DC.X + r * math.cos(a)) * 10 + 0.5) / 10, math.floor((DC.Z + r * math.sin(a)) * 10 + 0.5) / 10 })
	end
	return out
end
local diamondPts = ring(12, 33, math.pi + 0.1) -- diamond_01 = the west one, by the spiral's foot
for _, p in ring(8, 18, math.pi + 0.5) do
	table.insert(diamondPts, p)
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
	-- Quarry Ledge: 01-08 Stone on T1 (y 232), 09-16 Iron on T1, 17-30 Iron on T2 (y 226), 31-40 Iron on T3 (y 220).
	-- The corridor ramp -> cave tunnel (x -134..-120, z -112..-74) stays clear.
	quarry = list("quarry", {
		{ -140, -66 }, { -114, -102 }, { -98, -96 }, { -110, -62 }, { -124, -56 }, { -98, -52 }, { -144, -52 }, { -130, -6 },
		{ -134, -38 }, { -112, -36 }, { -98, -24 }, { -124, -20 }, { -142, -24 }, { -110, -8 }, { -146, -106 }, { -100, -66 },
		{ -158, -78, 226 }, { -184, -88, 226 }, { -188, -102, 226 }, { -170, -64, 226 }, { -188, -70, 226 }, { -158, -48, 226 }, { -176, -44, 226 },
		{ -190, -52, 226 }, { -164, -28, 226 }, { -182, -26, 226 }, { -170, -10, 226 }, { -190, -8, 226 }, { -160, -106, 226 }, { -174, -104, 226 },
		{ -206, -100, 220 }, { -220, -106, 220 }, { -214, -86, 220 }, { -204, -72, 220 }, { -218, -64, 220 },
		{ -206, -52, 220 }, { -222, -42, 220 }, { -236, -30, 220 }, { -224, -16, 220 }, { -208, -10, 220 },
	}, 232, false),
	-- Crystal Cave (floor y 232): 01-14 Gold in chamber A (z -206..-142), 15-28 Crystal in chamber B (z -270..-214)
	cave = list("cave", {
		{ -162, -152 }, { -162, -166 }, { -162, -180 }, { -162, -196 }, { -102, -152 }, { -102, -166 }, { -102, -180 },
		{ -102, -196 }, { -148, -199 }, { -116, -199 }, { -148, -146 }, { -116, -146 }, { -148, -174 }, { -116, -174 },
		{ -162, -220 }, { -162, -234 }, { -162, -248 }, { -162, -262 }, { -102, -220 }, { -102, -234 }, { -102, -248 },
		{ -102, -262 }, { -146, -230 }, { -118, -230 }, { -146, -252 }, { -118, -252 }, { -132, -240 }, { -150, -266 },
	}, 232, true),
	-- Magma Vent basin (floor y 270, x -80..80, z -290..-410), past the basalt bridge (x 30)
	magma = list("magma", {
		{ -10, -310 }, { 0, -302 }, { 6, -316 }, { 50, -306 }, { 62, -298 }, { 66, -314 }, { -64, -306 }, { -56, -318 },
		{ -68, -328 }, { 60, -336 }, { 70, -348 }, { 48, -352 }, { 70, -370 }, { -66, -350 }, { -56, -362 }, { -70, -372 },
		{ 10, -346 }, { 22, -338 }, { 26, -354 }, { 40, -386 }, { 52, -378 }, { 60, -394 }, { 20, -394 }, { -4, -380 },
	}, 270, true),
	-- Diamond Core pit floor (y 200), round the floating diamond at (150, -290)
	diamond = list("diamond", diamondPts, 200, true),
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
-- route = tank -> the area's first vein as walked (no shortcuts; the PathfindingService check walks it),
-- trail = the lantern path drawn on the ground, arch = the trailhead arch (look = toward home, where the sign faces).
local TANK = V(62, G, -112)
local function area(t: { [string]: any }): { [string]: any }
	t.walk = polyLength(t.route)
	return t
end
local function arch(at: Vector3, home: Vector3): CFrame
	return CFrame.lookAt(at, V(home.X, at.Y, home.Z))
end
Anchors.Areas = {
	edge = area({
		theme = "Edge",
		gate = nil,
		trailhead = V(76, G, -100),
		arch = arch(V(90, G, -97), V(70, G, -97)),
		trail = { V(80, G, -104), V(100, G, -90), V(116, G, -77) },
		route = { TANK, V(76, G, -100), V(100, G, -90), V(120, G, -74) },
		zone = { cf = CFrame.new(131, G + 20, -71), size = V(82, 80, 142) },
		landmark = V(152, G, -118),
	}),
	quarry = area({
		theme = "Quarry",
		gate = CFrame.lookAt(V(-93, G, -80), V(-100, G, -80)),
		trailhead = V(-78, G, -80),
		arch = arch(V(-89, G, -80), V(-70, G, -80)),
		trail = { V(-66, G, -80), V(-90, G, -80), V(-126, 232, -80), V(-138, 232, -72) },
		route = { TANK, V(40, G, -100), V(-90, G, -80), V(-126, 232, -80), V(-140, 232, -66) },
		zone = { cf = CFrame.new(-166, 245, -56), size = V(152, 90, 112) },
		landmark = V(-146, 232, -6),
	}),
	cave = area({
		theme = "Crystal",
		gate = CFrame.lookAt(V(-128, 232, -116), V(-128, 232, -140)),
		trailhead = V(-128, 232, -100),
		arch = arch(V(-128, 232, -109), V(-128, 232, -90)),
		trail = { V(-126, 232, -86), V(-128, 232, -112), V(-128, 232, -150), V(-128, 232, -206), V(-128, 232, -214) },
		route = { TANK, V(40, G, -100), V(-90, G, -80), V(-126, 232, -80), V(-128, 232, -112), V(-128, 232, -146), V(-152, 232, -150), V(-162, 232, -152) },
		zone = { cf = CFrame.new(-132, 250, -191), size = V(72, 36, 158) },
		landmark = V(-128, 232, -262),
	}),
	magma = area({
		theme = "Magma",
		gate = CFrame.lookAt(V(-40, G, -150), V(-40, G, -170)),
		trailhead = V(-40, G, -128),
		arch = arch(V(-40, G, -139), V(-40, G, -120)),
		trail = { V(-40, G, -132), V(-40, G, -200), V(30, G, -200), V(30, G, -208), V(30, 270, -256), V(30, 270, -292), V(10, 270, -304) },
		route = { TANK, V(30, G, -122), V(-40, G, -134), V(-40, G, -200), V(30, G, -200), V(30, G, -208), V(30, 270, -256), V(30, 270, -292), V(-10, 270, -310) },
		zone = { cf = CFrame.new(0, 290, -336), size = V(180, 80, 168) },
		landmark = V(-40, 270, -390),
	}),
	diamond = area({
		theme = "Diamond",
		gate = CFrame.lookAt(V(140, G, -150), V(140, G, -170)),
		trailhead = V(140, G, -128),
		arch = arch(V(140, G, -139), V(140, G, -120)),
		trail = { V(140, G, -132), V(140, G, -245), V(195, 236, -245), V(195, 218, -335), V(110, 200, -335), V(110, 200, -300) },
		route = { TANK, V(100, G, -126), V(140, G, -134), V(140, G, -245), V(195, 236, -245), V(195, 218, -335), V(110, 200, -335), V(110, 200, -300), V(117.2, 200, -293.3) },
		zone = { cf = CFrame.new(150, 240, -290), size = V(110, 100, 110) },
		landmark = V(150, 200, -290),
	}),
}
Anchors.Core = { zone = { cf = CFrame.new(0, G + 20, -71), size = V(180, 80, 142) } }

Anchors.Rack = CFrame.lookAt(V(-14, G, -105), V(-14, G, -95))
-- Elemental row (behind the tank, bays face south); the overhead feeder belt joins the main belt head
Anchors.Elementals = {
	water = CFrame.lookAt(V(10, G, -134), V(10, G, -120)),
	fire = CFrame.lookAt(V(24, G, -134), V(24, G, -120)),
	lightning = CFrame.lookAt(V(38, G, -134), V(38, G, -120)),
	void = CFrame.lookAt(V(52, G, -134), V(52, G, -120)),
}
local FY = G + 12.5 -- feeder ball-centre height (overhead: you walk under it)
Anchors.Feeder = { V(4, FY, -128), V(52, FY, -128), V(52, FY, -86), V(60, BY + 1, -80) }
-- Cliff Belt (overhead): platform -> over the ledge; the chute rides the gantry along the lip (Motion.chuteX)
Anchors.AutoBelt = { V(0, BY, -32), V(0, FY, -20), V(0, FY, -3) }
Anchors.Chute = { y = G + 9, z = 3, minX = -56, maxX = 56 }
Anchors.Altar = CFrame.lookAt(V(-66, G, -124), V(-66, G, -100))
Anchors.BoardWall = CFrame.lookAt(V(-86.5, G, -110), V(-60, G, -110)) -- face centre at the floor; 26 W x 13 H
Anchors.Pebble = CFrame.lookAt(V(4, G, -100), V(4, G, -80)) -- Old Pebble + the Goals board
Anchors.PassStand = CFrame.lookAt(V(-78, G, -40), V(-60, G, -40))
Anchors.CashSign = CFrame.lookAt(V(82, G, -126), V(62, G, -112))
Anchors.StarterSign = CFrame.lookAt(V(-16, G, -70), V(0, G, -62))

-- Store art: a 3/4 view from the east (gold frame diagonal, factory on top, valley below), and up from the valley
Anchors.HeroEye = V(95, 265, 120)
Anchors.HeroTarget = V(-10, 200, -30)
Anchors.HeroAltEye = V(30, 40, 90)
Anchors.HeroAltTarget = V(0, 160, 0)

return Anchors
