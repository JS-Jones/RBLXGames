--!strict
--[[
	Models/Ghosts: the Ghost Raptor, Ghost Trike, Ghost Rex and the two squad companions.

	Frame: facing -Z, +Y up, pivot on the ground under the body (the feet). PrimaryPart = `Body`.
	Every part carries a "Role" attribute (Body, Belly, Shade, Mouth, Limb, Lid, Eye, Teeth, Star, Crest, Ring) that
	ApplyGhostLook reads. Builders give a neutral Fog look; call Models.ApplyGhostLook(model, look) for a tier.

	GhostRaptor(): Model   21 parts. Named: Body, Head, Jaw, EyeL, EyeR, Crest, CrestL, CrestR, FootL, FootR, Tail1..3
	GhostTrike(): Model    17 parts. Named: Body, Head, Frill, EyeL, EyeR (+ LidL/LidR half-lids)
	GhostRex(): Model      31 parts. Named: Body, Head, Jaw, EyeL, EyeR, TeethTop(+L/R), TeethBottom(+L/R), MouthTop, MouthBottom, ArmL, ArmR,
	                       Star1..3 (hidden: Transparency 1)
	CompanionRaptor() / CompanionTrike(): Model   8 parts each, 0.25 scale built in. Named: Body, EyeBar, Ring

	Animation helpers (anchored CFrame setters; call them every frame you animate, after any PivotTo):
	SetJaw(rex, open: number)       0..1 -> the Jaw (and TeethBottom*) hinge 0..35 deg down at the jaw's back end
	SetRexArms(rex, wave: number)   -1..1 -> the tiny arms swing +-40 deg in opposite phase (Rampage wave)
	SetRexStars(rex, t: number?)    t = seconds since RexBonk: 3 stars circle the head for Theme bonk time (1.2 s);
	                                nil or t >= 1.2 hides them
	SetMastery(companion, stars)    0 hides the Ring; 1..3 shows it Neon in Bronze / Silver / Gold (T 0.3)
]]

local Theme = require(script.Parent.Parent.Theme)
local Util = require(script.Parent.Util)

local C = Theme.Colors
local M = Theme.Materials
local add = Util.add
local rad = math.rad

local Ghosts = {}

local FOG = Theme.Tiers.Fog
local JAW_MAX = rad(35)
local BONK_TIME = 1.2

