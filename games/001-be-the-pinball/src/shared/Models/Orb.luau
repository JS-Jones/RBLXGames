--!strict
--[[
	Models/Orb: the player orb, its skins and trails, the mannequin and the demo orb.

	Orb(radius?): Model   pivot = the shell centre. Built at D 8 then ScaleTo(radius / 4) (default radius 4).
	                      Parts: Shell (Primary, Glass), Sheen, Sheen2 (+ AccentA/AccentB per skin). PointLight "Light"
	                      in Shell. Starts with the Classic skin.
	ApplyOrbSkin(orb, skinId)   any Theme.OrbSkins id (unknown -> orb_classic). Keeps the orb's current scale.
	                            Adds AccentA/B and a ParticleEmitter "SkinFx" in Shell when the skin has them.
	                            Sets attribute "Skin". The Light range is Theme's range at radius 4; Table/Orbs scales it.
	StepOrbSkin(orb, t)         per-frame skin animation (client): hue cycles (Aurora, Spectral), the Magma Heart light
	                            pulse, Lava Lamp blob bob, Storm bolt flicker. Cheap; no-op for static skins.
	ApplyTrail(orb, trailId)    a Trail "SkinTrail" between Shell attachments "TrailTop"/"TrailBottom" (spaced to the
	                            widest width factor x D, so width = factor x D at any ScaleTo) + "TrailSparkles"
	                            emitter. "trail_none" (or unknown) removes them. Sets attribute "Trail".
	Mannequin(pose, look): Model  pose "Cheer" | "Stand", look "Kid" | "Statue"; 5.6 tall, faces -Z,
	                            pivot at the feet. 11 parts. Named: Head (Primary), Mouth
	DemoOrb(skinId?): Model     an Orb with a Kid Cheer mannequin standing inside (feet 2.8 below the centre).
	                            Pivot = the shell centre. 14 parts.
]]

local Theme = require(script.Parent.Parent.Theme)
local Util = require(script.Parent.Util)

local C = Theme.Colors
local M = Theme.Materials
local add = Util.add
local rad = math.rad

local Orb = {}

local D = 8
local R = D / 2

