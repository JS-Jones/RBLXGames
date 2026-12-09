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
	buildBallPile(opts?): Model "BallPile"      orange ring + metal rim + 8 heaped Mega Balls (non-colliding, so you
	        walk into the pile). Built at the origin: PivotTo(CFrame.new(Geo.PileCenter)).
	buildSuperJumpPad(opts?): Model "SuperJumpPad"   a Mint Neon disc (O7) with a white ring; PrimaryPart "Pad",
	        built at the origin, top at y = 0.4. World makes the contract's Pads.Pad_<side>_<f> Parts from it.
	opts: { anchored: boolean? }
]]

local Mk = require(script.Parent.Mk)
local Geo = require(script.Parent.Geo)

type Opts = { anchored: boolean? }

local C, M = Mk.C, Mk.M
local Theme = Mk.Theme
local ST = Theme.Stairs

local Climb = {}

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
		-- the divider-side balustrade (solid: nobody drops onto the flight beside it)
		local xr = xDiv - sx * (if f.lane == "I" then 0.25 else -0.25)
		Mk.beam(flights, "Balustrade", a + Vector3.new(xr - f.x, 3, 0), b + Vector3.new(xr - f.x, 3, 0), 0.5, 2.6, ST.Rail, M.Metal, true)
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
				invisible(Mk.block(m, "Barrier", Vector3.new(LW, 10, 0.5), CFrame.new(xi, l.y + 5, l.z1 - 0.25), ST.Rail))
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
	wall(Vector3.new(0.6, H, A.FootZ - S.DeckZ0), Vector3.new(sx * (S.XOuter + 0.3), H / 2, (A.FootZ + S.DeckZ0) / 2))
	-- inner edge (plaza side) above the Low deck, south of the bridges
	wall(Vector3.new(0.6, H - lowY, midTurnZ1 - S.DeckZ1), Vector3.new(sx * (S.XInner - 0.3), (H + lowY) / 2, (midTurnZ1 + S.DeckZ1) / 2))
	-- the deck landings' back edge
	wall(Vector3.new(width, H - lowY, 0.6), Vector3.new(xMid, (H + lowY) / 2, S.DeckZ0 - 0.3))
	-- the stacked turn landings' south edge (floors 3+), and Mid's
	local y3 = Geo.deckY(2) + 8
	wall(Vector3.new(width, H - y3, 0.6), Vector3.new(xMid, (H + y3) / 2, turnZ1 + 0.3))
	local midTop = Geo.deckY(1) + (Geo.deckY(2) - Geo.deckY(1)) / 2
	wall(Vector3.new(width, 10, 0.6), Vector3.new(xMid, midTop + 5, midTurnZ1 + 0.3))

	assert(foot, "no stairs")
	local f = foot :: BasePart
	f.PivotOffset = f.CFrame:ToObjectSpace(CFrame.new(sx * math.abs(A.FootX), 0, A.FootZ))
	return Mk.finish(m, f, opts)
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