local function v(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end

local function at(x: number, y: number, z: number, rx: number?, ry: number?, rz: number?): CFrame
	return CFrame.new(x, y, z) * CFrame.Angles(rad(rx or 0), rad(ry or 0), rad(rz or 0))
end

-- a ghost body part in the neutral Fog look
local function gp(model: Model, name: string, shape: string, size: Vector3, cf: CFrame, role: string): BasePart
	local color = FOG.Body
	local mat = M.Bone
	if role == "Eye" then
		color = FOG.Eye
		mat = M.Glow
	elseif role == "Teeth" then
		color = Theme.Palette.Bone
	elseif role == "Star" then
		color = C.EyeWhite
		mat = M.Glow
	end
	local p = add(model, name, shape, size, cf, color, mat)
	p.CastShadow = false
	Util.role(p, role)
	if role == "Eye" then
		p:SetAttribute("BaseSize", size)
	elseif role == "Star" then
		p.Transparency = 1
	elseif role ~= "Teeth" then
		p.Transparency = if role == "Limb" then FOG.BodyTransparency + FOG.LimbExtraTransparency else FOG.BodyTransparency
	end
	return p
end

-- relative CFrame storage (scale-aware) so the setters survive ScaleTo
local function scaled(cf: CFrame, s: number): CFrame
	return cf - cf.Position + cf.Position * s
end

local function bodyOf(model: Model): BasePart?
	return model.PrimaryPart
end

---------------------------------------------------------------------------------------------------------------------
-- Ghost Raptor
---------------------------------------------------------------------------------------------------------------------
function Ghosts.GhostRaptor(): Model
	local m = Instance.new("Model")
	m.Name = "GhostRaptor"
	local body = gp(m, "Body", "Block", v(3.6, 3.4, 5), at(0, 4.7, 0.6, 18), "Body")
	gp(m, "Neck", "Block", v(1.8, 3.0, 1.8), at(0, 6.6, -1.8, -22), "Body")
	gp(m, "Head", "Block", v(2.8, 2.4, 3.4), at(0, 8.0, -3.0, -4), "Body")
	gp(m, "Snout", "Wedge", v(2.4, 1.4, 2.2), at(0, 7.5, -5.6), "Body")
	gp(m, "Jaw", "Block", v(2.2, 0.8, 3), at(0, 6.55, -4.9, -10), "Body")
	gp(m, "EyeL", "Ball", v(1.2, 1.2, 1.2), at(-1.25, 8.65, -4.0), "Eye")
	gp(m, "EyeR", "Ball", v(1.2, 1.2, 1.2), at(1.25, 8.65, -4.0), "Eye")
	-- signature: a 3-spike crest across the head, the tallest in the middle, swept back
	gp(m, "Crest", "Wedge", v(0.6, 1.9, 1.5), at(0, 10.05, -2.4), "Body")
	gp(m, "CrestL", "Wedge", v(0.5, 1.4, 1.2), at(-0.8, 9.75, -2.5, 0, 0, 16), "Body")
	gp(m, "CrestR", "Wedge", v(0.5, 1.4, 1.2), at(0.8, 9.75, -2.5, 0, 0, -16), "Body")
	gp(m, "ArmL", "Block", v(0.6, 1.6, 0.6), at(-1.5, 5.3, -2.0, -40), "Body")
	gp(m, "ArmR", "Block", v(0.6, 1.6, 0.6), at(1.5, 5.3, -2.0, -40), "Body")
	gp(m, "ThighL", "Block", v(1.4, 2.6, 2.2), at(-1.15, 3.5, 0.6, -15), "Body")
	gp(m, "ThighR", "Block", v(1.4, 2.6, 2.2), at(1.15, 3.5, 0.6, -15), "Body")
	gp(m, "ShinL", "Block", v(1, 2.4, 1), at(-1.15, 1.6, 0.9, 20), "Limb")
	gp(m, "ShinR", "Block", v(1, 2.4, 1), at(1.15, 1.6, 0.9, 20), "Limb")
	gp(m, "FootL", "Wedge", v(1.4, 0.9, 2.4), at(-1.15, 0.45, -0.1), "Limb")
	gp(m, "FootR", "Wedge", v(1.4, 0.9, 2.4), at(1.15, 0.45, -0.1), "Limb")
	gp(m, "Tail1", "Block", v(2.4, 2.2, 2.8), at(0, 5.0, 3.9, -6), "Body")
	gp(m, "Tail2", "Block", v(1.7, 1.6, 2.6), at(0, 5.35, 6.4, -6), "Limb")
	gp(m, "Tail3", "Wedge", v(1.1, 1.3, 2.6), at(0, 5.6, 8.9, -6, 180), "Limb")
	m:SetAttribute("Species", "Raptor")
	return Util.finish(m, body)
end

---------------------------------------------------------------------------------------------------------------------
-- Ghost Trike
---------------------------------------------------------------------------------------------------------------------
function Ghosts.GhostTrike(): Model
	local m = Instance.new("Model")
	m.Name = "GhostTrike"
	local body = gp(m, "Body", "Block", v(6, 4.6, 7.5), at(0, 3.9, 0.8), "Body")
	gp(m, "Head", "Block", v(4.4, 3.6, 3.6), at(0, 4.0, -3.9), "Body")
	gp(m, "Beak", "Wedge", v(3, 2.4, 2), at(0, 3.0, -6.6), "Body")
	gp(m, "NoseHorn", "Wedge", v(0.8, 1.4, 1.1), at(0, 4.85, -5.9, 10), "Body")
	gp(m, "HornL", "Wedge", v(1, 1, 4), at(-1.35, 6.3, -5.3, 25), "Body")
	gp(m, "HornR", "Wedge", v(1, 1, 4), at(1.35, 6.3, -5.3, 25), "Body")
	-- signature: the big round frill, tilted back so it reads from above
	gp(m, "Frill", "Cylinder", v(0.9, 7.2, 7.2), at(0, 6.3, -1.6, 25) * CFrame.Angles(0, rad(90), 0), "Body")
	gp(m, "FrillRim", "Cylinder", v(0.5, 8.0, 8.0), at(0, 6.4, -1.15, 25) * CFrame.Angles(0, rad(90), 0), "Shade")
	gp(m, "EyeL", "Ball", v(1.1, 1.1, 1.1), at(-1.85, 4.75, -5.45), "Eye")
	gp(m, "EyeR", "Ball", v(1.1, 1.1, 1.1), at(1.85, 4.75, -5.45), "Eye")
	gp(m, "LidL", "Block", v(1.35, 0.6, 1.35), at(-1.85, 5.2, -5.45, 8), "Lid")
	gp(m, "LidR", "Block", v(1.35, 0.6, 1.35), at(1.85, 5.2, -5.45, 8), "Lid")
	gp(m, "LegFL", "Block", v(1.6, 2.2, 1.6), at(-2.3, 1.1, -1.8), "Limb")
	gp(m, "LegFR", "Block", v(1.6, 2.2, 1.6), at(2.3, 1.1, -1.8), "Limb")
	gp(m, "LegBL", "Block", v(1.6, 2.2, 1.6), at(-2.3, 1.1, 3.4), "Limb")
	gp(m, "LegBR", "Block", v(1.6, 2.2, 1.6), at(2.3, 1.1, 3.4), "Limb")
	gp(m, "Tail", "Wedge", v(2.6, 2.4, 4), at(0, 3.4, 6.4, 0, 180), "Limb")
	m:SetAttribute("Species", "Trike")
	return Util.finish(m, body)
end

---------------------------------------------------------------------------------------------------------------------
-- Ghost Rex
---------------------------------------------------------------------------------------------------------------------
local JAW_HINGE = Vector3.new(0, 12.5, -4.6)

function Ghosts.GhostRex(): Model
	local m = Instance.new("Model")
	m.Name = "GhostRex"
	local body = gp(m, "Body", "Block", v(8, 8, 10), at(0, 10.0, 0.6, 15), "Body")
	gp(m, "Belly", "Block", v(6.6, 5, 7), at(0, 8.4, -1.5, 15), "Belly")
	gp(m, "Neck", "Block", v(5, 5.5, 4), at(0, 13.2, -3.9, -20), "Body")
	gp(m, "Head", "Block", v(6.4, 5.4, 8), at(0, 15.2, -5.6), "Body")
	gp(m, "Snout", "Block", v(5.6, 2.6, 3.4), at(0, 14.0, -10.2), "Body")
	gp(m, "Brow", "Block", v(6.6, 1.4, 2.4), at(0, 17.7, -8.7, -6), "Shade")
	gp(m, "EyeL", "Ball", v(1.6, 1.6, 1.6), at(-2.15, 16.35, -9.35), "Eye")
	gp(m, "EyeR", "Ball", v(1.6, 1.6, 1.6), at(2.15, 16.35, -9.35), "Eye")
	-- blunt cartoon teeth: wedges hanging from the snout (fixed) ...
	gp(m, "TeethTopL", "Wedge", v(1.1, 1.1, 1.1), at(-1.8, 12.2, -11.1, 0, 0, 180), "Teeth")
	gp(m, "TeethTop", "Wedge", v(1.1, 1.1, 1.1), at(0, 12.2, -11.1, 0, 0, 180), "Teeth")
	gp(m, "TeethTopR", "Wedge", v(1.1, 1.1, 1.1), at(1.8, 12.2, -11.1, 0, 0, 180), "Teeth")
	-- ... and the hinged lower jaw (flat top, thin chin), its teeth ride with it
	local jaw = gp(m, "Jaw", "Wedge", v(5.2, 1.6, 7), at(0, 11.7, -8.1, 0, 0, 180), "Body")
	-- dark mouth plates (roof fixed, floor rides the jaw) so the open mouth reads as a hole
	gp(m, "MouthTop", "Block", v(4.8, 0.3, 6.2), at(0, 12.62, -8.6), "Mouth")
	local tb = {
		gp(m, "MouthBottom", "Block", v(4.2, 0.2, 5.6), at(0, 12.55, -8.1), "Mouth"),
		gp(m, "TeethBottomL", "Wedge", v(1, 1.1, 1), at(-1.6, 13.05, -10.5), "Teeth"),
		gp(m, "TeethBottom", "Wedge", v(1, 1.1, 1), at(0, 13.05, -10.5), "Teeth"),
		gp(m, "TeethBottomR", "Wedge", v(1, 1.1, 1), at(1.6, 13.05, -10.5), "Teeth"),
	}
	-- signature: comically tiny arms
	-- (outboard of the jaw so they stay visible beside it when it's open)
	local armL = gp(m, "ArmL", "Block", v(1.1, 2.4, 1.1), at(-3.25, 10.2, -5.9, -70), "Body")
	local armR = gp(m, "ArmR", "Block", v(1.1, 2.4, 1.1), at(3.25, 10.2, -5.9, -70), "Body")
	gp(m, "ThighL", "Block", v(3.2, 6, 5), at(-3.5, 7.0, 1.4, -12), "Body")
	gp(m, "ThighR", "Block", v(3.2, 6, 5), at(3.5, 7.0, 1.4, -12), "Body")
	gp(m, "ShinL", "Block", v(2.2, 5, 2.2), at(-3.5, 3.3, 2.2, 18), "Limb")
	gp(m, "ShinR", "Block", v(2.2, 5, 2.2), at(3.5, 3.3, 2.2, 18), "Limb")
	gp(m, "FootL", "Block", v(2.8, 1.6, 4.6), at(-3.5, 0.8, 0.9), "Limb")
	gp(m, "FootR", "Block", v(2.8, 1.6, 4.6), at(3.5, 0.8, 0.9), "Limb")
	-- tail: one continuous taper, tops stepping down, held out level (no staircase)
	gp(m, "Tail1", "Block", v(5.6, 5, 4.4), at(0, 10.0, 6.7, -3), "Body")
	gp(m, "Tail2", "Block", v(3.8, 3.6, 3.8), at(0, 10.3, 10.4, -3), "Body")
	gp(m, "Tail3", "Wedge", v(2.2, 2.8, 3.8), at(0, 10.2, 14.1, -3, 180), "Limb")
	for i = 1, 3 do
		gp(m, "Star" .. i, "Ball", v(1.2, 1.2, 1.2), at(0, 20 + i * 0.01, -5.6), "Star")
	end
	m:SetAttribute("Species", "Rex")

	-- hinge data for SetJaw (relative to Body at scale 1)
	local hinge = CFrame.new(JAW_HINGE)
	jaw:SetAttribute("HingeRel", body.CFrame:Inverse() * hinge)
	jaw:SetAttribute("JawRel", hinge:Inverse() * jaw.CFrame)
	for _, t in tb do
		t:SetAttribute("JawRel", hinge:Inverse() * t.CFrame)
	end
	for _, arm in { armL, armR } do
		local shoulder = CFrame.new(arm.Position.X, 11.0, -5.0)
		arm:SetAttribute("ShoulderRel", body.CFrame:Inverse() * shoulder)
		arm:SetAttribute("ArmRel", shoulder:Inverse() * arm.CFrame)
	end
	return Util.finish(m, body)
end

function Ghosts.SetJaw(model: Model, open: number)
	local body = bodyOf(model)
	local jaw = model:FindFirstChild("Jaw")
	if not body or not jaw or not jaw:IsA("BasePart") then
		return
	end
	local hingeRel = jaw:GetAttribute("HingeRel")
	if typeof(hingeRel) ~= "CFrame" then
		return
	end
	local s = model:GetScale()
	local hinge = body.CFrame * scaled(hingeRel, s) * CFrame.Angles(-JAW_MAX * math.clamp(open, 0, 1), 0, 0)
	for _, name in { "Jaw", "MouthBottom", "TeethBottomL", "TeethBottom", "TeethBottomR" } do
		local p = model:FindFirstChild(name)
		if p and p:IsA("BasePart") then
			local rel = p:GetAttribute("JawRel")
			if typeof(rel) == "CFrame" then
				p.CFrame = hinge * scaled(rel, s)
			end
		end
	end
end

function Ghosts.SetRexArms(model: Model, wave: number)
	local body = bodyOf(model)
	if not body then
		return
	end
	local s = model:GetScale()
	local a = rad(40) * math.clamp(wave, -1, 1)
	for i, name in { "ArmL", "ArmR" } do
		local arm = model:FindFirstChild(name)
		if arm and arm:IsA("BasePart") then
			local sh = arm:GetAttribute("ShoulderRel")
			local rel = arm:GetAttribute("ArmRel")
			if typeof(sh) == "CFrame" and typeof(rel) == "CFrame" then
				local sign = if i == 1 then 1 else -1
				arm.CFrame = body.CFrame * scaled(sh, s) * CFrame.Angles(a * sign, 0, 0) * scaled(rel, s)
			end
		end
	end
end

function Ghosts.SetRexStars(model: Model, t: number?)
	local body = bodyOf(model)
	local head = model:FindFirstChild("Head")
	if not body or not head or not head:IsA("BasePart") then
		return
	end
	local s = model:GetScale()
	local show = t ~= nil and t >= 0 and t < BONK_TIME
	for i = 1, 3 do
		local star = model:FindFirstChild("Star" .. i)
		if star and star:IsA("BasePart") then
			if show then
				local ang = (t :: number) * math.pi * 2 * 1.4 + (i - 1) * math.pi * 2 / 3
				local r = 3.6 * s
				local top = head.CFrame * CFrame.new(0, head.Size.Y / 2 + 1.4 * s, 0)
				star.CFrame = CFrame.new(top.Position + Vector3.new(math.cos(ang) * r, math.sin(ang * 2) * 0.3 * s, math.sin(ang) * r))
				star.Transparency = 0
			else
				star.Transparency = 1
			end
		end
	end
end

---------------------------------------------------------------------------------------------------------------------
-- Companions (0.25 scale built in, <= 8 parts, no Highlight ever)
---------------------------------------------------------------------------------------------------------------------
local function ring(m: Model, y: number): BasePart
	local r = add(m, "Ring", "Cylinder", v(0.1, 3, 3), Util.vcyl(v(0, y, 0)), C.Bronze, M.Glow)
	r.Transparency = 1
	Util.role(r, "Ring")
	return r
end

local function compEyeBar(m: Model, size: Vector3, cf: CFrame): BasePart
	local e = gp(m, "EyeBar", "Block", size, cf, "Eye")
	return e
end

function Ghosts.CompanionRaptor(): Model
	local m = Instance.new("Model")
	m.Name = "CompanionRaptor"
	local body = gp(m, "Body", "Block", v(0.9, 0.85, 1.25), at(0, 1.05, 0.15, 12), "Body")
	gp(m, "Head", "Block", v(0.75, 0.65, 0.9), at(0, 1.62, -0.6), "Body")
	gp(m, "Snout", "Wedge", v(0.6, 0.4, 0.55), at(0, 1.5, -1.3), "Body")
	gp(m, "Crest", "Wedge", v(0.3, 0.5, 0.6), at(0, 2.18, -0.55), "Crest")
	compEyeBar(m, v(0.95, 0.27, 0.27), at(0, 1.72, -0.85))
	gp(m, "Tail", "Wedge", v(0.6, 0.6, 1.0), at(0, 1.1, 1.2, -6, 180), "Body")
	gp(m, "Legs", "Block", v(0.75, 0.65, 0.4), at(0, 0.33, 0.15), "Limb")
	ring(m, 0.05)
	m:SetAttribute("Species", "Raptor")
	m:SetAttribute("Companion", true)
	return Util.finish(m, body)
end

function Ghosts.CompanionTrike(): Model
	local m = Instance.new("Model")
	m.Name = "CompanionTrike"
	local body = gp(m, "Body", "Block", v(1.6, 1.15, 1.9), at(0, 0.95, 0.2), "Body")
	gp(m, "Head", "Block", v(1.1, 0.9, 0.9), at(0, 1.0, -0.95), "Body")
	gp(m, "Frill", "Cylinder", v(0.25, 1.8, 1.8), at(0, 1.5, -0.5, 25) * CFrame.Angles(0, rad(90), 0), "Crest")
	gp(m, "Horn", "Wedge", v(0.3, 0.3, 0.9), at(0, 1.55, -1.45, 25), "Body")
	compEyeBar(m, v(1.2, 0.27, 0.27), at(0, 1.18, -1.2))
	gp(m, "Tail", "Wedge", v(0.65, 0.6, 1.0), at(0, 0.8, 1.6, 0, 180), "Body")
	gp(m, "Legs", "Block", v(1.4, 0.5, 1.4), at(0, 0.25, 0.2), "Limb")
	ring(m, 0.05)
	m:SetAttribute("Species", "Trike")
	m:SetAttribute("Companion", true)
	return Util.finish(m, body)
end

function Ghosts.SetMastery(model: Model, stars: number)
	local r = model:FindFirstChild("Ring")
	if not r or not r:IsA("BasePart") then
		return
	end
	local n = math.clamp(math.floor(stars), 0, 3)
	if n == 0 then
		r.Transparency = 1
	else
		r.Color = Theme.MedalOrder[n]
		r.Material = M.Glow
		r.Transparency = 0.3
	end
end

return Ghosts
