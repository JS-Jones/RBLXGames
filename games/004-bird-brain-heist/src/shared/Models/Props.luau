--!strict
--[[
	Models/Props: extra base dressing and mid-height cover (owner: world-builder). Anchored, pivot = base centre
	(y 0), front = local -Z. Cover props (jet, helicopter, bunker, fuelTanks) have CanCollide + CanQuery on their
	big masses (the World puts them in Solid); dressing (windsock, flagpole, signs, controlTower, barracks, helipad)
	is mostly decoration. No LaserRed anywhere (threat colour only).

	Props.jet(): Model            ~22 L x 18 W x 7 H parked cartoon jet (delta wings, tail fin, Coal intake)
	Props.helicopter(): Model     ~18 L x 9 H, a 24-wide rotor (non-collide) on skids
	Props.bunker(): Model         14 x 9 x 12 concrete pillbox with a Coal gun slit and sandbag lip
	Props.fuelTanks(): Model      two lying ArmyOlive tanks on cradles, ~16 x 9 x 12
	Props.helipad(): Model        flat painted pad (d 30) with a Stencil ring and "H" (ground decal, no height)
	Props.windsock(): Model       pole + striped sock pointing local +X (the wind blows toward +X)
	Props.flagpole(text?): Model  14-stud pole + Stencil flag (an OliveDark star) streaming toward +X
	Props.targetSign(): Model     a range target board with a cartoon pigeon silhouette and rings (OliveDark/Stencil)
	Props.noPigeonsSign(): Model  "NO PIGEONS" sign with a crossed-out pigeon (Content.Signs.Fence)
	Props.controlTower(): Model   backdrop: 30-tall control tower (outside the field)
	Props.barracks(): Model       backdrop: long olive barracks hut (outside the field)
]]

local Theme = require(script.Parent.Parent.Theme)
local Content = require(script.Parent.Parent.Content)
local Util = require(script.Parent.Util)

local C = Theme.Colors
local M = Theme.Materials

local Props = {}

local add = Util.add
local solid = Util.solid

local function finish(m: Model, primary: BasePart): Model
	m.PrimaryPart = primary
	primary.PivotOffset = primary.CFrame:Inverse()
	return m
end

local function pad(m: Model, w: number, d: number): BasePart
	return solid(add(m, "Pad", "Block", Vector3.new(w, 0.4, d), CFrame.new(0, 0.2, 0), C.Tarmac, M.Concrete))
end

function Props.jet(): Model
	local m = Instance.new("Model")
	m.Name = "Jet"
	local p = pad(m, 24, 26)
	solid(add(m, "Fuselage", "Cylinder", Vector3.new(20, 3.6, 3.6), Util.zcyl(0, 3.4, 0), C.SteelSlate, M.Metal))
	add(m, "Nose", "Ball", Vector3.one * 3.6, CFrame.new(0, 3.4, -10), C.SteelSlate, M.Metal)
	add(m, "Canopy", "Ball", Vector3.one * 2.6, CFrame.new(0, 5.0, -6), C.KeyCyan:Lerp(C.Coal, 0.55))
	for _, sx in { -1, 1 } do
		-- swept wings + tailplanes
		solid(add(m, "Wing", "Block", Vector3.new(9, 0.6, 5), Util.at(sx * 5.6, 2.8, 2.6, 0, sx * -28, 0), C.ArmyOlive))
		add(m, "Tailplane", "Block", Vector3.new(4, 0.4, 2.4), Util.at(sx * 3, 3.6, 8.6, 0, sx * -25, 0), C.ArmyOlive)
		add(m, "Gear", "Cylinder", Vector3.new(0.8, 1.6, 1.6), CFrame.new(sx * 2.6, 0.8, 2.5), C.Coal)
	end
	add(m, "Gear", "Cylinder", Vector3.new(0.8, 1.6, 1.6), CFrame.new(0, 0.8, -7), C.Coal)
	solid(add(m, "Fin", "Wedge", Vector3.new(0.6, 5, 5), CFrame.new(0, 7.4, 7.6), C.ArmyOlive))
	add(m, "Exhaust", "Cylinder", Vector3.new(0.6, 3, 3), Util.zcyl(0, 3.4, 10.2), C.Coal)
	local star = add(m, "Roundel", "Block", Vector3.new(0.1, 2.4, 2.4), CFrame.new(0, 4.4, 3), C.ArmyOlive)
	star.Transparency = 1
	Util.text(star, Enum.NormalId.Right, "★", C.Stencil, { name = "StarR", stroke = false, font = Enum.Font.GothamBold })
	Util.text(star, Enum.NormalId.Left, "★", C.Stencil, { name = "StarL", stroke = false, font = Enum.Font.GothamBold })
	return finish(m, p)
