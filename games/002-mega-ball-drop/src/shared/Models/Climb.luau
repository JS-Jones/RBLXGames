--!strict
--[[
	Models/Climb: the trip loop pieces (owner: world-builder). Built IN PLACE in world space from Models/Geo.

	buildStairs(opts?): Model "Stairs"       west switchbacks (two 10-wide lanes, x -87..-67) whose north landings
	                                         hit every deck top exactly; an orange bridge from each deck landing to
	                                         the deck's west end (x -55). No obstacles; invisible side barriers.
	                                         Pivot: the stair foot (lane A start) on the ground.
	buildSlide(opts?): Model "Slide"         east: a pink entry bridge per deck (x 55..63), ONE shared round helix
	                                         (Models/SlidePath) round a violet column, then the low ground run-out west
	                                         to the catch pad. The floor's top face follows Geo.slide(d) (the rider path
	                                         minus the rider height) within 0.6 studs. Pivot: the catch pad.
	buildBallPile(opts?): Model "BallPile"   orange ring + metal rim + 8 heaped Mega Balls (non-colliding, so you
	                                         walk into the pile). Pivot: the ring centre on the ground, built at the
	                                         origin: PivotTo(CFrame.new(Geo.PileCenter)).
	opts: { anchored: boolean? }
]]

local Mk = require(script.Parent.Mk)
local Geo = require(script.Parent.Geo)

type Opts = { anchored: boolean? }

local C, M = Mk.C, Mk.M
local Theme = Mk.Theme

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

-- Flights per deck gap: an odd count for the first gap (ground south -> north landing), then even counts, so every
-- deck top is a north landing. Each flight's rise stays <= MAX_RISE.
local MAX_RISE = 11
local STEP_RISE = 1.4

local function flightPlan(): { { h0: number, f: number } }
	local plan = {}
	local h = 0
	for d = 1, 3 do
		local top = Geo.deckY(d)
		local gap = top - h
		local n = if d == 1 then 1 else 2
		while gap / n > MAX_RISE do
			n += 2
		end
		for _ = 1, n do
			table.insert(plan, { h0 = h, f = gap / n })
			h += gap / n
		end
		h = top
	end
	return plan
end

