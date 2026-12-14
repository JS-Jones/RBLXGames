--!strict
--[[
	Models/Nest: the Start and Goal nests (owner: world-builder). style.md "Nest dome".

	Nest.build(kind: "Start" | "Goal", opts?): Model     anchored; pivot = dome centre on the ground (y 0); the OPEN
		side (gate / arch) faces local -Z (the World turns the Goal 180 deg so its arch faces the incoming flock).
		Children: "Dome" (BrainMagenta ForceField ellipsoid 44 x 36 x 44, Transparency 0.35, centred at y 0), "Rim"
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
	local dome = Util.ellipsoid(m, "Dome", N.DomeSize, CFrame.new(), N.Dome, N.DomeMaterial)
	dome.Transparency = N.DomeTransparency
	noShadow(dome)
	-- the straw bowl, twigs and two eggs (cosy, readable from the lobby)
	add(m, "Bowl", "Cylinder", Vector3.new(1.6, 16, 16), Util.vcyl(0, 2.1, 4), N.Bowl)
	for i = 1, 10 do
		local a = (i - 1) / 10 * math.pi * 2
		local pos = Vector3.new(math.cos(a) * 7.6, 2.6, 4 + math.sin(a) * 7.6)
		add(m, "Twig", "Wedge", Vector3.new(1.2, 1.6, 4.2), CFrame.lookAt(pos, Vector3.new(0, 2.6, 4)) * CFrame.Angles(0, math.pi / 2, 0), N.Twigs)
	end
	Util.ellipsoid(m, "Egg", Vector3.new(1.8, 2.4, 1.8), CFrame.new(-1.2, 3.8, 4.4), N.Eggs)
	Util.ellipsoid(m, "Egg", Vector3.new(1.8, 2.4, 1.8), CFrame.new(1.1, 3.7, 3.2), N.Eggs)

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
		add(arch, "LegL", "Block", Vector3.new(2.4, 26, 2.4), CFrame.new(-13, 13, -23.5), ac)
		add(arch, "LegR", "Block", Vector3.new(2.4, 26, 2.4), CFrame.new(13, 13, -23.5), ac)
		local top = add(arch, "Top", "Block", Vector3.new(30, 5, 2.4), CFrame.new(0, 27.5, -23.5), ac)
		arch.PrimaryPart = top
		-- "GOAL" faces the incoming flock (local -Z) and the lobby side
		Util.text(top, Enum.NormalId.Front, N.GoalArch.Text, N.GoalArch.TextColor, { name = "GoalFront", stroke = false })
		Util.text(top, Enum.NormalId.Back, N.GoalArch.Text, N.GoalArch.TextColor, { name = "GoalBack", stroke = false })
		local sub = add(arch, "SubSign", "Block", Vector3.new(16, 3.2, 0.4), CFrame.new(0, 23.2, -23.5), C.Panel)
		Util.text(sub, Enum.NormalId.Front, Content.Signs.GoalNest, N.GoalArch.Color, { name = "Sign" })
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
