--!strict
--[[
	Models/Town: town pieces (owner: world-builder; style.md "Towns, market, Post Board", "Shapes and silhouette").
	Every builder: pivot = base centre at y 0, front = -Z; unanchored + welded by default (opts.anchored = true anchors).

	Town.house(town, seed, opts?): Model   <= 7 parts: Cream body, 2 roof Wedges in the town colour (0.6 overhang),
		Bark door, 2 Window insets, a chimney. Sizes 16-26 wide from the seed. Attribute "Size" (Vector3 footprint+height).
		opts.size: Vector3? forces the body size (recipient buildings); opts.windows: false = no windows (recipient
		buildings place their own spot)
	Town.bell(opts?): Model                <= 6 parts: 2 Bark posts, crossbeam, brass bell ("Bell" part at (0, 11, 0)),
		Attachment "Beacon" on the crossbeam top (the Big Order beacon Beam starts here)
	Town.safeRing(town, r, groundY?, opts?): Model   12 Bark poles on a circle of radius r (pivot = the centre) with
		town-colour / Cream bunting Beams between pole tops. groundY(x, z) (world space, for the pole feet) is optional;
		the model is built in WORLD space when groundY is given (pass opts.center).
	Town.impostor(town, landmark: CFrame?, opts?): Model   <= 10 parts, Persistent: a ground disc in the town colour
		(r 150) + the landmark silhouette at `landmark` (relative to the pivot), inset 0.4 inside the real landmark.
	Town.Roof(town): Color3, Town.Trim(town): Color3
]]

local Theme = require(script.Parent.Parent.Theme)
local Util = require(script.Parent.Util)

local Town = {}

local C = Theme.Colors
local M = Theme.Materials
local rad = math.rad

local function T(town: string): any
	return (Theme.Towns :: any)[town] or Theme.Towns.Crumbsby
end
function Town.Roof(town: string): Color3
	return T(town).Roof
end
function Town.Trim(town: string): Color3
	return T(town).Trim
end

-- a gable roof of 2 wedges over a body (w x d) whose top is at y; ridge along Z
function Town.gable(m: Model, w: number, d: number, y: number, rh: number, color: Color3, cf: CFrame?)
	local base = cf or CFrame.new()
	local half = w / 2 + 0.6
	Util.add(m, "RoofL", "Wedge", Vector3.new(d + 1.2, rh, half), base * CFrame.new(-half / 2, y + rh / 2, 0) * CFrame.Angles(0, rad(90), 0), color)
	Util.add(m, "RoofR", "Wedge", Vector3.new(d + 1.2, rh, half), base * CFrame.new(half / 2, y + rh / 2, 0) * CFrame.Angles(0, rad(-90), 0), color)
end

function Town.house(town: string, seed: number, opts: { [string]: any }?): Model
	local o = opts or {}
	local t = T(town)
	local rng = Random.new(seed)
	local size: Vector3 = o.size or Vector3.new(16 + rng:NextInteger(0, 10), 10 + rng:NextInteger(0, 6), 14 + rng:NextInteger(0, 8))
	local w, h, d = size.X, size.Y, size.Z
	local m = Instance.new("Model")
	m.Name = "House"
	local body = Util.add(m, "Body", "Block", size, CFrame.new(0, h / 2, 0), t.Wall)
	local rh = math.max(6, w * 0.42)
	Town.gable(m, w, d, h, rh, t.Roof)
	Util.add(m, "Door", "Block", Vector3.new(3.6, 6.4, 0.5), CFrame.new(if o.windows == false then -w / 4 else 0, 3.2, -d / 2 - 0.15), t.Door, M.Wood)
	if o.windows ~= false then
		for _, s in { -1, 1 } do
			Util.add(m, "Window", "Block", Vector3.new(3.2, 3.2, 0.5), CFrame.new(s * w / 4 + s * 0.6, h * 0.62, -d / 2 - 0.15), t.Window)
		end
	end
	local side = if rng:NextNumber() < 0.5 then -1 else 1
	Util.add(m, "Chimney", "Block", Vector3.new(2.6, rh * 0.8 + 2, 2.6), CFrame.new(side * w / 4, h + rh * 0.45 + 1, d / 5), t.Trim)
	m:SetAttribute("Size", Vector3.new(w, h + rh, d))
	return Util.finish(m, body, { anchored = o.anchored, scale = o.scale, cframe = o.cframe })
