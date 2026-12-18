--!strict
--[[
	Models/Mine: rock veins (owner: world-builder; style.md "Ores and rocks", "Vein depletion").

	Mine.vein(tier, opts?): Model "Vein"   one chunky faceted boulder in the vein body colour with ore nuggets.
	        tier = "stone" | "iron" | "gold" | "crystal" | "magma" | "diamond" (case-insensitive).
	        opts: { size: "small" | "medium" | "big"?, seed: number?, rocks: number?, anchored: boolean? }
	        small 6 x 5 x 6 (6 parts), medium 7 x 6 x 7 (6 parts), big 9 x 7 x 9 (9 parts; Gold and up +1 Neon cap).
	        Nuggets face local -Z (World pivots the vein to look at its trail).
	        PrimaryPart "Core" (Block). Body pieces "Body", nuggets "Nugget". Glow (PointLight / Sparkles / embers)
	        from Theme.Ores. BillboardGui "Label" on Core (MaxDistance 70): TextLabels "Tier" ("IRON") and "Rocks"
	        ("24 ROCKS"). Attributes Tier, Rocks, Max, Radius. Pivot = the centre of its base (y 0).
	Mine.setLeft(model, left, max?)   depletion, NO extra parts: 4 stages by rocks left (full, 2/3, 1/3, empty);
	        each stage below full hides nuggets and shrinks the body 15%; 0 = Mine.stump. Refill restores. Updates
	        the Rocks attribute and the label. Works on anchored (static) veins.
	Mine.stump(model)                 the body hides; Core becomes the flat CliffDark rubble stump (0.8 tall),
	        label "MINED OUT".
	Mine.stage(left, max): number     3 full .. 0 empty
]]

local Mk = require(script.Parent.Mk)
local Shared = script.Parent.Parent
local Content: any = require(Shared:WaitForChild("Content") :: ModuleScript)

type Opts = { size: string?, seed: number?, rocks: number?, anchored: boolean? }

local C, M = Mk.C, Mk.M
local Theme = Mk.Theme

local Mine = {}

local ROCKS_FMT = string.split(Content.Signs.Vein, "\n")[2] or "%d ROCKS"

local SIZES = {
	small = { w = 6, h = 5, d = 6, nuggets = 2, extra = 0 },
	medium = { w = 7, h = 6, d = 7, nuggets = 2, extra = 0 },
	big = { w = 9, h = 7, d = 9, nuggets = 3, extra = 2 },
}

local function cap(s: string): string
	return string.upper(string.sub(s, 1, 1)) .. string.lower(string.sub(s, 2))
end

local function remember(p: BasePart, base: CFrame)
	p:SetAttribute("Off", base:ToObjectSpace(p.CFrame))
	p:SetAttribute("Size0", p.Size)
	p:SetAttribute("Color0", p.Color)
end

local function label(core: BasePart, h: number, tierName: string, color: Color3): BillboardGui
	local bb = Mk.board(core, "Label", Vector3.new(0, h * 0.75 + 2.5, 0), Vector2.new(7, 3), Theme.OreLabelDistance)
	Mk.text(bb, "Tier", tierName, color, UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.55))
	Mk.text(bb, "Rocks", "", C.Text, UDim2.fromScale(0, 0.55), UDim2.fromScale(1, 0.45))
	return bb
end

