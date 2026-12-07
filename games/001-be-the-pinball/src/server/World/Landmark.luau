--!strict
--[[
	World/Landmark: "the Old Bones", a colossal fossil Rex skeleton sprawled over the north ridge of the far valley
	(owner: environment-artist). It's the skyline landmark for the intro swoop, the hub drift and the store shots:
	a long arched spine with tall dorsal spikes, a ribcage that the moon peeks through, and a huge open-jawed skull
	turned toward the table. Pure scenery: Bone shades tinted a little toward Mist so it frames but never competes
	with the fossils you play on, and nothing glows (style.md Neon discipline). About 80 parts.

	Landmark.Build(world: Model): Model
]]

local Util = require(script.Parent.Util)

local Theme = Util.Theme
local C = Theme.Colors
local M = Theme.Materials

local Landmark = {}

local HAZE = 0.22
local BONE = C.Bone:Lerp(C.Mist, HAZE)
local SHADE = C.BoneShade:Lerp(C.Mist, HAZE)
local DARK = C.BoneDark:Lerp(C.Mist, HAZE)

-- A block from a to b (local space of `frame`), square cross-section w.
local function beam(parent: Instance, frame: CFrame, name: string, a: Vector3, b: Vector3, w: number, color: Color3): Part
	local mid = (a + b) / 2
	local dir = b - a
	local up = if math.abs(dir.Unit.Y) > 0.95 then Vector3.new(0, 0, 1) else Vector3.new(0, 1, 0)
	return Util.part(parent, {
		Name = name,
		Size = Vector3.new(w, w, dir.Magnitude + w * 0.5),
		CFrame = frame * CFrame.lookAt(mid, b, up),
		Color = color,
		Material = M.Bone,
		CastShadow = false,
	})
end

