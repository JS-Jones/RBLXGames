--!strict
--[[
	Models/Cosmetics: Dash trails and poof debris from Models/Looks (owner: world-builder; design/cosmetics.md).
	Used by the lobby previews; the gameplay View/Fx may call the same functions (client) so looks match.

	Cosmetics.trail(pigeon: Model, key, enabled?): { Trail }
		Adds (or replaces) the two Dash Trails "Dash_L" / "Dash_R" between attachments 0.25 apart at the wing tips
		(WingL.TipL / WingR.TipR from Models.Birds.Attach). enabled default true (gameplay turns them on for the dash
		+ 0.15 s). Golden Comet adds a "DashSparkle" emitter on Body (enabled with the trail). Glide trails untouched.
	Cosmetics.poof(parent: Instance, key, pos: Vector3): Model
		One-shot debris burst at pos (<= 16 anchored-free parts with velocities, fade + Debris cleanup 1.4 s) and a
		sparkle burst for Fireworks / Gold Coins. The white puff + "POOF!" stamp + feathers stay the gameplay Fx's.
]]

local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")

local Util = require(script.Parent.Util)
local Looks = require(script.Parent.Looks)

local Cosmetics = {}

local rad = math.rad

local function seq(colors: { Color3 }, hard: boolean?): ColorSequence
	if #colors == 1 then
		return ColorSequence.new(colors[1])
	end
	local keys = {}
	if hard then
		local n = #colors
		for i, c in colors do
			local a, b = (i - 1) / n, i / n
			table.insert(keys, ColorSequenceKeypoint.new(a, c))
			table.insert(keys, ColorSequenceKeypoint.new(if i == n then 1 else math.max(a, b - 0.001), c))
		end
	else
		for i, c in colors do
			table.insert(keys, ColorSequenceKeypoint.new((i - 1) / (#colors - 1), c))
		end
	end
	return ColorSequence.new(keys)
end

function Cosmetics.trail(pigeon: Model, key: string, enabled: boolean?): { Trail }
	local lk = (Looks.Trails :: any)[key] or Looks.Trails.FeatherStreak
	local out = {}
	for _, s in { "L", "R" } do
		local wing = pigeon:FindFirstChild("Wing" .. s)
		local tip = wing and wing:FindFirstChild("Tip" .. s)
		if wing and tip and tip:IsA("Attachment") then
			local old = wing:FindFirstChild("Dash_" .. s)
			if old then
				old:Destroy()
			end
			local scale = pigeon:GetScale()
			local a0 = wing:FindFirstChild("DashA0_" .. s) :: Attachment?
			if not a0 then
				local n0 = Instance.new("Attachment")
				n0.Name = "DashA0_" .. s
				n0.Position = tip.Position + Vector3.new(0, 0.125 * scale, 0)
				n0.Parent = wing
				local n1 = Instance.new("Attachment")
				n1.Name = "DashA1_" .. s
				n1.Position = tip.Position - Vector3.new(0, 0.125 * scale, 0)
				n1.Parent = wing
				a0 = n0
			end
			local t = Instance.new("Trail")
			t.Name = "Dash_" .. s
			t.Attachment0 = a0
			t.Attachment1 = wing:FindFirstChild("DashA1_" .. s) :: Attachment
			t.Color = seq(lk.colors, lk.hard)
			t.Transparency = NumberSequence.new(lk.transparency or 0, 1)
			t.WidthScale = NumberSequence.new(1, 0)
			t.Lifetime = lk.lifetime
			t.LightEmission = lk.light
			t.FaceCamera = true
			t.MinLength = 0.05
			t.Enabled = enabled ~= false
			t:SetAttribute("Width", lk.width)
			t.Parent = wing
			-- Trails draw between the attachments: widen the pair to the look's width
			local half = lk.width / 2 * scale
			a0.Position = tip.Position + Vector3.new(0, half, 0)
			local a1 = t.Attachment1
			if a1 then
				a1.Position = tip.Position - Vector3.new(0, half, 0)
			end
			table.insert(out, t)
		end
	end
	local body = pigeon:FindFirstChild("Body")
	if body then
		local old = body:FindFirstChild("DashSparkle")
		if old then
			old:Destroy()
		end
		if lk.sparkle then
			local e = Instance.new("ParticleEmitter")
			e.Name = "DashSparkle"
			e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
			e.Color = ColorSequence.new(lk.sparkle)
			e.Rate = 40
			e.Lifetime = NumberRange.new(0.5)
			e.Size = NumberSequence.new(0.5, 0)
			e.Speed = NumberRange.new(0.5, 2)
			e.SpreadAngle = Vector2.new(180, 180)
			e.LightEmission = 0.8
			e.Enabled = enabled ~= false
			e.Parent = body
		end
	end
	return out
end

local function piece(m: Model, shape: string, color: Color3, rng: Random): BasePart
	local p: BasePart
	if shape == "chip" then
		p = Util.add(m, "Debris", "Block", Vector3.new(0.4, 0.05, 0.25), CFrame.new(), color)
	elseif shape == "coin" then
		p = Util.add(m, "Debris", "Cylinder", Vector3.new(0.12, 0.8, 0.8), CFrame.new(), color, Enum.Material.Metal)
	elseif shape == "spark" then
		p = Util.add(m, "Debris", "Ball", Vector3.one * 0.3, CFrame.new(), color, Enum.Material.Neon)
	elseif shape == "duck" then
		p = Util.add(m, "Debris", "Ball", Vector3.one * 0.9, CFrame.new(), color)
		local h = Util.add(m, "DuckHead", "Ball", Vector3.one * 0.6, CFrame.new(0, 0.45, -0.3), color)
		local b = Util.add(m, "DuckBill", "Wedge", Vector3.new(0.25, 0.15, 0.25), CFrame.new(0, 0.42, -0.65), Looks.Palette.DuckBill)
		for _, q in { h, b } do
			q.Anchored = false
			local w = Instance.new("WeldConstraint")
			w.Part0 = p
			w.Part1 = q
			w.Parent = q
		end
	elseif shape == "feather" then
		p = Util.ellipsoid(m, "Debris", Vector3.new(0.25, 0.08, 0.7), CFrame.new(), color)
	else
		p = Util.add(m, "Debris", "Ball", Vector3.one * rng:NextNumber(0.5, 0.7), CFrame.new(), color)
	end
	return p
end

function Cosmetics.poof(parent: Instance, key: string, pos: Vector3): Model
	local lk = (Looks.Poofs :: any)[key] or Looks.Poofs.FeatherPoof
	local rng = Random.new()
	local m = Instance.new("Model")
	m.Name = "PoofDebris"
	local n = math.min(16, lk.count)
	for i = 1, n do
		local p = piece(m, lk.shape, lk.colors[(i - 1) % #lk.colors + 1], rng)
		local dir = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(0.6, 1.4), rng:NextNumber(-1, 1)).Unit
		p.CFrame = CFrame.new(pos + dir) * CFrame.Angles(rad(rng:NextNumber(0, 360)), rad(rng:NextNumber(0, 360)), 0)
		p.Anchored = false
		p.CanCollide = false
		p.Massless = false
		p.AssemblyLinearVelocity = dir * rng:NextNumber(18, 32) * 0.6
		p.AssemblyAngularVelocity = Vector3.new(rng:NextNumber(-12, 12), rng:NextNumber(-12, 12), rng:NextNumber(-12, 12))
		TweenService:Create(p, TweenInfo.new(1.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Transparency = 1 }):Play()
	end
	if lk.shape == "spark" or lk.shape == "coin" then
		local a = Util.add(m, "Burst", "Ball", Vector3.one * 0.2, CFrame.new(pos), lk.colors[1])
		a.Transparency = 1
		local e = Instance.new("ParticleEmitter")
		e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		e.Color = ColorSequence.new(lk.colors[1])
		e.Rate = 0
		e.Lifetime = NumberRange.new(0.8)
		e.Speed = NumberRange.new(8, 14)
		e.SpreadAngle = Vector2.new(180, 180)
		e.Size = NumberSequence.new(0.6, 0)
		e.LightEmission = 0.8
		e.Parent = a
		task.defer(function()
			e:Emit(if lk.shape == "spark" then 30 else 20)
		end)
	end
	m.Parent = parent
	Debris:AddItem(m, 1.4)
	return m
end

return Cosmetics