end

function Props.helicopter(): Model
	local m = Instance.new("Model")
	m.Name = "Helicopter"
	local body = solid(add(m, "Body", "Ball", Vector3.one * 7, CFrame.new(0, 4.6, -1), C.ArmyOlive))
	add(m, "Window", "Ball", Vector3.one * 4.6, CFrame.new(0, 5.4, -3.2), C.KeyCyan:Lerp(C.Coal, 0.55))
	solid(add(m, "Boom", "Cylinder", Vector3.new(9, 1.6, 1.6), Util.zcyl(0, 5.4, 6.5), C.ArmyOlive))
	add(m, "TailFin", "Block", Vector3.new(0.4, 3, 2), CFrame.new(0, 6.6, 10.8), C.OliveDark)
	add(m, "TailRotor", "Block", Vector3.new(0.2, 4, 0.5), Util.at(0.5, 6.6, 10.8, 30, 0, 0), C.Coal)
	for _, sx in { -1, 1 } do
		add(m, "Skid", "Block", Vector3.new(0.5, 0.5, 9), CFrame.new(sx * 2.6, 0.25, -1), C.Coal)
	end
	add(m, "Mast", "Cylinder", Vector3.new(1.6, 0.8, 0.8), Util.vcyl(0, 8.7, -1), C.SteelSlate, M.Metal)
	for _, a in { 20, 110 } do
		add(m, "Rotor", "Block", Vector3.new(24, 0.25, 1.2), Util.at(0, 9.5, -1, 0, a, 0), C.Coal)
	end
	local star = add(m, "Star", "Block", Vector3.new(0.1, 2, 2), CFrame.new(3.4, 4.6, 0), C.ArmyOlive)
	star.Transparency = 1
	Util.text(star, Enum.NormalId.Right, "★", C.Stencil, { name = "Star", stroke = false, font = Enum.Font.GothamBold })
	m.PrimaryPart = body
	body.PivotOffset = CFrame.new(0, -4.6, 1)
	return m
end

function Props.bunker(): Model
	local m = Instance.new("Model")
	m.Name = "Bunker"
	local p = pad(m, 18, 16)
	solid(add(m, "Shell", "Block", Vector3.new(14, 7, 12), CFrame.new(0, 3.9, 0), C.Tarmac:Lerp(C.SteelSlate, 0.25), M.Concrete))
	solid(add(m, "Roof", "Block", Vector3.new(15, 1.6, 13), CFrame.new(0, 8.2, 0), C.Tarmac:Lerp(C.SteelSlate, 0.4), M.Concrete))
	add(m, "Slit", "Block", Vector3.new(8, 1.2, 0.3), CFrame.new(0, 5.6, -6.1), C.Coal)
	solid(add(m, "Bags", "Cylinder", Vector3.new(15, 2.4, 2.4), CFrame.new(0, 1.6, -7.6), C.Sand))
	local num = add(m, "Plate", "Block", Vector3.new(4, 1.4, 0.2), CFrame.new(0, 3.4, -6.1), C.OliveDark)
	Util.text(num, Enum.NormalId.Front, "B-3", C.Stencil, { name = "Stencil", stroke = false })
	return finish(m, p)
end

function Props.fuelTanks(): Model
	local m = Instance.new("Model")
	m.Name = "FuelTanks"
	local p = pad(m, 20, 16)
	for i, x in { -4, 4 } do
		local h = if i == 1 then 4.6 else 4.2
		local t = solid(add(m, "Tank", "Cylinder", Vector3.new(14, 7, 7), Util.zcyl(x, h, 0), C.ArmyOlive))
		add(m, "Band", "Cylinder", Vector3.new(1, 7.3, 7.3), Util.zcyl(x, h, -3.5), C.Stencil)
		add(m, "Cradle", "Block", Vector3.new(5, 1.4, 1.2), CFrame.new(x, 0.9, 4.5), C.SteelSlate, M.Metal)
		Util.text(t, Enum.NormalId.Right, "FUEL", C.Stencil, { name = "Stencil", stroke = false, font = Theme.UI.FontBody })
	end
	return finish(m, p)
end

