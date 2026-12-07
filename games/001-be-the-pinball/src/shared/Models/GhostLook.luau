--!strict
--[[
	Models/GhostLook: tier looks for ghosts, the Rex and companions.

	ApplyGhostLook(model, look, isCompanion: boolean?)
		look = Theme.Tiers[id] / Theme.TiersByIndex[tier] (a TierLook), Theme.Rex or Theme.RexEcho (a RexLook),
		or Theme.Lantern (an OVERLAY: apply the tier/Rex look first, then the Lantern; re-apply the tier look to end it).
		Sets colour, material, transparency (the wisp rule: Limb parts +LimbExtraTransparency), Neon eyes (Shadow eyes
		1.3x), Rex teeth and bonk-star colours, and the visual scale (ScaleTo(look.Scale); companions keep their scale).
		Ghosts (not companions) also get:
		  - a Highlight named "GhostHighlight" (DepthMode Occluded; Lantern: AlwaysOnTop, fill T 1)
		  - a ParticleEmitter "Wisps" and, when the look has one, a PointLight "GhostLight" in the PrimaryPart
		Companions get the Companion* fields and never a Highlight, emitter or light.
		Attributes on the model: "Look" (tier id, "Rex" or "RexEcho"), "Lantern" (boolean).
	SetGhostHighlight(model, enabled)   Hunt's 24-nearest cap: toggles the GhostHighlight without touching the look
	FlickerOutline(model, hz?, duration?)   the Echo fade-in flicker (outline T 0 <-> 0.6); defaults from Theme.RexEcho.
		Spawns a thread; returns immediately.
]]

local Theme = require(script.Parent.Parent.Theme)

local C = Theme.Colors
local M = Theme.Materials

local GhostLook = {}

local HIGHLIGHT = "GhostHighlight"

local function highlightOf(model: Model, create: boolean): Highlight?
	local h = model:FindFirstChild(HIGHLIGHT)
	if h and h:IsA("Highlight") then
		return h
	end
	if not create then
		return nil
	end
	local nh = Instance.new("Highlight")
	nh.Name = HIGHLIGHT
	nh.Adornee = model
	nh.DepthMode = Enum.HighlightDepthMode.Occluded
	nh.Parent = model
	return nh
end

local function colorSeq(a: Color3, b: Color3?): ColorSequence
	return ColorSequence.new(a, b or a)
end

local function applyLantern(model: Model, look: any, isCompanion: boolean)
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			local role = p:GetAttribute("Role")
			if role == "Body" or role == "Belly" or role == "Shade" or role == "Mouth" or role == "Lid" or role == "Teeth" or role == "Crest" then
				p.Transparency = math.max(p.Transparency, look.BodyTransparency)
			elseif role == "Limb" then
				p.Transparency = math.max(p.Transparency, math.min(look.BodyTransparency + 0.1, 0.95))
			end
		end
	end
	if not isCompanion then
		local h = highlightOf(model, true) :: Highlight
		h.FillTransparency = look.HighlightFillTransparency
		h.DepthMode = look.DepthMode
		h.Enabled = true
	end
	model:SetAttribute("Lantern", true)
end

