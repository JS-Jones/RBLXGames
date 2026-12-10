--!strict
--[[
	Models/Climb rev 4: the trip-loop pieces (owner: world-builder). Built IN PLACE in world space from Models/Anchors.

	buildStairs(side, opts?): Model "W" | "E"   one mirrored staircase (style "Stair form"; plan in Models/Anchors):
	        the straight Low flight up the outer lane, then one stacked A/B module per floor gap. Each flight is
	        Tread blocks (1 rise x 1.4 run, collidable) on one continuous "Stringer" beam (visual), with one solid
	        Metal "Balustrade" on the lane-divider side. Landing_<k> (deck landings, gem Neon "LandingEdge",
	        "BackRail"), Bridge_<k> onto the deck end, Turn_<k> (turn landings + "EndRail"), one violet "Column" behind
	        the landings' outer back corner, invisible "Barrier" walls on the open edges. No obstacles on any walking surface.
	        Pivot: the foot of the Low flight on the ground.
	buildSlide(opts?): Model "Slide"          the pink helix + ground run-out from Models/SlidePath, built in place: Helix
	        (Floor + outer Wall per chord), RunOut (Floor, Lips, Corners), Column (violet, a gem Neon Band per deck,
	        pink cap + Topper ball), Entries (Entry_<k> lip Part, attribute Floor, CanTouch; a pink arch with a gem
	        bar), CatchPad by the Pile. PrimaryPart Column; pivot = the column foot.
	buildBallPile(opts?): Model "BallPile"      orange ring + metal rim + 8 heaped Mega Balls (non-colliding, so you
	        walk into the pile). Built at the origin: PivotTo(CFrame.new(Geo.PileCenter)).
	buildSuperJumpPad(opts?): Model "SuperJumpPad"   a Mint Neon disc (O7) with a white ring; PrimaryPart "Pad",
	        built at the origin, top at y = 0.4. World makes the contract's Pads.Pad_<side>_<f> Parts from it.
	opts: { anchored: boolean? }
]]

local Mk = require(script.Parent.Mk)
local Geo = require(script.Parent.Geo)
local SlidePath = require(script.Parent.SlidePath)

type Opts = { anchored: boolean? }

local C, M = Mk.C, Mk.M
local Theme = Mk.Theme
local ST = Theme.Stairs

local Climb = {}

-- every short invisible barrier on the stairs is this tall: above the Jump Coil's 10.8-stud jump with margin
local BARRIER_H = 16
Climb.BarrierHeight = BARRIER_H
-- the divider barrier's depth (perpendicular to the flight): low edge ~5 above the tread line, end corner >= 8 above
-- the landing it leans over
local DIVIDER_H = 9

local function model(name: string): Model
	local m = Instance.new("Model")
	m.Name = name
	return m
end

local function invisible(p: BasePart)
	p.Transparency = 1
	p.CastShadow = false
end

-- Stairs -----------------------------------------------------------------------------------------------------------