function Climb.buildStairs(opts: Opts?): Model
	local S = Geo.Stairs
	local m = model("Stairs")
	local laneA = (S.x0 + S.laneSplit) / 2 -- west lane, goes north
	local laneB = (S.laneSplit + S.x1) / 2 -- east lane, goes south
	local laneW = S.laneSplit - S.x0
	local zS, zN = S.southZ0, S.northZ1 -- flights run between these
	local run = zS - zN
	local plan = flightPlan()
	local deckAt: { [number]: boolean } = {}
	for d = 1, 3 do
		deckAt[math.floor(Geo.deckY(d) * 10 + 0.5)] = true
	end
	local foot: BasePart? = nil
	local topY = 0
	for k, fl in plan do
		local north = k % 2 == 1
		local x = if north then laneA else laneB
		local rises = math.max(2, math.ceil(fl.f / STEP_RISE))
		local treads = rises - 1
		local tr = run / treads
		for i = 1, treads do
			local top = fl.h0 + i * fl.f / rises
			-- distance along the flight from its start to the tread centre
			local s = (i - 0.5) * tr
			local z = if north then zS - s else zN + s
			local p = Mk.block(m, "Tread", Vector3.new(laneW, 2, tr + 0.05), CFrame.new(x, top - 1, z), C.Stairs)
			if k == 1 and i == 1 then
				foot = p
			end
		end
		-- hand rail along the lane's outer edge
		local xr = if north then S.x0 + 0.4 else S.x1 - 0.4
		local za, zb = if north then zS else zN, if north then zN else zS
		Mk.beam(m, "HandRail", Vector3.new(xr, fl.h0 + 3.4, za), Vector3.new(xr, fl.h0 + fl.f + 3.4, zb), 0.5, 0.5, C.Metal, M.Metal, false)
		-- the landing this flight arrives at
		local y = fl.h0 + fl.f
		topY = y
		if north then
			local depth = S.northZ1 - S.northZ0
			Mk.block(m, "Landing", Vector3.new(S.x1 - S.x0, 1.5, depth), CFrame.new((S.x0 + S.x1) / 2, y - 0.75, (S.northZ0 + S.northZ1) / 2), C.Stairs)
			-- an east-side rail where there is no deck bridge
			local isDeck = deckAt[math.floor(y * 10 + 0.5)] == true
			local zr0 = if isDeck then Geo.DeckZ1 else Geo.DeckZ0
			local rail = Mk.block(m, "EdgeRail", Vector3.new(0.6, 3, S.northZ1 - zr0), CFrame.new(S.x1 - 0.3, y + 1.5, (zr0 + S.northZ1) / 2), C.Metal, M.Metal)
			rail.CastShadow = false
		else
			local depth = S.southZ1 - S.southZ0
			Mk.block(m, "Landing", Vector3.new(S.x1 - S.x0, 1.5, depth), CFrame.new((S.x0 + S.x1) / 2, y - 0.75, (S.southZ0 + S.southZ1) / 2), C.Stairs)
		end
	end
	-- the spine between the lanes and the corner columns
	local h = topY + 1
	Mk.block(m, "Spine", Vector3.new(1.2, h, run), CFrame.new(S.laneSplit, h / 2, (zS + zN) / 2), C.Cabinet)
	for _, c in { Vector2.new(S.x0, S.northZ0), Vector2.new(S.x0, S.southZ1), Vector2.new(S.x1, S.southZ1) } do
		Mk.block(m, "Column", Vector3.new(1.6, h, 1.6), CFrame.new(c.X, h / 2, c.Y), C.Cabinet)
	end
	Mk.neon(m, "SpineCap", Vector3.new(1.4, 0.6, run), CFrame.new(S.laneSplit, h + 0.3, (zS + zN) / 2), C.Stairs)
	-- invisible barriers: west, north, east (flights + south landings), south above the ground entry
	local bh = h + 12
	local depthAll = S.southZ1 - S.northZ0
	invisible(Mk.block(m, "Barrier", Vector3.new(0.6, bh, depthAll), CFrame.new(S.x0 - 0.3, bh / 2, (S.northZ0 + S.southZ1) / 2), C.Metal))
	invisible(Mk.block(m, "Barrier", Vector3.new(S.x1 - S.x0, bh, 0.6), CFrame.new((S.x0 + S.x1) / 2, bh / 2, S.northZ0 - 0.3), C.Metal))
	invisible(Mk.block(m, "Barrier", Vector3.new(0.6, bh, S.southZ1 - zN), CFrame.new(S.x1 + 0.3, bh / 2, (zN + S.southZ1) / 2), C.Metal))
	invisible(Mk.block(m, "Barrier", Vector3.new(S.x1 - S.laneSplit, bh, 0.6), CFrame.new((S.laneSplit + S.x1) / 2, bh / 2, S.southZ1 + 0.3), C.Metal))
	local entryH = 8
	invisible(Mk.block(m, "Barrier", Vector3.new(S.laneSplit - S.x0, bh - entryH, 0.6), CFrame.new((S.x0 + S.laneSplit) / 2, entryH + (bh - entryH) / 2, S.southZ1 + 0.3), C.Metal))
	-- bridges to each deck's west end
	for d = 1, 3 do
		local y = Geo.deckY(d)
		local x0, x1 = S.x1, -Geo.HalfW
		local cx = (x0 + x1) / 2
		Mk.block(m, "Bridge_" .. d, Vector3.new(x1 - x0, 1.5, Geo.DeckZ1 - Geo.DeckZ0), CFrame.new(cx, y - 0.75, Geo.DeckZ), C.Stairs)
		Mk.block(m, "BridgeRail", Vector3.new(x1 - x0, 0.5, 0.5), CFrame.new(cx, y + 3.2, Geo.DeckZ1 - 0.25), C.Metal, M.Metal, false)
		invisible(Mk.block(m, "Barrier", Vector3.new(x1 - x0, 8, 0.5), CFrame.new(cx, y + 4, Geo.DeckZ1 + 0.25), C.Metal))
	end
	assert(foot, "no stairs")
	local f = foot :: BasePart
	f.PivotOffset = f.CFrame:ToObjectSpace(CFrame.new(laneA, 0, zS))
	return Mk.finish(m, f, opts)
end

-- Slide ------------------------------------------------------------------------------------------------------------

local function key(v: Vector3): string
	return string.format("%d,%d,%d", math.floor(v.X * 2 + 0.5), math.floor(v.Y * 2 + 0.5), math.floor(v.Z * 2 + 0.5))
end

-- keeps the fewest points whose chords stay within `tol` of every dropped point (the trough stays within 1 stud)
local function simplify(pts: { Vector3 }, tol: number): { Vector3 }
	local out = { pts[1] }
	local a = 1
	while a < #pts do
		local best = a + 1
		for c = a + 2, #pts do
			local ok = true
			local A, Cp = pts[a], pts[c]
			local ab = Cp - A
			for b = a + 1, c - 1 do
				local t = math.clamp((pts[b] - A):Dot(ab) / ab:Dot(ab), 0, 1)
				if (A + ab * t - pts[b]).Magnitude > tol then
					ok = false
					break
				end
			end
			if not ok then
				break
			end
			best = c
		end
		table.insert(out, pts[best])
		a = best
	end
	return out
