--!strict
--[[
	Models/Scenery: the valley kit. WORLD-UPRIGHT, pivot at the base centre (y = 0), deterministic per seed.

	CliffChunk(size, seed?)   size = Vector3 (w, h, d) or a number (w; h = 0.6 w, d = 0.7 w). 2-4 Slate strata,
	                          StoneDark -> Stone -> StoneLight cap, each stepped back and turned a little; 1-2 Fern tufts. <= 6
	DeadTree(height, seed?)   a leaning Bark trunk (2 pieces), 3 branches, 2 twigs, 1 Mist moss strip.                     8
	Fern(size)                5 Fern-coloured fronds fanned from one point.                                                  5
	FossilArch(span)          two bone ribs (each 4 chunky segments) under a BoneShade spine; height 0.65 x span; the
	                          rib feet sink 3 studs (half-buried).                                                           9
	Rock(size)                2 rotated Slate blocks, partly sunk.                                                           2
	Moon(diameter?)           a Neon Moonlight Ball + a halo Ball 1.4x at T 0.88. Pivot = the CENTRE. Default 96 studs. 2
	                          Named: Moon (Primary), Halo
	SpawnPad()                a round SpawnLocation "Spawn" (Bone, Neutral, Duration 0, CanCollide true: characters
	                          stand on it), a Neon Glow rim and 4 BoneShade standing stones.                                 6
]]

local Theme = require(script.Parent.Parent.Theme)
local Util = require(script.Parent.Util)

local P = Theme.Palette
local C = Theme.Colors
local M = Theme.Materials
local add = Util.add
local rad = math.rad

local Scenery = {}

