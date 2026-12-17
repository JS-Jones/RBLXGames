--!strict
--[[
	Carry (client, Rock Tycoon; forked from 002's Carry): what you carry, drawn client-side (nothing welded or
	replicated).
	- BALLS: 002's two-arm overhead pose (Shared/CarryPose) and the overhead stack from the player's `Carry` count and
	  `CarryKind` (the look of the newest kind, Theme.Balls): up to Theme.Ball.StackVisible balls at 0.9x each, a spring
	  sway that grows with height, a "xN" badge beyond the visible stack, a soft light that grows with N, a Whump per
	  ball popping in (pitch rising) and a pop-out per ball while pouring.
	- ROCKS: a rock bundle on your back from `Pack` (count) tinted by GameState.pack tiers (Theme.Ores): one chunk per
	  rock up to 8, packed in a 2-wide grid behind the torso, and the bundle bobs as you walk.

	Carry.Start()
	Carry.rockAnchor(): Vector3?    where rocks fly to when mined (your back)
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local Ctx = require(script.Parent.Ctx)
local FallMath = require(script.Parent.FallMath)
local Audio = require(script.Parent.Fall.Audio)

local Theme = Ctx.Theme
local B = Theme.Ball
local LocalPlayer = Players.LocalPlayer

local Carry = {}

local folder: Folder? = nil
local balls: { BasePart } = {}
local shownKind = ""
local shown = 0
local badge: BillboardGui? = nil
local badgeText: TextLabel? = nil
local light: PointLight? = nil
local sway, swayV, lastYaw = 0, 0, 0
local motors: { [string]: Instance } = {}
local motorChar: Model? = nil

local rocks: { BasePart } = {}
local rockKey = ""

local function num(name: string): number
	local v = LocalPlayer:GetAttribute(name)
	return if type(v) == "number" then v else 0
end

local function part(name: string, size: Vector3, color: Color3, mat: Enum.Material, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	if shape then
		p.Shape = shape
	end
	p.Size = size
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Massless = true
	p.Color = color
	p.Material = mat
	p.Parent = folder
	return p
end

-- Balls ---------------------------------------------------------------------------------------------------------------
local function makeBall(i: number, kind: string): BasePart
	local s = B.Diameter * B.StackScale ^ (i - 1)
	local look = Ctx.ballLook(kind)
	local p = part("CarryBall" .. i, Vector3.one * s, look.Color or Theme.Colors.Marble, look.Material or Enum.Material.SmoothPlastic, Enum.PartType.Ball)
	p.Reflectance = look.Reflectance or 0
	local bandSpec = look.Band
	local band = part("Band", Vector3.new(s * 0.16, s * 1.01, s * 1.01), if type(bandSpec) == "table" then bandSpec.color else Theme.Colors.Gold, Enum.Material.Neon, Enum.PartType.Cylinder)
	band.Parent = p
	return p
end

local function popBall(p: BasePart)
	local band = p:FindFirstChild("Band")
	if band then
		band:Destroy()
	end
	p.Material = Enum.Material.Neon
	TweenService:Create(p, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.In), { Size = Vector3.zero, Transparency = 1 }):Play()
	Debris:AddItem(p, 0.25)
end

local function clearBalls()
	for _, p in balls do
		p:Destroy()
	end
	table.clear(balls)
	badge, badgeText, light = nil, nil, nil
	shown = 0
end

local function rebuild(n: number, kind: string)
	if kind ~= shownKind then
		clearBalls()
		shownKind = kind
	end
	local want = math.min(n, B.StackVisible)
	while #balls > want do
		local p = table.remove(balls) :: BasePart
		if badge and badge.Parent == p then
			badge, badgeText = nil, nil
		end
		if light and light.Parent == p then
			light = nil
		end
		popBall(p)
	end
	local grew = false
	while #balls < want do
		local i = #balls + 1
		local p = makeBall(i, kind)
		table.insert(balls, p)
		local full = p.Size
		p.Size = full * 0.2
		TweenService:Create(p, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Size = full }):Play()
		Audio.play("Whump", 0.8 + i * 0.07, 0.6)
		grew = true
	end
	if n > shown and not grew and n > B.StackVisible then
		Audio.play("Whump", 1.3, 0.4)
	end
	if n > B.StackVisible then
		local top = balls[#balls]
		if top and (not badge or badge.Parent ~= top) then
			if badge then
				badge:Destroy()
			end
			local bb = Instance.new("BillboardGui")
			bb.Name = "CountBadge"
			bb.Size = UDim2.fromOffset(110, 56)
			bb.StudsOffsetWorldSpace = Vector3.new(0, top.Size.Y * 0.5 + 1.6, 0)
			bb.AlwaysOnTop = true
			bb.MaxDistance = 220
			bb.Adornee = top
			local l = Instance.new("TextLabel")
			l.BackgroundTransparency = 1
			l.Size = UDim2.fromScale(1, 1)
			l.Font = Theme.UI.Font
			l.TextScaled = true
			l.TextColor3 = Theme.Colors.Gold
			l.TextStrokeColor3 = Theme.UI.TextStroke
			l.TextStrokeTransparency = 0
			l.Parent = bb
			bb.Parent = top
			badge, badgeText = bb, l
		end
		if badgeText then
			badgeText.Text = FallMath.fill(Ctx.Content.Hud.Carry, n)
		end
		local base = balls[1]
		if base and not light then
			local pl = Instance.new("PointLight")
			pl.Color = Theme.Colors.Gold
			pl.Range = 14
			pl.Parent = base
			light = pl
		end
		if light then
			light.Brightness = math.min(0.5 + 0.1 * (n // 10), 2)
		end
	else
		if badge then
			badge:Destroy()
			badge, badgeText = nil, nil
		end
		if light then
			light:Destroy()
			light = nil
		end
	end
	shown = n
end

local function isJoint(d: Instance): boolean
	return d:IsA("Motor6D") or d.ClassName == "AnimationConstraint"
end

local function pose()
	local CarryPose = Ctx.CarryPose
	local char = LocalPlayer.Character
	local n = num("Carry")
	if not CarryPose or not char or n <= 0 then
		return
	end
	if motorChar ~= char or next(motors) == nil then
		motorChar = char
		table.clear(motors)
		for _, d in char:GetDescendants() do
			if isJoint(d) then
				motors[d.Name] = d
			end
		end
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	local rig = if hum and hum.RigType == Enum.HumanoidRigType.R6 then "R6" else "R15"
	local ok, transforms = pcall(CarryPose.transforms, rig, os.clock(), n)
	if ok and type(transforms) == "table" then
		for name, cf in transforms do
			local m = motors[name]
			if m and m.Parent then
				pcall(function()
					(m :: any).Transform = cf
				end)
			end
		end
	end
end

local function stackStep(dt: number)
	local n = num("Carry")
	local char = LocalPlayer.Character
	local head = char and char:FindFirstChild("Head")
	if n <= 0 or not head or not head:IsA("BasePart") then
		if #balls > 0 then
			rebuild(0, shownKind)
		end
		return
	end
	local kind = Ctx.ballKind(LocalPlayer:GetAttribute("CarryKind"))
	if n ~= shown or kind ~= shownKind or #balls ~= math.min(n, B.StackVisible) then
		rebuild(n, kind)
	end
	local t = os.clock()
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local yaw = lastYaw
	if hrp and hrp:IsA("BasePart") then
		local look = hrp.CFrame.LookVector
		yaw = math.atan2(-look.X, -look.Z)
		local dYaw = (yaw - lastYaw + math.pi) % (2 * math.pi) - math.pi
		swayV += dYaw * 2
		local speed = hrp.AssemblyLinearVelocity.Magnitude
		swayV += math.sin(t * 9) * math.min(speed, 30) * 0.0006
	end
	lastYaw = yaw
	local idle = math.rad(B.WobbleDeg) * 0.35 * math.sin(t * 2 * math.pi / B.WobblePeriod)
	swayV += (idle - sway) * 40 * dt
	swayV *= math.exp(-4 * dt)
	sway = math.clamp(sway + swayV * dt, -0.35, 0.35)
	local heightK = math.min(#balls, B.StackVisible) / B.StackVisible
	local cf = CFrame.new(head.Position + Vector3.new(0, head.Size.Y * 0.5 + B.HeadGap, 0)) * CFrame.Angles(0, yaw, 0)
	local prevR = 0
	for i, p in balls do
		local rad = p.Size.Y * 0.5
		local tilt = sway * (0.4 + heightK) * (i / B.StackVisible)
		cf = cf * CFrame.new(0, prevR, 0) * CFrame.Angles(0, 0, tilt / math.max(i, 1)) * CFrame.new(0, rad, 0)
		prevR = rad
		p.CFrame = cf
		local band = p:FindFirstChild("Band")
		if band and band:IsA("BasePart") then
			band.CFrame = cf * CFrame.Angles(0, 0, math.rad(90))
		end
	end
end

-- Rocks on your back --------------------------------------------------------------------------------------------------
local function packTiers(n: number): { string }
	local s = Ctx.state
	local list = type(s) == "table" and type(s.pack) == "table" and s.pack or {}
	local out = {}
	for i = 1, math.min(n, 8) do
		out[i] = if type(list[i]) == "string" then list[i] else "stone"
	end
	return out
end

local function torso(): BasePart?
	local char = LocalPlayer.Character
	local t = char and (char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso"))
	return if t and t:IsA("BasePart") then t else nil
end

function Carry.rockAnchor(): Vector3?
	local t = torso()
	if t then
		return (t.CFrame * CFrame.new(0, 0.3, t.Size.Z * 0.5 + 1)).Position
	end
	return nil
end

local function rocksStep()
	local n = num("Pack")
	local tiers = packTiers(n)
	local key = table.concat(tiers, ",")
	if key ~= rockKey then
		rockKey = key
		for _, r in rocks do
			r:Destroy()
		end
		table.clear(rocks)
		local size = (B.RockSize or 2) * 0.55
		for i, tier in tiers do
			local look = Ctx.oreLook(tier)
			local r = part("PackRock" .. i, Vector3.new(size, size * 0.85, size), look.Ore or Theme.Colors.Marble, look.OreMaterial or Enum.Material.Slate)
			r.Reflectance = look.Reflectance or 0
			table.insert(rocks, r)
			local full = r.Size
			r.Size = full * 0.3
			TweenService:Create(r, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Size = full }):Play()
		end
	end
	local t = torso()
	if not t or #rocks == 0 then
		for _, r in rocks do
			r.CFrame = CFrame.new(0, -500, 0)
		end
		return
	end
	local bob = math.sin(os.clock() * 8) * 0.06
	local size = (B.RockSize or 2) * 0.55
	for i, r in rocks do
		local col = (i - 1) % 2
		local row = (i - 1) // 2
		local off = CFrame.new((col - 0.5) * size * 1.05, -0.6 + row * size * 0.85 + bob, t.Size.Z * 0.5 + size * 0.55)
		r.CFrame = t.CFrame * off * CFrame.Angles(i * 0.7, i * 1.3, i * 0.4)
	end
end

function Carry.Start()
	local f = Instance.new("Folder")
	f.Name = "RTClientCarry"
	f.Parent = workspace
	folder = f
	RunService.PreSimulation:Connect(pose)
	RunService.RenderStepped:Connect(function(dt)
		stackStep(dt)
		rocksStep()
	end)
	LocalPlayer.CharacterAdded:Connect(function()
		motorChar = nil
	end)
end

return Carry
