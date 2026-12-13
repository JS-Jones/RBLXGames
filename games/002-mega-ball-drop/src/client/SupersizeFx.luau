--!strict
--[[
	SupersizeFx (client): the world spectacle when ANY player Supersizes (owner 2026-12-13: "some sort of animation
	and effect for when people supersize"). On Fx:Supersize { userId, name, level }:
	- the character plays the power-up pose (Poser.power -> Shared/PowerPose: crouch, burst with arms up, roar, settle)
	- the character glows in the new tier's colour (a Highlight that fades out)
	- at the burst (PowerPose.BurstAt): a light pillar shoots up from the feet, a neon shockwave ring sweeps out along the
	  ground, a star burst bursts from the chest, and "S<level>" + "SUPERSIZE!" rise over the head
	- nearby players (<= 70 studs) feel a short camera shake and hear the Supersize sound (yours already plays it)
	All parts are client-side, anchored, non-colliding and cleaned up after ~3 s. Far characters (> 250 studs) are skipped.

	SupersizeFx.Start()     SupersizeFx.play(plr, level)   (tests / previews)
]]

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Ctx = require(script.Parent.Ctx)
local Poser = require(script.Parent.Poser)
local Audio = require(script.Parent.Fall.Audio)
local Fx = require(script.Parent.Fall.Fx)
local PowerPose = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("PowerPose") :: ModuleScript) :: any

local Theme = Ctx.Theme
local LocalPlayer = Players.LocalPlayer

local SupersizeFx = {}

local FAR = 250
local NEAR = 70
local folder: Folder? = nil

local function tierColor(level: number): Color3
	local tiers = (Theme.Ball and Theme.Ball.Tiers) or {}
	local n = #tiers
	if n == 0 then
		return Theme.Colors.Gold
	end
	return tiers[math.clamp(level + 1, 1, n)]
end

local function part(name: string, shape: Enum.PartType, size: Vector3, cf: CFrame, color: Color3, t: number): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = shape
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = Enum.Material.Neon
	p.Transparency = t
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = folder
	return p
end