function Mine.vein(tier: string?, opts: Opts?): Model
	local o = opts or {}
	local tierId = string.lower(tier or "stone")
	local ore = Theme.Ores[cap(tierId)] or Theme.Ores.Stone
	local sz = SIZES[o.size or "small"] or SIZES.small
	local rng = Random.new(o.seed or 1)
	local w, h, d = sz.w, sz.h, sz.d
	local m = Instance.new("Model")
	m.Name = "Vein"
	local spin = CFrame.Angles(0, rng:NextNumber(-0.35, 0.35), 0)
	local base = CFrame.new()
	local core = Mk.block(m, "Core", Vector3.new(w * 0.62, h * 0.55, d * 0.62), spin * CFrame.new(0, h * 0.275, 0), ore.Rock, M.Rock)
	-- faceted body: two wedges leaning in from front and back, a corner wedge cap
	Mk.wedge(m, "Body", Vector3.new(w, h * 0.8, d * 0.55), spin * CFrame.new(0, h * 0.4, d * 0.22) * CFrame.Angles(0, math.pi, 0), ore.Rock, M.Rock)
	Mk.wedge(m, "Body", Vector3.new(w * 0.9, h, d * 0.55), spin * CFrame.new(rng:NextNumber(-0.4, 0.4), h * 0.5, -d * 0.22), ore.Rock, M.Rock)
	Mk.cwedge(m, "Body", Vector3.new(w * 0.5, h * 0.45, d * 0.5), spin * CFrame.new(w * 0.22, h * 0.78, 0) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), C.CliffLight, M.Rock)
	if sz.extra > 0 then
		Mk.cwedge(m, "Body", Vector3.new(w * 0.45, h * 0.5, d * 0.45), spin * CFrame.new(-w * 0.3, h * 0.3, d * 0.25) * CFrame.Angles(0, 2.2, 0), ore.Rock, M.Rock)
		Mk.cwedge(m, "Body", Vector3.new(w * 0.4, h * 0.4, d * 0.4), spin * CFrame.new(w * 0.3, h * 0.25, -d * 0.3) * CFrame.Angles(0, -0.8, 0), C.CliffDark, M.Rock)
	end
	-- fewer, bigger ore nuggets (>= 1.6) on the FRONT faces (local -Z: World turns the vein to face its trail),
	-- so at least a quarter of the face you walk up to shows the ore colour
	local glowPart: BasePart? = nil
	for i = 1, sz.nuggets do
		local a = -math.pi / 2 + (i - (sz.nuggets + 1) / 2) * 0.95 + rng:NextNumber(-0.2, 0.2)
		local r = w * 0.4
		local y = h * rng:NextNumber(0.35, 0.6)
		local sN = rng:NextNumber(1.7, 2.3) * (if sz.extra > 0 then 1.15 else 1)
		local n = Mk.block(m, "Nugget", Vector3.new(sN, sN, sN), CFrame.new(math.cos(a) * r, y, math.sin(a) * r) * CFrame.Angles(0.6, a, 0.7), ore.Ore, ore.OreMaterial)
		n.Reflectance = ore.Reflectance or 0
		if ore.Neon then
			n.CastShadow = false
		end
		glowPart = glowPart or n
	end
	-- Gold and up: a Neon ore cap on the crown
	if ore.Light then
		local crown = Mk.cwedge(m, "Nugget", Vector3.new(w * 0.3, h * 0.25, d * 0.3), CFrame.new(w * 0.12, h * 0.95, -d * 0.05) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), ore.Ore, M.Neon)
		crown.CastShadow = false
	end
	local g = glowPart :: BasePart
	if ore.Light then
		local l = Mk.Util.light(g, ore.Light.color, ore.Light.range, 1)
		l.Name = "Glow"
	end
	if ore.Sparkles then
		local sp = Instance.new("Sparkles")
		sp.SparkleColor = ore.Ore
		sp.Parent = g
	end
	if ore.Emit then
		local pe = Instance.new("ParticleEmitter")
		pe.Name = "Embers"
		pe.Color = ColorSequence.new(ore.Emit.color)
		pe.LightEmission = 1
		pe.Rate = ore.Emit.rate
		pe.Lifetime = NumberRange.new(ore.Emit.life)
		pe.Speed = NumberRange.new(ore.Emit.rise)
		pe.EmissionDirection = Enum.NormalId.Top
		pe.Size = NumberSequence.new(0.3, 0)
		pe.Parent = g
	end
	for _, p in m:GetChildren() do
		if p:IsA("BasePart") then
			remember(p, base)
		end
	end
	label(core, h, string.upper(Content.Rocks[tierId] or ore.Label), ore.Ore)
	core.PivotOffset = core.CFrame:ToObjectSpace(base)
	local rocks = o.rocks or 3
	m:SetAttribute("Tier", tierId)
	m:SetAttribute("Rocks", rocks)
	m:SetAttribute("Max", rocks)
	m:SetAttribute("Radius", math.max(w, d) / 2)
	m:SetAttribute("Height", h)
	Mk.finish(m, core, o)
	Mine.setLeft(m, rocks, rocks)
	return m
