--!strict
--[[
	Models/Factory: the machine on the core plot (owner: world-builder; style.md "Model list").
	Local models have their base at y 0 and face +Z (their front). World pivots them onto Shared/Anchors.

	Factory.platform(opts?): Model "Platform"   d 16 x 1.5 Marble "Dais" (top y 1.5), Gold rim, 4 low bumpers, a
	        "Sign" post with a SurfaceGui (Content.Signs.Platform). Parts: 9.
	Factory.tank(level, opts?): Model "Tank"   level 1..4 (10 / 25 / 60 / 150): a Forge hopper on 4 Metal legs, 2
	        Steel bands, a funnel and a chute (toward +Z, into the furnace), and a "Counter" panel part with a
	        SurfaceGui "Gui" on its -Z face (TextLabel "Line1" = "0 / 10", Line2 = "ROCK TANK"). Bigger per level. Parts: <= 13.
	Factory.tankPad(opts?): Model "TankPad"   the step-on load pad: PrimaryPart "TankPad" (Marble disc d 7, Forge
	        rim) + a small "LOAD" sign. Parts: 4.
	Factory.furnace(level, opts?): Model "Furnace"   12 x 12 x 12 brick body, Wedge roof, "Mouth" (Ember Neon, a
	        PointLight "Glow") on the +Z face at y 2..5, Cylinder chimney with Smoke; level >= 2 adds a second
	        chimney. Parts: <= 12.
	Factory.belt(points, opts?): Model "Belt"   WORLD-SCALE from Anchors.BeltPath (ball-centre points): per straight
	        segment a Rubber belt "Surface" (top 2.5 under the path; SurfaceGui "Chevrons" the client may scroll),
	        two Forge Metal rails, leg pairs every 16; Steel end rollers. The last segment is the chute onto the
	        dais. Parts: ~4 per 16 studs.
	Factory.gate(i, mult?, opts?): Model "Gate"   8 W x 9 H arch over the belt: 2 Metal posts, a Forge beam with a
	        "x1.5" sign both sides, a 3-block Neon inner frame in Theme.Gates[i]. The belt runs along local Z.
	        Base (floor) at y 0, the belt top at y 3. Parts: 6.
	Factory.autoBelt(points?, opts?): Model "AutoBelt"   the Cliff Belt (Anchors.AutoBelt; overhead, walk under it).
	Factory.feeder(points?, opts?): Model "Feeder"   the elemental feeder (Anchors.Feeder; overhead) into the belt head.
	Factory.chute(opts?): Model "Chute"   WORLD-SCALE: a gantry over the ledge lip + Hopper (Model, PrimaryPart
	        "Hopper", Attachment "Spout") the client slides between attributes MinX..MaxX. Parts: 7.
	opts: { anchored: boolean? }
]]

local Mk = require(script.Parent.Mk)
local Shared = script.Parent.Parent
local Anchors = require(Shared:WaitForChild("Anchors") :: ModuleScript)
local Content: any = require(Shared:WaitForChild("Content") :: ModuleScript)

type Opts = { anchored: boolean? }

local C, M = Mk.C, Mk.M
local Theme = Mk.Theme
local TF = Theme.Factory
local TBelt = Theme.Belt
local TP = Theme.Platform
local UP = CFrame.Angles(0, 0, math.pi / 2) -- turns a cylinder's X axis to vertical

local Factory = {}

local function vcyl(parent: Instance, name: string, h: number, d: number, pos: Vector3, color: Color3, mat: Enum.Material?, solid: boolean?): Part
	return Mk.cyl(parent, name, h, d, CFrame.new(pos) * UP, color, mat, solid)
end