function GhostLook.ApplyGhostLook(model: Model, look: any, isCompanion: boolean?)
	local comp = isCompanion == true
	if look.Body == nil and look.DepthMode ~= nil then
		applyLantern(model, look, comp)
		return
	end
	local isRex = look.Id == nil
	local tierId: string = if isRex then (if look == Theme.RexEcho then "RexEcho" else "Rex") else look.Id

	local prevScale = model:GetScale()
	if prevScale ~= 1 then
		model:ScaleTo(1)
	end

	local bodyColor: Color3 = if comp and look.CompanionColor then look.CompanionColor else look.Body
	local material: Enum.Material = if comp and look.CompanionMaterial then look.CompanionMaterial else look.Material
	local bodyT: number = if comp and look.CompanionTransparency then look.CompanionTransparency else look.BodyTransparency
	local limbT = if comp then bodyT else math.min(bodyT + (look.LimbExtraTransparency or 0.2), 0.95)
	local eyeColor: Color3 = if comp and look.CompanionEye then look.CompanionEye else look.Eye
	local reflect: number = look.Reflectance or 0
	local eyeScale = if tierId == "Shadow" and not comp then 1.3 else 1
	local neonCrest = comp and tierId == "Shadow"

	for _, p in model:GetDescendants() do
		if not p:IsA("BasePart") then
			continue
		end
		local role = p:GetAttribute("Role")
		if role == "Body" or role == "Belly" or role == "Shade" or role == "Limb" or role == "Crest" then
			if role == "Crest" and neonCrest then
				p.Color = eyeColor
				p.Material = M.Glow
				p.Transparency = 0
				p.Reflectance = 0
			else
				p.Material = material
				p.Reflectance = reflect
				p.Transparency = if role == "Limb" then limbT else bodyT
				if role == "Belly" then
					p.Color = bodyColor:Lerp(C.White, 0.35)
				elseif role == "Shade" then
					p.Color = bodyColor:Lerp(Theme.Palette.Bark, 0.3)
				else
					p.Color = bodyColor
				end
			end
		elseif role == "Mouth" then
			p.Color = bodyColor:Lerp(C.Tar, 0.75)
			p.Material = material
			p.Reflectance = 0
			p.Transparency = math.min(bodyT * 0.5, 0.3)
		elseif role == "Lid" then
			p.Color = bodyColor
			p.Material = material
			p.Reflectance = reflect
			p.Transparency = math.min(bodyT, 0.12)
		elseif role == "Eye" then
			p.Color = eyeColor
			p.Material = M.Glow
			p.Transparency = 0
			local base = p:GetAttribute("BaseSize")
			if typeof(base) == "Vector3" then
				p.Size = base * eyeScale
			end
		elseif role == "Teeth" then
			p.Color = look.Teeth or Theme.Palette.Bone
			p.Material = M.Bone
			p.Transparency = math.min(bodyT * 0.5, 0.3)
		elseif role == "Star" then
			p.Color = look.BonkStars or C.EyeWhite
			p.Material = M.Glow
		end
	end

	local root = model.PrimaryPart
	if comp then
		local h = highlightOf(model, false)
		if h then
			h:Destroy()
		end
		if root then
			for _, name in { "Wisps", "GhostLight" } do
				local x = root:FindFirstChild(name)
				if x then
					x:Destroy()
				end
			end
		end
	else
		local h = highlightOf(model, true) :: Highlight
		h.FillColor = look.HighlightFill
		h.FillTransparency = look.HighlightFillTransparency
		h.OutlineColor = look.HighlightOutline
		h.OutlineTransparency = look.HighlightOutlineTransparency
		h.DepthMode = Enum.HighlightDepthMode.Occluded
		if root then
			local e = root:FindFirstChild("Wisps") :: ParticleEmitter?
			if not e then
				local ne = Instance.new("ParticleEmitter")
				ne.Name = "Wisps"
				ne.Parent = root
				e = ne
			end
			local em = e :: ParticleEmitter
			local alt: Color3? = look.ParticleAlt
			em.Color = colorSeq(look.Particle, alt)
			em.LightEmission = look.ParticleLightEmission
			em.Rate = look.ParticleRate
			em.Lifetime = NumberRange.new(1.0, 1.8)
			em.Speed = NumberRange.new(0.6, 1.6)
			em.SpreadAngle = Vector2.new(180, 180)
			em.Drag = 1
			em.Acceleration = Vector3.new(0, if tierId == "Ember" then 3 else 1.2, 0)
			local size = if tierId == "Shadow" then 1.4 elseif tierId == "Golden" then 0.6 else 0.9
			em.Size = NumberSequence.new(size, 0)
			em.Transparency = NumberSequence.new(if tierId == "Shadow" then 0.2 else 0.35, 1)
			em.LockedToPart = false

			local light = root:FindFirstChild("GhostLight") :: PointLight?
			if look.Light then
				if not light then
					local nl = Instance.new("PointLight")
					nl.Name = "GhostLight"
					nl.Shadows = false
					nl.Parent = root
					light = nl
				end
				local l = light :: PointLight
				l.Color = look.Light
				l.Range = look.LightRange
				l.Brightness = look.LightBrightness
				l.Enabled = true
			elseif light then
				light:Destroy()
			end
		end
	end

	local target = if comp then prevScale else (look.Scale or 1)
	if target ~= 1 then
		model:ScaleTo(target)
	end
	model:SetAttribute("Look", tierId)
	model:SetAttribute("Lantern", false)
end

function GhostLook.SetGhostHighlight(model: Model, enabled: boolean)
	local h = highlightOf(model, false)
	if h then
		h.Enabled = enabled
	end
end

function GhostLook.FlickerOutline(model: Model, hz: number?, duration: number?)
	local rate = hz or Theme.RexEcho.OutlineFlickerHz
	local time = duration or Theme.RexEcho.OutlineFlickerTime
	local h = highlightOf(model, false)
	if not h or rate <= 0 or time <= 0 then
		return
	end
	local base = h.OutlineTransparency
	task.spawn(function()
		local t0 = os.clock()
		local on = true
		while os.clock() - t0 < time and h.Parent do
			on = not on
			h.OutlineTransparency = if on then base else 0.6
			task.wait(1 / (rate * 2))
		end
		if h.Parent then
			h.OutlineTransparency = base
		end
	end)
end

return GhostLook
