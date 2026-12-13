--!strict
--[[
	PadGlow (client): the Supersize Pad's giant Mega Ball says "READY!" (owner 2026-12-13: "make the ball at the
	supersize thing glow and float with some simple animation to signify that its ready to supersize").
	Local to each player: only while YOU can afford your next Supersize (KitCoins >= GameState.supersizeCost, not MAX):
	- the "Statue" ball floats up 2.5 studs, bobs gently and spins slowly
	- it glows: a pulsing gold Highlight + a PointLight, and gold sparkles drift off it
	- the 8 "Halo" blocks orbit the ball
	When you can't afford it (or after you Supersize) everything eases back to the statue's resting place.
	Only the local client moves these anchored parts, so other players see their own state.

	PadGlow.Start()
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Ctx = require(script.Parent.Ctx)

local Theme = Ctx.Theme
local LocalPlayer = Players.LocalPlayer

local PadGlow = {}

local RISE = 2.5 -- studs the ball floats up when ready
local BOB = 0.6 -- studs of bob
local SPIN = 0.6 -- rad/s
local HALO_SPIN = 1.2 -- rad/s

local statue: BasePart? = nil
local statueHome: CFrame? = nil
local halos: { { part: BasePart, home: CFrame } } = {}
local hl: Highlight? = nil
local light: PointLight? = nil
local sparks: ParticleEmitter? = nil
local w = 0 -- 0 = resting, 1 = fully "ready"
local spin = 0
local haloSpin = 0

local function ready(): boolean
	local s = Ctx.state
	if type(s) ~= "table" then
		return false
	end
	local cost = tonumber(s.supersizeCost)
	if not cost or cost <= 0 then
		return false -- MAX tier
	end
	local coins = LocalPlayer:GetAttribute("KitCoins")
	return type(coins) == "number" and coins >= cost
end

local function find(): boolean
	if statue and statue.Parent then
		return true
	end
	local world = workspace:FindFirstChild("World")
	local pad = world and world:FindFirstChild("SupersizePad")
	local st = pad and pad:FindFirstChild("Statue", true)
	if not pad or not st or not st:IsA("BasePart") then
		return false
	end
	statue = st
	statueHome = st.CFrame
	table.clear(halos)
	for _, d in pad:GetDescendants() do
		if d.Name == "Halo" and d:IsA("BasePart") then
			table.insert(halos, { part = d, home = d.CFrame })
		end
	end
	local gold = Theme.Colors.Gold
	local h = Instance.new("Highlight")
	h.Name = "ReadyGlow"
	h.Adornee = st
	h.FillColor = gold
	h.OutlineColor = Color3.new(1, 1, 1)
	h.FillTransparency = 1
	h.OutlineTransparency = 1
	h.DepthMode = Enum.HighlightDepthMode.Occluded
	h.Parent = st
	hl = h
	local l = Instance.new("PointLight")
	l.Color = gold
	l.Range = 22
	l.Brightness = 0
	l.Parent = st
	light = l
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(gold, Color3.new(1, 1, 1))
	e.LightEmission = 1
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(1, 0) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(1, 1.8)
	e.Speed = NumberRange.new(1.5, 3)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Acceleration = Vector3.new(0, 2, 0)
	e.Rate = 0
	e.Parent = st
	sparks = e
	return true
end

local function step(dt: number)
	if not find() then
		return
	end
	local st, home = statue :: BasePart, statueHome :: CFrame
	local target = if ready() then 1 else 0
	w += (target - w) * math.min(1, dt * 3)
	if w < 0.002 and target == 0 then
		if st.CFrame ~= home then
			w = 0
			st.CFrame = home
			for _, h in halos do
				h.part.CFrame = h.home
			end
			if hl then
				hl.FillTransparency, hl.OutlineTransparency = 1, 1
			end
			if light then
				light.Brightness = 0
			end
			if sparks then
				sparks.Rate = 0
			end
		end
		return
	end
	local t = os.clock()
	spin = (spin + dt * SPIN * w) % (2 * math.pi)
	haloSpin = (haloSpin + dt * HALO_SPIN * w) % (2 * math.pi)
	local lift = w * (RISE + BOB * math.sin(t * 2.2))
	local centre = home.Position + Vector3.new(0, lift, 0)
	st.CFrame = CFrame.new(centre) * (home - home.Position) * CFrame.Angles(0, spin, 0)
	-- halos orbit the ball's (moving) centre
	local rot = CFrame.Angles(0, haloSpin, 0)
	for _, h in halos do
		local rel = h.home.Position - home.Position
		local cf = h.home - h.home.Position
		h.part.CFrame = CFrame.new(centre + rot:VectorToWorldSpace(rel)) * rot * cf
	end
	local pulse = 0.5 + 0.5 * math.sin(t * 4)
	if hl then
		hl.FillTransparency = 1 - w * (0.35 + 0.3 * pulse)
		hl.OutlineTransparency = 1 - w * 0.9
	end
	if light then
		light.Brightness = w * (2 + 2 * pulse)
	end
	if sparks then
		sparks.Rate = if w > 0.5 then 14 else 0
	end
end

function PadGlow.Start()
	RunService.RenderStepped:Connect(step)
end

return PadGlow