local function v(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end

local function beam(model: Instance, name: string, a: Vector3, b: Vector3, w: number, color: Color3, mat: Enum.Material?): BasePart
	local mid = (a + b) / 2
	local dir = b - a
	local up = if math.abs(dir.Unit.Y) > 0.95 then Vector3.new(0, 0, 1) else Vector3.new(0, 1, 0)
	return add(model, name, "Block", v(w, w, dir.Magnitude), CFrame.lookAt(mid, b, up), color, mat)
end

function Scenery.CliffChunk(size: any, seed: number?): Model
	local rng = Random.new(seed or 1)
	local w, h, d
	if typeof(size) == "Vector3" then
		w, h, d = size.X, size.Y, size.Z
	else
		local n = tonumber(size) or 30
		w, h, d = n, n * 0.6, n * 0.7
	end
	local m = Instance.new("Model")
	m.Name = "CliffChunk"
	local layers = if h >= 25 then rng:NextInteger(3, 4) else rng:NextInteger(2, 3)
	local colors = { C.StoneDark, P.Stone, P.Stone, C.StoneLight }
	local y = 0
	local cx, cz = 0, 0
	local first: BasePart? = nil
	local lw, ld = w, d
	for i = 1, layers do
		local lh = h / layers * (if i == layers then 0.8 else 1.07)
		local color = if i == 1 then colors[1] elseif i == layers then colors[4] else colors[2]
		local part = add(m, "Stratum" .. i, "Block", v(lw, lh, ld), CFrame.new(cx, y + lh / 2, cz) * CFrame.Angles(0, rad(rng:NextNumber(-5, 5)), rad(rng:NextNumber(-2, 2))), color, M.Stone)
		first = first or part
		y += lh * 0.95
		local step = rng:NextNumber(2, 6)
		lw = math.max(lw - step * 2, w * 0.35)
		ld = math.max(ld - step * 2, d * 0.35)
		cx += rng:NextNumber(-1.5, 1.5)
		cz += rng:NextNumber(-1.5, 1.5)
	end
	local tufts = math.min(rng:NextInteger(1, 2), 6 - layers)
	for i = 1, tufts do
		local tw = math.clamp(w * 0.12, 2, 6)
		add(m, "Tuft" .. i, "Wedge", v(tw, tw * 0.5, tw), CFrame.new(cx + rng:NextNumber(-lw / 3, lw / 3), y + tw * 0.2, cz + rng:NextNumber(-ld / 3, ld / 3)) * CFrame.Angles(0, rad(rng:NextNumber(0, 360)), 0), C.Fern)
	end
	return Util.finish(m, first :: BasePart)
end

function Scenery.DeadTree(height: number?, seed: number?): Model
	local H = height or 28
	local rng = Random.new(seed or 1)
	local m = Instance.new("Model")
	m.Name = "DeadTree"
	local yaw = rng:NextNumber(0, math.pi * 2)
	local lean = v(math.cos(yaw), 0, math.sin(yaw)) * math.tan(rad(5))
	local base = v(0, -1, 0)
	local mid = base + (v(0, 1, 0) + lean) * H * 0.6
	local top = mid + (v(0, 1, 0) + lean * 2.2) * H * 0.42
	local trunk = beam(m, "Trunk", base, mid, 2.5, P.Bark)
	beam(m, "TrunkTop", mid - (mid - base).Unit * 0.5, top, 1.6, P.Bark)
	local ends = {}
	for i = 1, 3 do
		local t = 0.45 + i * 0.15
		local from = base:Lerp(top, t)
		local a = yaw + rad(120 * i + rng:NextNumber(-30, 30))
		local up = rad(rng:NextNumber(30, 60))
		local len = H * rng:NextNumber(0.22, 0.34)
		local dir = v(math.cos(a) * math.cos(up), math.sin(up), math.sin(a) * math.cos(up))
		local to = from + dir * len
		beam(m, "Branch" .. i, from, to, 0.9, P.Bark)
		table.insert(ends, { from = from, to = to, a = a })
	end
	for i = 1, 2 do
		local e = ends[i]
		local a = e.a + rad(if i == 1 then 40 else -40)
		local to = e.to + v(math.cos(a), 0.8, math.sin(a)) * H * 0.1
		beam(m, "Twig" .. i, e.to, to, 0.45, P.Bark)
	end
	local hang = ends[3].from:Lerp(ends[3].to, 0.6)
	add(m, "Moss", "Block", v(0.3, 4, 0.3), CFrame.new(hang - v(0, 2, 0)), P.Mist)
	return Util.finish(m, trunk)
end

function Scenery.Fern(size: number?): Model
	local s = size or 6
	local m = Instance.new("Model")
	m.Name = "Fern"
	local first: BasePart? = nil
	for i = 1, 5 do
		local a = rad(72 * i + 15)
		local L = s * 0.55
		local dir = v(math.cos(a), 0, math.sin(a))
		local cf = CFrame.lookAt(dir * L * 0.4 + v(0, L * 0.3, 0), dir * L * 0.4 + v(0, L * 0.3, 0) + dir) * CFrame.Angles(rad(35), 0, 0)
		local f = add(m, "Frond" .. i, "Block", v(math.max(s * 0.14, 0.5), 0.3, L), cf, C.Fern)
		first = first or f
	end
	return Util.finish(m, first :: BasePart)
end

function Scenery.FossilArch(span: number?): Model
	local S = span or 40
	local H = S * 0.65
	local m = Instance.new("Model")
	m.Name = "FossilArch"
	local spine = add(m, "Spine", "Block", v(3, 3, S * 0.5), CFrame.new(0, H, 0), C.BoneShade)
	local w = math.max(S * 0.06, 2)
	for i, z in { -S * 0.14, S * 0.14 } do
		for _, sx in { -1, 1 } do
			local foot = v(S / 2 * sx, -3, z)
			local shoulder = v(S * 0.4 * sx, H * 0.62, z)
			local top = v(1.2 * sx, H - 0.5, z)
			local side = if sx < 0 then "L" else "R"
			beam(m, "Rib" .. i .. side .. "Low", foot, shoulder, w, P.Bone)
			beam(m, "Rib" .. i .. side .. "High", shoulder - (shoulder - foot).Unit * w * 0.4, top, w * 0.85, P.Bone)
		end
	end
	return Util.finish(m, spine)
end

function Scenery.Rock(size: number?): Model
	local s = size or 6
	local m = Instance.new("Model")
	m.Name = "Rock"
	local big = add(m, "RockA", "Block", v(s, s * 0.7, s * 0.85), CFrame.new(0, s * 0.25, 0) * CFrame.Angles(rad(8), rad(25), rad(-6)), P.Stone, M.Stone)
	add(m, "RockB", "Block", v(s * 0.6, s * 0.45, s * 0.55), CFrame.new(s * 0.45, s * 0.12, s * 0.3) * CFrame.Angles(rad(-10), rad(-35), rad(12)), C.StoneDark, M.Stone)
	return Util.finish(m, big)
end

function Scenery.Moon(diameter: number?): Model
	local d = diameter or 96
	local m = Instance.new("Model")
	m.Name = "Moon"
	local moon = add(m, "Moon", "Ball", Vector3.one * d, CFrame.new(), P.Moonlight, M.Glow)
	local halo = add(m, "Halo", "Ball", Vector3.one * d * 1.4, CFrame.new(), P.Moonlight, M.Glow)
	halo.Transparency = 0.88
	return Util.finish(m, moon)
end

function Scenery.SpawnPad(): Model
	local m = Instance.new("Model")
	m.Name = "SpawnPad"
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "Spawn"
	spawn.Shape = Enum.PartType.Cylinder
	spawn.Size = v(1, 18, 18)
	spawn.CFrame = Util.vcyl(v(0, 0.5, 0))
	spawn.Color = P.Bone
	spawn.Material = M.Bone
	spawn.TopSurface = Enum.SurfaceType.Smooth
	spawn.BottomSurface = Enum.SurfaceType.Smooth
	spawn.Anchored = true
	spawn.CanCollide = true
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Parent = m
	local rim = add(m, "Rim", "Cylinder", v(0.6, 19.6, 19.6), Util.vcyl(v(0, 0.3, 0)), P.Glow, M.Glow)
	rim.CastShadow = false
	for i = 1, 4 do
		local a = rad(45 + 90 * i)
		local pos = v(math.cos(a) * 11.5, 2.5, math.sin(a) * 11.5)
		add(m, "Stone" .. i, "Block", v(1.8, 5.2, 1.3), CFrame.lookAt(pos, v(0, 2.5, 0)) * CFrame.Angles(rad(-6), 0, rad(4)), C.BoneShade)
	end
	return Util.finish(m, spawn)
end

return Scenery
