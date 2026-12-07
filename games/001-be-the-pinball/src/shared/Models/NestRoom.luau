--!strict
--[[
	Models/NestRoom: the hidden Egg Nest room. WORLD-UPRIGHT, pivot at the floor centre (the room's inside floor at y 0;
	the inside is 44 x 26 x 44, so the room centre is 13 above the pivot). 28 parts.

	Attachments (in the Floor part):
	  NestEgg1..3     egg base points on the nest (put Models.Egg() pivots here)
	  CameraAnchor    the fixed Nest camera: front-high corner (+X, +Z), looking at the eggs
	  Entry           where the orb appears, in front of the entry tunnel (orb centre height 4)
	  Exit            in front of the exit arch (orb centre height 4)
	The EggNest and EggNestLore signs are built in (Content.Signs), so World doesn't add them again.
]]

local Theme = require(script.Parent.Parent.Theme)
local Content = require(script.Parent.Parent.Content)
local Util = require(script.Parent.Util)

local P = Theme.Palette
local C = Theme.Colors
local M = Theme.Materials
local add = Util.add
local rad = math.rad

local NestRoom = {}

local function v(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end

local FLIP = CFrame.Angles(0, math.pi, 0)

local function lines(list: { string }): { Util.Line }
	local out: { Util.Line } = {}
	for i, line in list do
		local sig = string.sub(line, 1, 2) == "- "
		table.insert(out, { text = line, color = if sig then C.BoneShade else P.Bone, weight = if sig then 0.7 elseif i == 1 then 1.2 else 1 })
	end
	return out
end

function NestRoom.NestRoom(): Model
	local m = Instance.new("Model")
	m.Name = "NestRoom"
	local floor = add(m, "Floor", "Block", v(48, 2, 48), CFrame.new(0, -1, 0), C.MossDeep)
	add(m, "WallBack", "Block", v(48, 28, 2), CFrame.new(0, 13, -23), C.StoneDark, M.Stone)
	add(m, "WallFront", "Block", v(48, 28, 2), CFrame.new(0, 13, 23), C.StoneDark, M.Stone)
	add(m, "WallLeft", "Block", v(2, 28, 44), CFrame.new(-23, 13, 0), C.StoneDark, M.Stone)
	add(m, "WallRight", "Block", v(2, 28, 44), CFrame.new(23, 13, 0), C.StoneDark, M.Stone)
	add(m, "Roof", "Block", v(48, 2, 48), CFrame.new(0, 27, 0), C.StoneDark, M.Stone)

	-- entry tunnel (matches the Nest Skull's cyan eye tunnels) and the exit arch, both on the back wall
	local frame = add(m, "EntryFrame", "Block", v(8.6, 8.6, 0.6), CFrame.new(-13, 4.6, -21.75), C.Shrink, M.Glow)
	local fl = Instance.new("PointLight")
	fl.Color = C.Shrink
	fl.Range = 12
	fl.Brightness = 1.2
	fl.Shadows = false
	fl.Parent = frame
	add(m, "EntryHole", "Block", v(6.6, 6.6, 0.6), CFrame.new(-13, 4.2, -21.45), C.Tar)
	add(m, "ExitHole", "Block", v(7, 8, 0.6), CFrame.new(13, 4, -21.6), C.Tar)
	add(m, "ExitToothL", "Block", v(1.6, 8.6, 1.4), CFrame.new(8.7, 4.3, -21.4), P.Bone)
	add(m, "ExitToothR", "Block", v(1.6, 8.6, 1.4), CFrame.new(17.3, 4.3, -21.4), P.Bone)

	-- the nest: a bark bowl with a crossed ring of bone sticks
	local nestC = v(0, 0, -4)
	add(m, "Nest", "Cylinder", v(1.5, 16, 16), Util.vcyl(nestC + v(0, 0.75, 0)), P.Bark)
	for i = 1, 8 do
		local a = (i - 1) / 8 * math.pi * 2
		local pos = nestC + v(math.cos(a) * 7, 1.7, math.sin(a) * 7)
		local tangent = v(-math.sin(a), 0, math.cos(a))
		local tilt = if i % 2 == 0 then 14 else -14
		add(m, "Stick" .. i, "Block", v(0.9, 0.9, 7.4), CFrame.lookAt(pos, pos + tangent) * CFrame.Angles(rad(tilt), 0, 0), C.BoneShade)
	end
	local eggs = { v(-3.2, 1.5, -2.2), v(3.2, 1.5, -2.2), v(0, 1.5, -7.4) }
	for i, p in eggs do
		local a = Instance.new("Attachment")
		a.Name = "NestEgg" .. i
		a.CFrame = floor.CFrame:Inverse() * CFrame.new(nestC + p)
		a.Parent = floor
	end

	-- glowing crystal clusters in three corners
	for i, c in { v(-19, 0, -19), v(19, 0, -19), v(-19, 0, 19) } do
		local big = add(m, "Crystal" .. i .. "A", "Block", v(2.2, 7.5, 2.2), CFrame.new(c + v(0, 3.2, 0)) * CFrame.Angles(rad(12), rad(30 * i), rad(-10)), P.Glow, M.Glow)
		add(m, "Crystal" .. i .. "B", "Block", v(1.6, 4.6, 1.6), CFrame.new(c + v(1.6, 1.8, 1.2)) * CFrame.Angles(rad(-20), rad(20 * i), rad(28)), P.Glow, M.Glow)
		local l = Instance.new("PointLight")
		l.Color = P.Glow
		l.Range = 16
		l.Brightness = 1.4
		l.Shadows = false
		l.Parent = big
	end

	-- signs: EggNest over the nest, EggNestLore on the left wall
	local sign = add(m, "SignEggNest", "Block", v(20, 5, 0.6), CFrame.new(0, 14.5, -21.6) * FLIP, P.Bark)
	Util.text(sign, Enum.NormalId.Front, lines(Content.Signs.EggNest), { stroke = P.Bark })
	local lore = add(m, "SignLore", "Block", v(15, 6.5, 0.6), CFrame.new(-21.6, 9, 4) * CFrame.Angles(0, rad(-90), 0), P.Bark)
	Util.text(lore, Enum.NormalId.Front, lines(Content.Signs.EggNestLore), { stroke = P.Bark })

	local cam = Instance.new("Attachment")
	cam.Name = "CameraAnchor"
	cam.CFrame = floor.CFrame:Inverse() * CFrame.lookAt(v(16, 18, 17), nestC + v(0, 2, -1))
	cam.Parent = floor
	local entry = Instance.new("Attachment")
	entry.Name = "Entry"
	entry.CFrame = floor.CFrame:Inverse() * CFrame.lookAt(v(-13, 4, -17), v(-13, 4, -10))
	entry.Parent = floor
	local exit = Instance.new("Attachment")
	exit.Name = "Exit"
	exit.CFrame = floor.CFrame:Inverse() * CFrame.lookAt(v(13, 4, -17), v(13, 4, -24))
	exit.Parent = floor
	return Util.finish(m, floor)
end

return NestRoom
