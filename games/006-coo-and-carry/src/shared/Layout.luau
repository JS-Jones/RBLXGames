--!strict
--[[
	Layout: THE World/Game interface for Coo & Carry (owner: world-builder; contract §6). PURE DATA + pure helpers,
	identical on server and client. No gameplay or marker code looks up world instances: read these positions.
	World.Build places every model at these exact positions (test 015 checks each anchor <= 0.5 studs).
	+Z = south, ground top y = 0. Every CFrame's LookVector = the "front" of that thing (where a bird arrives from).

	Layout.TownOrder: { TownId }      "Crumbsby", "Millwhistle", "Gullhaven", "Saucerton", "Rindleford"
	Layout.Towns[TownId] = {
		center: Vector3        plaza centre on the ground (Rindleford: the plateau, y 230)
		frame: CFrame          town frame at center; LookVector points at the Giant Scarecrow (the town's "front")
		stall: CFrame          PAD: the stall's perch rail top centre (bird perches here; BUY)        PerchAt "<T>.Stall"
		chute: CFrame          PAD: the Post Chute hopper rim top centre (SELL)                         PerchAt "<T>.Chute"
		board: CFrame          PAD: the Post Board roof ridge top centre (letters, upgrades counter)    PerchAt "<T>.Board"
		bell: CFrame           the bell (Big Order beacon rises from here to y 600)
		pile: CFrame           the goods pile base centre (Model:ScaleTo by stock)
		bubbles: { [GoodId]: Vector3 }   the 2 want bubbles' centres (40 above the market)
		podium: CFrame         Big Order podium base centre (World.PodiumAnchor moves here)
		approach: { Vector3 }  8 entry points on a ring 200 out (NPCs: nearest one, then the pad)
		makes: GoodId, wants: { GoodId }   (mirrors gdd §5 / Content signs; Config is the truth for numbers)
		landmark: CFrame       landmark base centre (facing its front)
	}
	Layout.Recipients[RecipientId] = { sill: Vector3, spot: CFrame, town: PlaceId }
		sill = the delivery point (just outside the window / at the figure); spot = the window base (sill top) with
		LookVector pointing OUT of the window (the recipient faces this way). town is a TownId, or "Roost" for Gus.
	Layout.Roost = { center, counter: CFrame (PAD "Roost.Counter"), board: CFrame (PAD "Roost.Board"),
		plots: { { cframe: CFrame (plot base centre, facing the lane), perch: Vector3 (HOME lands here) } } (12),
		postOffice: CFrame }
	Layout.Spawn: CFrame               the SpawnLocation (Roost Row, in front of the Post Office; plot 0 / HOME fallback)
	Layout.Intro = { basket: CFrame (basket base on Windy Hill, facing Pip's window), rings: { CFrame } (3; centre,
		LookVector = flight direction), start: Vector3 (where the bird pops out), hill: Vector3 (hill top) }
	Layout.Crag = { top: Vector3, perches: { Vector3 }, base: Vector3 }
	Layout.Scarecrow: CFrame           base centre, facing south (toward Crumbsby and Windy Hill)
	Layout.Thermals: { Vector3 }       8 sunflower-patch centres on the ground (4B per decisions 19; drawn in W4)
	Layout.Washing: { { a: Vector3, b: Vector3, town: TownId? } }   rope ends (pole tops). Laundry always leaves a
		14-stud gap at the middle of every line and at both ends. Entry 1 is the intro line (gap on the ring path).
	Layout.Smoke: { { pos: Vector3, r: number } }   empty in M1 (chimney smoke is 4B, decisions 19)
	Layout.Waypoints[A][B]: { Vector3 }   NPC/bot low line from A's exit to B's entry (clear of the Scarecrow, Crag,
		Cheese Mountain, Windy Hill); high line = same xz at Npc.HighY
	Layout.Terrain: { Shape }          the ground shapes World builds (and groundY reads), see Shape below
	Layout.groundY(x, z): number       top of the terrain (ground, hills, plateau, terrace, headland; sea = SeaY).
		Buildings and props are NOT included (raycast World.Solid / World.Towns for those)
	Layout.isSeaXZ(x, z): boolean      over open water (east of SeaX, the Gullhaven cove; not the headland)
	Layout.isSea(pos): boolean         over water AND at or below the surface + 1.5 (SPLOOSH)
	Layout.Bounds = 1450 (soft edge push), Layout.GroundHalf = 1500, Layout.SeaX = 1150, Layout.SeaY = -2
	Layout.Pads: { { id: string, cframe: CFrame } }   every perch pad (towns + Roost) in one list
	Layout.townAt(pos): TownId?        the town whose centre is nearest within 320 studs (no radius rules here)
]]

export type TownId = string
export type Shape = {
	kind: string, -- "box" | "cyl" | "ball"
	name: string,
	min: Vector3?, -- box: min corner
	max: Vector3?, -- box: max corner (top = max.Y)
	c: Vector3?, -- cyl: top centre (c.Y = top); ball: centre
	r: number?,
	h: number?, -- cyl: height below the top
	look: string?, -- "grass" | "rock" | "cheese" | "rockdark" | "sand" | "cobble" (World picks Theme tokens)
}
export type Town = {
	center: Vector3,
	frame: CFrame,
	stall: CFrame,
	chute: CFrame,
	board: CFrame,
	bell: CFrame,
	pile: CFrame,
	bubbles: { [string]: Vector3 },
	podium: CFrame,
	approach: { Vector3 },
	makes: string,
	wants: { string },
	landmark: CFrame,
}
export type Recipient = { sill: Vector3, spot: CFrame, town: string }

local V = Vector3.new

local Layout = {}

Layout.Bounds = 1450
Layout.GroundHalf = 1500
Layout.SeaX = 1150
Layout.SeaY = -2
Layout.Cove = { min = V(1100, -20, 300), max = V(1150, 0, 380) } -- Gullhaven's harbour inlet (water)

Layout.TownOrder = { "Crumbsby", "Millwhistle", "Gullhaven", "Saucerton", "Rindleford" }

local CENTERS: { [string]: Vector3 } = {
	Crumbsby = V(0, 0, 850),
	Millwhistle = V(-1000, 0, 250),
	Gullhaven = V(1000, 0, 250),
	Saucerton = V(600, 0, -850),
	Rindleford = V(-650, 230, -800),
}
local MAKES = { Crumbsby = "Crusts", Millwhistle = "Seeds", Gullhaven = "Fish", Saucerton = "Teacups", Rindleford = "Cheese" }
local WANTS = {
	Crumbsby = { "Seeds", "Cheese" },
	Millwhistle = { "Crusts", "Fish" },
	Gullhaven = { "Seeds", "Teacups" },
	Saucerton = { "Fish", "Cheese" },
	Rindleford = { "Crusts", "Teacups" },
}

-- town frame: at the centre, LookVector toward the Scarecrow (front = -Z local)
local function frameOf(c: Vector3): CFrame
	return CFrame.lookAt(c, V(0, c.Y, 0))
end
-- a point in town-local coordinates (x right, y up, z back; -z = toward the Scarecrow)
local function loc(f: CFrame, x: number, y: number, z: number): Vector3
	return f:PointToWorldSpace(V(x, y, z))
end
-- a CFrame in town-local coordinates, facing the town front (-Z local), turned by yaw degrees
local function locCF(f: CFrame, x: number, y: number, z: number, yaw: number?): CFrame
	return f * CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(yaw or 0), 0)