local function tween(inst: Instance, secs: number, goal: { [string]: any }, style: Enum.EasingStyle?)
	TweenService:Create(inst, TweenInfo.new(secs, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goal):Play()
end

local function glow(char: Model, color: Color3)
	local h = Instance.new("Highlight")
	h.Name = "SupersizeGlow"
	h.FillColor = color
	h.OutlineColor = Color3.new(1, 1, 1)
	h.FillTransparency = 0.35
	h.OutlineTransparency = 0
	h.DepthMode = Enum.HighlightDepthMode.Occluded
	h.Parent = char
	task.delay(1.6, function()
		if h.Parent then
			tween(h, 1, { FillTransparency = 1, OutlineTransparency = 1 })
		end
	end)
	Debris:AddItem(h, 2.8)
end

local function burst(root: BasePart, level: number, color: Color3)
	local feet = root.Position - Vector3.new(0, 3, 0)
	-- light pillar: thin -> wide -> gone, 140 studs tall
	local pillar = part("Pillar", Enum.PartType.Cylinder, Vector3.new(140, 1, 1),
		CFrame.new(feet + Vector3.new(0, 70, 0)) * CFrame.Angles(0, 0, math.pi / 2), color, 0.15)
	tween(pillar, 0.25, { Size = Vector3.new(140, 7, 7) }, Enum.EasingStyle.Back)
	task.delay(0.45, function()
		tween(pillar, 0.9, { Size = Vector3.new(140, 0.2, 0.2), Transparency = 1 })
	end)
	Debris:AddItem(pillar, 1.6)
	-- shockwave ring on the ground: 2 -> 46 studs, fading
	local ring = part("Shockwave", Enum.PartType.Cylinder, Vector3.new(0.3, 2, 2),
		CFrame.new(feet + Vector3.new(0, 0.2, 0)) * CFrame.Angles(0, 0, math.pi / 2), color, 0.1)
	tween(ring, 0.9, { Size = Vector3.new(0.3, 46, 46), Transparency = 1 }, Enum.EasingStyle.Quart)
	Debris:AddItem(ring, 1.1)
	local ring2 = part("Shockwave2", Enum.PartType.Cylinder, Vector3.new(0.3, 2, 2),
		CFrame.new(feet + Vector3.new(0, 0.25, 0)) * CFrame.Angles(0, 0, math.pi / 2), Color3.new(1, 1, 1), 0.3)
	tween(ring2, 0.6, { Size = Vector3.new(0.3, 26, 26), Transparency = 1 }, Enum.EasingStyle.Quart)
	Debris:AddItem(ring2, 0.8)
	-- star burst from the chest
	local a = Instance.new("Attachment")
	a.Parent = root
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(color, Color3.new(1, 1, 1))
	e.LightEmission = 1
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.6), NumberSequenceKeypoint.new(1, 0) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(0.7, 1.3)
	e.Speed = NumberRange.new(22, 40)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Drag = 3
	e.Rate = 0
	e.Parent = a
	e:Emit(if Ctx.reducedMotion() then 30 else 90)
	Debris:AddItem(a, 2)
	-- "S2  SUPERSIZE!" rising over the head
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(260, 110)
	bb.StudsOffsetWorldSpace = Vector3.new(0, 4, 0)
	bb.AlwaysOnTop = true
	bb.LightInfluence = 0
	bb.Adornee = root
	local big = Instance.new("TextLabel")
	big.BackgroundTransparency = 1
	big.Size = UDim2.fromScale(1, 0.62)
	big.Font = Theme.Font or Enum.Font.FredokaOne
	big.TextScaled = true
	big.Text = "S" .. tostring(level)
	big.TextColor3 = color
	big.TextStrokeTransparency = 0
	big.Parent = bb
	local small = big:Clone()
	small.Position = UDim2.fromScale(0, 0.62)
	small.Size = UDim2.fromScale(1, 0.38)
	small.Text = "SUPERSIZE!"
	small.TextColor3 = Color3.new(1, 1, 1)
	small.Parent = bb
	bb.Parent = folder
	tween(bb, 2.2, { StudsOffsetWorldSpace = Vector3.new(0, 10, 0) })
	task.delay(1.5, function()
		tween(big, 0.7, { TextTransparency = 1, TextStrokeTransparency = 1 })
		tween(small, 0.7, { TextTransparency = 1, TextStrokeTransparency = 1 })
	end)
	Debris:AddItem(bb, 2.4)
end

function SupersizeFx.play(plr: Player, level: number)
	local char = plr.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not char or not root or not root:IsA("BasePart") then
		return
	end
	local cam = workspace.CurrentCamera
	local dist = if cam then (root.Position - cam.CFrame.Position).Magnitude else 0
	if dist > FAR then
		return
	end
	local color = tierColor(level)
	Poser.power(plr)
	glow(char, color)
	task.delay(PowerPose.BurstAt, function()
		if not root.Parent then
			return
		end
		burst(root, level, color)
		if plr == LocalPlayer or dist <= NEAR then
			Fx.shake(if plr == LocalPlayer then 0.6 else 0.3, 0.45)
		end
		if plr ~= LocalPlayer and dist <= NEAR then
			Audio.play("Supersize", 1, 0.45)
		end
	end)
end

function SupersizeFx.Start()
	local f = Instance.new("Folder")
	f.Name = "SupersizeFx"
	f.Parent = workspace
	folder = f
	Ctx.on("Fx:Supersize", function(p: any)
		if type(p) ~= "table" then
			return
		end
		local plr = Players:GetPlayerByUserId(tonumber(p.userId) or 0)
		if plr then
			SupersizeFx.play(plr, tonumber(p.level) or 1)
		end
	end)
end

return SupersizeFx
