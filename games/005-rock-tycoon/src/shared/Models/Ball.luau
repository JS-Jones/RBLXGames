--!strict
--[[
	Models/Ball: dropped / belt balls, carried rock chunks and the overhead carry stack (owner: world-builder).
	The CLIENT builds these (adapted from game 002's Models/Ball). Every part is a ghost: CanCollide / CanQuery /
	CanTouch off and Massless. Unanchored by default.

	Ball.look(kind): table          Theme.Balls entry for a kind id ("stone" or "Stone"; unknown -> Stone)
	Ball.build(kind, opts?): Model "Ball"   PrimaryPart "Ball" (d Theme.Ball.Diameter = 5) + an optional "Band"
	        (Cylinder ring, Neon if the look says so), Sparkles / PointLight / particles from Theme.Balls.
	        Pivot = the ball's BOTTOM (base at y 0). Attribute Kind. Parts: <= 2.
	Ball.rock(tier, opts?): Model "Rock"     a 2 x 2 x 2 chunk: 1 Block core + 2 CornerWedges in the vein / ore
	        colours (Theme.Ores). Pivot = bottom. Attribute Tier. Parts: 3.
	Ball.carryStack(n, kind, opts?): Model "CarryStack"   min(n, 6) balls stacked (each 0.9x the one below), named
	        Ball<i> (attribute StackIndex), a Band on the bottom ball; beyond 6 a BillboardGui "Badge" (TextLabel
	        "Count" = "x N") and a soft PointLight "Glow". Pivot = the stack's bottom. Wobble is client-side.
	opts: { anchored: boolean?, scale: number? }
]]

local Mk = require(script.Parent.Mk)

type Opts = { anchored: boolean?, scale: number? }

local C, M = Mk.C, Mk.M
local Theme = Mk.Theme
local TB = Theme.Ball

local Ball = {}

local function cap(s: string): string
	return string.upper(string.sub(s, 1, 1)) .. string.lower(string.sub(s, 2))
end

function Ball.look(kind: string?): any
	local k = cap(string.gsub(kind or "stone", "%*", "") :: string)
	return Theme.Balls[k] or Theme.Balls.Stone
end

local function ghost(p: BasePart)
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CastShadow = false
end

local function dress(ball: BasePart, look: any)
	ball.Reflectance = look.Reflectance or 0
	if look.Sparkles then
		local sp = Instance.new("Sparkles")
		sp.SparkleColor = look.Color
		sp.Parent = ball
	end
	if look.Light then
		local l = Mk.Util.light(ball, look.Light.color, look.Light.range, 1)
		l.Name = "Glow"
	end
	if look.Emit then
		local pe = Instance.new("ParticleEmitter")
		pe.Name = "Emit"
		pe.Color = ColorSequence.new(look.Emit.color)
		pe.LightEmission = 0.8
		pe.Rate = look.Emit.rate or 5
		pe.Lifetime = NumberRange.new(look.Emit.life or 0.5)
		pe.Speed = NumberRange.new(math.abs(look.Emit.rise or 2))
		pe.EmissionDirection = if (look.Emit.rise or 1) < 0 then Enum.NormalId.Bottom else Enum.NormalId.Top
		pe.Size = NumberSequence.new(0.4, 0)
		pe.Parent = ball
	end
end

local function band(parent: Instance, ball: BasePart, look: any, d: number)
	if not look.Band then
		return
	end
	local mat = if look.Band.neon then M.Neon else M.Default
	local b = Mk.cyl(parent, "Band", 0.5, d * 1.03, ball.CFrame * CFrame.Angles(0, 0, math.pi / 2), look.Band.color, mat, false)
	ghost(b)
end

function Ball.build(kind: string?, opts: Opts?): Model
	local o = opts or {}
	local look = Ball.look(kind)
	local d = TB.Diameter * (o.scale or 1)
	local m = Instance.new("Model")
	m.Name = "Ball"
	local ball = Mk.ball(m, "Ball", d, CFrame.new(0, d / 2, 0), look.Color, look.Material, false)
	ghost(ball)
	dress(ball, look)
	band(m, ball, look, d)
	m:SetAttribute("Kind", kind or "stone")
	ball.PivotOffset = CFrame.new(0, -d / 2, 0)
	return Mk.finish(m, ball, o)
end

function Ball.rock(tier: string?, opts: Opts?): Model
	local o = opts or {}
	local ore = Theme.Ores[cap(tier or "stone")] or Theme.Ores.Stone
	local s = Theme.Ball.RockSize * (o.scale or 1)
	local m = Instance.new("Model")
	m.Name = "Rock"
	local core = Mk.block(m, "Core", Vector3.new(s, s * 0.7, s * 0.8), CFrame.new(0, s * 0.35, 0) * CFrame.Angles(0, 0.4, 0.15), ore.Rock, M.Rock, false)
	ghost(core)
	local w1 = Mk.cwedge(m, "Chip", Vector3.new(s * 0.7, s * 0.6, s * 0.7), CFrame.new(s * 0.15, s * 0.95, 0) * CFrame.Angles(0, 1.1, 0), ore.Ore, ore.OreMaterial, false)
	ghost(w1)
	local w2 = Mk.cwedge(m, "Chip", Vector3.new(s * 0.5, s * 0.5, s * 0.6), CFrame.new(-s * 0.3, s * 0.75, s * 0.1) * CFrame.Angles(0, -2, 0), ore.Rock, M.Rock, false)
	ghost(w2)
	m:SetAttribute("Tier", tier or "stone")
	core.PivotOffset = core.CFrame:ToObjectSpace(CFrame.new())
	return Mk.finish(m, core, o)
end

function Ball.carryStack(n: number, kind: string?, opts: Opts?): Model
	local o = opts or {}
	local look = Ball.look(kind)
	local count = math.max(1, math.floor(n))
	local shown = math.min(count, TB.StackVisible)
	local m = Instance.new("Model")
	m.Name = "CarryStack"
	local d = TB.Diameter * (o.scale or 1)
	local y = 0
	local bottom: BasePart? = nil
	local top: BasePart? = nil
	for i = 1, shown do
		local cy = y + d / 2
		local p = Mk.ball(m, "Ball" .. i, d, CFrame.new(0, cy, 0), look.Color, look.Material, false)
		ghost(p)
		p.Reflectance = look.Reflectance or 0
		p:SetAttribute("StackIndex", i)
		bottom = bottom or p
		top = p
		y = cy + d / 2 - d * 0.12
		d *= TB.StackScale
	end
	local b0 = bottom :: BasePart
	local d0 = b0.Size.X
	local bandLook = look.Band or { color = C.Gold, neon = true }
	local bd = Mk.cyl(m, "Band", 0.5, d0 * 1.03, b0.CFrame * CFrame.Angles(0, 0, math.pi / 2), bandLook.color, if bandLook.neon then M.Neon else M.Default, false)
	ghost(bd)
	if count > TB.StackVisible and top then
		local bb = Mk.board(top, "Badge", Vector3.new(0, top.Size.Y / 2 + 1.4, 0), Vector2.new(4, 2), 120)
		local label = Mk.text(bb, "Count", "x" .. tostring(count), C.Gold, UDim2.fromScale(0, 0), UDim2.fromScale(1, 1))
		label.TextColor3 = C.Gold
		local glow = Mk.Util.light(b0, look.Color, 12, math.min(2, 0.5 + 0.1 * math.floor(count / 10)))
		glow.Name = "Glow"
	end
	b0.PivotOffset = CFrame.new(0, -d0 / 2, 0)
	m:SetAttribute("Count", count)
	m:SetAttribute("Kind", kind or "stone")
	return Mk.finish(m, b0, o)
end

return Ball
