--!strict
--[[
	Models/Cover: line-of-sight breakers (owner: world-builder). style.md model list; all <= 26 tall, anchored,
	pivot = base centre (y 0), front = local -Z. Solid parts have CanCollide + CanQuery (the World parents every cover
	model under World.Solid, so shots stop on them). Hardware stands on a Tarmac "Pad" (hue rule: olive never on grass).

	Cover.hangar(): Model        44 W x 22 H x 32 D half-cylinder hut, steel end walls, door, 2 ribs, stencil number
	Cover.sandbags(len?): Model  len (16-24) x ~5 H x 4: three rolled Sand bags (2 bottom, 1 top)
	Cover.crates(seed?): Model   a seeded stack of 3-4 ArmyOlive crates (<= 14 tall), OliveDark bands, a stencil star
	Cover.jeep(): Model          8 W x 6 H x 13 L, star on the hood, spare wheel
	Cover.waterTower(): Model    14 W x 26 H, 4 legs, 2 braces, tank, squashed roof, stencil band
	Cover.radar(): Model         20 W x ~22 H; the dish assembly ("Dish", "Rim", "Horn", "HornTip") is unanchored on a
	                             motor HingeConstraint (10 deg/s, server physics; no script). Dish parts CanCollide
	                             false but CanQuery true (shots still stop on them).
	Cover.number(n): string      stencil label helper
]]

local Theme = require(script.Parent.Parent.Theme)
local Util = require(script.Parent.Util)

local C = Theme.Colors
local M = Theme.Materials

local Cover = {}

local add = Util.add
local solid = Util.solid
local rad = math.rad

local function pad(m: Model, w: number, d: number): BasePart
	return solid(add(m, "Pad", "Block", Vector3.new(w, 0.4, d), CFrame.new(0, 0.2, 0), C.Tarmac, M.Concrete))
end

local function finish(m: Model, primary: BasePart): Model
	m.PrimaryPart = primary
	primary.PivotOffset = primary.CFrame:Inverse()
	return m
end

function Cover.number(n: number): string
	return string.format("%02d", n)
end

function Cover.hangar(label: string?): Model
	local m = Instance.new("Model")
	m.Name = "Hangar"
	local p = pad(m, 50, 38)
	-- roof: a 44-d cylinder along Z, half below the ground
	solid(add(m, "Roof", "Cylinder", Vector3.new(30, 44, 44), Util.zcyl(0, 0, 0), C.ArmyOlive))
	for _, z in { -15.4, 15.4 } do
		solid(add(m, "EndWall", "Cylinder", Vector3.new(0.8, 43, 43), Util.zcyl(0, 0, z), C.SteelSlate, M.Metal))
	end
	for _, z in { -6, 6 } do
		add(m, "Rib", "Cylinder", Vector3.new(1, 44.8, 44.8), Util.zcyl(0, 0, z), C.OliveDark)
	end
	local door = solid(add(m, "Door", "Block", Vector3.new(16, 13, 0.6), CFrame.new(0, 6.5, -15.9), C.OliveDark))
	Util.text(door, Enum.NormalId.Front, label or "07", C.Stencil, { name = "Stencil", stroke = false, size = UDim2.fromScale(0.6, 0.6), pos = UDim2.fromScale(0.2, 0.2) })
	return finish(m, p)
end

function Cover.sandbags(len: number?): Model
	local L = len or 20
	local m = Instance.new("Model")
	m.Name = "Sandbags"
	local b1 = solid(add(m, "Bag", "Cylinder", Vector3.new(L, 2.6, 2.6), CFrame.new(0, 1.3, -0.95), C.Sand))
	solid(add(m, "Bag", "Cylinder", Vector3.new(L - 0.6, 2.6, 2.6), CFrame.new(0, 1.3, 0.95), C.Sand))
	solid(add(m, "Bag", "Cylinder", Vector3.new(L - 2.4, 2.5, 2.5), CFrame.new(0, 3.4, 0), C.Sand))
	return finish(m, b1)
end