function Props.helipad(): Model
	local m = Instance.new("Model")
	m.Name = "Helipad"
	local base = solid(add(m, "Pad", "Cylinder", Vector3.new(0.24, 32, 32), Util.vcyl(0, 0.12, 0), C.Tarmac, M.Concrete))
	add(m, "Ring", "Cylinder", Vector3.new(0.26, 28, 28), Util.vcyl(0, 0.13, 0), C.Stencil, M.Concrete)
	add(m, "Inner", "Cylinder", Vector3.new(0.28, 25, 25), Util.vcyl(0, 0.14, 0), C.Tarmac, M.Concrete)
	for _, x in { -3.5, 3.5 } do
		add(m, "H", "Block", Vector3.new(1.8, 0.1, 12), CFrame.new(x, 0.3, 0), C.Stencil, M.Concrete)
	end
	add(m, "H", "Block", Vector3.new(7, 0.1, 1.8), CFrame.new(0, 0.3, 0), C.Stencil, M.Concrete)
	return finish(m, base)
end

function Props.windsock(): Model
	local m = Instance.new("Model")
	m.Name = "Windsock"
	local pole = solid(add(m, "Pole", "Cylinder", Vector3.new(16, 0.8, 0.8), Util.vcyl(0, 8, 0), C.SteelSlate, M.Metal))
	-- 3 striped rings taper toward +X (Stencil / Warn orange / Stencil; never red)
	local cols = { C.Stencil, C.Warn, C.Stencil }
	for i = 1, 3 do
		local d = 3.0 - (i - 1) * 0.6
		add(m, "Sock", "Cylinder", Vector3.new(2.2, d, d), Util.at(0.6 + i * 2.2, 15.4 - i * 0.35, 0, 0, 0, -8), cols[i])
	end
	m:SetAttribute("WindDir", Vector3.xAxis)
	return finish(m, pole)
end

function Props.flagpole(): Model
	local m = Instance.new("Model")
	m.Name = "Flagpole"
	local pole = solid(add(m, "Pole", "Cylinder", Vector3.new(14, 0.6, 0.6), Util.vcyl(0, 7, 0), C.Stencil, M.Metal))
	add(m, "Knob", "Ball", Vector3.one * 1, CFrame.new(0, 14.3, 0), C.LoafGold)
	local flag = add(m, "Flag", "Block", Vector3.new(6, 3.8, 0.2), Util.at(3.3, 11.8, 0, 0, -6, -4), C.ArmyOlive)
	Util.text(flag, Enum.NormalId.Front, "★", C.Stencil, { name = "StarF", stroke = false, font = Enum.Font.GothamBold })
	Util.text(flag, Enum.NormalId.Back, "★", C.Stencil, { name = "StarB", stroke = false, font = Enum.Font.GothamBold })
	return finish(m, pole)
end

-- a cartoon pigeon drawn in UI frames on a SurfaceGui (no images needed)
local function drawPigeon(part: BasePart, face: Enum.NormalId, ink: Color3, crossed: boolean)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Pigeon" .. face.Name
	gui.Face = face
	gui.LightInfluence = 0
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 30
	gui.Parent = part
	local f = Util.frame
	f(gui, { 0.5, 0.6 }, { 0.42, 0.3 }, ink, { round = 0.5 }) -- body
	f(gui, { 0.33, 0.4 }, { 0.17, 0.24 }, ink, { round = 0.5 }) -- head
	f(gui, { 0.23, 0.42 }, { 0.07, 0.04 }, ink, { rot = 15 }) -- beak
	f(gui, { 0.75, 0.55 }, { 0.16, 0.08 }, ink, { rot = -20 }) -- tail
	f(gui, { 0.55, 0.5 }, { 0.22, 0.12 }, ink:Lerp(Color3.new(1, 1, 1), 0.35), { round = 0.5, rot = -12, z = 2 }) -- wing
	f(gui, { 0.31, 0.37 }, { 0.04, 0.05 }, Color3.new(1, 1, 1), { round = 0.5, z = 2 }) -- eye
	f(gui, { 0.45, 0.82 }, { 0.02, 0.1 }, ink, {}) -- legs
	f(gui, { 0.55, 0.82 }, { 0.02, 0.1 }, ink, {})
	if crossed then
		f(gui, { 0.5, 0.55 }, { 0.95, 0.06 }, C.Coal, { rot = 35, z = 3 })
	end
end