end

function Town.bell(opts: { [string]: any }?): Model
	local o = opts or {}
	local m = Instance.new("Model")
	m.Name = "BellFrame"
	local postA = Util.add(m, "PostL", "Block", Vector3.new(1.4, 14, 1.4), CFrame.new(-3.6, 7, 0), C.Bark, M.Wood)
	Util.add(m, "PostR", "Block", Vector3.new(1.4, 14, 1.4), CFrame.new(3.6, 7, 0), C.Bark, M.Wood)
	local beam = Util.add(m, "Beam", "Block", Vector3.new(9.2, 1.4, 1.8), CFrame.new(0, 14.2, 0), C.Bark, M.Wood)
	local bell = Util.add(m, "Bell", "Cylinder", Vector3.new(3.6, 4.2, 4.2), Util.vcyl(0, 11, 0), Theme.Mail.Bell, M.Brass)
	Util.add(m, "BellTop", "Ball", Vector3.one * 2.8, CFrame.new(0, 13, 0), Theme.Mail.Bell, M.Brass)
	Util.add(m, "Lip", "Cylinder", Vector3.new(0.5, 5.2, 5.2), Util.vcyl(0, 9.2, 0), Theme.Mail.Bell, M.Brass)
	local a = Instance.new("Attachment")
	a.Name = "Beacon"
	a.Parent = beam
	a.Position = Vector3.new(0, 0.7, 0)
	bell:SetAttribute("Role", "Bell")
	return Util.finish(m, postA, { anchored = o.anchored, scale = o.scale, cframe = o.cframe })
end