local function v(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end

local function scaled(cf: CFrame, s: number): CFrame
	return cf - cf.Position + cf.Position * s
end

local function withScale(model: Model, fn: () -> ())
	local s = model:GetScale()
	if s ~= 1 then
		model:ScaleTo(1)
	end
	fn()
	if s ~= 1 then
		model:ScaleTo(s)
	end
end

---------------------------------------------------------------------------------------------------------------------
-- Mannequin
---------------------------------------------------------------------------------------------------------------------
function Orb.Mannequin(pose: string?, look: string?): Model
	local cheer = pose ~= "Stand"
	local colors = if look == "Statue" then Theme.Mannequin.Statue else Theme.Mannequin.Kid
	local m = Instance.new("Model")
	m.Name = "Mannequin"
	local head = add(m, "Head", "Block", v(1.8, 1.8, 1.8), CFrame.new(0, 4.3, 0), colors.Skin)
	add(m, "Cap", "Block", v(1.9, 0.6, 1.9), CFrame.new(0, 5.3, 0), colors.Cap)
	add(m, "Brim", "Block", v(1.9, 0.2, 1), CFrame.new(0, 5.1, -1.35), colors.Brim)
	add(m, "EyeL", "Block", v(0.35, 0.5, 0.1), CFrame.new(-0.42, 4.55, -0.92), colors.Face)
	add(m, "EyeR", "Block", v(0.35, 0.5, 0.1), CFrame.new(0.42, 4.55, -0.92), colors.Face)
	add(m, "Mouth", "Block", v(0.7, 0.45, 0.1), CFrame.new(0, 3.9, -0.92), colors.Face)
	add(m, "Torso", "Block", v(1.8, 1.8, 1), CFrame.new(0, 2.5, 0), colors.Shirt)
	add(m, "LegL", "Block", v(0.8, 1.6, 0.8), CFrame.new(-0.45, 0.8, 0), colors.Pants)
	add(m, "LegR", "Block", v(0.8, 1.6, 0.8), CFrame.new(0.45, 0.8, 0), colors.Pants)
	for i, sx in { -1, 1 } do
		local name = if i == 1 then "ArmL" else "ArmR"
		local cf
		if cheer then
			local shoulder = v(1.2 * sx, 3.15, 0)
			cf = CFrame.new(shoulder) * CFrame.Angles(0, 0, rad(-22 * sx)) * CFrame.new(0, 0.8, 0)
		else
			cf = CFrame.new(1.25 * sx, 2.55, 0)
		end
		add(m, name, "Block", v(0.7, 1.6, 0.7), cf, colors.Skin)
	end
	m:SetAttribute("Pose", if cheer then "Cheer" else "Stand")
	return Util.finish(m, head)
end

---------------------------------------------------------------------------------------------------------------------
-- Orb
---------------------------------------------------------------------------------------------------------------------
local SHEEN_DIR = v(-1, 1.1, -1).Unit
local SHEEN2_DIR = v(1, -0.5, 1).Unit

function Orb.Orb(radius: number?): Model
	local m = Instance.new("Model")
	m.Name = "Orb"
	local shell = add(m, "Shell", "Ball", v(D, D, D), CFrame.new(), C.White, M.Glass)
	local sheen = add(m, "Sheen", "Ball", Vector3.one * D * 0.22, CFrame.new(SHEEN_DIR * (R - 0.55)), C.White, M.Glow)
	local sheen2 = add(m, "Sheen2", "Ball", Vector3.one * D * 0.1, CFrame.new(SHEEN2_DIR * (R - 0.25)), C.White, M.Glow)
	sheen.CastShadow = false
	sheen2.CastShadow = false
	local light = Instance.new("PointLight")
	light.Name = "Light"
	light.Shadows = false
	light.Parent = shell
	Util.finish(m, shell)
	Orb.ApplyOrbSkin(m, "orb_classic")
	local r = radius or R
	if r ~= R then
		m:ScaleTo(r / R)
	end
	return m
end

-- a part on the shell surface along `dir`, its Z axis along the normal
local function surface(m: Model, shell: BasePart, name: string, shape: string, size: Vector3, dir: Vector3, out: number, roll: number, color: Color3, mat: Enum.Material): BasePart
	local d = dir.Unit
	local pos = d * (R + out)
	local cf = CFrame.lookAt(pos, pos + d) * CFrame.Angles(0, 0, rad(roll))
	local p = add(m, name, shape, size, shell.CFrame * cf, color, mat)
	p.CastShadow = false
	p:SetAttribute("Rest", cf)
	return p
end

local PARTICLES: { [string]: { speed: NumberRange, life: NumberRange, size: NumberSequence, accel: Vector3, drag: number, locked: boolean? } } = {
	Bubbles = { speed = NumberRange.new(0.5, 1), life = NumberRange.new(1, 1.6), size = NumberSequence.new(0.35, 0.5), accel = v(0, 2.5, 0), drag = 1 },
	Fireflies = { speed = NumberRange.new(0.5, 1.5), life = NumberRange.new(1.5, 2.5), size = NumberSequence.new(0.3, 0), accel = Vector3.zero, drag = 2 },
	Sparks = { speed = NumberRange.new(6, 10), life = NumberRange.new(0.2, 0.4), size = NumberSequence.new(0.3, 0), accel = Vector3.zero, drag = 3 },
	Flame = { speed = NumberRange.new(1, 3), life = NumberRange.new(0.4, 0.8), size = NumberSequence.new(1.2, 0), accel = v(0, 6, 0), drag = 1 },
	Snow = { speed = NumberRange.new(0.3, 0.8), life = NumberRange.new(1.6, 2.4), size = NumberSequence.new(0.3, 0.2), accel = v(0, -2, 0), drag = 1 },
	Aurora = { speed = NumberRange.new(0.4, 1), life = NumberRange.new(1.2, 1.8), size = NumberSequence.new(0.7, 0), accel = v(0, 1, 0), drag = 1 },
	Embers = { speed = NumberRange.new(1, 2), life = NumberRange.new(1, 1.5), size = NumberSequence.new(0.35, 0), accel = v(0, 4, 0), drag = 1 },
	Stars = { speed = NumberRange.new(0, 0.2), life = NumberRange.new(2, 3), size = NumberSequence.new(0.25, 0.2), accel = Vector3.zero, drag = 0, locked = true },
	Leaves = { speed = NumberRange.new(0.6, 1.2), life = NumberRange.new(1.6, 2.4), size = NumberSequence.new(0.45, 0.3), accel = v(0, -1, 0), drag = 1 },
	Wisps = { speed = NumberRange.new(0.6, 1.2), life = NumberRange.new(1.2, 1.8), size = NumberSequence.new(0.8, 0), accel = v(0, 1.2, 0), drag = 1 },
	Rainbow = { speed = NumberRange.new(1.5, 2.5), life = NumberRange.new(0.8, 1.2), size = NumberSequence.new(0.5, 0), accel = Vector3.zero, drag = 1 },
}

local function seq(colors: { Color3 }): ColorSequence
	if #colors == 1 then
		return ColorSequence.new(colors[1])
	end
	local kps = {}
	for i, c in colors do
		table.insert(kps, ColorSequenceKeypoint.new((i - 1) / (#colors - 1), c))
	end
	return ColorSequence.new(kps)
end

function Orb.ApplyOrbSkin(orb: Model, skinId: string)
	local id = if Theme.OrbSkins[skinId] then skinId else "orb_classic"
	local skin = Theme.OrbSkins[id]
	local shell = orb:FindFirstChild("Shell") :: BasePart?
	if not shell then
		return
	end
	local sh = shell :: BasePart
	withScale(orb, function()
		sh.Color = skin.Shell
		sh.Transparency = math.max(skin.ShellTransparency, 0.35)
		sh.Reflectance = skin.Reflectance
		local sheen = orb:FindFirstChild("Sheen") :: BasePart?
		local sheen2 = orb:FindFirstChild("Sheen2") :: BasePart?
		if sheen then
			sheen.Color = skin.Sheen
			sheen.Transparency = skin.SheenTransparency
		end
		if sheen2 then
			sheen2.Color = skin.Sheen
			sheen2.Transparency = math.min(skin.SheenTransparency + 0.1, 0.9)
		end
		local light = sh:FindFirstChild("Light") :: PointLight?
		if light then
			light.Color = skin.Light
			light.Brightness = skin.LightBrightness
			light.Range = skin.LightRange
		end
		for _, name in { "AccentA", "AccentB" } do
			local a = orb:FindFirstChild(name)
			if a then
				a:Destroy()
			end
		end
		local ac = skin.AccentColor
		local kind = skin.Accent
		if kind == "Blobs" then
			surface(orb, sh, "AccentA", "Ball", Vector3.one * 1.9, v(-1, -0.3, 0.6), -1.6, 0, ac, M.Glow)
			surface(orb, sh, "AccentB", "Ball", Vector3.one * 1.5, v(1, 0.4, 0.7), -1.4, 0, ac, M.Glow)
		elseif kind == "Bolt" then
			surface(orb, sh, "AccentA", "Block", v(0.35, 2.4, 0.2), v(-0.8, 0.5, -0.9), 0.02, 28, ac, M.Glow)
			surface(orb, sh, "AccentB", "Block", v(0.35, 2.0, 0.2), v(-0.75, 0.05, -1.05), 0.02, -30, ac, M.Glow)
		elseif kind == "Cracks" then
			surface(orb, sh, "AccentA", "Block", v(0.25, 2.2, 0.2), v(-0.9, 0.3, -0.7), 0.02, 35, ac, M.Glow)
			surface(orb, sh, "AccentB", "Block", v(0.25, 1.8, 0.2), v(0.8, -0.4, -0.8), 0.02, -20, ac, M.Glow)
		elseif kind == "Crystals" then
			surface(orb, sh, "AccentA", "Block", v(0.8, 0.8, 1.8), v(-0.6, -0.9, -0.5), 0.2, 45, ac, M.Glow)
			surface(orb, sh, "AccentB", "Block", v(0.6, 0.6, 1.4), v(0.7, -0.8, -0.3), 0.15, 45, ac, M.Glow)
		elseif kind == "Spots" then
			surface(orb, sh, "AccentA", "Ball", Vector3.one * 1.3, v(-0.8, 0.2, -0.8), -0.35, 0, ac, M.Glow)
			surface(orb, sh, "AccentB", "Ball", Vector3.one * 1.0, v(0.9, -0.5, -0.4), -0.3, 0, ac, M.Glow)
		elseif kind == "Rim" then
			local rim = add(orb, "AccentA", "Ball", Vector3.one * (D + 0.5), sh.CFrame, ac, M.Fx)
			rim:SetAttribute("Rest", CFrame.new())
		end
		local fx = sh:FindFirstChild("SkinFx") :: ParticleEmitter?
		local def = PARTICLES[skin.ParticleKind]
		if def and #skin.Particles > 0 then
			if not fx then
				local nf = Instance.new("ParticleEmitter")
				nf.Name = "SkinFx"
				nf.Parent = sh
				fx = nf
			end
			local e = fx :: ParticleEmitter
			e.Color = seq(skin.Particles)
			e.Rate = skin.ParticleRate
			e.LightEmission = skin.ParticleLightEmission
			e.Speed = def.speed
			e.Lifetime = def.life
			e.Size = def.size
			e.Acceleration = def.accel
			e.Drag = def.drag
			e.LockedToPart = def.locked == true
			e.SpreadAngle = Vector2.new(180, 180)
			e.Shape = Enum.ParticleEmitterShape.Sphere
			e.ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward
			e.Transparency = NumberSequence.new(0.1, 1)
		elseif fx then
			fx:Destroy()
		end
	end)
	orb:SetAttribute("Skin", id)
end

function Orb.StepOrbSkin(orb: Model, t: number)
	local id = orb:GetAttribute("Skin")
	local skin = if type(id) == "string" then Theme.OrbSkins[id] else nil
	local shell = orb:FindFirstChild("Shell") :: BasePart?
	if not skin or not shell then
		return
	end
	local sh = shell :: BasePart
	local light = sh:FindFirstChild("Light") :: PointLight?
	if skin.HueCycle > 0 then
		local hue = (t / skin.HueCycle) % 1
		local c = Color3.fromHSV(hue, skin.HueSaturation, 1)
		local comp = Color3.fromHSV((hue + 0.5) % 1, skin.HueSaturation, 1)
		if skin.ParticleKind == "Rainbow" then
			sh.Color = c
		end
		for _, name in { "Sheen", "Sheen2" } do
			local p = orb:FindFirstChild(name) :: BasePart?
			if p then
				p.Color = if skin.ParticleKind == "Rainbow" then comp else c
			end
		end
		if light then
			light.Color = c
		end
	end
	if skin.LightPulse > 0 and light then
		light.Brightness = skin.LightBrightness * (0.7 + 0.5 * (0.5 + 0.5 * math.sin(t * math.pi * 2 / skin.LightPulse)))
	end
	if skin.Accent == "Blobs" or skin.Accent == "Bolt" then
		local s = orb:GetScale()
		for i, name in { "AccentA", "AccentB" } do
			local p = orb:FindFirstChild(name) :: BasePart?
			local rest = p and p:GetAttribute("Rest")
			if p and typeof(rest) == "CFrame" then
				if skin.Accent == "Blobs" then
					local bob = CFrame.new(0, math.sin(t * 1.3 + i * 2) * 0.7, 0)
					p.CFrame = sh.CFrame * scaled(bob * rest, s)
				else
					p.Transparency = if math.floor(t * 9 + i) % 6 == 0 then 0.8 else 0
				end
			end
		end
	end
end

function Orb.ApplyTrail(orb: Model, trailId: string)
	local shell = orb:FindFirstChild("Shell") :: BasePart?
	if not shell then
		return
	end
	local sh = shell :: BasePart
	local look = Theme.Trails[trailId]
	withScale(orb, function()
		for _, name in { "SkinTrail", "TrailSparkles", "TrailTop", "TrailBottom" } do
			local x = sh:FindFirstChild(name)
			if x then
				x:Destroy()
			end
		end
		if not look or #look.Colors == 0 then
			return
		end
		local widest = math.max(look.Width0, look.Width1, 0.05)
		local half = widest * D / 2
		local a0 = Instance.new("Attachment")
		a0.Name = "TrailTop"
		a0.Position = v(0, half, 0)
		a0.Parent = sh
		local a1 = Instance.new("Attachment")
		a1.Name = "TrailBottom"
		a1.Position = v(0, -half, 0)
		a1.Parent = sh
		local tr = Instance.new("Trail")
		tr.Name = "SkinTrail"
		tr.Attachment0 = a0
		tr.Attachment1 = a1
		tr.Color = seq(look.Colors)
		tr.Transparency = NumberSequence.new(look.Transparency0, look.Transparency1)
		tr.WidthScale = NumberSequence.new(look.Width0 / widest, look.Width1 / widest)
		tr.Lifetime = look.Lifetime
		tr.LightEmission = look.LightEmission
		tr.FaceCamera = look.FaceCamera
		tr.MinLength = look.MinLength
		tr.Parent = sh
		if #look.Sparkles > 0 and look.SparkleRate > 0 then
			local e = Instance.new("ParticleEmitter")
			e.Name = "TrailSparkles"
			e.Color = seq(look.Sparkles)
			e.Rate = look.SparkleRate
			e.LightEmission = 1
			e.Speed = NumberRange.new(0.3, 1)
			e.Lifetime = NumberRange.new(0.4, 0.8)
			e.Size = NumberSequence.new(0.45, 0)
			e.SpreadAngle = Vector2.new(180, 180)
			e.Shape = Enum.ParticleEmitterShape.Sphere
			e.Parent = sh
		end
	end)
	orb:SetAttribute("Trail", if look and #look.Colors > 0 then trailId else "trail_none")
end

function Orb.DemoOrb(skinId: string?): Model
	local orb = Orb.Orb(R)
	orb.Name = "DemoOrb"
	local man = Orb.Mannequin("Cheer", "Kid")
	man:PivotTo(CFrame.new(0, -Theme.Mannequin.Height / 2, 0))
	man.Parent = orb
	Orb.ApplyOrbSkin(orb, skinId or "orb_classic")
	return orb
end

return Orb