function Props.targetSign(): Model
	local m = Instance.new("Model")
	m.Name = "PigeonTarget"
	local post = solid(add(m, "Post", "Block", Vector3.new(0.8, 5, 0.8), CFrame.new(0, 2.5, 0.4), C.Bark))
	solid(add(m, "Board", "Block", Vector3.new(6, 6, 0.4), CFrame.new(0, 7, 0), C.Stencil))
	for i, d in { 5.6, 4.0, 2.4 } do
		local ring = add(m, "Ring", "Cylinder", Vector3.new(0.1, d, d), Util.zcyl(0, 7, -0.22 - i * 0.02), if i % 2 == 1 then C.OliveDark else C.Stencil)
		ring.CastShadow = false
	end
	local face = add(m, "Face", "Block", Vector3.new(5.4, 5.4, 0.05), CFrame.new(0, 7, -0.3), C.Stencil)
	face.Transparency = 1
	drawPigeon(face, Enum.NormalId.Front, C.Coal, false)
	return finish(m, post)
end

function Props.noPigeonsSign(): Model
	local m = Instance.new("Model")
	m.Name = "NoPigeonsSign"
	local postA = solid(add(m, "Post", "Block", Vector3.new(0.6, 6, 0.6), CFrame.new(-3.4, 3, 0.3), C.SteelSlate, M.Metal))
	solid(add(m, "Post", "Block", Vector3.new(0.6, 6, 0.6), CFrame.new(3.4, 3, 0.3), C.SteelSlate, M.Metal))
	solid(add(m, "Board", "Block", Vector3.new(8, 6.5, 0.3), CFrame.new(0, 8, 0), C.Stencil))
	local icon = add(m, "Icon", "Block", Vector3.new(3.6, 3.6, 0.05), CFrame.new(0, 9.3, -0.2), C.Stencil)
	icon.Transparency = 1
	drawPigeon(icon, Enum.NormalId.Front, C.PigeonSlate, true)
	local txt = add(m, "Text", "Block", Vector3.new(7.6, 2.6, 0.05), CFrame.new(0, 6.2, -0.2), C.Stencil)
	txt.Transparency = 1
	Util.text(txt, Enum.NormalId.Front, Content.Signs.Fence, C.OliveDark, { name = "Sign", stroke = false, font = Theme.UI.FontBody })
	return finish(m, postA)
end

function Props.controlTower(): Model
	local m = Instance.new("Model")
	m.Name = "ControlTower"
	local base = solid(add(m, "Base", "Block", Vector3.new(14, 20, 14), CFrame.new(0, 10, 0), C.Tarmac, M.Concrete))
	add(m, "Band", "Block", Vector3.new(14.4, 1.2, 14.4), CFrame.new(0, 19.4, 0), C.OliveDark)
	add(m, "Cab", "Block", Vector3.new(16, 6, 16), CFrame.new(0, 23, 0), C.KeyCyan:Lerp(C.Coal, 0.5))
	add(m, "Roof", "Block", Vector3.new(18, 1.4, 18), CFrame.new(0, 26.7, 0), C.ArmyOlive)
	add(m, "Antenna", "Cylinder", Vector3.new(7, 0.4, 0.4), Util.vcyl(4, 30.9, 4), C.SteelSlate, M.Metal)
	add(m, "Radome", "Ball", Vector3.one * 3.4, CFrame.new(-4, 29, -4), C.Stencil)
	local door = add(m, "Door", "Block", Vector3.new(4, 7, 0.3), CFrame.new(0, 3.5, -7.1), C.OliveDark)
	Util.text(door, Enum.NormalId.Front, "OPS", C.Stencil, { name = "Stencil", stroke = false })
	return finish(m, base)
end

function Props.barracks(): Model
	local m = Instance.new("Model")
	m.Name = "Barracks"
	local base = solid(add(m, "Hut", "Cylinder", Vector3.new(40, 16, 16), Util.zcyl(0, 0, 0), C.ArmyOlive))
	for _, z in { -20.2, 20.2 } do
		add(m, "End", "Cylinder", Vector3.new(0.6, 15.4, 15.4), Util.zcyl(0, 0, z), C.SteelSlate, M.Metal)
	end
	add(m, "Door", "Block", Vector3.new(4, 6, 0.4), CFrame.new(0, 3, -20.5), C.OliveDark)
	for _, z in { -10, 0, 10 } do
		add(m, "Window", "Block", Vector3.new(0.4, 2, 3), CFrame.new(7.4, 4.6, z), C.Stencil)
	end
	return finish(m, base)
end

return Props