function Climb.buildStairs(side: any, opts: Opts?): Model
	local A = Geo.Anchors
	local S = A.Stairs
	local sx = A.sideSign(side)
	local name = if sx < 0 then "W" else "E"
	local m = model(name)
	m:SetAttribute("Side", name)
	local LW = S.Width
	local xDiv = sx * S.XDivider
	local xMid = sx * (S.XInner + S.XOuter) / 2
	local width = S.XOuter - S.XInner
	local foot: BasePart? = nil
	local topY = Geo.deckY(Geo.FloorCount)

	local flights = m
	for idx, f in A.flights(sx) do
		local tr = f.run / f.steps
		local z1 = f.z0 + f.dir * f.run
		for i = 1, f.steps do
			local top = f.y0 + i * f.rise / f.steps
			local z = f.z0 + f.dir * (i - 0.5) * tr
			local p = Mk.block(flights, "Tread", Vector3.new(LW, 1.6, tr + 0.05), CFrame.new(f.x, top - 0.8, z), ST.Tread)
			p:SetAttribute("Floor", f.floor)
			if idx == 1 and i == 1 then
				foot = p
			end
		end
		-- one continuous beam under the treads: its top runs through every inner corner, so the flight reads as a
		-- single unbroken diagonal from the side
		local a = Vector3.new(f.x, f.y0, f.z0)
		local b = Vector3.new(f.x, f.y0 + f.rise, z1)
		local str = Mk.beam(flights, "Stringer", a, b, LW, 2.2, ST.Landing, M.Default, false)
		str.CastShadow = true
		-- the divider-side balustrade (solid: nobody drops onto the flight beside it). A sloped box's top end face
		-- leans forward by h * tan(slope) past its end, so the rail stops that much short: nothing pokes out onto
		-- the landing where players turn the corner (owner playtest #2: "invisible wall at the corner").
		local tanA = f.rise / f.run
		local slope = (b - a).Unit
		local xr = xDiv - sx * (if f.lane == "I" then 0.25 else -0.25)
		local balH = 2.6
		local bBal = b - slope * (balH * tanA)
		Mk.beam(flights, "Balustrade", a + Vector3.new(xr - f.x, 3, 0), bBal + Vector3.new(xr - f.x, 3, 0), 0.5, balH, ST.Rail, M.Metal, true)
		-- an invisible wall over the divider so a coil jump (10.8) can't hop between the two lanes of a module. Its top
		-- runs BARRIER_H above the tread line and it is only DIVIDER_H deep (bottom ~5 above the line, just over the
		-- balustrade). Like the balustrade it stops DIVIDER_H * tan short of the flight's top, so its leaning end face
		-- ends exactly over the flight's last tread with its low corner ~8.7 above the landing: nothing over a landing
		-- a walker crosses. (rev 4 made it BARRIER_H + 2 deep and full length: its end face swept 10 studs across every
		-- turn and deck landing from 1.4 studs up, the invisible wall the owner had to jump over at every corner.)
		local dx = Vector3.new(xDiv - f.x, BARRIER_H, 0)
		local bBar = b - slope * (DIVIDER_H * tanA)
		invisible(Mk.beam(flights, "Barrier", a + dx, bBar + dx, 0.5, DIVIDER_H, ST.Rail, M.Default, true))
	end

	-- landings
	for _, l in A.landings(sx) do
		local cx, cz = (l.x0 + l.x1) / 2, (l.z0 + l.z1) / 2
		if l.kind == "Deck" then
			local k = l.floor
			local slab = Mk.block(m, "Landing_" .. k, Vector3.new(l.x1 - l.x0, 1.5, l.z1 - l.z0), CFrame.new(cx, l.y - 0.75, cz), ST.Landing)
			slab:SetAttribute("Floor", k)
			local e = Mk.neon(m, "LandingEdge", Vector3.new(0.4, 1, l.z1 - l.z0), CFrame.new(sx * (S.XOuter + 0.2), l.y - 0.5, cz), Theme.GemAccent(k))
			e.CastShadow = false
			Mk.block(m, "BackRail", Vector3.new(width, 3, 0.5), CFrame.new(xMid, l.y + 1.5, l.z0 + 0.25), ST.Rail, M.Metal)
			-- the bridge onto the deck end, in front of the tower
			local bx0, bx1 = S.BridgeX[1], S.BridgeX[2]
			local bz0, bz1 = S.BridgeZ[1], S.BridgeZ[2]
			local bridge = Mk.block(m, "Bridge_" .. k, Vector3.new(bx1 - bx0, 1, bz1 - bz0), CFrame.new(sx * (bx0 + bx1) / 2, l.y - 0.5, (bz0 + bz1) / 2), ST.Landing)
			bridge:SetAttribute("Floor", k)
			if k == Geo.FloorCount then
				-- the top landing has no flight leaving south from its inner lane: close it
				local xi = sx * (S.XInner + S.XDivider) / 2
				Mk.block(m, "TopRail", Vector3.new(LW, 3, 0.5), CFrame.new(xi, l.y + 1.5, l.z1 - 0.25), ST.Rail, M.Metal)
				invisible(Mk.block(m, "Barrier", Vector3.new(LW, BARRIER_H, 0.5), CFrame.new(xi, l.y + BARRIER_H / 2, l.z1 - 0.25), ST.Rail))
			end
		else
			local t = Mk.block(m, "Turn_" .. l.floor, Vector3.new(l.x1 - l.x0, 1.5, l.z1 - l.z0), CFrame.new(cx, l.y - 0.75, cz), ST.Landing)
			t:SetAttribute("Floor", l.floor)
			Mk.block(m, "EndRail", Vector3.new(width, 3, 0.5), CFrame.new(xMid, l.y + 1.5, l.z1 - 0.25), ST.Rail, M.Metal)
		end
	end

	-- one violet column behind the deck landings' outer back corner (nothing in front of the flights, so the
	-- zig-zag reads unbroken from the plaza)
	local ch = topY + 3
	local cx, cz = sx * (S.XOuter + 0.9), S.DeckZ0 - 0.9
	Mk.block(m, "Column", Vector3.new(1.8, ch, 1.8), CFrame.new(cx, ch / 2, cz), ST.Post)
	local cap = Mk.neon(m, "ColumnCap", Vector3.new(2.2, 0.8, 2.2), CFrame.new(cx, ch + 0.4, cz), C.Stairs)
	cap.CastShadow = false

	-- invisible barriers on the open edges (the climb itself has no obstacles)
	local H = topY + 20
	local lowY = Geo.deckY(1) - 2
	local midTurnZ1 = A.turnZ(2) + S.TurnDepth
	local turnZ1 = A.turnZ(3) + S.TurnDepth
	local function wall(size: Vector3, pos: Vector3)
		invisible(Mk.block(m, "Barrier", size, CFrame.new(pos), ST.Rail))
	end
	-- outer edge, the whole length (Low flight included)
	local SLD = A.Slide
	if name ~= SLD.Side then
		wall(Vector3.new(0.6, H, A.FootZ - S.DeckZ0), Vector3.new(sx * (S.XOuter + 0.3), H / 2, (A.FootZ + S.DeckZ0) / 2))
	else
		-- the slide side: the run-out passes under the Low flight (UnderZ) and every deck landing has a slide mouth in
		-- the north half of its outer edge (EntryZ, OpeningH tall), so the wall is built round those gaps
		local xw = sx * (S.XOuter + 0.3)
		local function span(z0: number, z1: number, y0: number, y1: number)
			if y1 - y0 > 0.1 and z1 - z0 > 0.1 then
				wall(Vector3.new(0.6, y1 - y0, z1 - z0), Vector3.new(xw, (y0 + y1) / 2, (z0 + z1) / 2))
			end
		end
		local under = 30 -- the Low flight is above y 32 where the run-out passes
		local ez0, ez1 = SLD.EntryZ[1], SLD.EntryZ[2]
		span(SLD.UnderZ[2], A.FootZ, 0, H)
		span(ez1, SLD.UnderZ[2], under, H)
		span(S.DeckZ0, ez0, under, H)
		local y = under
		for k = 1, Geo.FloorCount do
			span(ez0, ez1, y, Geo.deckY(k))
			y = Geo.deckY(k) + SLD.OpeningH
		end
		span(ez0, ez1, y, H)
	end
	-- inner edge (plaza side) above the Low deck, south of the bridges
	wall(Vector3.new(0.6, H - lowY, midTurnZ1 - S.DeckZ1), Vector3.new(sx * (S.XInner - 0.3), (H + lowY) / 2, (midTurnZ1 + S.DeckZ1) / 2))
	-- the deck landings' back edge
	wall(Vector3.new(width, H - lowY, 0.6), Vector3.new(xMid, (H + lowY) / 2, S.DeckZ0 - 0.3))
	-- the stacked turn landings' south edge (floors 3+), and Mid's
	local y3 = Geo.deckY(2) + 8
	wall(Vector3.new(width, H - y3, 0.6), Vector3.new(xMid, (H + y3) / 2, turnZ1 + 0.3))
	local midTop = Geo.deckY(1) + (Geo.deckY(2) - Geo.deckY(1)) / 2
	wall(Vector3.new(width, BARRIER_H, 0.6), Vector3.new(xMid, midTop + BARRIER_H / 2, midTurnZ1 + 0.3))

	assert(foot, "no stairs")
	local f = foot :: BasePart
	f.PivotOffset = f.CFrame:ToObjectSpace(CFrame.new(sx * math.abs(A.FootX), 0, A.FootZ))
	return Mk.finish(m, f, opts)
