--!strict
--[[
	Models/Ball: the carried Mega Ball and the carry stack (owner: world-builder). The CLIENT builds these.
	Unanchored by default, CanCollide/CanQuery/CanTouch off and Massless (they ride on the character visually).

	Ball.size(tier): number          carried ball diameter for a Supersize level (5 + 0.4/level, cap 7)
	Ball.color(tier): Color3         the tier colour (Theme.Ball.Tiers)
	buildMegaBall(tier?, opts?): Model "MegaBall"
		PrimaryPart "Ball" (a Ball part) + "Band" (a Neon equator band: Peg cyan, Gold from tier 5).
		Pivot: the ball's BOTTOM (so PivotTo(head top + 0.3 up) seats it). opts: { anchored, color, scale }
	buildCarryStack(n, tier?, opts?): Model "CarryStack"
		min(n, 6) balls, each 0.9x the one below, bottom ball = the tier size; PrimaryPart = the bottom ball.
		Beyond 6: a BillboardGui "Badge" (TextLabel "Count" = "×N") on the top ball and a soft PointLight
		"Glow" on the bottom ball (Brightness 0.5 + 0.1 per 10 balls, max 2). Pivot: the stack's bottom.
		Every stack ball is named "Ball<i>" (1 = bottom) with attribute StackIndex; one Neon "Band" rings the bottom
		ball (at most 7 parts).
		Wobble is client-side: rotate each ball about the one below (see Theme.Ball.WobbleDeg / WobblePeriod).
]]

local Mk = require(script.Parent.Mk)

type Opts = { anchored: boolean?, color: Color3?, scale: number? }

local C, M = Mk.C, Mk.M
local B = Mk.Theme.Ball

local Ball = {}

function Ball.size(tier: number?): number
	local t = math.max(0, math.floor(tier or 0))
	return math.min(B.Diameter + B.SupersizeGrow * t, B.SupersizeMax)
end

function Ball.color(tier: number?): Color3
	local t = math.max(0, math.floor(tier or 0))
	return B.Tiers[math.min(t + 1, #B.Tiers)]
end

local function ghost(p: BasePart)
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
end

function Ball.buildMegaBall(tier: number?, opts: Opts?): Model
	local o = opts or {}
	local t = math.max(0, math.floor(tier or 0))
	local d = Ball.size(t) * (o.scale or 1)
	local m = Instance.new("Model")
	m.Name = "MegaBall"
	local ball = Mk.ball(m, "Ball", d, CFrame.new(0, d / 2, 0), o.color or Ball.color(t), B.Material, false)
	ghost(ball)
	local bandColor = if t >= B.TierNeonBandFrom then C.Gold else C.Peg
	local band = Mk.cyl(m, "Band", 0.5, d * 1.03, CFrame.new(0, d / 2, 0) * CFrame.Angles(0, 0, math.pi / 2), bandColor, M.Neon, false)
	ghost(band)
	band.CastShadow = false
	ball.PivotOffset = CFrame.new(0, -d / 2, 0)
	m:SetAttribute("Tier", t)
	return Mk.finish(m, ball, o)
end

function Ball.buildCarryStack(n: number, tier: number?, opts: Opts?): Model
	local o = opts or {}
	local count = math.max(1, math.floor(n))
	local shown = math.min(count, B.StackVisible)
	local t = math.max(0, math.floor(tier or 0))
	local m = Instance.new("Model")
	m.Name = "CarryStack"
	local color = o.color or Ball.color(t)
	local d = Ball.size(t) * (o.scale or 1)
	local y = 0
	local bottom: BasePart? = nil
	local top: BasePart? = nil
	for i = 1, shown do
		-- each ball sits a little into the one below so the totem reads as one stack
		local cy = y + d / 2
		local p = Mk.ball(m, "Ball" .. i, d, CFrame.new(0, cy, 0), color, B.Material, false)
		ghost(p)
		p:SetAttribute("StackIndex", i)
		bottom = bottom or p
		top = p
		y = cy + d / 2 - d * 0.12
		d *= B.StackScale
	end
	local b0 = bottom :: BasePart
	local bandColor = if t >= B.TierNeonBandFrom then C.Gold else C.Peg
	local d0 = b0.Size.X
	local band = Mk.cyl(m, "Band", 0.5, d0 * 1.03, b0.CFrame * CFrame.Angles(0, 0, math.pi / 2), bandColor, M.Neon, false)
	ghost(band)
	band.CastShadow = false
	if count > B.StackVisible and top then
		local bb = Instance.new("BillboardGui")
		bb.Name = "Badge"
		bb.Size = UDim2.new(4, 0, 2, 0)
		bb.StudsOffset = Vector3.new(0, top.Size.Y / 2 + 1.4, 0)
		bb.LightInfluence = 0
		bb.AlwaysOnTop = false
		local label = Instance.new("TextLabel")
		label.Name = "Count"
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1, 1)
		label.Font = Mk.Theme.UI.Font
		label.TextScaled = true
		label.Text = "×" .. tostring(count)
		label.TextColor3 = C.Gold
		local stroke = Instance.new("UIStroke")
		stroke.Color = C.Flash
		stroke.Thickness = 2
		stroke.Parent = label
		label.Parent = bb
		bb.Parent = top
		local glow = Mk.Util.light(b0, color, 12, math.min(2, 0.5 + 0.1 * math.floor(count / 10)))
		glow.Name = "Glow"
	end
	b0.PivotOffset = CFrame.new(0, -d0 / 2, 0)
	m:SetAttribute("Count", count)
	m:SetAttribute("Tier", t)
	return Mk.finish(m, b0, o)
end

return Ball
