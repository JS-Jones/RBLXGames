--!strict
--[[
	World/Hangar: the Hangar Deck's dressing and shop pedestals (owner: world-builder). Used by World/Deck.

	Hangar.shell(parent, cf: CFrame)        the big quonset hangar behind the spawn: olive arch roof (half-ring of
		Blocks), ribs, a dark interior, half-open sliding doors, the Neon "HANGAR DECK" name board, its floor is the caller's.
		cf = the centre of the door line on the deck floor, LookVector = out of the hangar (toward the plaza). ~40 parts.
	Hangar.pedestal(parent, name, cf: CFrame, color: Color3): Model
		A round preview pedestal (base, Neon ring, ArmyOlive collar) with an anchored invisible "Turntable" part on top
		(its CFrame is the display spot; World/Deck spins it and welds the preview model to it). Model attribute
		"Pedestal" = name. ~5 parts.
	Hangar.bunting(parent, a: Vector3, b: Vector3, colors: { Color3 }, sag: number?)   a string of pennant flags
	Hangar.lights(parent, a: Vector3, b: Vector3, color: Color3, n: number?)       a string of Neon bulbs
	Hangar.floodlight(parent, cf: CFrame)  a lattice mast with a lamp head and a SpotLight aimed at the deck
	Hangar.crates(parent, cf: CFrame, seed: number)  a little stack of supply crates (seeded)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Theme = require(Shared:WaitForChild("Theme") :: ModuleScript)
local Content = require(Shared:WaitForChild("Content") :: ModuleScript)
local Models = require(Shared:WaitForChild("Models") :: ModuleScript)

local U = Models.Util
local C = Theme.Colors
local M = Theme.Materials

local Hangar = {}

local rad = math.rad

function Hangar.shell(parent: Instance, cf: CFrame)
	local m = Instance.new("Model")
	m.Name = "Hangar"
	m.Parent = parent
	local R, depth, thick = 30, 30, 2
	local segs = 12
	-- the arch roof: a half ring of olive slabs, ribs at the front and back edges
	for i = 1, segs do
		local a = math.pi * (i - 0.5) / segs
		local chord = 2 * R * math.sin(math.pi / segs / 2) + 0.6
		local pos = cf * CFrame.new(math.cos(a) * R, math.sin(a) * R, depth / 2)
		local rot = CFrame.Angles(0, 0, a - math.pi / 2)
		local slab = U.add(m, "Roof", "Block", Vector3.new(chord, thick, depth), CFrame.new(pos.Position) * (cf - cf.Position) * rot, C.ArmyOlive)
		U.solid(slab)
		for _, z in { 0.6, depth - 0.6 } do
			local rp = cf * CFrame.new(math.cos(a) * (R + 0.6), math.sin(a) * (R + 0.6), z)
			U.add(m, "Rib", "Block", Vector3.new(chord, 1.4, 1.4), CFrame.new(rp.Position) * (cf - cf.Position) * rot, C.OliveDark)
		end
	end
	-- dark interior back wall (a tall block hidden behind the doors)
	U.add(m, "Interior", "Block", Vector3.new(2 * R, R, 1), cf * CFrame.new(0, R / 2, depth - 1), C.Coal)
	-- sliding doors, pulled half open on both sides (steel with olive stripes)
	for _, s in { -1, 1 } do
		local door = U.add(m, "Door", "Block", Vector3.new(16, 24, 1), cf * CFrame.new(s * (R - 9), 12, 1.2), C.SteelSlate, M.Metal)
		U.solid(door)
		for _, y in { 6, 18 } do
			U.add(m, "DoorStripe", "Block", Vector3.new(16.2, 1.2, 1.1), cf * CFrame.new(s * (R - 9), y, 1.2), C.OliveDark)
		end
		U.text(door, Enum.NormalId.Front, if s < 0 then "04" else "★", C.Stencil, { name = "Stencil", stroke = false })
	end
	-- the gable face above the door opening: a stencil band + the Neon name board
	local band = U.add(m, "Gable", "Block", Vector3.new(2 * R - 8, 4.5, 1), cf * CFrame.new(0, 26.5, 0.4), C.OliveDark)
	U.solid(band)
	local nameBoard = U.add(m, "NameBoard", "Block", Vector3.new(30, 5, 0.6), cf * CFrame.new(0, 26.5, -0.4), C.Panel)
	U.text(nameBoard, Enum.NormalId.Front, (Content.Signs :: any).HangarDeck or "HANGAR DECK", C.LoafGold, { name = "Name" })
	local glow = U.add(m, "NameGlow", "Block", Vector3.new(31, 0.4, 0.4), cf * CFrame.new(0, 23.8, -0.8), C.LoafGold, M.Neon)
	glow.CastShadow = false
	-- warm interior light pouring out of the door
	local lamp = U.add(m, "Lamp", "Ball", Vector3.one * 1.6, cf * CFrame.new(0, 20, 6), C.LoafGold, M.Neon)
	local pl = Instance.new("PointLight")
	pl.Color = C.LoafGold
	pl.Range = 40
	pl.Brightness = 1.5
	pl.Parent = lamp
	return m
end

function Hangar.pedestal(parent: Instance, name: string, cf: CFrame, color: Color3): Model
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	m:SetAttribute("Pedestal", name)
	local base = U.solid(U.add(m, "Base", "Cylinder", Vector3.new(2.2, 8, 8), cf * CFrame.new(0, 1.1, 0) * CFrame.Angles(0, 0, rad(90)), C.SteelSlate, M.Metal))
	U.add(m, "Collar", "Cylinder", Vector3.new(0.6, 8.6, 8.6), cf * CFrame.new(0, 0.3, 0) * CFrame.Angles(0, 0, rad(90)), C.OliveDark)
	U.add(m, "Ring", "Cylinder", Vector3.new(0.3, 8.3, 8.3), cf * CFrame.new(0, 2.25, 0) * CFrame.Angles(0, 0, rad(90)), color, M.Neon)
	U.add(m, "Top", "Cylinder", Vector3.new(0.3, 7.2, 7.2), cf * CFrame.new(0, 2.4, 0) * CFrame.Angles(0, 0, rad(90)), C.Panel)
	local tt = Instance.new("Part")
	tt.Name = "Turntable"
	tt.Size = Vector3.new(1, 0.2, 1)
	tt.CFrame = cf * CFrame.new(0, 2.55, 0)
	tt.Anchored = true
	tt.CanCollide = false
	tt.CanQuery = false
	tt.CanTouch = false
	tt.Transparency = 1
	tt.Parent = m
	local spot = Instance.new("SpotLight")
	spot.Face = Enum.NormalId.Top
	spot.Angle = 70
	spot.Range = 10
	spot.Brightness = 2
	spot.Color = color
	spot.Parent = base
	m.PrimaryPart = base
	return m
end

function Hangar.bunting(parent: Instance, a: Vector3, b: Vector3, colors: { Color3 }, sag: number?)
	local m = Instance.new("Model")
	m.Name = "Bunting"
	m.Parent = parent
	local n = math.max(3, math.floor((b - a).Magnitude / 3.2))
	local dip = sag or 2.5
	local prev = a
	for i = 1, n do
		local t = i / n
		local p = a:Lerp(b, t) - Vector3.new(0, math.sin(t * math.pi) * dip, 0)
		U.add(m, "Rope", "Block", Vector3.new(0.12, 0.12, (p - prev).Magnitude), CFrame.lookAt((p + prev) / 2, p), C.Ink)
		local mid = (p + prev) / 2
		local flag = U.add(m, "Flag", "Wedge", Vector3.new(0.12, 1.8, 1.6), CFrame.lookAt(mid, mid + (p - prev).Unit) * CFrame.new(0, -0.95, 0) * CFrame.Angles(rad(180), rad(90), 0), colors[(i - 1) % #colors + 1])
		flag.CastShadow = false
		prev = p
	end
	return m
end

function Hangar.lights(parent: Instance, a: Vector3, b: Vector3, color: Color3, n: number?)
	local m = Instance.new("Model")
	m.Name = "StringLights"
	m.Parent = parent
	local count = n or 10
	local prev = a
	for i = 1, count do
		local t = i / count
		local p = a:Lerp(b, t) - Vector3.new(0, math.sin(t * math.pi) * 1.6, 0)
		U.add(m, "Wire", "Block", Vector3.new(0.1, 0.1, (p - prev).Magnitude), CFrame.lookAt((p + prev) / 2, p), C.Coal)
		if i < count then
			U.add(m, "Bulb", "Ball", Vector3.one * 0.6, CFrame.new(p - Vector3.new(0, 0.35, 0)), color, M.Neon)
		end
		prev = p
	end
	return m
end

function Hangar.floodlight(parent: Instance, cf: CFrame)
	local m = Instance.new("Model")
	m.Name = "Floodlight"
	m.Parent = parent
	local h = 22
	for _, o in { Vector3.new(-1, 0, -1), Vector3.new(1, 0, -1), Vector3.new(-1, 0, 1), Vector3.new(1, 0, 1) } do
		U.add(m, "Leg", "Block", Vector3.new(0.5, h, 0.5), cf * CFrame.new(o * 0.9 + Vector3.new(0, h / 2, 0)), C.SteelSlate, M.Metal)
	end
	for _, y in { 6, 12, 18 } do
		U.add(m, "Brace", "Block", Vector3.new(2.3, 0.4, 2.3), cf * CFrame.new(0, y, 0), C.OliveDark)
	end
	local head = U.add(m, "Head", "Block", Vector3.new(4.5, 2.4, 1.4), cf * CFrame.new(0, h + 1, 0) * CFrame.Angles(rad(-25), 0, 0), C.OliveDark)
	local lens = U.add(m, "Lens", "Block", Vector3.new(4, 1.9, 0.2), head.CFrame * CFrame.new(0, 0, -0.75), C.SplatWhite, M.Neon)
	local spot = Instance.new("SpotLight")
	spot.Face = Enum.NormalId.Front
	spot.Angle = 60
	spot.Range = 60
	spot.Brightness = 1.2
	spot.Color = Color3.fromRGB(255, 246, 220)
	spot.Parent = lens
	return m
end

function Hangar.crates(parent: Instance, cf: CFrame, seed: number)
	local rng = Random.new(seed)
	local m = Instance.new("Model")
	m.Name = "Crates"
	m.Parent = parent
	local spots = { Vector3.new(0, 0, 0), Vector3.new(4.4, 0, 0.4), Vector3.new(1.8, 4, 0.2) }
	for i, o in spots do
		if i == 3 and rng:NextNumber() < 0.3 then
			break
		end
		local s = 4 + rng:NextNumber() * 0.4
		local c = cf * CFrame.new(o + Vector3.new(0, s / 2, 0)) * CFrame.Angles(0, rad(rng:NextNumber(-12, 12)), 0)
		local box = U.solid(U.add(m, "Crate", "Block", Vector3.one * s, c, if i == 2 then C.OliveDark else C.ArmyOlive))
		U.add(m, "Band", "Block", Vector3.new(s + 0.1, 0.5, s + 0.1), c, C.Straw)
		U.text(box, Enum.NormalId.Front, if i == 1 then "CRUMBS" else "★", C.Stencil, { name = "Stencil", stroke = false })
	end
	return m
end

return Hangar