function Factory.platform(opts: Opts?): Model
	local m = Instance.new("Model")
	m.Name = "Platform"
	local d = TP.Diameter
	vcyl(m, "Rim", 0.8, d + 1.2, Vector3.new(0, 0.4, 0), TP.Rim, M.Default)
	local dais = vcyl(m, "Dais", 1.5, d, Vector3.new(0, 0.75, 0), TP.Dais, M.Marble)
	for i = 0, 3 do
		local a = i * math.pi / 2 + math.pi / 4
		Mk.block(m, "Bumper", Vector3.new(3, 1, 1.2), CFrame.new(math.cos(a) * (d / 2 - 0.6), 2, math.sin(a) * (d / 2 - 0.6)) * CFrame.Angles(0, -a + math.pi / 2, 0), TP.Bumper, M.Marble)
	end
	-- sign on the west side (the belt comes in from the east)
	Mk.block(m, "SignPost", Vector3.new(0.6, 5, 0.6), CFrame.new(-d / 2 - 2, 2.5, 0), C.Wood, M.Default)
	local sign = Mk.block(m, "Sign", Vector3.new(0.4, 2.6, 6), CFrame.new(-d / 2 - 2, 5.6, 0), C.Board, M.Default)
	local gui = Mk.surface(sign, Enum.NormalId.Left, string.split(Content.Signs.Platform, "\n"), { C.Gold, C.Text })
	gui.Name = "Gui"
	Mk.surface(sign, Enum.NormalId.Right, string.split(Content.Signs.Platform, "\n"), { C.Gold, C.Text }).Name = "GuiBack"
	Mk.pivotAt(m, dais, CFrame.new())
	return Mk.finish(m, dais, opts)
end

local TANK_SIZES = { { d = 9, h = 10 }, { d = 10, h = 12 }, { d = 11, h = 13.5 }, { d = 12, h = 15 } }

