--!strict
--[[
	Models/Scenery: the mountain and the valley (owner: world-builder; style.md "Mountain + valley").
	Low poly, muted, cool (scenery never uses warm or Neon colours). Seeded: the same seed gives the same world.

	Scenery.pine(seed, opts?): Model "Pine"   Cylinder trunk + two stacked wedge-pair crowns (Pine tones), ~6 x 14.
	        Base at y 0. Parts: 5.
	Scenery.build(seed?, opts?): Model "Scenery"   WORLD-SCALE (pivot = world origin):
	        the valley floor (Grass, top y -1) with dark patches, a 5-segment River with banks and a plank bridge,
	        pine groves (never in front of the board), 2 layers of Haze ridges, the mountain masses round the north
	        areas (NW, N, NE of the pit), the Edge's east wall, flank masses east and west, snow-capped pyramid peaks
	        in 3 depth layers (the far one Haze), cliff faces with Cliff / Strata colour bands, strata ledges every
	        ~40 studs, rotated facets and small pines; boulders at the cliff foot. Walls are solid; everything out
	        of reach is non-colliding. Parts: ~650.
	Scenery.face(m, x0, x1, y0, y1, fz, rng, pines)   dresses a cliff face at z = fz (3-tone bands Cliff / Strata /
	        StrataClay, strata ledges every ~40, rotated facets, pines on ledges). Board.build uses it on the buttresses.
	opts: { anchored: boolean?, scale: number? }
]]

local Mk = require(script.Parent.Mk)

type Opts = { anchored: boolean?, scale: number? }

local C, M = Mk.C, Mk.M
local S = Mk.Theme.Scenery

local Scenery = {}

