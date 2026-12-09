--!strict
--[[
	Models/Climb: the trip loop pieces (owner: world-builder). Built IN PLACE in world space from Models/Geo.

	buildStairs(opts?): Model "Stairs"       the west "grand stair" from Models/Anchors (35 deg, 1 x 1.4 steps): a
	                                         straight run north from the Pile to the Low platform, then 2 flights + a
	                                         U-turn per deck gap; deck platforms Bridge_<d> (x -77..-55). No obstacles;
	                                         solid guards between lanes, invisible edge barriers. Pivot: the foot.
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

function Climb.buildStairs(opts: Opts?): Model
	local A = Geo.Anchors
	local S = A.Stairs
	local m = model("Stairs")
	local laneX = { E = (S.LaneE.x0 + S.LaneE.x1) / 2, W = (S.LaneW.x0 + S.LaneW.x1) / 2 }
	local W = S.Width
	local foot: BasePart? = nil
	local topY = 0
	for k, f in A.flights() do
		local x = laneX[f.lane]
		local tr = f.run / f.steps
		for i = 1, f.steps do
			local top = f.y0 + i * f.rise / f.steps
			local z = f.z0 + f.dir * (i - 0.5) * tr
			local p = Mk.block(m, "Tread", Vector3.new(W, 1.6, tr + 0.05), CFrame.new(x, top - 0.8, z), C.Stairs)
			if k == 1 and i == 1 then
				foot = p
			end
			topY = math.max(topY, top)
		end
		-- a metal hand rail on each side of the flight; the one between the lanes is solid (no falling across)
		local za, zb = f.z0, f.z0 + f.dir * f.run
		for _, s in { -1, 1 } do
			local xr = x + s * (W / 2 - 0.3)
			local inner = (f.lane == "E" and s == -1) or (f.lane == "W" and s == 1)
			local rail = Mk.beam(m, "HandRail", Vector3.new(xr, f.y0 + 3.4, za), Vector3.new(xr, f.y0 + f.rise + 3.4, zb), 0.5, 0.5, C.Metal, M.Metal, false)
			rail.CastShadow = false
			if inner then
				-- the solid guard under the inner rail
				local g = Mk.beam(m, "Guard", Vector3.new(xr, f.y0 + 3, za), Vector3.new(xr, f.y0 + f.rise + 3, zb), 0.4, 3, C.Metal, M.Metal, true)
				g.Transparency = 1
				g.CastShadow = false
			end
		end
	end
	for _, l in A.landings() do
		local isDeck = string.sub(l.kind, 1, 4) == "Deck"
		local p = Mk.block(m, if isDeck then "Platform" else "Landing", Vector3.new(l.x1 - l.x0, 1.5, l.z1 - l.z0), CFrame.new((l.x0 + l.x1) / 2, l.y - 0.75, (l.z0 + l.z1) / 2), C.Stairs)
		if isDeck then
			p.Name = "Bridge_" .. string.sub(l.kind, 5)
			-- the back rail where the tower doesn't close the platform (x -77..-67 at z -57)
			Mk.block(m, "BackRail", Vector3.new(S.LaneW.x1 - S.LaneW.x0, 3, 0.5), CFrame.new(laneX.W, l.y + 1.5, l.z0 - 0.25), C.Metal, M.Metal)
			-- the platform's front corner by the deck (x -57..-55)
			Mk.block(m, "FrontRail", Vector3.new(S.PlatformX1 - S.XMax, 3, 0.5), CFrame.new((S.XMax + S.PlatformX1) / 2, l.y + 1.5, l.z1 + 0.25), C.Metal, M.Metal)
		elseif l.kind == "Turn" then
			Mk.block(m, "EndRail", Vector3.new(l.x1 - l.x0, 3, 0.5), CFrame.new((l.x0 + l.x1) / 2, l.y + 1.5, l.z1 + 0.25), C.Metal, M.Metal)
		end
	end
	-- violet columns along the west edge hold the upper flights; one neon cap marks the top
	local h = topY + 2
	local zs = { S.PlatformZ0, -33, A.flights()[#A.flights()].z0 + 10 }
	for _, z in zs do
		Mk.block(m, "Column", Vector3.new(1.6, h, 1.6), CFrame.new(S.XMin - 0.8, h / 2, z), C.Cabinet)
		Mk.neon(m, "ColumnCap", Vector3.new(2, 0.6, 2), CFrame.new(S.XMin - 0.8, h + 0.3, z), C.Stairs)
	end
	-- invisible barriers: the west edge of the upper flights and lane E's east edge above head height
	local zMax = A.FootZ
	local zMin = S.PlatformZ0
	local bh = h + 12
	local wz1 = A.landings()[#A.landings() - 3].z1 -- the highest U-turn landing's south edge
	local wy0 = Geo.deckY(1) - 6
	invisible(Mk.block(m, "Barrier", Vector3.new(0.6, bh - wy0, wz1 - zMin), CFrame.new(S.XMin - 0.3, wy0 + (bh - wy0) / 2, (zMin + wz1) / 2), C.Metal))
	local ez0 = S.PlatformZ1
	invisible(Mk.block(m, "Barrier", Vector3.new(0.6, bh - 8, zMax - ez0), CFrame.new(S.XMax + 0.3, 8 + (bh - 8) / 2, (ez0 + zMax) / 2), C.Metal))
	assert(foot, "no stairs")
	local f = foot :: BasePart
	f.PivotOffset = f.CFrame:ToObjectSpace(CFrame.new(A.FootX, 0, A.FootZ))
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