function Cover.crates(seed: number?): Model
	local rng = Random.new(seed or 1)
	local m = Instance.new("Model")
	m.Name = "Crates"
	local p = pad(m, 18, 12)
	local s = 6
	local xs = { -3.2, 3.2 }
	local tops = {}
	for i, x in xs do
		local h = if rng:NextNumber() < 0.5 then s else s + 1.2
		local c = solid(add(m, "Crate", "Block", Vector3.new(s, h, s), Util.at(x, 0.4 + h / 2, rng:NextNumber(-0.8, 0.8), 0, rng:NextNumber(-6, 6), 0), C.ArmyOlive))
		tops[i] = 0.4 + h
		if i == 1 then
			Util.text(c, Enum.NormalId.Front, "★", C.Stencil, { name = "Stencil", stroke = false, font = Enum.Font.GothamBold })
		end
	end
	add(m, "Band", "Block", Vector3.new(12.6, 0.8, 6.2), CFrame.new(0, 3.2, 0), C.OliveDark)
	local tx = xs[rng:NextInteger(1, 2)] * 0.5
	local top = solid(add(m, "Crate", "Block", Vector3.new(s, s, s), Util.at(tx, math.max(tops[1], tops[2]) + s / 2, 0, 0, rng:NextNumber(-12, 12), 0), C.ArmyOlive))
	Util.text(top, Enum.NormalId.Front, Cover.number(rng:NextInteger(1, 99)), C.Stencil, { name = "Stencil", stroke = false })
	if rng:NextNumber() < 0.6 then
		solid(add(m, "Crate", "Block", Vector3.new(4, 4, 4), Util.at(rng:NextNumber(-7, 7), 2.4, -5, 0, rng:NextNumber(0, 40), 0), C.OliveDark))
	end
	return finish(m, p)
end

function Cover.jeep(): Model
	local m = Instance.new("Model")
	m.Name = "Jeep"
	local p = pad(m, 11, 16)
	solid(add(m, "Body", "Block", Vector3.new(7.6, 2.6, 12.4), CFrame.new(0, 2.9, 0.3), C.ArmyOlive))
	local hood = add(m, "Hood", "Wedge", Vector3.new(7.6, 1.2, 4.6), CFrame.new(0, 4.8, -3.6), C.ArmyOlive)
	Util.text(hood, Enum.NormalId.Top, "★", C.Stencil, { name = "Star", stroke = false, font = Enum.Font.GothamBold })
	add(m, "Windshield", "Block", Vector3.new(7.6, 2.6, 0.3), CFrame.new(0, 5.7, -1.2), C.OliveDark)
	add(m, "RollBar", "Block", Vector3.new(7.6, 0.4, 0.4), CFrame.new(0, 6.6, 3.8), C.OliveDark)
	add(m, "Bumper", "Block", Vector3.new(8.4, 0.8, 0.8), CFrame.new(0, 2.0, -6.2), C.OliveDark)
	for _, x in { -3.9, 3.9 } do
		for _, z in { -4.0, 4.4 } do
			add(m, "Wheel", "Cylinder", Vector3.new(1.4, 3.2, 3.2), CFrame.new(x, 2.0, z), C.Coal)
		end
	end
	add(m, "Spare", "Cylinder", Vector3.new(1.2, 3.0, 3.0), Util.zcyl(0, 3.6, 7.1), C.Coal)
	return finish(m, p)
end

function Cover.waterTower(label: string?): Model
	local m = Instance.new("Model")
	m.Name = "WaterTower"
	local p = pad(m, 16, 16)
	for _, x in { -5, 5 } do
		for _, z in { -5, 5 } do
			solid(add(m, "Leg", "Cylinder", Vector3.new(16.4, 1.2, 1.2), Util.vcyl(x, 8.2, z), C.SteelSlate, M.Metal))
		end
	end
	for _, z in { -5, 5 } do
		add(m, "Brace", "Block", Vector3.new(14, 0.5, 0.5), Util.at(0, 8, z, 0, 0, 35), C.SteelSlate, M.Metal)
	end
	local tank = solid(add(m, "Tank", "Cylinder", Vector3.new(7.4, 13, 13), Util.vcyl(0, 19.7, 0), C.ArmyOlive))
	solid(Util.ellipsoid(m, "Roof", Vector3.new(13, 6, 13), CFrame.new(0, 23.0, 0), C.OliveDark))
	add(m, "Band", "Cylinder", Vector3.new(1.6, 13.3, 13.3), Util.vcyl(0, 19.4, 0), C.Stencil)
	Util.text(tank, Enum.NormalId.Front, label or "W-2", C.Stencil, { name = "StencilF", stroke = false })
	return finish(m, p)