end

-- Slide ------------------------------------------------------------------------------------------------------------

function Climb.buildSlide(opts: Opts?): Model
	local m = model("Slide")
	local SL = Theme.Slide
	local SD = Geo.Anchors.Slide
	local c, R, W = SD.Center, SD.Radius, SD.Width
	local pts = SlidePath.trough()
	local entryAt: { [number]: number } = {}
	for k = 1, Geo.FloorCount do
		entryAt[SlidePath.entryIndex(k)] = k
	end
	local function onHelix(p: Vector3): boolean
		return math.abs(Vector2.new(p.X - c.X, p.Z - c.Z).Magnitude - R) < 0.5
	end
	local up = Vector3.new(0, 1, 0)

	local helix = Instance.new("Model")
	helix.Name = "Helix"
	helix.Parent = m
	local run = Instance.new("Model")
	run.Name = "RunOut"
	run.Parent = m
	for i = 1, #pts - 1 do
		local a, b = pts[i], pts[i + 1]
		if onHelix(a) and onHelix(b) then
			Mk.beam(helix, "Floor", a, b, W, 1, SL.Floor, M.Default, true, 0.6)
			-- the outer wall (the column is the inner wall); open at every deck's mouth
			if not (entryAt[i] or entryAt[i + 1]) then
				local mid = (a + b) / 2
				local out = Vector3.new(mid.X - c.X, 0, mid.Z - c.Z).Unit * (W / 2 + 0.3)
				Mk.beam(helix, "Wall", a + out + up * 2.6, b + out + up * 2.6, 0.6, 3.6, SL.Lip, M.Default, true, 1.6)
			end
		else
			-- the ground run-out: a flat floor with low lips on both sides (hop over them)
			Mk.beam(run, "Floor", a, b, W, 0.4, SL.Floor, M.Default, true, 0.2)
			local dir = Vector3.new(b.X - a.X, 0, b.Z - a.Z).Unit
			local side = dir:Cross(up) * (W / 2 + 0.3)
			for _, sgn in { -1, 1 } do
				local o = side * sgn + up * 1.2
				Mk.beam(run, "Lip", a + o, b + o, 0.6, 1.4, SL.Lip, M.Default, true)
			end
			if i + 2 <= #pts then
				-- a flat corner pad where the run-out turns
				local nxt = pts[i + 2]
				local d1 = Vector3.new(nxt.X - b.X, 0, nxt.Z - b.Z)
				if d1.Magnitude > 0.1 and dir:Dot(d1.Unit) < 0.95 then
					Mk.block(run, "Corner", Vector3.new(W, 0.4, W), CFrame.lookAt(b, b + dir) * CFrame.new(0, -0.2, 0), SL.Floor)
				end
			end
		end
	end
	-- a back stop at the very top
	local top = pts[1]
	Mk.block(helix, "TopStop", Vector3.new(W + 1.2, 3.6, 0.6), CFrame.new(top + Vector3.new(0, 0.8, 2.2)), SL.Lip)

	-- the column, with a gem-coloured Neon band at every deck's mouth (the height progression) and a pink cap
	local colH = Geo.deckY(Geo.FloorCount) + 6
	local colD = (R - W / 2) * 2
	local column = Mk.Util.cylinder(m, {
		Name = "Column",
		Height = colH,
		Diameter = colD,
		CFrame = CFrame.new(c.X, colH / 2, c.Z),
		Color = C.Cabinet,
		Material = M.Default,
	}, true)
	for k = 1, Geo.FloorCount do
		local band = Mk.Util.cylinder(m, {
			Name = "Band",
			Height = 0.8,
			Diameter = colD + 0.4,
			CFrame = CFrame.new(c.X, Geo.deckY(k) + 4, c.Z),
			Color = Theme.GemAccent(k),
			Material = M.Neon,
		}, false)
		band.CastShadow = false
	end
	local cap = Mk.Util.cylinder(m, {
		Name = "ColumnCap",
		Height = 1,
		Diameter = colD + 1.5,
		CFrame = CFrame.new(c.X, colH + 0.5, c.Z),
		Color = SL.Floor,
		Material = M.Neon,
	}, false)
	cap.CastShadow = false
	Mk.ball(m, "Topper", 7, CFrame.new(c.X, colH + 3.5, c.Z), SL.Floor, M.Default, false)

	-- every deck's mouth: a step-down lip from the landing edge onto the trough, under a pink arch with a gem bar
	local entries = Instance.new("Model")
	entries.Name = "Entries"
	entries.Parent = m
	local z0, z1 = SD.EntryZ[1], SD.EntryZ[2]
	local xe = Geo.Stairs.XOuter
	for k = 1, Geo.FloorCount do
		local y = Geo.deckY(k)
		local lipW = (SD.LipX - xe) * 2 + 0.4
		local lip = Mk.block(entries, "Entry_" .. k, Vector3.new(lipW, 1, z1 - z0), CFrame.new(SD.LipX, y - 1, (z0 + z1) / 2), SL.Floor)
		lip:SetAttribute("Floor", k)
		lip.CanTouch = true
		for _, z in { z0 - 0.4, z1 + 0.4 } do
			Mk.block(entries, "ArchPost", Vector3.new(0.8, SD.OpeningH, 0.8), CFrame.new(xe + 0.6, y + SD.OpeningH / 2, z), SL.Lip, M.Default, false)
		end
		local bar = Mk.neon(entries, "ArchBar", Vector3.new(0.8, 0.8, z1 - z0 + 1.6), CFrame.new(xe + 0.6, y + SD.OpeningH + 0.4, (z0 + z1) / 2), Theme.GemAccent(k))
		bar.CastShadow = false
	end

	-- the catch pad where riders step off, by the Ball Pile
	local last = pts[#pts]
	local exit = Geo.Anchors.SlideExit
	local padAt = (last + exit) / 2
	Mk.Util.cylinder(m, {
		Name = "CatchPad",
		Height = 0.3,
		Diameter = 5,
		CFrame = CFrame.new(padAt.X, 0.15, padAt.Z),
		Color = SL.CatchPad,
		Material = M.Default,
	}, false)

	column.PivotOffset = column.CFrame:ToObjectSpace(CFrame.new(c.X, 0, c.Z))
	return Mk.finish(m, column, opts)
end

-- Ball Pile --------------------------------------------------------------------------------------------------------

function Climb.buildBallPile(opts: Opts?): Model
	local m = model("BallPile")
	local r = Geo.PileRadius
	local ring = Mk.Util.cylinder(m, {
		Name = "Ring",
		Height = 1,
		Diameter = r * 2,
		CFrame = CFrame.new(0, 0.5, 0),
		Color = C.Stairs,
		Material = M.Default,
	}, true)
	Mk.Util.cylinder(m, {
		Name = "Rim",
		Height = 0.7,
		Diameter = r * 2 + 1.6,
		CFrame = CFrame.new(0, 0.35, 0),
		Color = C.Metal,
		Material = M.Metal,
	}, true)
	local d = Theme.Ball.Diameter
	local spots = {}
	for i = 0, 4 do
		local a = i / 5 * math.pi * 2
		table.insert(spots, Vector3.new(math.cos(a) * 3.6, 1 + d / 2 - 0.3, math.sin(a) * 3.6))
	end
	table.insert(spots, Vector3.new(1.4, 1 + d * 1.15, 0.6))
	table.insert(spots, Vector3.new(-1.5, 1 + d * 1.15, -0.5))
	table.insert(spots, Vector3.new(0, 1 + d * 1.9, 0))
	for _, p in spots do
		local b = Mk.ball(m, "PileBall", d, CFrame.new(p), C.MegaBall, Theme.Ball.Material, false)
		b.CastShadow = true
	end
	ring.PivotOffset = ring.CFrame:ToObjectSpace(CFrame.new())
	return Mk.finish(m, ring, opts)
end

-- Super Jump pad -----------------------------------------------------------------------------------------------------

function Climb.buildSuperJumpPad(opts: Opts?): Model
	local m = model("SuperJumpPad")
	local pad = Mk.Util.cylinder(m, {
		Name = "Pad",
		Height = 0.3,
		Diameter = 7,
		CFrame = CFrame.new(0, 0.15, 0),
		Color = C.Mint,
		Material = M.Default,
	}, false)
	local ring = Mk.Util.cylinder(m, {
		Name = "PadRing",
		Height = 0.4,
		Diameter = 7.6,
		CFrame = CFrame.new(0, 0.1, 0),
		Color = C.Mint,
		Material = M.Neon,
	}, false)
	ring.CastShadow = false
	pad.PivotOffset = pad.CFrame:ToObjectSpace(CFrame.new())
	return Mk.finish(m, pad, opts)
end

return Climb
