--!strict
--[[
	Models/Surround: the plaza surround (owner: world-builder; style.md "Plaza surround", owner 2026-12-11: "a little
	bit better, still simple, but more filled in"). Muted pastels from Theme.Surround; Neon only on shop sign edges.
	Every builder: built at the origin, base at y = 0, FRONT = local -Z (PivotTo(CFrame.lookAt(pos, target)) faces
	the front at target). opts: { anchored: boolean?, scale: number? }.

	buildShop(seed, kind?)   "Shop"      14 W x 10 H x 12 D: walls, Wedge gable, 2 windows + sills, door, base trim,
	                                     a 4-Wedge striped awning, a sign Block (SurfaceGui text = kind) + Neon edge (15)
	buildHouse(seed)         "House"     10 W x 16 H x 10 D townhouse: walls, gable, chimney, 4 windows, 2 sills,
	                                     door, step, trim (13); opts.scale grows it (the Rooftop Rush ring)
	buildPine(seed)          "Pine"      trunk + 3 shrinking Blocks turned 45 degrees (4)
	buildBush(seed)          "Bush"      2-3 Balls (deco)
	buildBench()             "Bench"     seat, back, 2 legs, 1 rail (5)
	buildFlowerBed(seed)     "FlowerBed" soil, border, 4 flower Balls (6)
	buildFountain()          "Fountain"  2 stone tiers, water disc, column, top ball (solid, no transparency) (7)
	buildPicnic()            "Picnic"    top, 2 benches, 2 legs (5)
	buildCart(kind)          "Cart"      "Snack" (umbrella) | "Balloon" (3 balloons): box, 2 wheels, handle, top (7-8)
	buildBin()               "Bin"       Cylinder + lid (2)
	buildSkyline(seed)       "Tower"     a tall City Block with 2 window bands; base well below y 0 (3)
]]

local Mk = require(script.Parent.Mk)
local Shared = script.Parent.Parent
local Content: any = require(Shared:WaitForChild("Content") :: ModuleScript)

type Opts = { anchored: boolean?, scale: number? }

local M = Mk.M
local Theme = Mk.Theme
local S = Theme.Surround

local Surround = {}

local SHOP_NAMES = { "SNACKS", "TOYS", "PRIZES", "ICE CREAM", "ARCADE", "BALLOONS" }

local function model(name: string): Model
	local m = Instance.new("Model")
	m.Name = name
	return m
end

local function pick<T>(list: { T }, seed: number): T
	return list[(seed % #list) + 1]
end

local function deco(p: BasePart): BasePart
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	return p
end

local function finish(m: Model, primary: BasePart, opts: Opts?): Model
	primary.PivotOffset = primary.CFrame:ToObjectSpace(CFrame.new())
	local s = opts and opts.scale
	local out = Mk.finish(m, primary, opts)
	if s and s ~= 1 then
		out:ScaleTo(s)
	end
	return out
end

-- a gable over a W x D footprint at height h: two Wedges back to back (the ridge runs along X)
local function gable(m: Model, w: number, d: number, h: number, rh: number, color: Color3)
	Mk.wedge(m, "Roof", Vector3.new(w, rh, d / 2), CFrame.new(0, h + rh / 2, d / 4) * CFrame.Angles(0, math.pi, 0), color)
	Mk.wedge(m, "Roof", Vector3.new(w, rh, d / 2), CFrame.new(0, h + rh / 2, -d / 4), color)
end

function Surround.buildShop(seed: number, kind: string?, opts: Opts?): Model
	local W, H, D = 14, 10, 12
	local m = model("Shop")
	local fz = -D / 2 -- the front face
	local body = Mk.block(m, "Walls", Vector3.new(W, H, D), CFrame.new(0, H / 2, 0), pick(S.Walls, seed))
	gable(m, W + 1, D + 1, H, 4.5, pick(S.Roofs, seed + 1))
	Mk.block(m, "Trim", Vector3.new(W + 0.4, 0.8, D + 0.4), CFrame.new(0, 0.4, 0), S.Trim)
	Mk.block(m, "Door", Vector3.new(3, 5, 0.3), CFrame.new(0, 2.5, fz - 0.1), S.Door, M.Default, false)
	for _, x in { -4.4, 4.4 } do
		Mk.block(m, "Window", Vector3.new(3.4, 3, 0.3), CFrame.new(x, 4, fz - 0.1), S.Window, M.Default, false)
		Mk.block(m, "Sill", Vector3.new(4, 0.5, 0.6), CFrame.new(x, 2.3, fz - 0.25), S.WindowFrame, M.Default, false)
	end
	-- the striped awning: 4 Wedges sloping down and out from the wall over the door and windows
	local stripes = pick(S.Awnings, seed)
	for i = 0, 3 do
		local x = -W / 2 + W / 8 + i * W / 4
		local a = Mk.wedge(m, "Awning", Vector3.new(W / 4, 1.4, 3), CFrame.new(x, 6.9, fz - 1.5), stripes[(i % 2) + 1], M.Default, false)
		a.CastShadow = true
	end
	local sign = Mk.block(m, "Sign", Vector3.new(10, 2, 0.4), CFrame.new(0, 8.8, fz - 0.2), S.Trim, M.Default, false)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "SignGui"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 24
	gui.LightInfluence = 0.5
	local t = Instance.new("TextLabel")
	t.Name = "Text"
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(0.94, 0.86)
	t.Position = UDim2.fromScale(0.03, 0.07)
	t.Font = Theme.UI.Font
	t.TextScaled = true
	local names = (Content.Signs and Content.Signs.Shops) or SHOP_NAMES
	t.Text = kind or pick(names, seed)
	t.TextColor3 = S.Door
	t.Parent = gui
	gui.Parent = sign
	local edge = Mk.neon(m, "SignEdge", Vector3.new(10.4, 0.3, 0.5), CFrame.new(0, 7.65, fz - 0.25), pick(S.SignNeon, seed))
	edge.CastShadow = false
	return finish(m, body, opts)
end

function Surround.buildHouse(seed: number, opts: Opts?): Model
	local rng = Random.new(seed)
	local W, H, D = 10, 16, 10
	local m = model("House")
	local fz = -D / 2
	local body = Mk.block(m, "Walls", Vector3.new(W, H, D), CFrame.new(0, H / 2, 0), pick(S.Walls, seed))
	gable(m, W + 1, D + 1, H, 4, pick(S.Roofs, seed + 2))
	Mk.block(m, "Chimney", Vector3.new(1.6, 4, 1.6), CFrame.new(rng:NextNumber(-3, 3), H + 2.5, 2.2), pick(S.Roofs, seed + 2))
	Mk.block(m, "Trim", Vector3.new(W + 0.4, 0.8, D + 0.4), CFrame.new(0, 0.4, 0), S.Trim)
	for _, y in { 5.5, 11.5 } do
		for _, x in { -2.6, 2.6 } do
			if not (y < 8 and x > 0) then
				Mk.block(m, "Window", Vector3.new(2.4, 2.8, 0.3), CFrame.new(x, y, fz - 0.1), S.Window, M.Default, false)
			end
		end
		Mk.block(m, "Sill", Vector3.new(W - 1, 0.4, 0.6), CFrame.new(0, y - 1.7, fz - 0.25), S.WindowFrame, M.Default, false)
	end
	Mk.block(m, "Window", Vector3.new(2.4, 2.8, 0.3), CFrame.new(0, 11.5, fz - 0.1), S.Window, M.Default, false)
	Mk.block(m, "Door", Vector3.new(2.6, 4.6, 0.3), CFrame.new(2.6, 2.3, fz - 0.1), S.Door, M.Default, false)
	Mk.block(m, "Step", Vector3.new(3.6, 0.6, 1.4), CFrame.new(2.6, 0.3, fz - 0.7), S.Trim)
	return finish(m, body, opts)
end

function Surround.buildPine(seed: number, opts: Opts?): Model
	local rng = Random.new(seed)
	local s = rng:NextNumber(0.85, 1.3)
	local m = model("Pine")
	local trunk = Mk.block(m, "Trunk", Vector3.new(1.2 * s, 4 * s, 1.2 * s), CFrame.new(0, 2 * s, 0), S.Trunk)
	local y = 4 * s
	for i, w in { 6, 4.4, 2.8 } do
		local h = (4 - (i - 1) * 0.6) * s
		Mk.block(m, "Needles", Vector3.new(w * s, h, w * s), CFrame.new(0, y + h / 2, 0) * CFrame.Angles(0, math.rad(45 * i), 0), S.Pine, M.Default, false)
		y += h * 0.8
	end
	return finish(m, trunk, opts)
end

function Surround.buildBush(seed: number, opts: Opts?): Model
	local rng = Random.new(seed)
	local m = model("Bush")
	local d0 = rng:NextNumber(3, 4.6)
	local first = deco(Mk.ball(m, "Leaves", d0, CFrame.new(0, d0 * 0.4, 0), pick(S.Bush, seed), M.Default, false))
	for i = 1, rng:NextInteger(1, 2) do
		local d = d0 * rng:NextNumber(0.6, 0.85)
		local a = rng:NextNumber(0, math.pi * 2)
		deco(Mk.ball(m, "Leaves", d, CFrame.new(math.cos(a) * d0 * 0.45, d * 0.4, math.sin(a) * d0 * 0.45), pick(S.Bush, seed + i), M.Default, false))
	end
	return finish(m, first, opts)
end

function Surround.buildBench(opts: Opts?): Model
	local m = model("Bench")
	local seat = Mk.block(m, "Seat", Vector3.new(5, 0.4, 1.6), CFrame.new(0, 1.4, 0), S.Bench)
	Mk.block(m, "Back", Vector3.new(5, 1.2, 0.3), CFrame.new(0, 2.4, 0.75), S.Bench, M.Default, false)
	for _, x in { -2, 2 } do
		Mk.block(m, "Leg", Vector3.new(0.4, 1.2, 1.6), CFrame.new(x, 0.6, 0), S.BenchFrame, M.Default, false)
	end
	Mk.block(m, "Rail", Vector3.new(0.4, 2.2, 0.3), CFrame.new(0, 1.9, 0.75), S.BenchFrame, M.Default, false)
	return finish(m, seat, opts)
end

function Surround.buildFlowerBed(seed: number, opts: Opts?): Model
	local rng = Random.new(seed)
	local m = model("FlowerBed")
	local soil = Mk.block(m, "Soil", Vector3.new(7.4, 0.8, 3.4), CFrame.new(0, 0.4, 0), S.Soil)
	Mk.block(m, "Border", Vector3.new(8, 0.5, 4), CFrame.new(0, 0.25, 0), S.Trim, M.Default, false)
	for i = 1, 4 do
		local x = -2.7 + (i - 1) * 1.8
		local d = rng:NextNumber(0.9, 1.3)
		deco(Mk.ball(m, "Flower", d, CFrame.new(x, 0.9 + d / 2, rng:NextNumber(-0.8, 0.8)), pick(S.Flowers, seed + i), M.Default, false))
	end
	return finish(m, soil, opts)
end

function Surround.buildFountain(opts: Opts?): Model
	local m = model("Fountain")
	local function disc(name: string, d: number, h: number, y: number, color: Color3, solid: boolean): Part
		return Mk.Util.cylinder(m, { Name = name, Height = h, Diameter = d, CFrame = CFrame.new(0, y, 0), Color = color, Material = M.Default }, solid)
	end
	local base = disc("Basin", 14, 1.6, 0.8, S.FountainStone, true)
	disc("Water", 12.4, 0.3, 1.5, S.FountainWater, false)
	disc("Column", 1.6, 5, 3.5, S.FountainStone, true)
	disc("Bowl", 6, 0.8, 5.8, S.FountainStone, true)
	disc("WaterTop", 5.2, 0.3, 6.25, S.FountainWater, false)
	Mk.ball(m, "Top", 1.6, CFrame.new(0, 7.2, 0), S.FountainWater, M.Default, false)
	Mk.block(m, "Rim", Vector3.new(14.6, 0.4, 0.6), CFrame.new(0, 1.7, -7), S.Trim, M.Default, false)
	return finish(m, base, opts)
end

function Surround.buildPicnic(opts: Opts?): Model
	local m = model("Picnic")
	local top = Mk.block(m, "Top", Vector3.new(6, 0.4, 3), CFrame.new(0, 2.6, 0), S.Bench)
	for _, z in { -2.4, 2.4 } do
		Mk.block(m, "Bench", Vector3.new(6, 0.4, 1.2), CFrame.new(0, 1.4, z), S.Bench)
	end
	for _, x in { -2.4, 2.4 } do
		Mk.block(m, "Leg", Vector3.new(0.4, 2.4, 5.4), CFrame.new(x, 1.2, 0), S.BenchFrame, M.Default, false)
	end
	return finish(m, top, opts)
end

function Surround.buildCart(kind: string, opts: Opts?): Model
	local m = model("Cart")
	local stripes = pick(S.Awnings, if kind == "Balloon" then 2 else 0)
	local box = Mk.block(m, "Box", Vector3.new(4, 2.4, 2.4), CFrame.new(0, 2, 0), S.Trim)
	Mk.block(m, "Stripe", Vector3.new(4.1, 0.6, 2.5), CFrame.new(0, 2.6, 0), stripes[1], M.Default, false)
	for _, x in { -1.3, 1.3 } do
		Mk.cyl(m, "Wheel", 0.4, 1.6, CFrame.new(x, 0.8, -1.3) * CFrame.Angles(0, math.pi / 2, 0), S.BenchFrame, M.Default, false)
	end
	Mk.block(m, "Handle", Vector3.new(0.3, 0.3, 2.4), CFrame.new(2.2, 3, 0), S.BenchFrame, M.Default, false)
	if kind == "Balloon" then
		for i, c in { S.Flowers[1], S.Flowers[2], S.SignNeon[3] } do
			deco(Mk.ball(m, "Balloon", 1.4, CFrame.new(-1 + (i - 1), 7 + (i % 2) * 0.8, 0), c, M.Default, false))
		end
		Mk.block(m, "String", Vector3.new(0.15, 3.6, 0.15), CFrame.new(0, 4.9, 0), S.Trim, M.Default, false)
	else
		Mk.block(m, "Pole", Vector3.new(0.3, 3.6, 0.3), CFrame.new(0, 5, 0), S.Trim, M.Default, false)
		Mk.Util.cylinder(m, { Name = "Umbrella", Height = 0.6, Diameter = 6, CFrame = CFrame.new(0, 6.9, 0), Color = stripes[1], Material = M.Default }, false)
	end
	return finish(m, box, opts)
end

function Surround.buildBin(opts: Opts?): Model
	local m = model("Bin")
	local can = Mk.Util.cylinder(m, { Name = "Can", Height = 2.6, Diameter = 1.5, CFrame = CFrame.new(0, 1.3, 0), Color = S.BenchFrame, Material = M.Default }, true)
	Mk.Util.cylinder(m, { Name = "Lid", Height = 0.3, Diameter = 1.8, CFrame = CFrame.new(0, 2.75, 0), Color = S.Trim, Material = M.Default }, false)
	return finish(m, can, opts)
end

function Surround.buildSkyline(seed: number, opts: Opts?): Model
	local rng = Random.new(seed)
	local h = rng:NextNumber(30, 90)
	local w = rng:NextNumber(16, 34)
	local d = rng:NextNumber(14, 26)
	local base = -40 -- the lawn ends at 320; the towers stand on the void, so they reach well below the horizon
	local m = model("Tower")
	local body = deco(Mk.block(m, "Body", Vector3.new(w, h - base, d), CFrame.new(0, (h + base) / 2, 0), pick(S.City, seed), M.Default, false))
	for i, f in { 0.45, 0.75 } do
		deco(Mk.block(m, "Windows", Vector3.new(w + 0.2, 2.4, d + 0.2), CFrame.new(0, h * f + i, 0), S.CityWindows, M.Default, false))
	end
	return finish(m, body, opts)
end

return Surround
