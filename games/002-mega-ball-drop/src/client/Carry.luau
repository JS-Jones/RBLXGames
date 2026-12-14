--!strict
--[[
	Carry: the two-arm overhead carry pose (Shared/CarryPose) and the client-side Mega Ball stack for EVERY
	character whose player has Carry > 0 (contract §1.2). Nothing is welded and nothing is replicated.

	Carry.Start()
	Carry.predictPop()      your DROP press pops the top ball at once (input feels instant); the Carry attribute
	                        catches up a moment later
	Stack: up to Theme.Ball.StackVisible (6) balls at 0.9x each, a spring sway that grows with height, a "x N" badge
	on the top ball beyond 6, the owner's equipped trail (BallTrail) on the top ball, and a soft PointLight that grows with N. Supersize tier (BallTier) recolours and grows
	the base ball.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local Ctx = require(script.Parent.Ctx)
local FallMath = require(script.Parent.FallMath)
local Audio = require(script.Parent.Fall.Audio)
local Cosmetics = require(script.Parent.Cosmetics)

local Theme = Ctx.Theme
local B = Theme.Ball
local LocalPlayer = Players.LocalPlayer

local Carry = {}

type Rec = {
	balls: { BasePart },
	shown: number,
	badge: BillboardGui?,
	badgeText: TextLabel?,
	light: PointLight?,
	motors: { [string]: Instance }, -- Motor6D (R6) or AnimationConstraint (R15 after Roblox's joint upgrade)
	char: Model?,
	tier: number,
	sway: number,
	swayV: number,
	lastYaw: number,
}

local recs: { [Player]: Rec } = {}
local folder: Folder? = nil
local predicted: number? = nil
local predictedAt = 0

local function carryOf(plr: Player): number
	local n = plr:GetAttribute("Carry")
	local c = if type(n) == "number" then n else 0
	if plr == LocalPlayer and predicted then
		if os.clock() - predictedAt > 1.5 or c <= predicted then
			predicted = nil
		else
			c = predicted
		end
	end
	return c
end

function Carry.predictPop()
	local c = LocalPlayer:GetAttribute("Carry")
	if type(c) ~= "number" or c <= 0 then
		return
	end
	predicted = c - 1
	predictedAt = os.clock()
end

local function ballSize(i: number, tier: number): number
	local base = math.min(B.Diameter + B.SupersizeGrow * tier, B.SupersizeMax)
	return base * B.StackScale ^ (i - 1)
end

local function tierColor(tier: number): Color3
	return B.Tiers[math.clamp(tier + 1, 1, #B.Tiers)]
end

local function makeBall(i: number, tier: number): BasePart
	local s = ballSize(i, tier)
	local p = Instance.new("Part")
	p.Name = "MegaBall" .. i
	p.Shape = Enum.PartType.Ball
	p.Size = Vector3.one * s
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.Material = B.Material
	p.Color = tierColor(tier)
	-- The carried ball's neon band (style.md: "+1 Neon band on the carried ball only")
	local band = Instance.new("Part")
	band.Name = "Band"
	band.Shape = Enum.PartType.Cylinder
	band.Size = Vector3.new(s * 0.16, s * 1.01, s * 1.01)
	band.Anchored = true
	band.CanCollide = false
	band.CanQuery = false
	band.CanTouch = false
	band.Massless = true
	band.Material = Enum.Material.Neon
	band.Color = if tier >= B.TierNeonBandFrom then Theme.Colors.Gold else Theme.Colors.Pink
	band.Parent = p
	p.Parent = folder
	return p
end

local function clearBalls(r: Rec)
	for _, p in r.balls do
		p:Destroy()
	end
	table.clear(r.balls)
	r.badge = nil
	r.badgeText = nil
	r.light = nil
	r.shown = 0
end

local function popBall(p: BasePart)
	-- The popped ball shrinks into a flash (it is poured by the server).
	Cosmetics.clear(p) -- a shaped ball goes back to a ball for the pop
	local band = p:FindFirstChild("Band")
	if band then
		band:Destroy()
	end
	p.Material = Enum.Material.Neon
	TweenService:Create(p, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.In), { Size = Vector3.zero, Transparency = 1 }):Play()
	Debris:AddItem(p, 0.25)
end

local function ensureBadge(r: Rec)
	local top = r.balls[#r.balls]
	if not top then
		return
	end
	if r.badge and r.badge.Parent == top then
		return
	end
	if r.badge then
		r.badge:Destroy()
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
	l.TextStrokeColor3 = Theme.Colors.Flash
	l.TextStrokeTransparency = 0
	l.Parent = bb
	bb.Parent = top
	r.badge = bb
	r.badgeText = l
end

local function rebuild(plr: Player, r: Rec, n: number)
	local tierAttr = plr:GetAttribute("BallTier")
	local tier = if type(tierAttr) == "number" then tierAttr else 0
	-- owner 2026-12-14: the carried stack takes the player's equipped shape (BallShape)
	local shape = Cosmetics.shapeIndex(plr:GetAttribute("BallShape"))
	if tier ~= r.tier or shape ~= (r :: any).shape then
		clearBalls(r)
		r.tier = tier;
		(r :: any).shape = shape
	end
	local want = math.min(n, B.StackVisible)
	while #r.balls > want do
		local p = table.remove(r.balls) :: BasePart
		if r.badge and r.badge.Parent == p then
			r.badge = nil
			r.badgeText = nil
		end
		if r.light and r.light.Parent == p then
			r.light = nil
		end
		popBall(p)
	end
	while #r.balls < want do
		local i = #r.balls + 1
		local p = makeBall(i, tier)
		if shape > 1 then
			local band = p:FindFirstChild("Band")
			if band then
				band:Destroy() -- the neon band belongs to the round ball
			end
			Cosmetics.shape(p, shape, p.Size.X)
		end
		table.insert(r.balls, p)
		-- A new ball pops in (the stack visibly grows on pick-up).
		local full = p.Size
		p.Size = full * 0.2
		TweenService:Create(p, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Size = full }):Play()
		if plr == LocalPlayer then
			Audio.play("Whump", 0.8 + i * 0.07, 0.6)
		end
	end
	if n > B.StackVisible then
		ensureBadge(r)
		local t = r.badgeText
		if t then
			t.Text = FallMath.fill(Ctx.Content.Fall.Bin, tostring(n))
		end
		local base = r.balls[1]
		if base and not r.light then
			local light = Instance.new("PointLight")
			light.Color = Theme.Colors.Pink
			light.Range = 14
			light.Parent = base
			r.light = light
		end
		if r.light then
			r.light.Brightness = math.min(0.5 + 0.1 * (n // 10), 2)
		end
	else
		if r.badge then
			r.badge:Destroy()
			r.badge = nil
			r.badgeText = nil
		end
		if r.light then
			r.light:Destroy()
			r.light = nil
		end
	end
	-- QA-31: the equipped trail streams from the top ball of the carried stack (everyone sees it)
	local top = r.balls[#r.balls]
	if top then
		Cosmetics.carryTrail(top, plr:GetAttribute("BallTrail"), plr == LocalPlayer)
	end
	r.shown = n
end

local PoseProps = require(Ctx.Shared:WaitForChild("PoseProps") :: ModuleScript) :: any

local function findMotors(char: Model): { [string]: Instance }
	return (PoseProps.joints(char))
end

local function rigOf(char: Model): string
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum and hum.RigType == Enum.HumanoidRigType.R6 then
		return "R6"
	end
	return "R15"
end

local function getRec(plr: Player): Rec
	local r = recs[plr]
	if not r then
		r = {
			balls = {},
			shown = 0,
			badge = nil,
			badgeText = nil,
			light = nil,
			motors = {},
			char = nil,
			tier = 0,
			sway = 0,
			swayV = 0,
			lastYaw = 0,
		}
		recs[plr] = r
	end
	return r
end

-- Pose: every character with Carry > 0, after the Animator, so the legs still walk.
local function pose()
	local CarryPose = Ctx.CarryPose
	if not CarryPose then
		return
	end
	local t = os.clock()
	local cam = workspace.CurrentCamera
	for _, plr in Players:GetPlayers() do
		local char = plr.Character
		local n = carryOf(plr)
		if not char or n <= 0 then
			continue
		end
		local root = char.PrimaryPart
		if cam and root and (root.Position - cam.CFrame.Position).Magnitude > 150 then
			continue -- distance cull
		end
		local r = getRec(plr)
		if r.char ~= char or next(r.motors) == nil then
			r.char = char
			r.motors = findMotors(char)
		end
		local ok, transforms = pcall(CarryPose.transforms, rigOf(char), t, n)
		if ok and type(transforms) == "table" then
			for name, cf in transforms do
				local m = r.motors[name]
				if m and m.Parent then
					(m :: any).Transform = cf
				end
			end
		end
	end
end

-- Stack: positioned from the Head every frame, with a spring sway that grows with height.
local function stack(dt: number)
	local t = os.clock()
	for _, plr in Players:GetPlayers() do
		local r = getRec(plr)
		local n = carryOf(plr)
		local char = plr.Character
		local head = char and char:FindFirstChild("Head")
		if n <= 0 or not head or not head:IsA("BasePart") then
			if #r.balls > 0 then
				rebuild(plr, r, 0)
			end
			continue
		end
		if n ~= r.shown or #r.balls ~= math.min(n, B.StackVisible) then
			rebuild(plr, r, n)
		end
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		local yaw = 0
		if hrp and hrp:IsA("BasePart") then
			local look = hrp.CFrame.LookVector
			yaw = math.atan2(-look.X, -look.Z)
			-- Turning kicks the spring so the totem wobbles.
			local dYaw = (yaw - r.lastYaw + math.pi) % (2 * math.pi) - math.pi
			r.swayV += dYaw * 2
			local speed = hrp.AssemblyLinearVelocity.Magnitude
			r.swayV += math.sin(t * 9) * math.min(speed, 30) * 0.0006
		end
		r.lastYaw = yaw
		-- Damped spring toward a slow idle sway (±WobbleDeg at the top, WobblePeriod).
		local idle = math.rad(B.WobbleDeg) * 0.35 * math.sin(t * 2 * math.pi / B.WobblePeriod)
		r.swayV += (idle - r.sway) * 40 * dt
		r.swayV *= math.exp(-4 * dt)
		r.sway = math.clamp(r.sway + r.swayV * dt, -0.35, 0.35)
		local heightK = math.min(#r.balls, B.StackVisible) / B.StackVisible
		local base = CFrame.new(head.Position + Vector3.new(0, head.Size.Y * 0.5 + B.HeadGap, 0)) * CFrame.Angles(0, yaw, 0)
		local cf = base
		local prevR = 0
		for i, p in r.balls do
			local rad = p.Size.Y * 0.5
			local tilt = r.sway * (0.4 + heightK) * (i / B.StackVisible)
			cf = cf * CFrame.new(0, prevR, 0) * CFrame.Angles(0, 0, tilt / math.max(i, 1)) * CFrame.new(0, rad, 0)
			prevR = rad
			Cosmetics.place(p, cf)
			local band = p:FindFirstChild("Band")
			if band and band:IsA("BasePart") then
				band.CFrame = cf * CFrame.Angles(0, 0, math.rad(90))
			end
		end
	end
end

-- owner 2026-12-14: the Ball Pile shows YOUR equipped shape (local only; everyone sees their own)
local pileHome: { [BasePart]: CFrame } = {}
local pileD: { [BasePart]: number } = {}
local function shapePile()
	local world = workspace:FindFirstChild("World")
	local pile = world and world:FindFirstChild("BallPile", true)
	if not pile then
		return
	end
	local idx = Cosmetics.shapeIndex(LocalPlayer:GetAttribute("BallShape"))
	for _, d in pile:GetDescendants() do
		if d.Name == "PileBall" and d:IsA("BasePart") then
			local home = pileHome[d]
			if not home then
				home = d.CFrame
				pileHome[d] = home
				pileD[d] = d.Size.X -- the round ball's size, before any shape changes it
			end
			Cosmetics.shape(d, idx, pileD[d])
			Cosmetics.place(d, home :: CFrame)
		end
	end
end

function Carry.Start()
	local f = Instance.new("Folder")
	f.Name = "ClientCarry"
	f.Parent = workspace
	folder = f
	LocalPlayer:GetAttributeChangedSignal("BallShape"):Connect(shapePile)
	task.spawn(function()
		local world = workspace:WaitForChild("World", 60)
		if world then
			world:WaitForChild("BallPile", 60)
			shapePile()
		end
	end)
	RunService.PreSimulation:Connect(pose)
	RunService.RenderStepped:Connect(stack)
	Players.PlayerRemoving:Connect(function(plr)
		local r = recs[plr]
		if r then
			clearBalls(r)
			recs[plr] = nil
		end
	end)
end

return Carry