local function block(parent: Instance, frame: CFrame, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
	return Util.part(parent, {
		Name = name,
		Size = size,
		CFrame = frame * cf,
		Color = color,
		Material = material or M.Bone,
		CastShadow = false,
	})
end

-- Quadratic Bezier through the spine's control points.
local function bez(p0: Vector3, p1: Vector3, p2: Vector3, t: number): Vector3
	local u = 1 - t
	return p0 * (u * u) + p1 * (2 * u * t) + p2 * (t * t)
end

function Landmark.Build(world: Model): Model
	local m = Instance.new("Model")
	m.Name = "OldBones"
	m.Parent = world

	-- Local frame: +X runs tail -> head along the ridge, +Y up, +Z toward the valley (the table side).
	-- The ridge top of the first far ring sits at about world y 100-150 here.
	local frame = CFrame.new(-60, 0, -455) * CFrame.Angles(0, math.rad(-8), 0)

	-- The spine: tail on the ridge at the left, arching over the hips and the back, the neck dipping to the skull.
	local tail0, tail1 = Vector3.new(-230, 112, 0), Vector3.new(-150, 205, 0)
	local back1, back2 = Vector3.new(-10, 236, 0), Vector3.new(95, 175, 6)
	local pts: { Vector3 } = {}
	for i = 0, 9 do
		table.insert(pts, bez(tail0, Vector3.new(-200, 150, 0), tail1, i / 9))
	end
	for i = 1, 9 do
		table.insert(pts, bez(tail1, Vector3.new(-90, 250, 0), back1, i / 9))
	end
	for i = 1, 7 do
		table.insert(pts, bez(back1, Vector3.new(60, 230, 2), back2, i / 7))
	end

	for i, p in pts do
		local t = i / #pts
		local size = 6 + 10 * math.sin(math.min(t * 1.25, 1) * math.pi * 0.5)
		local nxt = pts[math.min(i + 1, #pts)]
		local prv = pts[math.max(i - 1, 1)]
		local dir = (nxt - prv).Unit
		local cf = CFrame.lookAt(p, p + dir)
		block(m, frame, "Vertebra", Vector3.new(size * 1.1, size, size * 0.7), cf, if i % 2 == 0 then BONE else SHADE)
		-- dorsal spikes, tallest over the hips and the back
		if i % 2 == 1 and i < #pts - 2 then
			local spike = size * 1.3
			beam(m, frame, "Spike", p, p + Vector3.new(-spike * 0.25, spike, 0), size * 0.32, SHADE)
		end
	end

	-- The ribcage: 6 pairs hanging from the back, curving out and down into the rock
	for r = 1, 6 do
		local idx = 10 + r + (if r > 3 then 1 else 0)
		local top = pts[idx]
		local len = 70 - math.abs(r - 3.5) * 9
		for _, s in { -1, 1 } do
			local mid = top + Vector3.new(-6, -len * 0.4, s * len * 0.55)
			local foot = top + Vector3.new(-14, -len * 1.05, s * len * 0.45)
			beam(m, frame, "Rib", top, mid, 5, BONE)
			beam(m, frame, "Rib", mid, foot, 4.2, SHADE)
		end
	end

	-- The hips and two thigh bones planted in the ridge
	local hip = pts[10]
	block(m, frame, "Hip", Vector3.new(38, 22, 10), CFrame.new(hip + Vector3.new(0, -8, 0)) * CFrame.Angles(0, 0, math.rad(-12)), SHADE)
	for _, s in { -1, 1 } do
		local knee = hip + Vector3.new(26, -70, s * 26)
		beam(m, frame, "Femur", hip + Vector3.new(4, -14, s * 6), knee, 9, BONE)
		beam(m, frame, "Shin", knee, knee + Vector3.new(-18, -40, s * 4), 7, SHADE)
	end

	-- The skull: huge, jaws open, turned toward the table, resting on the ridge
	local neck = pts[#pts]
	local skull = CFrame.new(neck + Vector3.new(34, -10, 10)) * CFrame.Angles(0, math.rad(-28), 0) * CFrame.Angles(0, 0, math.rad(-8))
	block(m, frame, "Cranium", Vector3.new(44, 30, 34), skull, BONE)
	block(m, frame, "Brow", Vector3.new(16, 5, 36), skull * CFrame.new(6, 14, 0), DARK)
	block(m, frame, "Snout", Vector3.new(46, 18, 26), skull * CFrame.new(38, 2, 0) * CFrame.Angles(0, 0, math.rad(-6)), BONE)
	block(m, frame, "Nose", Vector3.new(10, 8, 20), skull * CFrame.new(58, 9, 0), SHADE)
	local jaw = skull * CFrame.new(-8, -12, 0) * CFrame.Angles(0, 0, math.rad(-24))
	block(m, frame, "Jaw", Vector3.new(80, 8, 24), jaw * CFrame.new(40, -4, 0), SHADE)
	for _, s in { -1, 1 } do
		block(m, frame, "EyeSocket", Vector3.new(11, 10, 2), skull * CFrame.new(6, 4, s * 17), C.Bark, M.Stone)
		-- the Rex is still in there: red eyes glow in the sockets (round-1 F02). Sized up from 1.6 so they read at
		-- 500+ studs; still well inside the 11 x 10 socket.
		local eye = Util.part(m, {
			Name = "RexEye",
			Shape = "Ball",
			Size = Vector3.one * 4.5,
			CFrame = frame * skull * CFrame.new(6, 4, s * 17.6),
			Color = C.RexEye,
			Material = M.Glow,
			CastShadow = false,
		})
		local light = Instance.new("PointLight")
		light.Color = C.RexEye
		light.Brightness = 1
		light.Range = 14
		light.Parent = eye
		block(m, frame, "Cheek", Vector3.new(26, 8, 3), skull * CFrame.new(16, -8, s * 16), DARK)
	end
	for k = 1, 6 do
		local x = 22 + k * 6.5
		block(m, frame, "Tooth", Vector3.new(3, 8, 3), skull * CFrame.new(x, -9.5, 9) * CFrame.Angles(0, 0, math.rad(-6)), BONE)
		block(m, frame, "Tooth", Vector3.new(3, 8, 3), skull * CFrame.new(x, -9.5, -9) * CFrame.Angles(0, 0, math.rad(-6)), BONE)
		block(m, frame, "Tooth", Vector3.new(3, 7, 3), jaw * CFrame.new(10 + k * 9, 3, (if k % 2 == 0 then 8 else -8)), BONE)
	end

	-- A small arm reaching forward (the Rex's famous little arms), cheap and readable
	local chest = pts[20]
	for _, s in { -1, 1 } do
		local elbow = chest + Vector3.new(18, -32, s * 18)
		beam(m, frame, "Arm", chest + Vector3.new(4, -14, s * 10), elbow, 4, SHADE)
		beam(m, frame, "Arm", elbow, elbow + Vector3.new(12, 4, 0), 3, BONE)
	end

	-- The rock it sprawls over: a few big boulders so the bones sit IN the ridge, never float
	local rng = Random.new(77)
	for k = 1, 7 do
		local x = -240 + k * 52
		local w = rng:NextNumber(50, 80)
		local h = rng:NextNumber(110, 140)
		block(
			m,
			frame,
			"BoneRock",
			Vector3.new(w, h, rng:NextNumber(60, 90)),
			CFrame.new(x, h / 2 - 6, rng:NextNumber(-8, 8)) * CFrame.Angles(0, math.rad(rng:NextNumber(-10, 10)), 0),
			if k % 2 == 0 then C.Stone else C.StoneDark,
			M.Stone
		)
	end

	return m
end

return Landmark
