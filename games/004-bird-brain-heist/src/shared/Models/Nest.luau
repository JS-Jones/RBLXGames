--!strict
--[[
	Models/Nest: the Start and Goal nests (owner: world-builder). style.md "Nest dome".

	Nest.build(kind: "Start" | "Goal", opts?): Model     anchored; pivot = dome centre on the ground (y 0); the OPEN
		side (gate / arch) faces local -Z (the World turns the Goal 180 deg so its arch faces the incoming flock).
		Children: "Dome" (BrainMagenta ForceField Ball 44, Transparency 0.35, centred at y 0), "Rim"
		(Neon ring), "Pad", "Bowl" + twigs + eggs; Start: Model "Gate" (ForceField wall + Neon "TopBar", at local
		z -14, 28 wide x 12 tall; CanCollide false: the server seal is the rule, the client drops it on GateOpen) and
		a "START" sign facing the waiting flock; Goal: Model "Arch" (3 LoafGold Blocks, "GOAL" on both faces, the
		sub-sign from Content) and a LoafGold Neon "FinishRing" on the ground.
		Nothing here collides or blocks queries (the dome is visual; shots vs domes are math spheres).
	Nest.Radius = 22
]]

local Theme = require(script.Parent.Parent.Theme)
local Content = require(script.Parent.Parent.Content)
local Util = require(script.Parent.Util)

local Nest = {}
Nest.Radius = 22

local N = Theme.Nest
local C = Theme.Colors
local M = Theme.Materials

local function noShadow(p: BasePart)
	p.CastShadow = false
end