function Factory.tank(level: number?, opts: Opts?): Model
	local lv = math.clamp(math.floor(level or 1), 1, #TANK_SIZES)
	local sz = TANK_SIZES[lv]
	local m = Instance.new("Model")
	m.Name = "Tank"
	local legH = 5
	local body = vcyl(m, "Hopper", sz.h, sz.d, Vector3.new(0, legH + sz.h / 2, 0), TF.Tank.Body, M.Default)
	for i = 0, 3 do
		local a = i * math.pi / 2 + math.pi / 4
		local r = sz.d / 2 - 1
		Mk.block(m, "Leg", Vector3.new(1, legH + 1, 1), CFrame.new(math.cos(a) * r, (legH + 1) / 2, math.sin(a) * r), TF.Tank.Legs, M.Metal)
	end
	for _, y in { legH + 1.5, legH + sz.h - 1.5 } do
		vcyl(m, "Band", 0.8, sz.d + 0.4, Vector3.new(0, y, 0), TF.Tank.Band, M.Metal)
	end
	-- a rim lip on top and a funnel + chute toward the furnace (+Z)
	vcyl(m, "Lip", 0.6, sz.d + 0.8, Vector3.new(0, legH + sz.h + 0.3, 0), TF.Tank.Band, M.Metal)
	Mk.wedge(m, "Funnel", Vector3.new(3, 2, 3), CFrame.new(0, legH + 1, sz.d / 2 + 1.5) * CFrame.Angles(0, math.pi, 0), TF.Tank.Body, M.Default)
	local chuteLen = 15.5 - sz.d / 2 - 2.5
	Mk.beam(m, "Chute", Vector3.new(0, legH + 2, sz.d / 2 + 2.5), Vector3.new(0, legH + 1, sz.d / 2 + 2.5 + chuteLen), 2.4, 1, TF.Tank.Band, M.Metal)
	-- counter panel on the north face (-Z), seen from the plot and the load pad
	local panel = Mk.block(m, "Counter", Vector3.new(5, 3.2, 0.4), CFrame.new(0, legH + sz.h / 2, -sz.d / 2 - 0.3), TF.Tank.Panel, M.Default)
	Mk.surface(panel, Enum.NormalId.Front, { "0 / 10", "ROCK TANK" }, { TF.Tank.CountText, C.Text })
	m:SetAttribute("Level", lv)
	Mk.pivotAt(m, body, CFrame.new())
	return Mk.finish(m, body, opts)
end

function Factory.tankPad(opts: Opts?): Model
	local m = Instance.new("Model")
	m.Name = "TankPad"
	local r = Anchors.TankPad.radius
	local pad = vcyl(m, "TankPad", 0.5, r * 2, Vector3.new(0, 0.25, 0), C.Marble, M.Marble)
	vcyl(m, "Rim", 0.3, r * 2 + 0.8, Vector3.new(0, 0.15, 0), C.Forge, M.Default)
	Mk.block(m, "SignPost", Vector3.new(0.5, 3, 0.5), CFrame.new(r + 1, 1.5, 0), C.Wood, M.Default)
	local sign = Mk.block(m, "Sign", Vector3.new(0.3, 1.8, 4.5), CFrame.new(r + 1, 3.6, 0), C.Board, M.Default)
	local lines = string.split(Content.Signs.Tank, "\n")
	Mk.surface(sign, Enum.NormalId.Left, lines, { C.Forge, C.Text })
	Mk.surface(sign, Enum.NormalId.Right, lines, { C.Forge, C.Text }).Name = "GuiBack"
	Mk.pivotAt(m, pad, CFrame.new())
	return Mk.finish(m, pad, opts)
end

function Factory.furnace(level: number?, opts: Opts?): Model
	local lv = math.max(1, math.floor(level or 1))
	local m = Instance.new("Model")
	m.Name = "Furnace"
	local F = TF.Furnace
	local body = Mk.block(m, "Body", Vector3.new(12, 10, 12), CFrame.new(0, 5, 0), F.Body, F.BodyMaterial)
	Mk.block(m, "Plinth", Vector3.new(13, 1, 13), CFrame.new(0, 0.5, 0), C.CliffDark, M.Rock)
	for _, s in { -1, 1 } do
		Mk.wedge(m, "Roof", Vector3.new(13, 3.5, 6.5), CFrame.new(0, 11.75, s * 3.25) * CFrame.Angles(0, if s > 0 then math.pi else 0, 0), F.Roof, M.Rock)
	end
	-- the glowing mouth on the front (+Z) and its lintel
	local mouth = Mk.neon(m, "Mouth", Vector3.new(5, 3.5, 0.6), CFrame.new(0, 4.25, 6.1), F.Mouth)
	local glow = Mk.Util.light(mouth, F.Mouth, F.MouthLight, 1.4)
	glow.Name = "Glow"
	Mk.block(m, "Lintel", Vector3.new(7, 1, 1.2), CFrame.new(0, 6.5, 6.3), C.CliffDark, M.Rock)
	local function chimney(x: number)
		local ch = vcyl(m, "Chimney", 16, 3, Vector3.new(x, 8, -3), F.Chimney, M.Rock)
		vcyl(m, "ChimneyCap", 0.8, 3.8, Vector3.new(x, 16.4, -3), C.CliffDark, M.Rock)
		local smoke = Instance.new("Smoke")
		smoke.Color = F.Smoke
		smoke.Opacity = 0.12
		smoke.RiseVelocity = 4
		smoke.Size = 3
		smoke.Parent = ch
	end
	chimney(-3)
	if lv >= 2 then
		chimney(3)
	end
	m:SetAttribute("Level", lv)
	Mk.pivotAt(m, body, CFrame.new())
	return Mk.finish(m, body, opts)
end

local function chevrons(part: BasePart)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Chevrons"
	gui.Face = Enum.NormalId.Top
	gui.LightInfluence = 1
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 10
	local frame = Instance.new("Frame")
	frame.Name = "Scroll"
	frame.BackgroundTransparency = 1
	frame.Size = UDim2.fromScale(1, 1)
	frame.Parent = gui
	local len = part.Size.Z
	local count = math.max(1, math.floor(len / 4))
	for i = 1, count do
		local t = Instance.new("TextLabel")
		t.Name = "Chevron"
		t.BackgroundTransparency = 1
		t.Text = "^"
		t.Font = Enum.Font.GothamBold
		t.TextScaled = true
		t.TextColor3 = TBelt.Chevron
		t.TextTransparency = 0.3
		t.Size = UDim2.new(1, 0, 0, 30)
		t.Position = UDim2.new(0, 0, (i - 1) / count, 0)
		t.Parent = frame
	end
	gui.Parent = part
end

function Factory.belt(points: { Vector3 }, opts: Opts?): Model
	local m = Instance.new("Model")
	m.Name = "Belt"
	local W = TBelt.Width
	local first: BasePart? = nil
	local floorY = Anchors.Ground
	for i = 2, #points do
		local a = points[i - 1] - Vector3.new(0, 2.5, 0)
		local b = points[i] - Vector3.new(0, 2.5, 0)
		local last = i == #points
		-- surface: its top face passes through a and b (extended half a belt width at corners)
		local surf = Mk.beam(m, "Surface", a, b, W, 1, TBelt.Surface, M.Default, true, if last then 0 else W)
		chevrons(surf)
		first = first or surf
		local dir = (b - a)
		local flat = Vector3.new(dir.X, 0, dir.Z).Unit
		local side = flat:Cross(Vector3.new(0, 1, 0))
		for _, s in { -1, 1 } do
			Mk.beam(m, "Rail", a + side * s * (W / 2 + 0.3) + Vector3.new(0, 1, 0), b + side * s * (W / 2 + 0.3) + Vector3.new(0, 1, 0), 0.6, 1.6, TBelt.Rail, TBelt.RailMaterial, true, if last then 0 else W + 1.2)
		end
		if not last then
			local len = dir.Magnitude
			local nLegs = math.max(1, math.floor(len / TBelt.LegEvery))
			for k = 1, nLegs do
				local p = a + dir * ((k - 0.5) / nLegs)
				local h = p.Y - 1 - floorY
				if h > 0.5 then
					for _, s in { -1, 1 } do
						Mk.block(m, "Leg", Vector3.new(0.8, h, 0.8), CFrame.new(p + side * s * (W / 2 - 0.6) - Vector3.new(0, 1 + h / 2, 0)), TBelt.Leg, M.Metal)
					end
				end
			end
		end
	end
	-- end rollers at the furnace end and before the chute
	local function roller(p: Vector3, dir: Vector3)
		local flat = Vector3.new(dir.X, 0, dir.Z).Unit
		local side = flat:Cross(Vector3.new(0, 1, 0))
		Mk.cyl(m, "Roller", W + 0.4, 1.6, CFrame.lookAt(p, p + side), TBelt.Roller, M.Metal)
	end
	if #points >= 2 then
		roller(points[1] - Vector3.new(0, 3.3, 0), points[2] - points[1])
	end
	local primary = first :: BasePart
	Mk.pivotAt(m, primary, CFrame.new())
	return Mk.finish(m, primary, opts)
end

-- Overhead belts reuse Factory.belt (legs reach the floor): the Cliff Belt and the elemental feeder.
function Factory.autoBelt(points: { Vector3 }?, opts: Opts?): Model
	local m = Factory.belt(points or Anchors.AutoBelt, opts)
	m.Name = "AutoBelt"
	return m
end

function Factory.feeder(points: { Vector3 }?, opts: Opts?): Model
	local m = Factory.belt(points or Anchors.Feeder, opts)
	m.Name = "Feeder"
	return m
end

-- The Cliff Belt chute: a gantry over the Drop Ledge lip (x -60..60) and a hopper the client slides along it
-- (Motion.chuteX). Children: Gantry (Model, static) and Hopper (Model, PrimaryPart "Hopper"; Attachment "Spout").
function Factory.chute(opts: Opts?): Model
	local CH = Anchors.Chute
	local m = Instance.new("Model")
	m.Name = "Chute"
	local gantry = Instance.new("Model")
	gantry.Name = "Gantry"
	gantry.Parent = m
	local G = Anchors.Ground
	local railY = CH.y + 5
	local first: BasePart? = nil
	for _, s in { -1, 1 } do
		local post = Mk.block(gantry, "Post", Vector3.new(1.2, railY - G, 1.2), CFrame.new(s * 63.5, (railY + G) / 2, CH.z), C.Steel, M.Metal)
		first = first or post
	end
	Mk.block(gantry, "Rail", Vector3.new(128, 1, 1.4), CFrame.new(0, railY + 0.5, CH.z), C.Forge, M.Metal)
	local hopper = Instance.new("Model")
	hopper.Name = "Hopper"
	hopper.Parent = m
	local x0 = (CH.minX + CH.maxX) / 2
	local body = Mk.block(hopper, "Hopper", Vector3.new(4, 3, 4), CFrame.new(x0, CH.y + 1.5, CH.z), C.Forge, M.Default, false)
	Mk.wedge(hopper, "Funnel", Vector3.new(4, 2, 2), CFrame.new(x0, CH.y - 1, CH.z + 1) * CFrame.Angles(math.pi, 0, 0), C.Steel, M.Metal, false)
	Mk.block(hopper, "Trolley", Vector3.new(2, 1.6, 1.8), CFrame.new(x0, railY - 0.8, CH.z), C.Steel, M.Metal, false)
	Mk.quiet(Mk.neon(hopper, "Band", Vector3.new(4.2, 0.4, 4.2), CFrame.new(x0, CH.y + 3, CH.z), C.Gate))
	local spout = Instance.new("Attachment")
	spout.Name = "Spout"
	spout.Position = Vector3.new(0, -3.5, 0)
	spout.Parent = body
	hopper.PrimaryPart = body
	m:SetAttribute("MinX", CH.minX)
	m:SetAttribute("MaxX", CH.maxX)
	local primary = first :: BasePart
	Mk.pivotAt(m, primary, CFrame.new())
	return Mk.finish(m, primary, opts)
end

local GATE_MULT = { 1.5, 1.5, 1.5, 1.5, 2, 2, 2, 2.5 }

function Factory.gate(i: number, mult: number?, opts: Opts?): Model
	local m = Instance.new("Model")
	m.Name = "Gate"
	local L = Theme.GateLook
	local color = Theme.Gates[math.clamp(i, 1, #Theme.Gates)]
	local half = L.Width / 2 + 0.6
	local topY = 3 + L.Height
	local first: BasePart? = nil
	for _, s in { -1, 1 } do
		local p = Mk.block(m, "Post", Vector3.new(1.2, topY, 1.2), CFrame.new(s * half, topY / 2, 0), L.Post, M.Metal)
		first = first or p
	end
	local beam = Mk.block(m, "Beam", Vector3.new(L.Width + 2.6, 2.2, 1.6), CFrame.new(0, topY + 1.1, 0), L.Beam, M.Metal)
	-- Neon inner frame (4 blocks) around the ball's path
	local inX, inTop = L.Width / 2, topY - 0.3
	for _, s in { -1, 1 } do
		Mk.quiet(Mk.neon(m, "Frame", Vector3.new(0.4, inTop - 3, 0.5), CFrame.new(s * (inX - 0.2), 3 + (inTop - 3) / 2, 0), color))
	end
	Mk.quiet(Mk.neon(m, "Frame", Vector3.new(L.Width, 0.4, 0.5), CFrame.new(0, inTop - 0.2, 0), color))
	local mv = mult or GATE_MULT[math.clamp(i, 1, #GATE_MULT)]
	local s = tostring(mv)
	local text = string.format(Content.Signs.Gate, s)
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = Mk.surface(beam, face, { text }, { color })
		gui.Name = if face == Enum.NormalId.Front then "Gui" else "GuiBack"
	end
	m:SetAttribute("Gate", i)
	m:SetAttribute("Mult", mv)
	local primary = first :: BasePart
	Mk.pivotAt(m, primary, CFrame.new())
	return Mk.finish(m, primary, opts)
end

return Factory
