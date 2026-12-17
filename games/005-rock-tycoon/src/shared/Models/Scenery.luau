--!strict
--[[
	Models/Scenery: the mountain and the valley (owner: world-builder; style.md "Mountain + valley").
	Low poly, muted, cool (scenery never uses warm or Neon colours). Seeded: the same seed gives the same world.

	Scenery.pine(seed, opts?): Model "Pine"   Cylinder trunk + two stacked wedge-pair crowns (Pine tones), ~6 x 14.
	        Base at y 0. Parts: 5.
	Scenery.build(seed?, opts?): Model "Scenery"   WORLD-SCALE (pivot = world origin):
	        the valley floor (Grass, top y -1) and River, seeded pine scatter (never in front of the board),
	        distant Haze hills, the north mountain wall behind the plot and the Edge (vertical, unclimbable, y 249..330),
	        the east wall, flank masses east and west, snow-capped peaks, rock facets on the cliff face, and
	        boulders at the cliff foot. Walls are solid; everything out of reach is non-colliding. Parts: ~400.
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

-- a faceted peak: two wedge ridges crossed, plus a snow cap of the same shape
local function peak(m: Instance, pos: Vector3, w: number, h: number, rng: Random)
	local rot = CFrame.Angles(0, rng:NextNumber(0, math.pi), 0)
	local tone = S.Rock[rng:NextInteger(1, #S.Rock)]
	for _, side in { -1, 1 } do
		local p = Mk.wedge(m, "Peak", Vector3.new(w, h, w / 2), CFrame.new(pos + Vector3.new(0, h / 2, 0)) * rot * CFrame.new(0, 0, side * w / 4) * CFrame.Angles(0, if side > 0 then math.pi else 0, 0), tone, M.Rock, false)
		p.CanCollide = false
	end
	local cw, ch = w * 0.3, h * 0.3
	for _, side in { -1, 1 } do
		local p = Mk.wedge(m, "Snow", Vector3.new(cw, ch, cw / 2), CFrame.new(pos + Vector3.new(0, h - ch / 2, 0)) * rot * CFrame.new(0, 0, side * cw / 4) * CFrame.Angles(0, if side > 0 then math.pi else 0, 0), S.Snow, M.Default, false)
		p.CanCollide = false
	end
end

function Scenery.build(seed: number?, opts: Opts?): Model
	local rng = Random.new(seed or 5)
	local m = Instance.new("Model")
	m.Name = "Scenery"
	-- valley floor and river
	local floor = Mk.block(m, "Valley", Vector3.new(1800, 4, 900), CFrame.new(0, -3, 450), S.Grass[1], M.Default)
	Mk.block(m, "ValleyDark", Vector3.new(1800, 4, 700), CFrame.new(0, -3.05, 1250), S.Grass[2], M.Default, false)
	Mk.block(m, "River", Vector3.new(1800, 0.4, 26), CFrame.new(0, -0.9, 260), S.River, M.Default, false)
	-- the north mountain wall behind the plot and the Edge (gaps for later areas are cut in M2)
	Mk.block(m, "NorthWall", Vector3.new(286, 81, 58), CFrame.new(53, 289.5, -171), C.Cliff, M.Rock)
	Mk.block(m, "NorthMass", Vector3.new(286, 330, 140), CFrame.new(53, 165, -270), C.CliffDark, M.Rock)
	Mk.block(m, "EastWall", Vector3.new(24, 51, 146), CFrame.new(184, 274.5, -69), C.Cliff, M.Rock)
	-- flank masses that close the view east and west, from the valley up
	Mk.block(m, "EastFlank", Vector3.new(140, 300, 420), CFrame.new(266, 150, -190), C.Cliff, M.Rock)
	Mk.block(m, "WestFlank", Vector3.new(140, 330, 420), CFrame.new(-332, 165, -190), C.Cliff, M.Rock)
	-- faceted wedges on the wall faces (rock read)
	for i = 0, 6 do
		local x = -80 + i * 40 + rng:NextNumber(-6, 6)
		local hh = rng:NextNumber(30, 60)
		Mk.ramp(m, "Facet", Vector3.new(x, 249, -142 + rng:NextNumber(3, 5)), Vector3.new(x, 249 + hh, -142), rng:NextNumber(18, 30), S.Rock[rng:NextInteger(1, 3)], M.Rock, false)
	end
	-- peaks: a ridge behind the wall and the flanks
	for i = 0, 9 do
		local x = -300 + i * 62 + rng:NextNumber(-12, 12)
		peak(m, Vector3.new(x, 320, -230 - rng:NextNumber(0, 60)), rng:NextNumber(80, 120), rng:NextNumber(70, 120), rng)
	end
	for _, x in { 270, -335 } do
		for j = 0, 1 do
			peak(m, Vector3.new(x + rng:NextNumber(-20, 20), 295, -60 - j * 130), rng:NextNumber(90, 120), rng:NextNumber(60, 90), rng)
		end
	end
	-- cliff-face facets on the plot, Edge and quarry bodies (never on the board x -80..80)
	for i = 1, 26 do
		local x = if i % 2 == 0 then rng:NextNumber(84, 170) else rng:NextNumber(-240, -84)
		local y = rng:NextNumber(15, 200)
		local w = rng:NextNumber(10, 24)
		local h = rng:NextNumber(14, 40)
		local d = rng:NextNumber(3, 7)
		local f = Mk.wedge(m, "Facet", Vector3.new(w, h, d), CFrame.new(x, y, d / 2) * CFrame.Angles(0, math.pi, 0), S.Rock[rng:NextInteger(1, 3)], M.Rock, false)
		f.CanCollide = false
	end
	-- boulders at the cliff foot
	for i = 1, 14 do
		local x = if i % 2 == 0 then rng:NextNumber(85, 240) else rng:NextNumber(-260, -85)
		local s = rng:NextNumber(8, 18)
		local b = Mk.cwedge(m, "Boulder", Vector3.new(s, s * 0.7, s), CFrame.new(x, s * 0.35 - 1, rng:NextNumber(4, 30)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), S.Rock[rng:NextInteger(1, 3)], M.Rock, false)
		b.CanCollide = false
	end
	-- distant haze hills (south)
	for i = 0, 7 do
		local w, h, d = rng:NextNumber(220, 360), rng:NextNumber(60, 140), rng:NextNumber(120, 200)
		local pos = Vector3.new(-800 + i * 230 + rng:NextNumber(-40, 40), -1, rng:NextNumber(780, 900))
		for _, side in { -1, 1 } do
			local hpart = Mk.wedge(m, "Hill", Vector3.new(w, h, d / 2), CFrame.new(pos + Vector3.new(0, h / 2, side * d / 4)) * CFrame.Angles(0, if side > 0 then math.pi else 0, 0), S.Hills[(i % 2) + 1], M.Default, false)
			hpart.CanCollide = false
		end
	end
	-- pines: valley scatter, clear of the board's camera corridor (|x| < 120, z < 170) and the river
	local placed = 0
	local tries = 0
	while placed < 46 and tries < 400 do
		tries += 1
		local x = rng:NextNumber(-520, 520)
		local z = rng:NextNumber(20, 640)
		local clearBoard = math.abs(x) < 120 and z < 170
		local inRiver = math.abs(z - 260) < 20
		if not clearBoard and not inRiver then
			placed += 1
			local tree = Scenery.pine(rng:NextInteger(1, 1e6), { anchored = true, scale = rng:NextNumber(1.4, 2.4) })
			tree:PivotTo(CFrame.new(x, -1, z))
			tree.Parent = m
		end
	end
	Mk.pivotAt(m, floor, CFrame.new())
	return Mk.finish(m, floor, opts)
end

return Scenery