function Nest.build(kind: string, opts: { cframe: CFrame? }?): Model
	local m = Instance.new("Model")
	m.Name = kind .. "Nest"
	local add = Util.add
	add(m, "Pad", "Cylinder", Vector3.new(1.4, 42, 42), Util.vcyl(0, 0.7, 0), N.Pad, M.Concrete)
	local rim = add(m, "Rim", "Cylinder", Vector3.new(1.2, 45, 45), Util.vcyl(0, 0.6, 0), N.Rim, M.Neon)
	noShadow(rim)
	-- a true half-sphere: a Ball d 44 centred on the ground (the ground hides the lower half)
	local dome = add(m, "Dome", "Ball", Vector3.one * Nest.Radius * 2, CFrame.new(), N.Dome, N.DomeMaterial)
	dome.Transparency = N.DomeTransparency
	noShadow(dome)
	-- an inner glow shell (softer, reads as a glowing bubble at any range) and a ring of Neon rim lights
	local glow = add(m, "DomeGlow", "Ball", Vector3.one * (Nest.Radius * 2 - 1), CFrame.new(), N.Dome, M.Neon)
	glow.Transparency = 0.82
	noShadow(glow)
	for i = 1, 16 do
		local a = (i - 1) / 16 * math.pi * 2
		noShadow(add(m, "RimLight", "Ball", Vector3.one * 2.2, CFrame.new(math.cos(a) * 22.4, 0.7, math.sin(a) * 22.4), N.Rim, M.Neon))
	end
	-- landing pad markings: a Stencil ring on the pad
	add(m, "PadRing", "Cylinder", Vector3.new(1.46, 30, 30), Util.vcyl(0, 0.7, 0), C.Stencil, M.Concrete)
	add(m, "PadInner", "Cylinder", Vector3.new(1.5, 28, 28), Util.vcyl(0, 0.7, 0), N.Pad, M.Concrete)
	-- the straw bowl, twigs and two eggs (cosy, readable from the lobby)
	add(m, "Bowl", "Cylinder", Vector3.new(1.6, 16, 16), Util.vcyl(0, 2.1, 4), N.Bowl)
	for i = 1, 10 do
		local a = (i - 1) / 10 * math.pi * 2
		local pos = Vector3.new(math.cos(a) * 7.6, 2.6, 4 + math.sin(a) * 7.6)
		add(m, "Twig", "Wedge", Vector3.new(1.2, 1.6, 4.2), CFrame.lookAt(pos, Vector3.new(0, 2.6, 4)) * CFrame.Angles(0, math.pi / 2, 0), N.Twigs)
	end
	add(m, "Egg", "Ball", Vector3.one * 2, CFrame.new(-1.2, 3.6, 4.4), N.Eggs)
	add(m, "Egg", "Ball", Vector3.one * 2, CFrame.new(1.1, 3.5, 3.2), N.Eggs)

	if kind == "Start" then
		local gate = Instance.new("Model")
		gate.Name = "Gate"
		gate.Parent = m
		local g = N.Gate
		local wall = add(gate, "Wall", "Block", Vector3.new(28, 12, 0.6), CFrame.new(0, 7.4, -14), g.Color, g.Material)
		wall.Transparency = g.Transparency
		noShadow(wall)
		local bar = add(gate, "TopBar", "Block", Vector3.new(28.6, 0.8, 0.8), CFrame.new(0, 13.8, -14), g.TopBar, M.Neon)
		noShadow(bar)
		gate.PrimaryPart = wall
		-- START sign on the gate, facing the waiting flock (+Z), plus "START" over the wall for the lobby view
		local board = add(m, "StartSign", "Block", Vector3.new(14, 3.6, 0.4), CFrame.new(0, 10.6, -13.4) * CFrame.Angles(0, math.pi, 0), C.Panel)
		Util.text(board, Enum.NormalId.Front, Content.Signs.StartNest, N.StartSign.Color, { name = "Sign" })
	else
		local arch = Instance.new("Model")
		arch.Name = "Arch"
		arch.Parent = m
		local ac = N.GoalArch.Color
		-- wide and tall so it reads past the tower from the Start (legs at +-21, beam top y 38)
		add(arch, "LegL", "Block", Vector3.new(3, 34, 3), CFrame.new(-21, 17, -24), ac)
		add(arch, "LegR", "Block", Vector3.new(3, 34, 3), CFrame.new(21, 17, -24), ac)
		local top = add(arch, "Top", "Block", Vector3.new(48, 6, 3), CFrame.new(0, 35, -24), ac)
		arch.PrimaryPart = top
		-- "GOAL" faces the incoming flock (local -Z) and the lobby side
		Util.text(top, Enum.NormalId.Front, N.GoalArch.Text, N.GoalArch.TextColor, { name = "GoalFront", stroke = false })
		Util.text(top, Enum.NormalId.Back, N.GoalArch.Text, N.GoalArch.TextColor, { name = "GoalBack", stroke = false })
		local sub = add(arch, "SubSign", "Block", Vector3.new(18, 3.4, 0.4), CFrame.new(0, 30.2, -24), C.Panel)
		Util.text(sub, Enum.NormalId.Front, Content.Signs.GoalNest, N.GoalArch.Color, { name = "Sign" })
		-- twin Goal beacons beside the arch: gold Neon balls on 52-stud masts, seen past the tower from anywhere
		for _, x in { -34, 34 } do
			add(arch, "BeaconMast", "Cylinder", Vector3.new(52, 1.6, 1.6), Util.vcyl(x, 26, -20), C.Stencil, M.Metal)
			local b = add(arch, "Beacon", "Ball", Vector3.one * 7, CFrame.new(x, 54, -20), ac, M.Neon)
			noShadow(b)
			local pl = Instance.new("PointLight")
			pl.Color = ac
			pl.Range = 30
			pl.Brightness = 2
			pl.Parent = b
			local flag = add(arch, "BeaconFlag", "Block", Vector3.new(9, 5, 0.3), CFrame.new(x + math.sign(x) * 5.3, 46, -20), ac)
			Util.text(flag, Enum.NormalId.Front, N.GoalArch.Text, N.GoalArch.TextColor, { name = "FlagF", stroke = false })
			Util.text(flag, Enum.NormalId.Back, N.GoalArch.Text, N.GoalArch.TextColor, { name = "FlagB", stroke = false })
		end
		local ring = add(m, "FinishRing", "Cylinder", Vector3.new(0.4, 48, 48), Util.vcyl(0, 0.2, 0), N.FinishRing, M.Neon)
		noShadow(ring)
	end
	m.PrimaryPart = dome
	dome.PivotOffset = CFrame.new()
	if opts and opts.cframe then
		m:PivotTo(opts.cframe)
	end
	return m
end

return Nest
