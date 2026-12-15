--!strict
--[[
	Models/Pigeon: the hero pigeon (owner: world-builder). style.md "Model list" + assets/pigeon/out/pivots.json.

	Pigeon.build(birdKey?, hatKey?) / Pigeon.build(opts): Model   (birdKey = a Looks.Birds key; "Classic" = CityPigeon)
		A bird look (design/cosmetics.md): the Classic or Plain texture set (MeshIds.Pigeon / MeshIds.PigeonPlain; Plain
		falls back to Classic, then to the part fallback), per-node Colors, Models/Birds feature parts, optional hat
		(Models/Hats on the Head's HatAttach). Attributes "Bird" and "Hat" ("" = none).
		Attachments: Head.HatAttach / BeakAttach / CheekL / CheekR / CrestAttach, WingL.TipL, WingR.TipR,
		Tail.TailAttach, Body.NeckAttach (Models.Birds.Attach).
		The owner-approved MESH when it is available (Mesh.get: ReplicatedStorage.Assets.Pigeon from Game/Assets, or a
		mesh already loaded with Models.Mesh.load("Pigeon") on the server), else Pigeon.fallback. Never yields.
		opts { bird: string?, hat: string?, skin: string? (old name of bird), color: Color3? (overrides every node), scale: number?, anchored: boolean?, cframe: CFrame?, mesh: boolean?
		(false = always the fallback), trail: boolean? (false = no glide trails) }
	Pigeon.fallback(opts | skin?): Model     part-built, 14 parts, same node names and pivots as the mesh
	Pigeon.pose(model, p: Pose)              sets the joint Transforms (client-local, like an animation)
	Pigeon.Poses: { Glide, Flap(t), Dash, Dive, Idle(t) }   ready Pose tables from Theme.Pigeon.Poses

	Model layout (both versions): PrimaryPart "Body"; nodes Body, Head, WingL, WingR, Tail joined by Motor6Ds in Body
	named "Head", "WingL", "WingR", "Tail" (shoulder / neck / tail pivots from pivots.json). Pivot = the ground under
	the body (feet at y 0), facing -Z. Attachments: WingL has "TipL0"/"TipL1", WingR "TipR0"/"TipR1" (wing tips,
	0.5 apart) and Trails "GlideL"/"GlideR" (BrainMagenta, Transparency 0.6, Lifetime 0.3; Fx.dash recolours them).
	Every part: CanCollide/CanQuery/CanTouch false, Massless (gameplay uses the character root as the hitbox).
	Attribute "Source" = "mesh" | "fallback".

	Pose = { wingRoll: number?, wingYaw: number?, headPitch: number?, tailPitch: number?, bodyBob: number? } (degrees;
	studs for bodyBob). Wing rule (pivots.json poseNotes): wing = Yaw(-yaw*s) * Roll(roll*s), s = -1 WingL, +1 WingR;
	roll + = tip up, yaw + = folded back. Head/Tail pitch about +X, + = up.
]]

local Theme = require(script.Parent.Parent.Theme)
local Util = require(script.Parent.Util)
local Mesh = require(script.Parent.Mesh)
local Looks = require(script.Parent.Looks)
local Birds = require(script.Parent.Birds)
local Hats = require(script.Parent.Hats)

local Pigeon = {}

export type Pose = { wingRoll: number?, wingYaw: number?, headPitch: number?, tailPitch: number?, bodyBob: number? }
export type Opts = {
	bird: string?,
	hat: string?,
	skin: string?,
	color: Color3?,
	scale: number?,
	anchored: boolean?,
	cframe: CFrame?,
	mesh: boolean?,
	trail: boolean?,
}

local rad = math.rad
local C = Theme.Pigeon.Parts
local PIVOTS = {
	Head = Vector3.new(0, 2.75, -1.1),
	WingL = Vector3.new(-1.0, 2.3, -0.5),
	WingR = Vector3.new(1.0, 2.3, -0.5),
	Tail = Vector3.new(0, 2.1, 1.75),
}
local TIPS = { WingL = Vector3.new(-3.75, 2.35, 0.3), WingR = Vector3.new(3.75, 2.35, 0.3) }

local function norm(o: any, hat: string?): Opts
	local t: Opts = if type(o) == "string" then { bird = o } elseif type(o) == "table" then table.clone(o) else {}
	if hat then
		t.hat = hat
	end
	local b = t.bird or t.skin
	if b == "Classic" or b == nil or not (Looks.Birds :: any)[b] then
		b = "CityPigeon"
	end
	t.bird = b
	return t
end

type BirdLook = { tex: string, body: Color3, head: Color3, wings: Color3, tail: Color3, material: Enum.Material?, reflectance: number? }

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

-- joints, tips, trails, flags, scale, anchoring (shared by mesh and fallback)
local function rig(m: Model, o: Opts): Model
	local body = m:FindFirstChild("Body") :: BasePart
	for name, piv in PIVOTS do
		local part = m:FindFirstChild(name) :: BasePart
		Util.motor(body, part, CFrame.new(piv), name)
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
			local g = Theme.Pigeon.GlideTrail
			local t = Instance.new("Trail")
			t.Name = "Glide" .. s
			t.Attachment0 = a0
			t.Attachment1 = a1
			t.Color = ColorSequence.new(g.Color)
			t.Transparency = NumberSequence.new(g.Transparency, 1)
			t.Lifetime = g.Lifetime
			t.MinLength = 0.1
			t.FaceCamera = true
			t.LightEmission = 0.3
			t.Parent = part
		end
	end
	for name, a in Birds.Attach do
		local part = m:FindFirstChild(a.node) :: BasePart
		local at = Instance.new("Attachment")
		at.Name = name
		at.Parent = part
		at.WorldCFrame = if name == "HatAttach" then Hats.AttachCF else CFrame.new(a.pos)
	end
	local lk = look(o)
	if lk.material then
		for _, n in { "Body", "Head", "WingL", "WingR", "Tail" } do
			local p = m:FindFirstChild(n) :: BasePart
			p.Material = lk.material
			p.Reflectance = lk.reflectance or 0
		end
	end
	Birds.dress(m, o.bird or "CityPigeon")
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
	m:SetAttribute("Hat", o.hat or "")
	if o.hat and o.hat ~= "" and o.hat ~= "NoHat" then
		local hat = Hats.build(o.hat)
		if hat then
			hat:PivotTo(Hats.AttachCF)
			local w = Instance.new("WeldConstraint")
			w.Part0 = m:FindFirstChild("Head") :: BasePart
			w.Part1 = hat.PrimaryPart
			w.Parent = hat.PrimaryPart
			hat.Parent = m
		else
			m:SetAttribute("Hat", "")
		end
	end
	m.PrimaryPart = body
	body.PivotOffset = body.CFrame:Inverse()
	if o.scale and o.scale ~= 1 then
		m:ScaleTo(o.scale)
	end
	body.Anchored = o.anchored == true
	if o.cframe then
		m:PivotTo(o.cframe)
	end
	return m
end

function Pigeon.fallback(opts: any?, hatKey: string?): Model
	local o = norm(opts, hatKey)
	local lk = look(o)
	local skin = nodeColor(lk, o, "Body")
	local m = Instance.new("Model")
	m.Name = "Pigeon"
	local add = Util.add
	local body = add(m, "Body", "Ball", Vector3.one * 3.0, CFrame.new(0, 1.85, 0.25), skin, nil, "Tint")
	local classic = o.bird == "CityPigeon" and not o.color
	local head = add(m, "Head", "Ball", Vector3.one * 2.0, CFrame.new(0, 3.55, -1.6), nodeColor(lk, o, "Head"), nil, "Tint")
	local wc = if classic then C.WingBar else nodeColor(lk, o, "WingL")
	local wingL = add(m, "WingL", "Block", Vector3.new(3.1, 0.55, 2.5), CFrame.new(-2.35, 2.33, 0.05), wc)
	local wingR = add(m, "WingR", "Block", Vector3.new(3.1, 0.55, 2.5), CFrame.new(2.35, 2.33, 0.05), wc)
	add(m, "Tail", "Wedge", Vector3.new(2.0, 0.6, 2.3), Util.at(0, 2.0, 2.65, 0, 180, 0), if classic then C.TailTip else nodeColor(lk, o, "Tail"))
	-- wings read as rounded feathers: a sphere mesh on the block keeps the node a single part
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
		local w = Instance.new("WeldConstraint")
		w.Part0 = pair[1]
		w.Part1 = pair[2]
		w.Parent = pair[2]
	end
	m:SetAttribute("Source", "fallback")
	return rig(m, o)
end

function Pigeon.build(opts: any?, hatKey: string?): Model
	local o = norm(opts, hatKey)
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
				c.Color = nodeColor(lk, o, c.Name) -- feather colours show through the texture alpha
			end
			c.Parent = m
		end
	end
	m:SetAttribute("Source", "mesh")
	return rig(m, o)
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

local P = Theme.Pigeon.Poses
Pigeon.Poses = {
	Glide = { wingRoll = P.Glide.WingRoll, wingYaw = 0, headPitch = 0, tailPitch = 0 } :: Pose,
	Dash = { wingRoll = P.Dash.WingRoll, wingYaw = P.Dash.WingYaw, headPitch = P.Dash.HeadPitch, tailPitch = 0 } :: Pose,
	Dive = { wingRoll = P.Dive.WingRoll, wingYaw = P.Dive.WingYaw, headPitch = -10, tailPitch = 0 } :: Pose,
	-- t = seconds since the pose started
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
		return {
			wingRoll = P.Idle.WingRoll,
			wingYaw = P.Idle.WingYaw,
			headPitch = math.sin(t * P.Idle.HeadBobHz * 2 * math.pi) * 8,
			tailPitch = 0,
		}
	end,
}

return Pigeon