function Town.safeRing(town: string, r: number, groundY: ((number, number) -> number)?, opts: { [string]: any }?): Model
	local o = opts or {}
	local t = T(town)
	local center: Vector3 = o.center or Vector3.zero
	local m = Instance.new("Model")
	m.Name = "SafeRing"
	local poles: { BasePart } = {}
	for i = 0, 11 do
		local a = rad(i * 30 + 15)
		local x, z = center.X + math.sin(a) * r, center.Z + math.cos(a) * r
		local gy = if groundY then groundY(x, z) else center.Y
		local p = Util.add(m, "Pole", "Cylinder", Vector3.new(30, 1.6, 1.6), Util.vcyl(x, gy + 15, z), C.Bark, M.Wood)
		Util.add(p, "Cap", "Ball", Vector3.one * 2.4, CFrame.new(x, gy + 30.5, z), t.Roof)
		table.insert(poles, p)
	end
	for i, p in poles do
		local q = poles[i % #poles + 1]
		local a0 = Instance.new("Attachment")
		a0.Name = "BuntingA"
		a0.Parent = p
		a0.WorldPosition = p.Position + Vector3.new(0, 14, 0)
		local a1 = Instance.new("Attachment")
		a1.Name = "BuntingB"
		a1.Parent = q
		a1.WorldPosition = q.Position + Vector3.new(0, 14, 0)
		local b = Instance.new("Beam")
		b.Name = "Bunting"
		b.Attachment0 = a0
		b.Attachment1 = a1
		local kp = {}
		for k = 0, 9 do
			local col = if k % 2 == 0 then t.Bunting[1] else t.Bunting[2]
			table.insert(kp, ColorSequenceKeypoint.new(k / 10, col))
			table.insert(kp, ColorSequenceKeypoint.new(math.min(1, (k + 1) / 10 - 0.001), col))
		end
		kp[#kp] = ColorSequenceKeypoint.new(1, kp[#kp].Value)
		b.Color = ColorSequence.new(kp)
		b.Width0 = 3
		b.Width1 = 3
		b.CurveSize0 = -6
		b.CurveSize1 = 6
		b.FaceCamera = true
		b.LightInfluence = 0.6
		b.Segments = 12
		b.Parent = p
	end
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and d.Parent ~= m then
			d.Parent = m
		end
	end
	local root = poles[1]
	m.PrimaryPart = root
	m.WorldPivot = CFrame.new(center)
	if not o.anchored then
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") and d ~= root then
				local w = Instance.new("WeldConstraint")
				w.Part0 = root
				w.Part1 = d
				w.Parent = d
				d.Anchored = false
			end
		end
		root.Anchored = false
	end
	return m
end

-- 4 corner wedges: a pyramid roof of base s x s and height h, base centre at cf
function Town.pyramid(m: Model, s: number, h: number, cf: CFrame, color: Color3, name: string?)
	for k = 0, 3 do
		Util.add(m, name or "Pyramid", "Corner", Vector3.new(s / 2, h, s / 2), cf * CFrame.Angles(0, rad(90 * k), 0) * CFrame.new(-s / 4, h / 2, s / 4), color)
	end
end

local SILHOUETTE: { [string]: (m: Model, cf: CFrame, t: any) -> () } = {
	ClockTower = function(m, cf, t)
		Util.add(m, "Shaft", "Block", Vector3.new(25.2, 63.2, 25.2), cf * CFrame.new(0, 32, 0), t.Wall)
		Util.add(m, "Clock", "Block", Vector3.new(29.2, 23.2, 29.2), cf * CFrame.new(0, 76, 0), t.Wall)
		Util.add(m, "Belfry", "Block", Vector3.new(23.2, 7.2, 23.2), cf * CFrame.new(0, 94, 0), t.Trim)
		Town.pyramid(m, 27, 19.4, cf * CFrame.new(0, 98.3, 0), t.Roof, "Roof")
	end,
	Windmill = function(m, cf, t)
		Util.add(m, "Tower", "Cylinder", Vector3.new(64, 27, 27), cf * CFrame.new(0, 32, 0) * CFrame.Angles(0, 0, rad(90)), t.Wall)
		Util.add(m, "Cap", "Ball", Vector3.one * 26, cf * CFrame.new(0, 64, 0), t.Roof)
		Util.add(m, "SailA", "Block", Vector3.new(68, 7, 1), cf * CFrame.new(0, 64, -15) * CFrame.Angles(0, 0, rad(45)), Theme.Landmarks.Windmill.Sails)
		Util.add(m, "SailB", "Block", Vector3.new(68, 7, 1), cf * CFrame.new(0, 64, -15) * CFrame.Angles(0, 0, rad(-45)), Theme.Landmarks.Windmill.Sails)
	end,
	Lighthouse = function(m, cf, t)
		local L = Theme.Landmarks.Lighthouse
		for i = 0, 3 do
			Util.add(m, "Band", "Cylinder", Vector3.new(19.5, 21 - i, 21 - i), cf * CFrame.new(0, 10 + i * 20, 0) * CFrame.Angles(0, 0, rad(90)), L.Bands[i % 2 + 1])
		end
		Util.add(m, "Lamp", "Cylinder", Vector3.new(9, 13, 13), cf * CFrame.new(0, 85, 0) * CFrame.Angles(0, 0, rad(90)), L.Lamp, M.Neon)
		Util.add(m, "Cap", "Ball", Vector3.one * 14, cf * CFrame.new(0, 91, 0), t.Roof)
	end,
	Teapot = function(m, cf, _t)
		local P = Theme.Landmarks.Teapot
		Util.add(m, "Body", "Ball", Vector3.one * 58, cf * CFrame.new(0, 29, 0), P.Body)
		Util.add(m, "Lid", "Cylinder", Vector3.new(8, 30, 30), cf * CFrame.new(0, 60, 0) * CFrame.Angles(0, 0, rad(90)), P.Lid)
		Util.add(m, "Knob", "Ball", Vector3.one * 9, cf * CFrame.new(0, 67, 0), P.Body)
		Util.add(m, "Spout", "Cylinder", Vector3.new(34, 9, 9), cf * CFrame.new(-34, 36, 0) * CFrame.Angles(0, 0, rad(-40)), P.Spout)
		Util.add(m, "Handle", "Block", Vector3.new(6, 30, 6), cf * CFrame.new(32, 32, 0), P.Body)
	end,
	CheeseMountain = function() end, -- the mountain itself is Persistent terrain
}

function Town.impostor(town: string, landmark: CFrame?, opts: { [string]: any }?): Model
	local o = opts or {}
	local t = T(town)
	local m = Instance.new("Model")
	m.Name = town
	local disc = Util.add(m, "Disc", "Cylinder", Vector3.new(0.3, 300, 300), Util.vcyl(0, 0.1, 0), t.Roof)
	local fn = SILHOUETTE[t.Landmark]
	if fn then
		fn(m, landmark or CFrame.new(), t)
	end
	return Util.finish(m, disc, { anchored = o.anchored, cframe = o.cframe })
end

return Town