end

function Cover.radar(): Model
	local m = Instance.new("Model")
	m.Name = "Radar"
	local p = pad(m, 14, 14)
	local base = solid(add(m, "Base", "Block", Vector3.new(7, 4, 7), CFrame.new(0, 2.4, 0), C.SteelSlate, M.Metal))
	solid(add(m, "Mast", "Cylinder", Vector3.new(8, 2.4, 2.4), Util.vcyl(0, 8.4, 0), C.SteelSlate, M.Metal))
	local yoke = add(m, "Yoke", "Block", Vector3.new(4.6, 1.4, 3), CFrame.new(0, 12.8, 0), C.SteelSlate, M.Metal)
	-- dish assembly: tilted 30 deg up, facing local -Z; spins on a motor hinge about +Y
	local tilt = CFrame.new(0, 14.2, -0.6) * CFrame.Angles(rad(30), 0, 0)
	local dish = Util.ellipsoid(m, "Dish", Vector3.new(16, 16, 2.6), tilt, C.Stencil, M.Metal)
	local rim = add(m, "Rim", "Cylinder", Vector3.new(0.8, 16.6, 16.6), tilt * CFrame.new(0, 0, -0.2) * CFrame.Angles(0, rad(90), 0), C.SteelSlate, M.Metal)
	local horn = add(m, "Horn", "Cylinder", Vector3.new(5, 0.5, 0.5), tilt * CFrame.new(0, 0, -2.6) * CFrame.Angles(0, rad(90), 0), C.SteelSlate, M.Metal)
	local tip = add(m, "HornTip", "Ball", Vector3.one * 1.2, tilt * CFrame.new(0, 0, -5.1), C.OliveDark)
	for _, part in { dish, rim, horn, tip, yoke } do
		part.CanQuery = true
	end
	for _, part in { dish, rim, horn, tip } do
		local w = Instance.new("WeldConstraint")
		w.Part0 = yoke
		w.Part1 = part
		w.Parent = part
	end
	-- the hinge: base attachment (anchored) <-> yoke attachment (spinning). Axis = attachment X -> point it up.
	local up = CFrame.new(0, 12.1, 0) * CFrame.Angles(0, 0, rad(90))
	local a0 = Instance.new("Attachment")
	a0.Name = "SpinBase"
	a0.Parent = base
	a0.WorldCFrame = up
	local a1 = Instance.new("Attachment")
	a1.Name = "SpinDish"
	a1.Parent = yoke
	a1.WorldCFrame = up
	local hinge = Instance.new("HingeConstraint")
	hinge.Name = "Spin"
	hinge.Attachment0 = a0
	hinge.Attachment1 = a1
	hinge.ActuatorType = Enum.ActuatorType.Motor
	hinge.AngularVelocity = rad(10)
	hinge.MotorMaxTorque = 1e9
	hinge.MotorMaxAcceleration = 10
	hinge.Parent = yoke
	m:SetAttribute("Spins", true) -- the World unanchors Yoke + Dish parts after placing (they stay welded to Yoke)
	return finish(m, p)
end

-- call after the radar is placed and parented in the workspace: frees the dish assembly to spin on its hinge
function Cover.startRadar(m: Model)
	for _, name in { "Yoke", "Dish", "Rim", "Horn", "HornTip" } do
		local part = m:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			part.Anchored = false
			part.Massless = name ~= "Yoke"
		end
	end
end

return Cover