end

function Mine.stage(left: number, max: number): number
	if left <= 0 then
		return 0
	end
	local f = left / math.max(1, max)
	if f > 2 / 3 then
		return 3
	elseif f > 1 / 3 then
		return 2
	end
	return 1
end

local function basePivot(m: Model): CFrame?
	local core = m.PrimaryPart
	if not core then
		return nil
	end
	return core.CFrame * core.PivotOffset
end

local function place(p: BasePart, base: CFrame, f: number)
	local off = p:GetAttribute("Off")
	local s0 = p:GetAttribute("Size0")
	if typeof(off) ~= "CFrame" or typeof(s0) ~= "Vector3" then
		return
	end
	p.Size = s0 * f
	p.CFrame = base * (CFrame.new(off.Position * f) * off.Rotation)
end

local function setText(m: Model, text: string)
	local core = m.PrimaryPart
	local bb = core and core:FindFirstChild("Label")
	local rocks = bb and bb:FindFirstChild("Rocks")
	if rocks and rocks:IsA("TextLabel") then
		rocks.Text = text
	end
end

function Mine.stump(m: Model)
	local core = m.PrimaryPart
	local base = basePivot(m)
	if not core or not base then
		return
	end
	for _, p in m:GetChildren() do
		if p:IsA("BasePart") and p ~= core then
			p.Transparency = 1
			p.CanCollide = false
			p.CanQuery = false
			local glow = p:FindFirstChildWhichIsA("Light")
			if glow then
				glow.Enabled = false
			end
			for _, fx in p:GetChildren() do
				if fx:IsA("ParticleEmitter") or fx:IsA("Sparkles") then
					fx.Enabled = false
				end
			end
		end
	end
	local s0 = core:GetAttribute("Size0")
	local size = if typeof(s0) == "Vector3" then s0 else core.Size
	local st = Theme.Stump
	core.Size = Vector3.new(size.X * 1.3, st.Height, size.Z * 1.3)
	core.CFrame = base * CFrame.new(0, st.Height / 2, 0)
	core.Color = st.Color
	core.Material = st.Material
	core.PivotOffset = core.CFrame:ToObjectSpace(base)
	setText(m, Content.Signs.Stump)
end

function Mine.setLeft(m: Model, left: number, max: number?)
	local core = m.PrimaryPart
	local base = basePivot(m)
	if not core or not base then
		return
	end
	local mx = max or (m:GetAttribute("Max") :: number?) or left
	local n = math.max(0, math.floor(left))
	m:SetAttribute("Rocks", n)
	m:SetAttribute("Max", mx)
	local stage = Mine.stage(n, mx)
	if stage == 0 then
		Mine.stump(m)
		return
	end
	local f = 0.85 ^ (3 - stage)
	local nuggets = {}
	for _, p in m:GetChildren() do
		if p:IsA("BasePart") then
			if p == core then
				local c0 = p:GetAttribute("Color0")
				if typeof(c0) == "Color3" then
					p.Color = c0
				end
				p.Material = M.Rock
			end
			place(p, base, f)
			p.Transparency = 0
			p.CanCollide = true
			p.CanQuery = true
			if p.Name == "Nugget" then
				table.insert(nuggets, p)
			end
		end
	end
	core.PivotOffset = core.CFrame:ToObjectSpace(base)
	-- stage 3 shows every nugget, 2 hides a third, 1 keeps one
	local keep = if stage == 3 then #nuggets elseif stage == 2 then math.max(1, math.ceil(#nuggets * 2 / 3)) else 1
	for i, p in nuggets do
		local on = i <= keep
		p.Transparency = if on then 0 else 1
		p.CanCollide = on
	end
	for _, p in m:GetDescendants() do
		if p:IsA("Light") or p:IsA("ParticleEmitter") or p:IsA("Sparkles") then
			(p :: any).Enabled = true
		end
	end
	setText(m, string.format(ROCKS_FMT, n))
end

return Mine
