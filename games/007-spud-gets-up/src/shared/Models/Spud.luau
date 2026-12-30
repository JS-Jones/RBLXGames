--!strict
--[[
	Models/Spud: the player, a plump potato with a 13-expression face of separate pieces (owner: world-builder).
	Mesh: assets/spud/build.py (MeshIds.Spud). Part fallback (about 45 parts) with the same node names while the mesh
	pack is not loaded.

	FRAME: the RIG frame of the fork simulation (Fork/Tuning.luau): the model's Root sits at the chair's centre of mass
	= the fork pivot; Spud faces -Z (the camera); "L" = Spud's own left = -X. His bottom is at y = -0.65, so the
	model's WorldPivot is (0, -0.65, 0): PivotTo(cf) puts his base on cf. Models.Rig seats him in the chair.

	Spud.build(opts?): Model
		opts { skin: string? (Theme.Spud.Skins key, default "Classic") | Color3, face: string? (default "Bored"),
		       anchored: boolean? (default false), mesh: boolean? (false = force the part fallback),
		       forkAngle: number? (radians, the arms' grip angle in the model frame, default 0) }
		Attributes: Source = "mesh" | "fallback", Skin, Face.
	Spud.setFace(model, expr, opts?)   expr = a key of Theme.Spud.Faces: Bored, Determined, Straining, Slipping,
	                                   Falling, Deadpan, Landing, Cake, Eating, Reading, Worried, Mum, Sleeping.
	                                   opts { tween: number? (seconds for lids/brows/pupils; default 0 = instant) }
	                                   Unknown names are ignored. Shake (Straining) and squash (Landing) are left to
	                                   the caller (Model:ScaleTo / a small CFrame offset on the rig).
	Spud.look(model, dir: Vector3)     pupils look along dir in the model frame (-Z = at the camera), clamped to
	                                   40 degrees; the Deadpan face always looks at the camera.
	Spud.setSkin(model, skin)          Theme.Spud.Skins key or a Color3: tints Body, lids, arms and hands
	Spud.setArms(model, angle)         arms + mitten hands grip the fork handle at `angle` (radians, model frame)
	Spud.Faces: { string }             the 13 expression names, in Theme order
]]

local TweenService = game:GetService("TweenService")

local Theme = require(script.Parent.Parent.Theme)
local MeshData = require(script.Parent.MeshData)
local Mesh = require(script.Parent.Mesh)
local Util = require(script.Parent.Util)

local Spud = {}

local D: any = MeshData.Nodes.Spud
local P: any = MeshData.Pivots.Spud
local TS = Theme.Spud
local C = Theme.Colors
local rad = math.rad

Spud.Faces = {
	"Bored",
	"Determined",
	"Straining",
	"Slipping",
	"Falling",
	"Deadpan",
	"Landing",
	"Cake",
	"Eating",
	"Reading",
	"Worried",
	"Mum",
	"Sleeping",
}

local TINTED = { "Body", "LidL", "LidR", "ArmL", "ArmR", "HandL", "HandR" }
local EYE = { L = P.EyeL :: Vector3, R = P.EyeR :: Vector3 }
local SHOULDER = { L = P.ShoulderL :: Vector3, R = P.ShoulderR :: Vector3 }
local EYE_R = P.EyeRadius :: number
local GRIP = P.Grip :: { number }
local FORK_Z = P.ForkZ :: number
local ARM_LEN = P.ArmLength :: number
local MOUTHS = TS.Mouths :: { string }

-- fallback body = the same three ellipsoids the mesh's SDF is made of
local ELL = {
	{ c = Vector3.new(0, 0.8, 0), r = Vector3.new(1.27, 1.45, 1.08) },
	{ c = Vector3.new(0.16, 1.56, 0.02), r = Vector3.new(0.98, 0.77, 0.92) },
	{ c = Vector3.new(-0.28, 0.14, 0.05), r = Vector3.new(1.0, 0.72, 0.95) },
}

local function frontZ(x: number, y: number): number
	local z = 0
	for _, e in ELL do
		local q = 1 - ((x - e.c.X) / e.r.X) ^ 2 - ((y - e.c.Y) / e.r.Y) ^ 2
		if q > 0 then
			z = math.min(z, e.c.Z - e.r.Z * math.sqrt(q))
		end
	end
	return z
end

local function skinColor(skin: any): Color3
	if typeof(skin) == "Color3" then
		return skin
	end
	local s = (TS.Skins :: any)[skin or "Classic"]
	return if s then s.Color else TS.Skins.Classic.Color
end

-- ------------------------------------------------------------------ fallback
local function face(x: number, y: number, dz: number?): CFrame
	return CFrame.new(x, y, frontZ(x, y) - (dz or 0.02))
end

local function strokeParts(m: Model, node: string, pts: { Vector2 }, w: number, color: Color3)
	for i = 1, #pts - 1 do
		local a, b = pts[i], pts[i + 1]
		local mid = (a + b) / 2
		local d = b - a
		local cf = face(mid.X, mid.Y, 0.03) * CFrame.Angles(0, 0, math.atan2(d.Y, d.X))
		Util.part(m, node, "Block", Vector3.new(d.Magnitude + w * 0.8, w, 0.05), cf, color)
	end
end

local function arc(cx: number, cy: number, r: number, a0: number, a1: number, n: number): { Vector2 }
	local t = {}
	for i = 0, n do
		local a = rad(a0 + (a1 - a0) * i / n)
		table.insert(t, Vector2.new(cx + r * math.cos(a), cy + r * math.sin(a)))
	end
	return t
end

local function buildFallback(m: Model, skin: Color3)
	local ink = C.Ink
	for _, e in ELL do
		Util.part(m, "Body", "Ellipsoid", e.r * 2, CFrame.new(e.c), skin)
	end
	-- sprout
	local top = Vector3.new(0.12, 2.3, 0)
	Util.part(m, "Sprout", "Cylinder", Vector3.new(0.42, 0.12, 0.12), CFrame.new(top + Vector3.new(0.02, 0.2, 0)) * CFrame.Angles(0, 0, rad(95)), TS.Sprout)
	Util.part(m, "Sprout", "Ellipsoid", Vector3.new(0.5, 0.1, 0.26), CFrame.new(top + Vector3.new(0.3, 0.48, 0)) * CFrame.Angles(0, 0, rad(25)), TS.Sprout)
	Util.part(m, "Sprout", "Ellipsoid", Vector3.new(0.44, 0.1, 0.24), CFrame.new(top + Vector3.new(-0.18, 0.5, 0)) * CFrame.Angles(0, 0, rad(-30)), TS.Sprout)
	-- arms and hands (placed by setArms)
	for _, s in { "L", "R" } do
		Util.part(m, "Arm" .. s, "Cylinder", Vector3.new(ARM_LEN, 0.4, 0.4), CFrame.identity, skin)
		Util.part(m, "Hand" .. s, "Ball", Vector3.new(0.56, 0.56, 0.56), CFrame.identity, skin)
	end
	for _, s in { "L", "R" } do
		local c = EYE[s]
		Util.part(m, "Eye" .. s, "Ball", Vector3.one * EYE_R * 2, CFrame.new(c), C.White)
		local pc = c + Vector3.new(0, 0, -(EYE_R + 0.005))
		Util.part(m, "Pupil" .. s, "Cylinder", Vector3.new(0.05, 0.36, 0.36), CFrame.new(pc) * CFrame.Angles(0, rad(90), 0), TS.Pupil)
		Util.part(m, "Glint" .. s, "Ball", Vector3.one * 0.13, CFrame.new(c + Vector3.new(0.07, 0.08, -(EYE_R + 0.05))), C.White)
		-- lid: a flat skin ellipse over the eye's top with an Ink ellipse just behind it (its rim = the lid line);
		-- sized by setFace
		local lid = Util.part(m, "Lid" .. s, "Ellipsoid", Vector3.new(0.8, 0.4, 0.04), CFrame.new(c + Vector3.new(0, 0, -(EYE_R + 0.05))), skin)
		lid:SetAttribute("Role", "Skin")
		local line = Util.part(m, "Lid" .. s, "Ellipsoid", Vector3.new(0.86, 0.44, 0.04), CFrame.new(c + Vector3.new(0, 0, -(EYE_R + 0.03))), ink)
		line:SetAttribute("Role", "Line")
		-- closed lines on the closed lid
		local cz = c.Z - EYE_R - 0.07
		for i, pts in { arc(c.X, c.Y + 0.24, 0.32, -145, -35, 3), arc(c.X, c.Y - 0.3, 0.33, 35, 145, 3) } do
			local node = (if i == 1 then "Lash" else "Happy") .. s
			for k = 1, #pts - 1 do
				local a, b = pts[k], pts[k + 1]
				local mid, d = (a + b) / 2, b - a
				Util.part(m, node, "Block", Vector3.new(d.Magnitude + 0.04, 0.07, 0.04), CFrame.new(mid.X, mid.Y, cz) * CFrame.Angles(0, 0, math.atan2(d.Y, d.X)), ink)
			end
		end
		local b = (P :: any)["Brow" .. s] :: { number }
		Util.part(m, "Brow" .. s, "Block", Vector3.new(0.46, 0.1, 0.07), face(b[1], b[2], 0.04), ink)
	end
	for _, sx in { -1, 1 } do
		Util.part(m, "Cheeks", "Ellipsoid", Vector3.new(0.42, 0.26, 0.05), face(sx * 0.86, 0.98, 0.0), TS.Cheeks)
	end
	local sw = Vector3.new(-0.98, 1.9, -0.55)
	Util.part(m, "Sweat", "Ball", Vector3.one * 0.26, CFrame.new(sw), TS.Sweat)
	Util.part(m, "Tear", "Ball", Vector3.one * 0.16, face(EYE.R.X - 0.05, EYE.R.Y - 0.44, 0.07), TS.Sweat)
	-- mouths
	local mx, my = (P.Mouth :: { number })[1], (P.Mouth :: { number })[2]
	local tongue = Color3.fromRGB(255, 120, 150)
	strokeParts(m, "Mouth_Smile", arc(mx, my + 0.44, 0.56, -132, -48, 4), 0.12, ink)
	strokeParts(m, "Mouth_Flat", { Vector2.new(mx - 0.27, my + 0.01), Vector2.new(mx + 0.27, my - 0.01) }, 0.1, ink)
	strokeParts(m, "Mouth_Pout", arc(mx, my - 0.36, 0.34, 52, 128, 3), 0.11, ink)
	local zz = {}
	for i = 0, 6 do
		table.insert(zz, Vector2.new(mx - 0.42 + i * 0.14, my + (if i % 2 == 1 then 0.05 else -0.04)))
	end
	strokeParts(m, "Mouth_Strain", zz, 0.09, ink)
	Util.part(m, "Mouth_Strain", "Ellipsoid", Vector3.new(0.2, 0.17, 0.05), face(mx + 0.37, my - 0.08, 0.04), tongue)
	local function open(node: string, cy: number, w: number, h: number, tongueY: number?, tw: number?)
		Util.part(m, node, "Ellipsoid", Vector3.new(w, h, 0.05), face(mx, cy, 0.02), ink)
		if tongueY then
			Util.part(m, node, "Ellipsoid", Vector3.new(tw or w * 0.5, h * 0.3, 0.05), face(mx, tongueY, 0.05), tongue)
		end
	end
	-- grin: an Ink ellipse with a skin-coloured ellipse over its top half = a wide crescent smile, plus a tongue
	open("Mouth_Grin", my - 0.1, 0.9, 0.56, my - 0.28, 0.4)
	local cover = Util.part(m, "Mouth_Grin", "Ellipsoid", Vector3.new(1.02, 0.42, 0.05), face(mx, my + 0.08, 0.06), skin)
	cover:SetAttribute("Role", "Tint")
	open("Mouth_O", my - 0.02, 0.3, 0.38)
	open("Mouth_Wail", my - 0.1, 0.6, 0.84, my - 0.38, 0.36)
	open("Mouth_Chomp", my - 0.06, 0.76, 0.54, my - 0.22, 0.42)
end

local function buildMesh(m: Model, skin: Color3): boolean
	for node in D do
		local p = Util.mesh(m, "Spud", node)
		if not p then
			return false
		end
	end
	for _, n in TINTED do
		for _, p in Util.nodes(m)[n] or {} do
			p.Color = skin
		end
	end
	return true
end

-- ------------------------------------------------------------------ face
local function tweenOrSet(p: BasePart, c0: CFrame, t: number)
	local w = p:FindFirstChild("RootWeld") :: Weld?
	if not w then
		return
	end
	if t > 0 then
		TweenService:Create(w, TweenInfo.new(t, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { C0 = c0 }):Play()
	else
		w.C0 = c0
	end
end

local function placeNode(m: Model, node: string, xf: CFrame, pivot: Vector3?, t: number)
	local a = if pivot then CFrame.new(pivot) * xf * CFrame.new(-pivot) else xf
	for _, p in Util.nodes(m)[node] or {} do
		local rest = p:GetAttribute("Rest")
		if typeof(rest) == "CFrame" then
			tweenOrSet(p, a * rest, t)
		end
	end
end

local function lookRot(m: Model, f: any): CFrame
	local dir = if f.LookAtCamera then Vector3.new(0, 0, -1) else m:GetAttribute("Look")
	if typeof(dir) ~= "Vector3" or dir.Magnitude < 1e-3 then
		dir = Vector3.new(0, 0, -1)
	end
	local u = (dir :: Vector3).Unit
	local fwd = Vector3.new(0, 0, -1)
	local ang = math.acos(math.clamp(u:Dot(fwd), -1, 1))
	local maxA = rad(40)
	if ang > maxA then
		local axis = fwd:Cross(u)
		if axis.Magnitude > 1e-6 then
			return CFrame.fromAxisAngle(axis.Unit, maxA)
		end
	end
	return Util.rotBetween(fwd, u)
end

local function setLids(m: Model, s: string, lids: number, mesh: boolean, t: number)
	local c = EYE[s]
	if mesh then
		placeNode(m, "Lid" .. s, CFrame.Angles(rad((0.5 - lids) * 180), 0, 0), c, t)
		return
	end
	local list = Util.nodes(m)["Lid" .. s] or {}
	local h = 0.8 * lids
	local cy = EYE_R + 0.03 - h / 2
	for _, p in list do
		local role = p:GetAttribute("Role")
		local on = lids > 0.04
		local a = p:GetAttribute("Alpha")
		p.Transparency = if on then (if type(a) == "number" then a else 0) else 1
		if role == "Skin" then
			p.Size = Vector3.new(0.8, h + 0.06, 0.04)
			Util.placePart(p, CFrame.new(c + Vector3.new(0, cy, -(EYE_R + 0.05))))
		else
			p.Size = Vector3.new(0.86, h + 0.08, 0.04)
			Util.placePart(p, CFrame.new(c + Vector3.new(0, cy - 0.035, -(EYE_R + 0.03))))
		end
	end
end

function Spud.setFace(model: Model, expr: string, opts: { tween: number? }?)
	local f = (TS.Faces :: any)[expr]
	if not f then
		return
	end
	local t = if opts and opts.tween then opts.tween else 0
	local mesh = model:GetAttribute("Source") == "mesh"
	model:SetAttribute("Face", expr)
	local lids = f.Lids or 0
	local closed = lids >= 0.95
	for _, s in { "L", "R" } do
		setLids(model, s, lids, mesh, t)
		Util.visible(model, "Pupil" .. s, not closed)
		Util.visible(model, "Glint" .. s, f.Glint == true and not closed)
		Util.visible(model, "Lash" .. s, closed and not f.HappyLids)
		Util.visible(model, "Happy" .. s, closed and f.HappyLids == true)
		-- brows: Theme's faces use + = the inner end raised (worried / surprised), - = lowered (determined); + lifts them a little
		local deg = f.Brows or 0
		local b = (P :: any)["Brow" .. s] :: { number }
		local sign = if s == "R" then -1 else 1
		local bz = if mesh then D["Brow" .. s].c.Z else frontZ(b[1], b[2])
		local lift = math.max(deg, 0) * 0.004 - math.max(-deg, 0) * 0.002
		placeNode(model, "Brow" .. s, CFrame.new(0, lift, 0) * CFrame.Angles(0, 0, rad(sign * deg)), Vector3.new(b[1], b[2], bz), t)
	end
	local rotL = lookRot(model, f)
	local ps = f.Pupil or 1
	for _, s in { "L", "R" } do
		Util.scale(model, "Pupil" .. s, Vector3.new(if mesh then ps else 1, ps, if mesh then 1 else ps))
		placeNode(model, "Pupil" .. s, rotL, EYE[s], t)
		placeNode(model, "Glint" .. s, rotL, EYE[s], t)
	end
	Util.visible(model, "Cheeks", f.Cheeks == true)
	Util.visible(model, "Sweat", f.Sweat == true)
	Util.visible(model, "Tear", f.Tear == true)
	for _, mo in MOUTHS do
		Util.visible(model, "Mouth_" .. mo, mo == f.Mouth)
	end
end

function Spud.look(model: Model, dir: Vector3)
	model:SetAttribute("Look", dir)
	local f = (TS.Faces :: any)[model:GetAttribute("Face") or "Bored"]
	if not f then
		return
	end
	local r = lookRot(model, f)
	for _, s in { "L", "R" } do
		Util.place(model, "Pupil" .. s, r, EYE[s])
		Util.place(model, "Glint" .. s, r, EYE[s])
	end
end

function Spud.setSkin(model: Model, skin: any)
	local col = skinColor(skin)
	model:SetAttribute("Skin", if typeof(skin) == "string" then skin else "Custom")
	for _, n in TINTED do
		for _, p in Util.nodes(model)[n] or {} do
			if n ~= "LidL" and n ~= "LidR" or p:IsA("MeshPart") or p:GetAttribute("Role") == "Skin" then
				p.Color = col
			end
		end
	end
	for _, p in Util.nodes(model).Mouth_Grin or {} do
		if p:GetAttribute("Role") == "Tint" then
			p.Color = col
		end
	end
end

-- arms: the hand on the fork's side takes the front grip, blended near vertical so they never cross or pop
function Spud.setArms(model: Model, angle: number)
	local u = Vector3.new(math.cos(angle), math.sin(angle), 0)
	local mesh = model:GetAttribute("Source") == "mesh"
	for _, s in { "L", "R" } do
		local hs = if s == "R" then 1 else -1
		local k = math.clamp((u.X * hs + 0.35) / 0.7, 0, 1)
		local w = k * k * (3 - 2 * k)
		local g = GRIP[1] * (1 - w) + GRIP[2] * w
		local hand = u * g + Vector3.new(0, 0, FORK_Z)
		local sh = SHOULDER[s]
		local d = hand - sh
		local len = math.max(d.Magnitude, 0.2)
		local frame = Util.frameAlong(sh, d)
		for _, p in Util.nodes(model)["Arm" .. s] or {} do
			local b = p:GetAttribute("BaseSize") :: Vector3
			if mesh then
				local kx = len / ARM_LEN
				p.Size = Vector3.new(b.X * kx, b.Y, b.Z)
				local c = D["Arm" .. s].c
				Util.placePart(p, frame * CFrame.new(c.X * kx, c.Y, c.Z))
			else
				p.Size = Vector3.new(len, b.Y, b.Z)
				Util.placePart(p, frame * CFrame.new(len / 2, 0, 0))
			end
		end
		local hf = CFrame.new(hand) * CFrame.Angles(0, 0, angle)
		for _, p in Util.nodes(model)["Hand" .. s] or {} do
			Util.placePart(p, if mesh then hf * CFrame.new(D["Hand" .. s].c) else hf)
		end
	end
	model:SetAttribute("ForkAngle", angle)
end

function Spud.build(opts: { skin: any?, face: string?, anchored: boolean?, mesh: boolean?, forkAngle: number? }?): Model
	local o = opts or {}
	local m, root = Util.newModel("Spud", { anchored = true })
	local skin = skinColor(o.skin)
	local ok = o.mesh ~= false and Mesh.ready("Spud") and buildMesh(m, skin)
	if not ok then
		for _, d in m:GetChildren() do
			if d ~= root then
				d:Destroy()
			end
		end
		m:Destroy()
		m, root = Util.newModel("Spud", { anchored = true })
		buildFallback(m, skin)
	end
	m:SetAttribute("Source", if ok then "mesh" else "fallback")
	m:SetAttribute("Skin", if typeof(o.skin) == "string" then o.skin else (if o.skin then "Custom" else "Classic"))
	Spud.setArms(m, o.forkAngle or 0)
	Spud.setFace(m, o.face or "Bored")
	Util.finish(m, root, o.anchored, CFrame.new(0, P.Bottom :: number, 0))
	return m
end

return Spud
