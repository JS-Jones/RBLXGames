--!strict
--[[
	Models/Pigeon: the postie pigeon (owner: world-builder). Game 004's owner-approved mesh + rig (copied), plus the
	006 post gear (style.md "The pigeon"): PostBlue cap (crown, brim, CoinGold badge), Leather satchel + strap (the
	crate tower stands on it), brass leg tubes with caps, and the Fledgling sprout.

	Pigeon.build(opts | birdKey?): Model      mesh when loaded (Mesh.get), else Pigeon.fallback. Never yields.
	Pigeon.fallback(opts | birdKey?): Model   part-built (14 parts + gear), same nodes and pivots
	opts {
		bird: string?      "Classic"/"CityPigeon" (default), "Dove", "Sparrow", "Crow" (NPC Postbirds)
		postie: boolean?   default true: cap + satchel + tubes (false = a bare bird)
		npc: boolean?      Postbird cap colours (Cream crown, PostBlue brim, no badge)
		tubes: number?     1..3 visible tubes (1 right leg; 2 + left leg at Satchel III; 3 + satchel pocket at V)
		sprout: boolean?   Fledgling sprout on the cap
		color: Color3?, scale: number?, anchored: boolean?, cframe: CFrame?, mesh: boolean? (false = fallback),
		trail: boolean? (false = no glide trails)
	}
	Pigeon.setTubes(model, n)          shows tubes 1..n (others hidden: Transparency 1)
	Pigeon.setLetters(model, s)        s = the public "Tubes" attr ("10" = tube 1 holds a letter): caps SealRed / Brass
	Pigeon.setSprout(model, on)        shows or hides the sprout
	Pigeon.pose(model, Pose) / Pigeon.Poses { Glide, Flap(t), Dash, Dive, Idle(t), Perch(t) }   (004 rig rule)

	Gear: when the Gear mesh pack is loaded (Scenery.ready("Gear")), build/fallback swap the part cap, satchel and tubes
	for the textured meshes (Scenery.dressPigeon; NPC Postbirds keep their Cream part cap). Attribute "GearMesh" = true.
	Model layout: PrimaryPart "Body"; Motor6Ds in Body named Head, WingL, WingR, Tail; pivot = the ground under the
	body (feet at y 0), facing -Z. Gear parts are welded (Cap*, Sprout* to Head; Satchel*, Tube* to Body) and carry
	attribute "Gear". Body has Attachment "TowerAttach" on top of the satchel (the crate tower's base, TowerView).
	Tube parts: "Tube1".."Tube3" and caps "TubeCap1".."TubeCap3". Every part: CanCollide/CanQuery/CanTouch false,
	Massless. Attributes: "Source" = "mesh" | "fallback", "Bird", "Tubes" (count shown).
]]

local Theme = require(script.Parent.Parent.Theme)
local Util = require(script.Parent.Util)
local Mesh = require(script.Parent.Mesh)
local Looks = require(script.Parent.Looks)
local Scenery = require(script.Parent.Scenery)

local Pigeon = {}

export type Pose = { wingRoll: number?, wingYaw: number?, headPitch: number?, tailPitch: number?, bodyBob: number? }
export type Opts = {
	bird: string?,
	skin: string?,
	postie: boolean?,
	npc: boolean?,
	tubes: number?,
	sprout: boolean?,
	color: Color3?,
	scale: number?,
	anchored: boolean?,
	cframe: CFrame?,
	mesh: boolean?,
	trail: boolean?,
}

local rad = math.rad
local C = Looks.Parts
local TC = Theme.Colors
local TP = Theme.Pigeon
local PIVOTS = {
	Head = Vector3.new(0, 2.75, -1.1),
	WingL = Vector3.new(-1.0, 2.3, -0.5),
	WingR = Vector3.new(1.0, 2.3, -0.5),
	Tail = Vector3.new(0, 2.1, 1.75),
}
local TIPS = { WingL = Vector3.new(-3.75, 2.35, 0.3), WingR = Vector3.new(3.75, 2.35, 0.3) }
local HAT = CFrame.new(0, 4.38, -1.47) * CFrame.Angles(rad(23), 0, 0) -- 004 HatAttach frame
local SATCHEL_TOP = Vector3.new(0, 3.95, 0.55)

local function norm(o: any): Opts
	local t: Opts = if type(o) == "string" then { bird = o } elseif type(o) == "table" then table.clone(o) else {}
	local b = t.bird or t.skin
	if b == "Classic" or b == nil or not (Looks.Birds :: any)[b] then
		b = "CityPigeon"
	end
	t.bird = b
	return t
end

type BirdLook = { tex: string, body: Color3, head: Color3, wings: Color3, tail: Color3 }
local function look(o: Opts): BirdLook
	return (Looks.Birds :: any)[o.bird or "CityPigeon"]
end

local function nodeColor(lk: BirdLook, o: Opts, node: string): Color3
	if o.color then
		return o.color
	end
	if node == "Head" then
		return lk.head
	elseif node == "WingL" or node == "WingR" then
		return lk.wings
	elseif node == "Tail" then
		return lk.tail
	end
	return lk.body
end

local function weldTo(part0: BasePart, p: BasePart)
	local w = Instance.new("WeldConstraint")
	w.Part0 = part0
	w.Part1 = p
	w.Parent = p
end

-- the NPC looks' small feature parts (004 Models/Birds: Dove, Sparrow, Crow)
local function dress(m: Model, key: string)
	local head = m:FindFirstChild("Head") :: BasePart
	local function add(shape: string, size: Vector3, cf: CFrame, color: Color3)
		local p = if shape == "Ellipsoid" then Util.ellipsoid(m, "Feature", size, cf, color) else Util.add(m, "Feature", shape, size, cf, color)
		weldTo(head, p)
	end
	local beak = Vector3.new(0, 3.2, -2.7)
	if key == "Dove" then
		local b = beak + Vector3.new(0, -0.1, -0.35)
		add("Cylinder", Vector3.new(1.2, 0.15, 0.15), CFrame.new(b), TC.Bark)
		for _, s in { -1, 1 } do
			add("Ellipsoid", Vector3.new(0.35, 0.15, 0.6), CFrame.new(b + Vector3.new(s * 0.45, 0.08, 0)) * CFrame.Angles(0, rad(s * 30), 0), TC.Leaf)
		end
	elseif key == "Sparrow" then
		for _, s in { -1, 1 } do
			add("Ellipsoid", Vector3.new(0.2, 0.6, 0.75), CFrame.new(s * 0.9, 3.35, -2.0), TC.Cream)
		end
		add("Ellipsoid", Vector3.new(0.8, 0.5, 0.3), CFrame.new(0, 2.85, -2.3), TC.Ink)
	elseif key == "Crow" then
		add("Wedge", Vector3.new(0.55, 0.5, 1.1), CFrame.new(beak + Vector3.new(0, 0, -0.2)), TC.Ink)
	end
end

-- the post gear (style.md: cap 3, satchel 2, tubes 2 each, sprout 3)
local function gear(m: Model, o: Opts)
	local head = m:FindFirstChild("Head") :: BasePart
	local body = m:FindFirstChild("Body") :: BasePart
	local function g(parent: BasePart, name: string, shape: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?): BasePart
		local p = if shape == "Ellipsoid" then Util.ellipsoid(m, name, size, cf, color, mat) else Util.add(m, name, shape, size, cf, color, mat)
		p:SetAttribute("Gear", true)
		weldTo(parent, p)
		return p
	end
	if o.postie ~= false then
		local cap = TP.Cap
		local crown = if o.npc then Theme.Postbird.Cap.Crown else cap.Crown
		local brim = if o.npc then Theme.Postbird.Cap.Brim else cap.Brim
		g(head, "CapCrown", "Ellipsoid", Vector3.new(2.0, 0.9, 2.0), HAT * CFrame.new(0, 0.2, 0), crown)
		g(head, "CapBrim", "Wedge", Vector3.new(1.6, 0.3, 1.0), HAT * CFrame.new(0, -0.05, -1.15), brim)
		if not o.npc then
			g(head, "CapBadge", "Ball", Vector3.one * 0.5, HAT * CFrame.new(0, 0.3, -0.95), cap.Badge, Enum.Material.Metal)
		end
		local sat = TP.Satchel
		g(body, "Satchel", "Block", Vector3.new(1.9, 1.0, 1.7), CFrame.new(0, 3.45, 0.55), sat.Bag)
		g(body, "SatchelStrap", "Block", Vector3.new(3.1, 0.35, 0.4), CFrame.new(0, 2.55, -0.55) * CFrame.Angles(0, 0, rad(18)), sat.Strap)
		local tube = TP.LegTube
		local spots = {
			{ CFrame.new(0.95, 0.95, 0.05), CFrame.new(0.95, 1.55, 0.05) }, -- right leg
			{ CFrame.new(-0.95, 0.95, 0.05), CFrame.new(-0.95, 1.55, 0.05) }, -- left leg
			{ CFrame.new(0, 3.3, 1.5) * CFrame.Angles(0, 0, rad(90)), CFrame.new(0, 3.9, 1.5) }, -- satchel pocket
		}
		for i, s in spots do
			local t = g(body, "Tube" .. i, "Cylinder", Vector3.new(tube.Size.Y, 0.6, 0.6), s[1] * CFrame.Angles(0, 0, rad(90)), tube.Tube, tube.Material)
			t:SetAttribute("Tube", i)
			local c = g(body, "TubeCap" .. i, "Ball", Vector3.one * 0.55, s[2], tube.CapEmpty, tube.Material)
			c:SetAttribute("Tube", i)
		end
		local at = Instance.new("Attachment")
		at.Name = "TowerAttach"
		at.Parent = body
		at.WorldPosition = SATCHEL_TOP
	end
	local sp = TP.Fledgling
	local top = HAT * CFrame.new(0, 0.6, 0.1)
	g(head, "SproutStem", "Cylinder", Vector3.new(0.9, 0.2, 0.2), top * CFrame.new(0, 0.35, 0) * CFrame.Angles(0, 0, rad(90)), sp.Stem)
	g(head, "SproutLeafL", "Wedge", Vector3.new(0.15, 0.4, 0.75), top * CFrame.new(-0.32, 0.85, 0) * CFrame.Angles(0, rad(90), rad(25)), sp.Sprout)
	g(head, "SproutLeafR", "Wedge", Vector3.new(0.15, 0.4, 0.75), top * CFrame.new(0.32, 0.85, 0) * CFrame.Angles(0, rad(-90), rad(-25)), sp.Sprout)
end

local function rig(m: Model, o: Opts): Model
	local body = m:FindFirstChild("Body") :: BasePart
	for name, piv in PIVOTS do
		Util.motor(body, m:FindFirstChild(name) :: BasePart, CFrame.new(piv), name)
	end
	for _, wing in { "WingL", "WingR" } do
		local part = m:FindFirstChild(wing) :: BasePart
		local s = if wing == "WingL" then "L" else "R"
		local a0 = Instance.new("Attachment")
		a0.Name = "Tip" .. s .. "0"
		a0.Parent = part
		a0.WorldPosition = TIPS[wing] + Vector3.new(0, 0.25, 0)
		local a1 = Instance.new("Attachment")
		a1.Name = "Tip" .. s .. "1"
		a1.Parent = part
		a1.WorldPosition = TIPS[wing] - Vector3.new(0, 0.25, 0)
		if o.trail ~= false then
			local gt = TP.GlideTrail
			local t = Instance.new("Trail")
			t.Name = "Glide" .. s
			t.Attachment0 = a0
			t.Attachment1 = a1
			t.Color = ColorSequence.new(gt.Color)
			t.Transparency = NumberSequence.new(gt.Transparency, 1)
			t.Lifetime = gt.Lifetime
			t.MinLength = 0.1
			t.FaceCamera = true
			t.LightEmission = 0.3
			t.Parent = part
		end
	end
	dress(m, o.bird or "CityPigeon")
	gear(m, o)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.Massless = true
			d.Anchored = false
		end
	end
	m:SetAttribute("Bird", o.bird or "CityPigeon")
	if o.postie ~= false then
		-- the textured postie gear (Gear pack) replaces the part cap/satchel/tubes; parts stay when it isn't loaded
		Scenery.dressPigeon(m, o.npc == true)
	end
	m.PrimaryPart = body
	body.PivotOffset = body.CFrame:Inverse()
	Pigeon.setTubes(m, o.tubes or 1)
	Pigeon.setSprout(m, o.sprout == true)
	if o.scale and o.scale ~= 1 then
		m:ScaleTo(o.scale)
	end
	body.Anchored = o.anchored == true
	if o.cframe then
		m:PivotTo(o.cframe)
	end
	return m
end

function Pigeon.fallback(opts: any?): Model
	local o = norm(opts)
	local lk = look(o)
	local skin = nodeColor(lk, o, "Body")
	local m = Instance.new("Model")
	m.Name = "Pigeon"
	local add = Util.add
	local classic = o.bird == "CityPigeon" and not o.color
	local body = add(m, "Body", "Ball", Vector3.one * 3.0, CFrame.new(0, 1.85, 0.25), skin, nil, "Tint")
	local head = add(m, "Head", "Ball", Vector3.one * 2.0, CFrame.new(0, 3.55, -1.6), nodeColor(lk, o, "Head"), nil, "Tint")
	local wc = if classic then C.WingBar else nodeColor(lk, o, "WingL")
	local wingL = add(m, "WingL", "Block", Vector3.new(3.1, 0.55, 2.5), CFrame.new(-2.35, 2.33, 0.05), wc)
	local wingR = add(m, "WingR", "Block", Vector3.new(3.1, 0.55, 2.5), CFrame.new(2.35, 2.33, 0.05), wc)
	add(m, "Tail", "Wedge", Vector3.new(2.0, 0.6, 2.3), Util.at(0, 2.0, 2.65, 0, 180, 0), if classic then C.TailTip else nodeColor(lk, o, "Tail"))
	for _, w in { wingL, wingR } do
		local sm = Instance.new("SpecialMesh")
		sm.MeshType = Enum.MeshType.Sphere
		sm.Parent = w
	end
	local details: { { any } } = {
		{ body, add(m, "Chest", "Ball", Vector3.one * 2.3, CFrame.new(0, 1.75, -0.75), if classic then C.Chest else skin:Lerp(Color3.new(1, 1, 1), 0.25)) },
		{ body, add(m, "FootL", "Block", Vector3.new(0.5, 0.8, 0.9), CFrame.new(-0.6, 0.4, -0.1), C.Feet) },
		{ body, add(m, "FootR", "Block", Vector3.new(0.5, 0.8, 0.9), CFrame.new(0.6, 0.4, -0.1), C.Feet) },
		{ head, add(m, "Neck", "Cylinder", Vector3.new(0.7, 1.95, 1.95), Util.vcyl(0, 2.75, -1.25), if classic then C.NeckTeal else nodeColor(lk, o, "Head")) },
		{ head, add(m, "Beak", "Wedge", Vector3.new(0.55, 0.55, 0.9), CFrame.new(0, 3.3, -2.85), C.Beak) },
		{ head, add(m, "EyeL", "Ball", Vector3.one * 0.85, CFrame.new(-0.62, 3.8, -2.2), C.EyeRim) },
		{ head, add(m, "EyeR", "Ball", Vector3.one * 0.85, CFrame.new(0.62, 3.8, -2.2), C.EyeRim) },
		{ head, add(m, "PupilL", "Ball", Vector3.one * 0.45, CFrame.new(-0.7, 3.85, -2.55), C.Pupil) },
		{ head, add(m, "PupilR", "Ball", Vector3.one * 0.45, CFrame.new(0.7, 3.85, -2.55), C.Pupil) },
	}
	for _, pair in details do
		weldTo(pair[1], pair[2])
	end
	m:SetAttribute("Source", "fallback")
	return rig(m, o)
end

function Pigeon.build(opts: any?): Model
	local o = norm(opts)
	local lk = look(o)
	local src: Model? = nil
	if o.mesh ~= false then
		src = if lk.tex == "Plain" then (Mesh.get("PigeonPlain") or Mesh.get("Pigeon")) else Mesh.get("Pigeon")
	end
	if not src then
		return Pigeon.fallback(o)
	end
	local m = Instance.new("Model")
	m.Name = "Pigeon"
	for _, p in src:GetChildren() do
		if p:IsA("BasePart") then
			local c = p:Clone()
			for _, j in c:GetChildren() do
				if j:IsA("JointInstance") or j:IsA("WeldConstraint") then
					j:Destroy()
				end
			end
			if c:IsA("MeshPart") then
				c.Color = nodeColor(lk, o, c.Name)
			end
			c.Parent = m
		end
	end
	m:SetAttribute("Source", "mesh")
	return rig(m, o)
end

function Pigeon.setTubes(model: Model, n: number)
	for _, d in model:GetChildren() do
		if d:IsA("BasePart") then
			local i = d:GetAttribute("Tube")
			if type(i) == "number" then
				d.Transparency = if i <= n then 0 else 1
			end
		end
	end
	model:SetAttribute("Tubes", n)
end

function Pigeon.setLetters(model: Model, s: string)
	local tube = TP.LegTube
	for i = 1, 3 do
		local c = model:FindFirstChild("TubeCap" .. i)
		if c and c:IsA("BasePart") then
			local full = string.sub(s, i, i) == "1"
			c.Color = if full then tube.CapLetter else tube.CapEmpty
			c.Material = if full then Enum.Material.SmoothPlastic else tube.Material
		end
	end
end

function Pigeon.setSprout(model: Model, on: boolean)
	for _, n in { "SproutStem", "SproutLeafL", "SproutLeafR" } do
		local p = model:FindFirstChild(n)
		if p and p:IsA("BasePart") then
			p.Transparency = if on then 0 else 1
		end
	end
end

function Pigeon.pose(model: Model, p: Pose)
	local body = model:FindFirstChild("Body")
	if not body then
		return
	end
	local roll, yaw = p.wingRoll or 0, p.wingYaw or 0
	for _, wing in { "WingL", "WingR" } do
		local j = body:FindFirstChild(wing)
		if j and j:IsA("Motor6D") then
			local s = if wing == "WingL" then -1 else 1
			j.Transform = CFrame.Angles(0, rad(-yaw * s), 0) * CFrame.Angles(0, 0, rad(roll * s))
		end
	end
	local h = body:FindFirstChild("Head")
	if h and h:IsA("Motor6D") then
		h.Transform = CFrame.new(0, p.bodyBob or 0, 0) * CFrame.Angles(rad(p.headPitch or 0), 0, 0)
	end
	local t = body:FindFirstChild("Tail")
	if t and t:IsA("Motor6D") then
		t.Transform = CFrame.Angles(rad(p.tailPitch or 0), 0, 0)
	end
end

local P = Looks.Poses
Pigeon.Poses = {
	Glide = { wingRoll = P.Glide.WingRoll, wingYaw = 0, headPitch = 0, tailPitch = 0 } :: Pose,
	Dash = { wingRoll = P.Dash.WingRoll, wingYaw = P.Dash.WingYaw, headPitch = P.Dash.HeadPitch, tailPitch = 0 } :: Pose,
	Dive = { wingRoll = P.Dive.WingRoll, wingYaw = P.Dive.WingYaw, headPitch = -10, tailPitch = 0 } :: Pose,
	Flap = function(t: number): Pose
		local k = (math.sin(t * P.Flap.Hz * 2 * math.pi) + 1) / 2
		return {
			wingRoll = P.Flap.WingRollDown + (P.Flap.WingRollUp - P.Flap.WingRollDown) * k,
			wingYaw = 0,
			headPitch = 0,
			tailPitch = P.Flap.TailPitch,
			bodyBob = (k - 0.5) * P.Flap.BodyBob,
		}
	end,
	Idle = function(t: number): Pose
		return { wingRoll = P.Idle.WingRoll, wingYaw = P.Idle.WingYaw, headPitch = math.sin(t * P.Idle.HeadBobHz * 2 * math.pi) * 8, tailPitch = 0 }
	end,
	Perch = function(t: number): Pose
		return { wingRoll = P.Perch.WingRoll, wingYaw = P.Perch.WingYaw, headPitch = math.sin(t * P.Perch.HeadBobHz * 2 * math.pi) * 10, tailPitch = 0 }
	end,
}

return Pigeon