function Scenery.pine(seed: number, opts: Opts?): Model
	local rng = Random.new(seed)
	local s = ((opts and opts.scale) or 1) * rng:NextNumber(0.8, 1.3)
	local m = Instance.new("Model")
	m.Name = "Pine"
	local trunkH = 4 * s
	local trunk = Mk.cyl(m, "Trunk", trunkH, 1.2 * s, CFrame.new(0, trunkH / 2, 0) * CFrame.Angles(0, 0, math.pi / 2), S.Trunk, M.Default, false)
	local spin = rng:NextNumber(0, math.pi)
	local tone = S.Pine[rng:NextInteger(1, #S.Pine)]
	local tiers = { { w = 7 * s, h = 6 * s, y = trunkH - 0.5 * s }, { w = 4.6 * s, h = 5 * s, y = trunkH + 4 * s } }
	for t, tier in tiers do
		local rot = CFrame.Angles(0, spin + (t - 1) * math.pi / 2, 0)
		for _, side in { -1, 1 } do
			local w = Mk.wedge(m, "Crown", Vector3.new(tier.w, tier.h, tier.w / 2), CFrame.new(0, tier.y + tier.h / 2, 0) * rot * CFrame.new(0, 0, side * tier.w / 4) * CFrame.Angles(0, if side > 0 then math.pi else 0, 0), tone, M.Default, false)
			w.CanCollide = false
		end
	end
	trunk.PivotOffset = trunk.CFrame:ToObjectSpace(CFrame.new())
	return Mk.finish(m, trunk, opts)
end

-- a faceted peak: two crossed wedge pairs (a 4-sided pyramid) with a Snow cap over its top 15%
local function peak(m: Instance, pos: Vector3, w: number, h: number, rng: Random, tone: Color3?, snow: boolean)
	local rot = CFrame.Angles(0, rng:NextNumber(0, math.pi), 0)
	local c = tone or S.Rock[rng:NextInteger(1, #S.Rock)]
	for k = 0, 3 do
		local turn = rot * CFrame.Angles(0, k * math.pi / 2, 0)
		local p = Mk.wedge(m, "Peak", Vector3.new(w, h, w / 2), CFrame.new(pos + Vector3.new(0, h / 2, 0)) * turn * CFrame.new(0, 0, w / 4) * CFrame.Angles(0, math.pi, 0), c, M.Rock, false)
		p.CanCollide = false
		if snow then
			local cw, ch = w * 0.15, h * 0.15
			local sp = Mk.wedge(m, "Snow", Vector3.new(cw * 1.08, ch * 1.02, cw / 2 * 1.08), CFrame.new(pos + Vector3.new(0, h - ch / 2 + 0.05, 0)) * turn * CFrame.new(0, 0, cw / 4) * CFrame.Angles(0, math.pi, 0), S.Snow, M.Default, false)
			sp.CanCollide = false
		end
	end
end

-- a cliff face at z = face (x0..x1, y0..y1): Cliff / Strata colour bands (thin plates), a protruding strata ledge
-- every ~40 studs (CliffDark underside + CliffLight top wedge), rotated facets, and small pines on some ledges.
function Scenery.face(m: Instance, x0: number, x1: number, y0: number, y1: number, fz: number, rng: Random, pines: number)
	local w = x1 - x0
	local cx = (x0 + x1) / 2
	local bands = math.max(3, math.floor((y1 - y0) / 70))
	local bh = (y1 - y0) / bands
	local tones = { C.Cliff, C.Strata, C.StrataClay or C.Strata }
	for b = 0, bands - 1 do
		local col = tones[(b % 3) + 1]
		Mk.block(m, "Band", Vector3.new(w, bh, 0.6), CFrame.new(cx, y0 + bh * (b + 0.5), fz + 0.3), col, M.Rock, false).CanCollide = false
	end
	local ledges = {}
	local y = y0 + 36 + rng:NextNumber(-4, 4)
	while y < y1 - 14 do
		local deep = 2
		Mk.quiet(Mk.block(m, "Strata", Vector3.new(w, 3, deep), CFrame.new(cx, y, fz + 0.6 + deep / 2), C.CliffDark, M.Rock, false))
		Mk.quiet(Mk.wedge(m, "StrataTop", Vector3.new(w, 1.5, deep), CFrame.new(cx, y + 2.25, fz + 0.6 + deep / 2) * CFrame.Angles(0, math.pi, 0), C.CliffLight, M.Rock, false))
		table.insert(ledges, y + 3)
		y += 40 + rng:NextNumber(-5, 5)
	end
	-- rotated facets (5-20 deg off-axis) so no plain face is bigger than ~40 x 40
	local n = math.max(if y1 - y0 > 40 then 2 else 1, math.floor(w / 28))
	for k = 1, n do
		local fw, fh = math.min(rng:NextNumber(12, 22), w * 0.8), math.min(rng:NextNumber(16, 34), (y1 - y0) * 0.6)
		local fx = math.clamp(x0 + w * (k - 0.5) / n + rng:NextNumber(-5, 5), x0 + fw / 2, x1 - fw / 2)
		local fy = rng:NextNumber(y0 + fh / 2 + 2, math.max(y0 + fh / 2 + 2, y1 - fh / 2 - 2))
		local f = Mk.wedge(m, "Facet", Vector3.new(fw, fh, rng:NextNumber(3, 6)), CFrame.new(fx, fy, fz + 2) * CFrame.Angles(math.rad(rng:NextNumber(-12, 12)), math.pi + math.rad(rng:NextNumber(-20, 20)), math.rad(rng:NextNumber(-15, 15))), S.Rock[rng:NextInteger(1, 3)], M.Rock, false)
		Mk.quiet(f)
	end
	-- pines in clumps of 2-3 on the ledges
	local placed = 0
	while placed < pines and #ledges > 0 do
		local ly = ledges[rng:NextInteger(1, #ledges)]
		local px = rng:NextNumber(x0 + 6, x1 - 6)
		for _ = 1, rng:NextInteger(2, 3) do
			if placed >= pines then
				break
			end
			placed += 1
			local tree = Scenery.pine(rng:NextInteger(1, 1e6), { anchored = true, scale = 0.55 })
			tree:PivotTo(CFrame.new(px + rng:NextNumber(-4, 4), ly, fz + 1.6))
			tree.Parent = m
			px += rng:NextNumber(3, 5)
		end
	end
end

local function box(m: Instance, name: string, x0: number, x1: number, y0: number, y1: number, z0: number, z1: number, color: Color3)
	return Mk.block(m, name, Vector3.new(x1 - x0, y1 - y0, math.abs(z1 - z0)), CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), color, M.Rock)
end

function Scenery.build(seed: number?, opts: Opts?): Model
	local rng = Random.new(seed or 5)
	local m = Instance.new("Model")
	m.Name = "Scenery"
	-- valley floor, dark grass patches
	local floor = Mk.block(m, "Valley", Vector3.new(1800, 4, 900), CFrame.new(0, -3, 450), S.Grass[1], M.Default)
	Mk.block(m, "ValleyDark", Vector3.new(1800, 4, 700), CFrame.new(0, -3.05, 1250), S.Grass[2], M.Default, false)
	for _, p in { { -260, 120, 140, 70 }, { 230, 150, 160, 90 }, { -120, 420, 220, 110 }, { 330, 470, 180, 120 } } do
		Mk.quiet(Mk.block(m, "Patch", Vector3.new(p[3], 0.2, p[4]), CFrame.new(p[1], -0.95, p[2]) * CFrame.Angles(0, rng:NextNumber(-0.4, 0.4), 0), S.Grass[2], M.Default, false))
	end
	-- the river: 5 angled segments with CliffLight banks, and a Wood plank bridge
	local riverPts = { Vector3.new(-900, -0.9, 300), Vector3.new(-420, -0.9, 250), Vector3.new(-150, -0.9, 290), Vector3.new(120, -0.9, 240), Vector3.new(420, -0.9, 285), Vector3.new(900, -0.9, 250) }
	for i = 2, #riverPts do
		local a, b = riverPts[i - 1], riverPts[i]
		local mid = (a + b) / 2
		local len = (b - a).Magnitude + 26
		local look = CFrame.lookAt(mid, b)
		Mk.quiet(Mk.block(m, "River", Vector3.new(26, 0.4, len), look, S.River, M.Default, false))
		for _, s in { -1, 1 } do
			Mk.quiet(Mk.wedge(m, "Bank", Vector3.new(len - 10, 1.2, 4), look * CFrame.new(s * 15, -0.1, 0) * CFrame.Angles(0, s * math.pi / 2, 0), C.CliffLight, M.Rock, false))
		end
	end
	do
		local at = Vector3.new(-280, 0, 270)
		local dir = CFrame.lookAt(at, Vector3.new(-280, 0, 0)) * CFrame.Angles(0, math.rad(8), 0)
		Mk.quiet(Mk.block(m, "Bridge", Vector3.new(8, 0.8, 40), dir * CFrame.new(0, 0.6, 0), S.Trunk, M.Default, false))
		for _, s in { -1, 1 } do
			Mk.quiet(Mk.block(m, "BridgeRail", Vector3.new(0.5, 0.5, 40), dir * CFrame.new(s * 3.8, 2.6, 0), S.Trunk, M.Default, false))
			for _, z in { -18, 18 } do
				Mk.quiet(Mk.block(m, "BridgePost", Vector3.new(0.7, 2.6, 0.7), dir * CFrame.new(s * 3.8, 1.5, z), S.Trunk, M.Default, false))
			end
		end
	end
	-- the mountain round the north areas (the areas carve their own canyons, pits and caves)
	box(m, "Mass", -262, -110, 0, 320, -430, -300, C.CliffDark)
	box(m, "Mass", -110, 215, 0, 318, -470, -430, C.Cliff)
	box(m, "Mass", 85, 215, 0, 300, -430, -372, C.Cliff)
	Mk.block(m, "EastWall", Vector3.new(24, 51, 146), CFrame.new(184, 274.5, -69), C.Cliff, M.Rock)
	-- flank masses that close the view east and west, from the valley up
	Mk.block(m, "EastFlank", Vector3.new(140, 300, 490), CFrame.new(266, 150, -225), C.Cliff, M.Rock)
	Mk.block(m, "WestFlank", Vector3.new(140, 330, 490), CFrame.new(-332, 165, -225), C.Cliff, M.Rock)
	-- the cliff faces: colour bands, strata ledges, facets and pines (never on the board x -81..81)
	Scenery.face(m, 82, 172, 0, 249, 0, rng, 10)
	-- the board's buttresses (Models/Board: x 63.. either side, 3 steps): the big faces beside the board
	for _, s in { -1, 1 } do
		for _, st in { { w = 18, d = 13, y0 = 0, y1 = 96 }, { w = 15, d = 11, y0 = 96, y1 = 176 }, { w = 12, d = 9, y0 = 176, y1 = 244 } } do
			local xa, xb = s * 63, s * (63 + st.w)
			Scenery.face(m, math.min(xa, xb), math.max(xa, xb), st.y0, st.y1, st.d, rng, 0)
		end
	end
	Scenery.face(m, -150, -84, 0, 231, 0, rng, 5)
	Scenery.face(m, -196, -150, 0, 225, 0, rng, 4)
	Scenery.face(m, -242, -196, 0, 219, 0, rng, 4)
	Scenery.face(m, 196, 336, 0, 299, 20, rng, 5)
	Scenery.face(m, -402, -262, 0, 329, 20, rng, 0)
	-- peaks in 3 depth layers: a near ridge, a mid ridge, and a far ridge tinted Haze (no snow)
	for i = 0, 9 do
		local x = -320 + i * 66 + rng:NextNumber(-12, 12)
		peak(m, Vector3.new(x, 300, -490 - rng:NextNumber(0, 40)), rng:NextNumber(90, 130), rng:NextNumber(80, 130), rng, nil, true)
	end
	for i = 0, 6 do
		local x = -420 + i * 140 + rng:NextNumber(-20, 20)
		peak(m, Vector3.new(x, 280, -640 - rng:NextNumber(0, 60)), rng:NextNumber(150, 200), rng:NextNumber(150, 210), rng, S.Rock[2], true)
	end
	for i = 0, 5 do
		local x = -600 + i * 240 + rng:NextNumber(-30, 30)
		peak(m, Vector3.new(x, 200, -900 - rng:NextNumber(0, 80)), rng:NextNumber(260, 340), rng:NextNumber(220, 320), rng, S.Hills[2], false)
	end
	for _, x in { 270, -335 } do
		for j = 0, 1 do
			peak(m, Vector3.new(x + rng:NextNumber(-20, 20), 295, -60 - j * 130), rng:NextNumber(90, 120), rng:NextNumber(60, 90), rng, nil, true)
		end
	end
	-- boulders at the cliff foot
	for i = 1, 14 do
		local x = if i % 2 == 0 then rng:NextNumber(85, 240) else rng:NextNumber(-260, -85)
		local s = rng:NextNumber(8, 18)
		local b = Mk.cwedge(m, "Boulder", Vector3.new(s, s * 0.7, s), CFrame.new(x, s * 0.35 - 1, rng:NextNumber(4, 30)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), S.Rock[rng:NextInteger(1, 3)], M.Rock, false)
		b.CanCollide = false
	end
	-- distant haze ridges (south), 2 layers of wedge pairs
	for layer = 0, 1 do
		for i = 0, 6 do
			local w, h, d = rng:NextNumber(240, 380), rng:NextNumber(70, 150) * (1 + layer * 0.5), rng:NextNumber(120, 200)
			local pos = Vector3.new(-820 + i * 270 + layer * 130 + rng:NextNumber(-40, 40), -1, 760 + layer * 300 + rng:NextNumber(0, 80))
			for _, side in { -1, 1 } do
				local hpart = Mk.wedge(m, "Hill", Vector3.new(w, h, d / 2), CFrame.new(pos + Vector3.new(0, h / 2, side * d / 4)) * CFrame.Angles(0, if side > 0 then math.pi else 0, 0), S.Hills[layer + 1], M.Default, false)
				hpart.CanCollide = false
			end
		end
	end
	-- pines: groves of 5-8 along the cliff foot and the river, clear of the board's camera corridor (|x| < 120, z < 170)
	local groves = { { -170, 40 }, { 180, 45 }, { -330, 80 }, { 330, 70 }, { -60, 330 }, { 220, 330 }, { -480, 230 }, { 520, 220 }, { -230, 400 }, { 60, 470 } }
	for _, g in groves do
		for _ = 1, rng:NextInteger(5, 7) do
			local x, z = g[1] + rng:NextNumber(-28, 28), g[2] + rng:NextNumber(-22, 22)
			if not (math.abs(x) < 120 and z < 170) and math.abs(z - 270) > 30 then
				local tree = Scenery.pine(rng:NextInteger(1, 1e6), { anchored = true, scale = rng:NextNumber(1.4, 2.4) })
				tree:PivotTo(CFrame.new(x, -1, z))
				tree.Parent = m
			end
		end
	end
	Mk.pivotAt(m, floor, CFrame.new())
	return Mk.finish(m, floor, opts)
end

return Scenery