end

function Climb.buildSlide(opts: Opts?): Model
	local m = model("Slide")
	local SL = Theme.Slide
	local seen: { [string]: boolean } = {}
	local hc, hr = Geo.SlideCenter, Geo.SlideRadius
	local W = Geo.SlideWidth
	local function onHelix(p: Vector3): boolean
		return math.abs(Vector2.new(p.X - hc.X, p.Z - hc.Z).Magnitude - hr) < 1.5
	end
	local function segment(a: Vector3, b: Vector3)
		local k1, k2 = key(a), key(b)
		if seen[k1 .. "|" .. k2] or seen[k2 .. "|" .. k1] or (a - b).Magnitude < 0.2 then
			return
		end
		seen[k1 .. "|" .. k2] = true
		local ground = a.Y <= 1.5 and b.Y <= 1.5
		local helix = onHelix(a) and onHelix(b)
		local w = if ground then 10 else W
		local floorH = if ground then 0.5 else 1
		local lipH = if ground then 1 else 1.8
		Mk.beam(m, "Floor", a, b, w, floorH, SL.Floor, M.Default, true, if helix then 3 else 0)
		local len = (b - a).Magnitude
		local mid = (a + b) / 2
		local cf = CFrame.lookAt(mid, b)
		for _, s in { -1, 1 } do
			local off = cf * CFrame.new(s * (w / 2 + 0.4), lipH / 2, 0)
			-- on the helix only the outer lip is needed (the column is the inner wall)
			local outer = (Vector2.new(off.Position.X - hc.X, off.Position.Z - hc.Z).Magnitude > hr)
			if not helix or outer then
				Mk.block(m, "Lip", Vector3.new(0.8, lipH, len + (if helix then 2.4 else 0)), off, SL.Lip, M.Default, true)
			end
		end
	end
	-- a flat pad at every sharp turn (entry and run-out), so the lane stays continuous
	local pads: { [string]: boolean } = {}
	local function corner(prev: Vector3, at: Vector3, nxt: Vector3)
		local d0 = Vector3.new(at.X - prev.X, 0, at.Z - prev.Z)
		local d1 = Vector3.new(nxt.X - at.X, 0, nxt.Z - at.Z)
		if d0.Magnitude < 0.1 or d1.Magnitude < 0.1 or d0.Unit:Dot(d1.Unit) > 0.8 or pads[key(at)] then
			return
		end
		pads[key(at)] = true
		local ground = at.Y <= 1.5
		local w = if ground then 10 else W
		local h = if ground then 0.5 else 1
		Mk.block(m, "Corner", Vector3.new(w, h, w), CFrame.lookAt(at, at + d0) * CFrame.new(0, -h / 2, 0), SL.Floor, M.Default, true)
	end
	for d = 1, 3 do
		local pts = simplify(Geo.slide(d), 0.6)
		for i = 1, #pts - 1 do
			segment(pts[i], pts[i + 1])
			if i > 1 then
				corner(pts[i - 1], pts[i], pts[i + 1])
			end
		end
		-- the entry bridge from the deck's east end to the slide mouth
		local y = Geo.deckY(d)
		local x0, x1 = Geo.HalfW, 63
		Mk.block(m, "EntryBridge_" .. d, Vector3.new(x1 - x0, 1, Geo.DeckZ1 - Geo.DeckZ0), CFrame.new((x0 + x1) / 2, y - 0.5, Geo.DeckZ), SL.Floor)
	end
	-- the helix column with a glowing cap
	local colH = Geo.deckY(3) + 3
	local colD = (hr - W / 2) * 2
	Mk.Util.cylinder(m, { Name = "Column", Height = colH, Diameter = colD, CFrame = CFrame.new(hc.X, colH / 2, hc.Z), Color = C.Cabinet, Material = M.Default }, true)
	Mk.Util.cylinder(m, { Name = "ColumnCap", Height = 1, Diameter = colD + 1, CFrame = CFrame.new(hc.X, colH + 0.5, hc.Z), Color = C.Pink, Material = M.Neon }, false)
	-- the catch pad at the run-out end
	local exit = Geo.SlideExit
	local pad = Mk.Util.cylinder(m, {
		Name = "CatchPad",
		Height = 0.6,
		Diameter = 11,
		CFrame = CFrame.new(exit.X, 0.3, exit.Z),
		Color = SL.CatchPad,
		Material = M.Default,
	}, true)
	pad.PivotOffset = pad.CFrame:ToObjectSpace(CFrame.new(exit.X, 0, exit.Z))
	return Mk.finish(m, pad, opts)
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

return Climb