end

-- plaza template offsets (town-local; documented in Models: stall perch = base * (0, 14, -5), chute rim = base *
-- (0, 14, 0), board ridge = base * (0, 13, 0), bell = base * (0, 11, 0))
Layout.Template = {
	StallBase = V(-28, 0, -6),
	ChuteBase = V(28, 0, -6),
	BoardBase = V(0, 0, 24),
	BellBase = V(0, 0, -36),
	PileBase = V(-50, 0, 4),
	PodiumBase = V(0, 0, -60),
	Bubble1 = V(-18, 44, -8),
	Bubble2 = V(18, 44, -8),
	PlazaRadius = 66,
	StallPerch = V(0, 14, -5),
	ChuteRim = V(0, 14, 0),
	BoardRidge = V(0, 13, 0),
	BellAt = V(0, 11, 0),
	ApproachRadius = 200,
	ApproachHeight = 60,
}
local T = Layout.Template

-- landmark base per town (town-local x, z; yaw turns the landmark's own front)
local LANDMARK: { [string]: { x: number, z: number, yaw: number } } = {
	Crumbsby = { x = -85, z = -15, yaw = 180 }, -- clock tower; its front (Pip's window) faces south, to Windy Hill
	Millwhistle = { x = -62, z = 62, yaw = 0 },
	Gullhaven = { x = 0, z = 0, yaw = 0 }, -- set in world space below (headland)
	Saucerton = { x = -44, z = 48, yaw = 0 },
	Rindleford = { x = 0, z = 150, yaw = 0 }, -- the cheese peak on the back rim (the mountain itself is Terrain)
}

local Towns: { [string]: Town } = {}
for _, id in Layout.TownOrder do
	local c = CENTERS[id]
	local f = frameOf(c)
	local function pad(base: Vector3, off: Vector3): CFrame
		return locCF(f, base.X, base.Y, base.Z) * CFrame.new(off)
	end
	local approach = {}
	for i = 0, 7 do
		local a = math.rad(i * 45)
		table.insert(approach, c + V(math.sin(a) * T.ApproachRadius, T.ApproachHeight, math.cos(a) * T.ApproachRadius))
	end
	local w = WANTS[id]
	local lm = LANDMARK[id]
	Towns[id] = {
		center = c,
		frame = f,
		stall = pad(T.StallBase, T.StallPerch),
		chute = pad(T.ChuteBase, T.ChuteRim),
		board = pad(T.BoardBase, T.BoardRidge),
		bell = pad(T.BellBase, T.BellAt),
		pile = locCF(f, T.PileBase.X, 0, T.PileBase.Z),
		bubbles = { [w[1]] = loc(f, T.Bubble1.X, T.Bubble1.Y, T.Bubble1.Z), [w[2]] = loc(f, T.Bubble2.X, T.Bubble2.Y, T.Bubble2.Z) },
		podium = locCF(f, T.PodiumBase.X, 0, T.PodiumBase.Z, 180), -- faces back into the plaza
		approach = approach,
		makes = MAKES[id],
		wants = { w[1], w[2] },
		landmark = locCF(f, lm.x, 0, lm.z, lm.yaw),
	}
end
-- Crumbsby's clock tower sits at a fixed world spot (515 studs from Windy Hill, dead ahead of the basket)
Towns.Crumbsby.landmark = CFrame.lookAt(V(-85, 0, 835), V(-85, 0, 900)) -- front (window) faces south
-- Gullhaven's lighthouse stands on the headland east of the coast
Towns.Gullhaven.landmark = CFrame.lookAt(V(1262, 24, 175), V(1000, 24, 250))
-- Rindleford's cheese peak: on the plateau's back (north-west) rim, facing the town
do
	local f = Towns.Rindleford.frame
	Towns.Rindleford.landmark = locCF(f, 0, 0, 150, 0)
end
Layout.Towns = Towns

---------------------------------------------------------------- recipients (ids = gdd 7.1)
-- window spot: base = sill top centre in the wall plane, LookVector out of the window; sill = 2.5 out, 2 up
local function windowAt(base: Vector3, outDir: Vector3, town: string): Recipient
	local d = V(outDir.X, 0, outDir.Z).Unit
	local spot = CFrame.lookAt(base, base + d)
	return { sill = base + d * 2.5 + V(0, 2, 0), spot = spot, town = town }
end

-- building bases in town-local space (World/Towns builds these exact footprints; facing = toward the window)
Layout.Buildings = {} :: { [string]: { cframe: CFrame, size: Vector3, window: number } }
local function building(key: string, town: string, x: number, z: number, size: Vector3, windowY: number, faceCenter: boolean?): CFrame
	local f = Towns[town].frame
	local p = loc(f, x, 0, z)
	local look = if faceCenter == false then p + (p - CENTERS[town]) else CENTERS[town]
	local cf = CFrame.lookAt(p, V(look.X, p.Y, look.Z))
	Layout.Buildings[key] = { cframe = cf, size = size, window = windowY }
	return cf
end

local R: { [string]: Recipient } = {}
do
	-- Crumbsby: Granny Pip, clock tower window (south face, 54 up); tower 26 wide
	local lm = Towns.Crumbsby.landmark
	local wb = lm * CFrame.new(0, 54, -13) -- front face (-Z local = south)
	R.GrannyPip = windowAt(wb.Position, lm.LookVector, "Crumbsby")
	-- Baker Crumble: the bakery window (bakery faces the plaza)
	local bk = building("CrumbsbyBakery", "Crumbsby", 40, 42, V(26, 18, 20), 9)
	R.BakerCrumble = windowAt((bk * CFrame.new(0, 9, -10.2)).Position, bk.LookVector, "Crumbsby")
	-- Postmaster Gus: set with the Roost below
	-- Millwhistle: Barnaby at the mill window (windmill tower radius 15, window 40 up, facing the plaza)
	local mw = Towns.Millwhistle
	local mp = loc(mw.frame, LANDMARK.Millwhistle.x, 0, LANDMARK.Millwhistle.z)
	mw.landmark = CFrame.lookAt(mp, V(mw.center.X, 0, mw.center.Z))
	R.Barnaby = windowAt((mw.landmark * CFrame.new(0, 40, -15.2)).Position, mw.landmark.LookVector, "Millwhistle")
	local db = building("MillwhistleBakery", "Millwhistle", 55, 35, V(24, 18, 20), 9)
	R.BakerDough = windowAt((db * CFrame.new(0, 9, -10.2)).Position, db.LookVector, "Millwhistle")
	-- Farmer Oats: standing in his turnip field (full body figure), 260 out
	local fp = loc(mw.frame, 170, 0, 196)
	local fcf = CFrame.lookAt(fp, V(mw.center.X, 0, mw.center.Z))
	Layout.Buildings.TurnipField = { cframe = fcf, size = V(60, 1, 44), window = 0 }
	R.FarmerOats = { sill = fp + V(0, 4, 0) + fcf.LookVector * 2, spot = fcf, town = "Millwhistle" }
	-- Gullhaven: Keeper Wick on the lighthouse gallery (80 up the tower, which stands on the 24-high headland)
	local lh = Towns.Gullhaven.landmark
	R.KeeperWick = windowAt((lh * CFrame.new(0, 80, -13)).Position, lh.LookVector, "Gullhaven")
	-- Captain Flounder: on his boat in the cove (deck 3 above the sea)
	local bp = V(1126, Layout.SeaY + 3, 340)
	local bcf = CFrame.lookAt(bp, V(1000, bp.Y, 250))
	Layout.Buildings.Boat = { cframe = bcf, size = V(14, 6, 30), window = 0 }
	R.CaptainFlounder = { sill = bp + V(0, 4, 0) + bcf.LookVector * 2, spot = bcf, town = "Gullhaven" }
	-- Saucerton: Madame Brew on the teapot balcony (teapot Ø 60; balcony 38 up on its outer side)
	local sc = Towns.Saucerton
	local tp = loc(sc.frame, LANDMARK.Saucerton.x, 0, LANDMARK.Saucerton.z)
	sc.landmark = CFrame.lookAt(tp, V(sc.center.X, 0, sc.center.Z))
	local outward = (sc.landmark * CFrame.Angles(0, math.rad(120), 0))
	R.MadameBrew = windowAt((outward * CFrame.new(0, 38, -30.5)).Position, outward.LookVector, "Saucerton")
	Layout.Buildings.TeapotBalcony = { cframe = outward, size = V(10, 1, 6), window = 38 }
	local ts = building("SaucertonTeashop", "Saucerton", 50, 32, V(24, 18, 20), 9)
	R.Bess = windowAt((ts * CFrame.new(0, 9, -10.2)).Position, ts.LookVector, "Saucerton")
	-- Rindleford: Mayor Brie at the town hall window; Shepherd Fennel on his chalet balcony on the foothill shelf
	local th = building("RindlefordHall", "Rindleford", 36, 56, V(30, 26, 22), 14)
	R.MayorBrie = windowAt((th * CFrame.new(0, 14, -11.2)).Position, th.LookVector, "Rindleford")
	local rf = Towns.Rindleford.frame
	local cp = rf:PointToWorldSpace(V(0, 0, -252))
	cp = V(cp.X, 50, cp.Z)
	local ccf = CFrame.lookAt(cp, cp + rf.LookVector)
	Layout.Buildings.Chalet = { cframe = ccf, size = V(20, 16, 18), window = 12 }
	R.ShepherdFennel = windowAt((ccf * CFrame.new(0, 12, -9.2)).Position, ccf.LookVector, "Rindleford")
end

---------------------------------------------------------------- Roost Row (terrace top y 10)
do
	local y = 10
	local po = CFrame.lookAt(V(188, y, 1050), V(0, y, 1050)) -- Post Office faces west, toward Crumbsby
	local counter = po * CFrame.new(0, 8, -12) -- counter top at the open front
	local board = CFrame.lookAt(V(166, y + 13, 1086), V(0, y + 13, 1086))
	local plots = {}
	for row = 1, 2 do
		local z = if row == 1 then 1018 else 1082
		for i = 1, 6 do
			local x = 240 + (i - 1) * 44
			local cf = CFrame.lookAt(V(x, y, z), V(x, y, 1050))
			table.insert(plots, { cframe = cf, perch = (cf * CFrame.new(0, 3.5, -9)).Position })
		end
	end
	Layout.Roost = { center = V(320, y, 1050), postOffice = po, counter = counter, board = board, plots = plots }
	-- Gus stands behind his counter (his "sill" is the counter front)
	R.PostmasterGus = {
		sill = (counter * CFrame.new(0, 2, -2.5)).Position,
		spot = counter,
		town = "Roost",
	}
	Layout.Spawn = CFrame.lookAt(V(150, y + 0.5, 1050), V(0, y + 0.5, 1050))
end
Layout.Recipients = R

---------------------------------------------------------------- Windy Hill + intro
do
	local hill = V(-100, 50, 1350)
	local window = R.GrannyPip.sill
	local basket = CFrame.lookAt(hill, V(window.X, hill.Y, window.Z))
	local start = hill + V(0, 7, 0)
	local rings = {}
	for i, t in { 0.28, 0.52, 0.76 } do
		local p = start:Lerp(window, t) + V(0, 10 * math.sin(math.pi * t), 0)
		local nextP = start:Lerp(window, t + 0.05) + V(0, 10 * math.sin(math.pi * (t + 0.05)), 0)
		rings[i] = CFrame.lookAt(p, nextP)
	end
	Layout.Intro = { basket = basket, rings = rings, start = start, hill = hill }
end

---------------------------------------------------------------- landmarks
Layout.Scarecrow = CFrame.lookAt(V(0, 0, 0), V(0, 0, 1)) -- faces south
-- Hawk Crag (moved 80 east of the GDD's (400, -300) so the Crumbsby-Saucerton ribbon clears its spire by ~70)
Layout.Crag = {
	base = V(480, 0, -300),
	top = V(480, 224, -300),
	perches = { V(462, 150, -300), V(498, 120, -288), V(480, 185, -318), V(470, 205, -290) },
}

---------------------------------------------------------------- terrain (World builds these; groundY reads them)
local Terrain: { Shape } = {}
local function cyl(name: string, c: Vector3, r: number, h: number, look: string)
	table.insert(Terrain, { kind = "cyl", name = name, c = c, r = r, h = h, look = look })
end
local function ball(name: string, c: Vector3, r: number, look: string)
	table.insert(Terrain, { kind = "ball", name = name, c = c, r = r, look = look })
end
local function box(name: string, mn: Vector3, mx: Vector3, look: string)
	table.insert(Terrain, { kind = "box", name = name, min = mn, max = mx, look = look })
end
-- Cheese Mountain (Rindleford): foothill shelf, rock tier, the cheese plateau (town on top at y 230)
do
	local c = CENTERS.Rindleford
	cyl("Foothill", V(c.X, 50, c.Z), 290, 60, "rock")
	cyl("RockTier", V(c.X, 125, c.Z), 225, 80, "rockdark")
	cyl("Plateau", V(c.X, 230, c.Z), 175, 110, "cheese")
end
-- Windy Hill (top y 50)
ball("WindyHill", V(-100, -25, 1350), 75, "grass")
-- Roost Row terrace (top y 10)
box("RoostTerrace", V(140, -10, 990), V(500, 10, 1110), "cobble")
-- Gullhaven headland: a rock spit from the coast out to the lighthouse cliff (top y 24)
box("Headland", V(1140, -10, 150), V(1240, 24, 200), "rock")
cyl("LighthouseCliff", V(1262, 24, 175), 46, 40, "rock")
-- gentle interior mounds (<= 30 tall; sightlines stay open), hand-placed away from towns and routes
for i, m in { V(-420, 0, 380), V(380, 0, 500), V(-420, 0, -150), V(900, 0, -500), V(-1150, 0, -300), V(150, 0, -1150), V(-1150, 0, 900), V(700, 0, 900) } do
	ball("Mound" .. i, V(m.X, -100, m.Z), 125, "grass")
end
-- the ring of tall rounded edge hills (north, west, south edges; the sea is the east edge). Seeded, deterministic.
do
	local rng = Random.new(6006)
	local function edge(x: number, z: number)
		local r = 150 + rng:NextNumber() * 70
		ball("EdgeHill", V(x, -40 - rng:NextNumber() * 30, z), r, "grass")
	end
	for x = -1500, 1060, 200 do
		edge(x + rng:NextNumber() * 60, -1590)
		edge(x + rng:NextNumber() * 60, 1590)
	end
	for z = -1400, 1400, 200 do
		edge(-1590, z + rng:NextNumber() * 60)
	end
end
Layout.Terrain = Terrain

function Layout.isSeaXZ(x: number, z: number): boolean
	local cv = Layout.Cove
	local water = x > Layout.SeaX or (x >= cv.min.X and x <= cv.max.X and z >= cv.min.Z and z <= cv.max.Z)
	if not water then
		return false
	end
	-- the headland and cliff are land
	if x >= 1140 and x <= 1240 and z >= 150 and z <= 200 then
		return false
	end
	local dx, dz = x - 1262, z - 175
	if dx * dx + dz * dz <= 46 * 46 then
		return false
	end
	return true
end

function Layout.groundY(x: number, z: number): number
	local y = if Layout.isSeaXZ(x, z) then Layout.SeaY else 0
	for _, s in Terrain do
		if s.kind == "cyl" then
			local c = s.c :: Vector3
			local dx, dz = x - c.X, z - c.Z
			if dx * dx + dz * dz <= (s.r :: number) ^ 2 and c.Y > y then
				y = c.Y
			end
		elseif s.kind == "ball" then
			local c = s.c :: Vector3
			local r = s.r :: number
			local dx, dz = x - c.X, z - c.Z
			local d2 = dx * dx + dz * dz
			if d2 < r * r then
				local top = c.Y + math.sqrt(r * r - d2)
				if top > y then
					y = top
				end
			end
		elseif s.kind == "box" then
			local mn, mx = s.min :: Vector3, s.max :: Vector3
			if x >= mn.X and x <= mx.X and z >= mn.Z and z <= mx.Z and mx.Y > y then
				y = mx.Y
			end
		end
	end
	return y
end

function Layout.isSea(pos: Vector3): boolean
	return pos.Y <= Layout.SeaY + 1.5 and Layout.isSeaXZ(pos.X, pos.Z)
end

function Layout.townAt(pos: Vector3): string?
	local best, bestD = nil, 320
	for id, t in Towns do
		local d = (V(pos.X, 0, pos.Z) - V(t.center.X, 0, t.center.Z)).Magnitude
		if d < bestD then
			best, bestD = id, d
		end
	end
	return best
end

---------------------------------------------------------------- pads (one list)
do
	local pads = {}
	for _, id in Layout.TownOrder do
		local t = Towns[id]
		table.insert(pads, { id = id .. ".Stall", cframe = t.stall })
		table.insert(pads, { id = id .. ".Chute", cframe = t.chute })
		table.insert(pads, { id = id .. ".Board", cframe = t.board })
	end
	table.insert(pads, { id = "Roost.Counter", cframe = Layout.Roost.counter })
	table.insert(pads, { id = "Roost.Board", cframe = Layout.Roost.board })
	Layout.Pads = pads
end

---------------------------------------------------------------- thermals (sunflower patches; 4B)
do
	local th = {}
	for _, id in Layout.TownOrder do
		local t = Towns[id]
		local p = if id == "Rindleford" then t.frame:PointToWorldSpace(V(120, 0, -250)) else t.frame:PointToWorldSpace(V(110, 0, -190))
		table.insert(th, V(p.X, 0, p.Z))
	end
	for _, p in { V(150, 0, 160), V(-560, 0, 250), V(280, 0, 380) } do
		table.insert(th, p)
	end
	for i, p in th do
		th[i] = V(p.X, Layout.groundY(p.X, p.Z), p.Z)
	end
	Layout.Thermals = th
end
Layout.Smoke = {} :: { { pos: Vector3, r: number } }

---------------------------------------------------------------- washing lines (low-sky course)
do
	local lines: { { a: Vector3, b: Vector3, town: string? } } = {}
	-- 1: the intro line, between ring 3 and Pip's window; its middle gap sits on the flight path
	do
		local s, w = Layout.Intro.start, R.GrannyPip.sill
		local t = 0.88
		local p = s:Lerp(w, t) + V(0, 10 * math.sin(math.pi * t), 0)
		local side = (w - s).Unit:Cross(V(0, 1, 0)).Unit
		table.insert(lines, { a = p - side * 26, b = p + side * 26, town = "Crumbsby" })
	end
	-- 2 per route end: 150 and 245 out along the route, across it, 30 and 42 above the ground there
	for _, a in Layout.TownOrder do
		for _, b in Layout.TownOrder do
			if a ~= b then
				local ca, cb = CENTERS[a], CENTERS[b]
				local dir = V(cb.X - ca.X, 0, cb.Z - ca.Z).Unit
				local side = dir:Cross(V(0, 1, 0)).Unit
				local d1, d2 = 150, 245
				if a == "Rindleford" then
					d1, d2 = 130, 245
				end
				for k, d in { d1, d2 } do
					local p = V(ca.X, 0, ca.Z) + dir * d + side * (if k == 1 then 22 else -22)
					local gy = Layout.groundY(p.X, p.Z)
					local h = if k == 1 then 30 else 42
					p = V(p.X, gy + h, p.Z)
					table.insert(lines, { a = p - side * 22, b = p + side * 22, town = a })
				end
			end
		end
	end
	Layout.Washing = lines
end

---------------------------------------------------------------- NPC waypoints (low line)
do
	local obstacles = {
		{ c = V(0, 0, 0), r = 110 }, -- Scarecrow
		{ c = Layout.Crag.base, r = 110 }, -- Hawk Crag
		{ c = V(CENTERS.Rindleford.X, 0, CENTERS.Rindleford.Z), r = 330, town = "Rindleford" }, -- Cheese Mountain
		{ c = V(-100, 0, 1350), r = 110 }, -- Windy Hill
	}
	local function lowY(p: Vector3): number
		return math.max(80, Layout.groundY(p.X, p.Z) + 55)
	end
	local W: { [string]: { [string]: { Vector3 } } } = {}
	for _, a in Layout.TownOrder do
		W[a] = {}
		for _, b in Layout.TownOrder do
			if a ~= b then
				local ca, cb = V(CENTERS[a].X, 0, CENTERS[a].Z), V(CENTERS[b].X, 0, CENTERS[b].Z)
				local dir = (cb - ca).Unit
				local p0, p1 = ca + dir * T.ApproachRadius, cb - dir * T.ApproachRadius
				local n = math.max(2, math.ceil((p1 - p0).Magnitude / 180))
				local pts = {}
				for i = 0, n do
					local p = p0:Lerp(p1, i / n)
					for _, o in obstacles do
						if o.town ~= a and o.town ~= b then
							local d = V(p.X - o.c.X, 0, p.Z - o.c.Z)
							if d.Magnitude < o.r then
								local side = dir:Cross(V(0, 1, 0))
								local push = if d:Dot(side) >= 0 then side else -side
								-- slide sideways until clear
								local q = p
								for _ = 1, 40 do
									q += push * 10
									if V(q.X - o.c.X, 0, q.Z - o.c.Z).Magnitude >= o.r then
										break
									end
								end
								p = q
							end
						end
					end
					table.insert(pts, V(p.X, 0, p.Z))
				end
				for i, p in pts do
					pts[i] = V(p.X, lowY(p), p.Z)
				end
				-- the plateau town: end (or start) high enough to clear the rim
				if b == "Rindleford" then
					pts[#pts] = V(pts[#pts].X, CENTERS.Rindleford.Y + T.ApproachHeight, pts[#pts].Z)
				elseif a == "Rindleford" then
					pts[1] = V(pts[1].X, CENTERS.Rindleford.Y + T.ApproachHeight, pts[1].Z)
				end
				W[a][b] = pts
			end
		end
	end
	Layout.Waypoints = W
end

return Layout
