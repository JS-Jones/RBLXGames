--!strict
--[[
	Environment (client): the immersive climb (style.md "The immersive climb"; GDD rev 8 §4; owner playtest #2).
	Everything here follows THIS client's camera height, so each player sees their own altitude.
	- Sky: Lighting, Atmosphere, the base ColorCorrection, Bloom and Sky.StarCount interpolated between Theme.SkyKeys by
	  camera Y (linear), followed with a Theme.SkyFollow (1.5 s) critically damped smoothing; written at 10 Hz and only
	  when the smoothed height moved. ClockTime rises with Y, so the sun sets as you climb. Events (Events.luau) layer
	  their own tint on top in a separate ColorCorrectionEffect and never touch ClockTime.
	- Beats (Theme.Environment), all built once at Start and pooled (about 200 parts, anchored, no collisions or
	  queries, never in the playfield strip in front of the board): circling birds (plaza), balloons drifting up
	  (Rooftop Rush), the drifting cloud layer y 110-140 (Cloud Hopper / Cloud Nine), wind streaks and a toy jet with a
	  contrail (Jet Stream), the horizon rim (Thin Air up), 80 stars fading in from y 200, the Moon and two planets, and
	  a shooting star every ~12 s (Moonwalk, Star Summit). The world's TOP beacon pulses.
	- The world-built Backdrop Moon, Planets and Stars are hidden on this client (they're client-side now).

	Environment.Start()      Environment.height(): number   the smoothed camera height the sky is showing
]]

local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")

local Ctx = require(script.Parent.Ctx)

local Theme = Ctx.Theme
local C = Theme.Colors
local E = Theme.Environment or {}
local KEYS: { any } = Theme.SkyKeys or {}

local Environment = {}

local root: Folder? = nil
local smoothY = 0
local velY = 0
local appliedY = -1e9
local applyAcc = 0
local started = false

-- Sky ---------------------------------------------------------------------------------------------------------------
local atmosphere: Atmosphere? = nil
local baseCC: ColorCorrectionEffect? = nil
local bloom: BloomEffect? = nil
local sky: Sky? = nil

local function findEffects()
	local a = Lighting:FindFirstChildOfClass("Atmosphere")
	atmosphere = a
	local cc: ColorCorrectionEffect? = nil
	local named = Lighting:FindFirstChild("ColorCorrection")
	if named and named:IsA("ColorCorrectionEffect") then
		cc = named
	else
		for _, ch in Lighting:GetChildren() do
			if ch:IsA("ColorCorrectionEffect") and ch.Name ~= "MBDEventsCC" then
				cc = ch
				break
			end
		end
	end
	baseCC = cc
	local b = Lighting:FindFirstChild("Bloom")
	bloom = if b and b:IsA("BloomEffect") then b else Lighting:FindFirstChildOfClass("BloomEffect")
	local s = Lighting:FindFirstChildOfClass("Sky")
	if not s then
		local ns = Instance.new("Sky")
		ns.Name = "Sky"
		ns.Parent = Lighting
		s = ns
	end
	sky = s
	if s then
		-- owner 2026-12-14: our own Moon part is THE moon; Roblox's sky moon moved with the clock as you climbed
		s.MoonAngularSize = 0
	end
end

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

local function applySky(y: number)
	local n = #KEYS
	if n == 0 then
		return
	end
	local lo, hi = KEYS[1], KEYS[1]
	local t = 0
	if y <= KEYS[1].Y then
		lo, hi = KEYS[1], KEYS[1]
	elseif y >= KEYS[n].Y then
		lo, hi = KEYS[n], KEYS[n]
	else
		for i = 1, n - 1 do
			if y >= KEYS[i].Y and y < KEYS[i + 1].Y then
				lo, hi = KEYS[i], KEYS[i + 1]
				t = (y - lo.Y) / math.max(hi.Y - lo.Y, 1e-3)
				break
			end
		end
	end
	Lighting.ClockTime = lerp(lo.Clock, hi.Clock, t) % 24 -- keys may run past 24 so the clock never sweeps backwards
	Lighting.Brightness = lerp(lo.Bright, hi.Bright, t)
	Lighting.Ambient = lo.Amb:Lerp(hi.Amb, t)
	Lighting.OutdoorAmbient = lo.Out:Lerp(hi.Out, t)
	local a = atmosphere
	if a and a.Parent then
		a.Density = lerp(lo.Dens, hi.Dens, t)
		a.Haze = lerp(lo.Haze, hi.Haze, t)
		a.Color = lo.AtmColor:Lerp(hi.AtmColor, t)
		a.Decay = lo.Decay:Lerp(hi.Decay, t)
	end
	local cc = baseCC
	if cc and cc.Parent then
		cc.TintColor = lo.Tint:Lerp(hi.Tint, t)
		cc.Saturation = lerp(lo.Sat, hi.Sat, t)
	end
	local b = bloom
	if b and b.Parent and lo.Bloom and hi.Bloom then
		b.Intensity = lerp(lo.Bloom, hi.Bloom, t)
	end
	local s = sky
	if s and s.Parent then
		s.StarCount = math.floor(lerp(lo.Stars, hi.Stars, t))
	end
end

-- Part helpers --------------------------------------------------------------------------------------------------------
local function part(name: string, size: Vector3, color: Color3, material: Enum.Material?, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	if shape then
		p.Shape = shape
	end
	p.Size = size
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CFrame = CFrame.new(0, -2000, 0)
	p.Parent = root
	return p
end

local function wedge(name: string, size: Vector3, color: Color3): WedgePart
	local w = Instance.new("WedgePart")
	w.Name = name
	w.Size = size
	w.Color = color
	w.Material = Enum.Material.SmoothPlastic
	w.Anchored = true
	w.CanCollide = false
	w.CanQuery = false
	w.CanTouch = false
	w.CastShadow = false
	w.CFrame = CFrame.new(0, -2000, 0)
	w.Parent = root
	return w
end

local function setShown(list: { BasePart }, on: boolean, shownFlag: { on: boolean })
	if shownFlag.on == on then
		return
	end
	shownFlag.on = on
	for _, p in list do
		p.Transparency = if on then 0 else 1
	end
end

-- Clouds (Cloud Hopper / Cloud Nine) ----------------------------------------------------------------------------------
type Cloud = { x: number, y: number, z: number, half: number, front: boolean, parts: { BasePart }, offs: { Vector3 } }
local clouds: { Cloud } = {}
local cloudParts: { BasePart } = {}
local cloudCFs: { CFrame } = {}
local CLOUD_SPAN = 420
local cloudAcc = 0

local function buildClouds(rng: Random)
	local Cl = E.Clouds or {}
	local count = Cl.Count or 24
	local keep = (Cl.KeepOutX or 60) + 20
	local color = Cl.Color or C.Cloud
	for i = 1, count do
		local front = i % 3 == 0
		local z = if front then rng:NextNumber(-30, 170) else rng:NextNumber(-340, -110)
		local x = rng:NextNumber(-CLOUD_SPAN, CLOUD_SPAN)
		if front and math.abs(x) < keep + 20 then
			x = (if x < 0 then -1 else 1) * (keep + 20 + rng:NextNumber(0, 120))
		end
		local cl: Cloud = {
			x = x,
			y = rng:NextNumber(Cl.YMin or 110, Cl.YMax or 140),
			z = z,
			half = 22,
			front = front,
			parts = {},
			offs = {},
		}
		local n = rng:NextInteger(3, 4)
		for j = 1, n do
			local w = rng:NextNumber(14, 30)
			local p = if j == n then wedge("CloudTop", Vector3.new(w * 0.7, rng:NextNumber(4, 7), rng:NextNumber(10, 18)), color)
				else part("Cloud", Vector3.new(w, rng:NextNumber(5, 9), rng:NextNumber(10, 20)), color)
			local off = Vector3.new(rng:NextNumber(-12, 12), (j - 1) * 2.5 + (if j == n then 5 else 0), rng:NextNumber(-5, 5))
			table.insert(cl.parts, p)
			table.insert(cl.offs, off)
			table.insert(cloudParts, p)
			table.insert(cloudCFs, CFrame.new(x, cl.y, z) + off)
		end
		table.insert(clouds, cl)
	end
end

local function stepClouds(dt: number)
	local speed = (E.Clouds and E.Clouds.Speed) or 4
	local keep = ((E.Clouds and E.Clouds.KeepOutX) or 60) + 20
	local i = 0
	for _, cl in clouds do
		cl.x += speed * dt
		if cl.x > CLOUD_SPAN then
			cl.x -= CLOUD_SPAN * 2
		end
		-- Front clusters never cross the strip in front of the board: they skip from one side to the other.
		if cl.front and cl.x > -(keep + cl.half) and cl.x < keep + cl.half then
			cl.x = keep + cl.half
		end
		for j, p in cl.parts do
			i += 1
			local o = cl.offs[j]
			cloudCFs[i] = CFrame.new(cl.x + o.X, cl.y + o.Y, cl.z + o.Z)
			cloudParts[i] = p
		end
	end
	if i > 0 then
		workspace:BulkMoveTo(cloudParts, cloudCFs, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

-- Birds (plaza) --------------------------------------------------------------------------------------------------------
type Bird = { cx: number, cy: number, cz: number, r: number, phase: number, left: BasePart, right: BasePart }
local birds: { Bird } = {}
local birdParts: { BasePart } = {}
local birdCFs: { CFrame } = {}
local birdShown = { on = true }

local function buildBirds()
	local B = E.Birds or {}
	local color = B.Color or C.Backboard
	local spots = { Vector3.new(-115, 62, 10), Vector3.new(120, 70, 30), Vector3.new(-95, 78, 140) }
	for i = 1, math.min(B.Count or 3, #spots) do
		local s = spots[i]
		local b: Bird = {
			cx = s.X,
			cy = s.Y,
			cz = s.Z,
			r = 22 + i * 4,
			phase = i * 2.1,
			left = wedge("BirdWing", Vector3.new(0.3, 0.8, 3.2), color),
			right = wedge("BirdWing", Vector3.new(0.3, 0.8, 3.2), color),
		}
		table.insert(birds, b)
		table.insert(birdParts, b.left)
		table.insert(birdParts, b.right)
		table.insert(birdCFs, CFrame.new())
		table.insert(birdCFs, CFrame.new())
	end
end

local function stepBirds(now: number)
	local orbit = (E.Birds and E.Birds.Orbit) or 8
	for i, b in birds do
		local a = now * math.pi * 2 / orbit + b.phase
		local pos = Vector3.new(b.cx + math.cos(a) * b.r, b.cy + math.sin(now * 0.7 + b.phase) * 2, b.cz + math.sin(a) * b.r)
		local heading = CFrame.lookAt(pos, pos + Vector3.new(-math.sin(a), 0, math.cos(a)))
		local flap = math.sin(now * 9 + b.phase) * 0.6
		birdCFs[i * 2 - 1] = heading * CFrame.Angles(0, 0, 0.3 + flap) * CFrame.new(-1.4, 0, 0) * CFrame.Angles(0, math.pi / 2, 0)
		birdCFs[i * 2] = heading * CFrame.Angles(0, 0, -0.3 - flap) * CFrame.new(1.4, 0, 0) * CFrame.Angles(0, -math.pi / 2, 0)
	end
	if #birdParts > 0 then
		workspace:BulkMoveTo(birdParts, birdCFs, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

-- Balloons (Rooftop Rush) -----------------------------------------------------------------------------------------------
type Balloon = { x: number, z: number, y: number, speed: number, ball: BasePart, string: BasePart }
local balloons: { Balloon } = {}
local balloonParts: { BasePart } = {}
local balloonCFs: { CFrame } = {}
local balloonShown = { on = true }

local function buildBalloons(rng: Random)
	local Bl = E.Balloons or {}
	local colors = Bl.Colors or { C.Pink, C.Gold, C.Peg, C.Mint }
	for i = 1, Bl.Count or 4 do
		local side = if i % 2 == 0 then 1 else -1
		local b: Balloon = {
			x = side * rng:NextNumber(90, 140),
			z = rng:NextNumber(-20, 90),
			y = rng:NextNumber(40, 160),
			speed = rng:NextNumber(3, 5),
			ball = part("Balloon", Vector3.new(5, 6, 5), colors[(i - 1) % #colors + 1], Enum.Material.SmoothPlastic, Enum.PartType.Ball),
			string = part("BalloonString", Vector3.new(0.15, 6, 0.15), C.Flash, Enum.Material.SmoothPlastic),
		}
		table.insert(balloons, b)
		table.insert(balloonParts, b.ball)
		table.insert(balloonParts, b.string)
		table.insert(balloonCFs, CFrame.new())
		table.insert(balloonCFs, CFrame.new())
	end
end

local function stepBalloons(dt: number, now: number)
	for i, b in balloons do
		b.y += b.speed * dt
		if b.y > 175 then
			b.y = 40
		end
		local sway = math.sin(now * 0.8 + i) * 1.5
		balloonCFs[i * 2 - 1] = CFrame.new(b.x + sway, b.y, b.z)
		balloonCFs[i * 2] = CFrame.new(b.x + sway * 0.8, b.y - 6, b.z)
	end
	if #balloonParts > 0 then
		workspace:BulkMoveTo(balloonParts, balloonCFs, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

-- Wind streaks and the jet (Jet Stream) --------------------------------------------------------------------------------
type Streak = { p: BasePart, t: number, x0: number, dir: number, y: number, z: number }
local streaks: { Streak } = {}
local streakAt = 0
local jetParts: { BasePart } = {}
local jetOffs: { CFrame } = {}
local jetCFs: { CFrame } = {}
local jetTrail: Trail? = nil
local jetT = -1 -- seconds into the current crossing (< 0 = parked)
local jetNext = 15
local JET_SPEED = 140
local JET_SPAN = 700

local function buildWind()
	local color = (E.Wind and E.Wind.Color) or C.Flash
	for _ = 1, 4 do
		local p = part("WindStreak", Vector3.new(12, 0.2, 0.2), color, Enum.Material.Neon)
		p.Transparency = 1
		table.insert(streaks, { p = p, t = -1, x0 = 0, dir = 1, y = 0, z = 0 })
	end
end

local function buildJet()
	local J = E.Jet or {}
	local body = J.Body or C.Flash
	local stripe = J.Stripe or C.Pink
	local hull = part("JetBody", Vector3.new(14, 2.2, 2.2), body)
	local function add(p: BasePart, off: CFrame)
		table.insert(jetParts, p)
		table.insert(jetOffs, off)
		table.insert(jetCFs, CFrame.new(0, -2000, 0))
	end
	add(hull, CFrame.new())
	add(part("JetStripe", Vector3.new(14.1, 0.5, 2.3), stripe), CFrame.new(0, 0.2, 0))
	add(part("JetWing", Vector3.new(3, 0.4, 16), body), CFrame.new(0.5, -0.3, 0))
	add(part("JetTailplane", Vector3.new(2, 0.3, 6), body), CFrame.new(-6, 0.2, 0))
	add(wedge("JetFin", Vector3.new(0.4, 3, 3), stripe), CFrame.new(-6, 2, 0) * CFrame.Angles(0, math.pi / 2, 0))
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(-7, 0.5, 0)
	a0.Parent = hull
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(-7, -0.5, 0)
	a1.Parent = hull
	local tr = Instance.new("Trail")
	tr.Attachment0 = a0
	tr.Attachment1 = a1
	tr.Lifetime = 3
	tr.MinLength = 0.5
	tr.Color = ColorSequence.new(C.Flash)
	tr.Transparency = NumberSequence.new(0.2, 1)
	tr.WidthScale = NumberSequence.new(1, 3)
	tr.LightEmission = 0.4
	tr.Enabled = false
	tr.Parent = hull
	jetTrail = tr
end

local function stepJet(dt: number, camY: number)
	local tr = jetTrail
	if jetT < 0 then
		jetNext -= dt
		if jetNext <= 0 and camY >= ((E.Jet and E.Jet.ShowFrom) or 140) then
			jetT = 0
			jetNext = (E.Jet and E.Jet.Every) or 40
		else
			return
		end
	end
	jetT += dt
	local x = -JET_SPAN + JET_SPEED * jetT
	if x > JET_SPAN then
		jetT = -1
		if tr then
			tr.Enabled = false
		end
		for i in jetParts do
			jetCFs[i] = CFrame.new(0, -2000, 0)
		end
		workspace:BulkMoveTo(jetParts, jetCFs, Enum.BulkMoveMode.FireCFrameChanged)
		return
	end
	local base = CFrame.new(x, 232 + math.sin(jetT * 0.6) * 4, -300)
	for i, off in jetOffs do
		jetCFs[i] = base * off
	end
	workspace:BulkMoveTo(jetParts, jetCFs, Enum.BulkMoveMode.FireCFrameChanged)
	if tr and not tr.Enabled and jetT > 0.1 then
		tr.Enabled = true
	end
end

local function stepWind(dt: number, camY: number, now: number)
	local W = E.Wind or {}
	local inBand = camY >= (W.ShowFrom or 150) and camY <= (W.HideAbove or 200)
	if inBand and now - streakAt >= (W.Every or 2) then
		streakAt = now
		for _, s in streaks do
			if s.t < 0 then
				local side = if math.random() < 0.5 then -1 else 1
				s.t = 0
				s.dir = side
				s.x0 = side * (70 + math.random() * 30)
				s.y = camY + (math.random() - 0.5) * 30
				s.z = -40 + math.random() * 100
				s.p.Transparency = 0.3
				break
			end
		end
	end
	for _, s in streaks do
		if s.t >= 0 then
			s.t += dt
			if s.t > 1.4 then
				s.t = -1
				s.p.Transparency = 1
			else
				s.p.CFrame = CFrame.new(s.x0 + s.dir * 110 * s.t, s.y, s.z)
				s.p.Transparency = 0.3 + 0.7 * (s.t / 1.4)
			end
		end
	end
end

-- Space: horizon, stars, Moon, planets, shooting star ------------------------------------------------------------------
local horizon: BasePart? = nil
local stars: { BasePart } = {}
local starColors: { Color3 } = {}
local starAlpha = -1
local twinkleAt = 0
local spaceParts: { BasePart } = {}
local spaceShown = { on = true }
local shooter: BasePart? = nil
local shooterTrail: Trail? = nil
local shootT = -1
local shootNext = 6
local shootFrom = Vector3.zero
local shootDir = Vector3.zero

local function buildSpace(rng: Random)
	local H = E.Horizon or {}
	local h = part("Horizon", Vector3.new(10, 2048, 2048), H.Color or C.Hill, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
	h.CFrame = CFrame.new(0, -600, -60) * CFrame.Angles(0, 0, math.pi / 2)
	h.Transparency = 1
	horizon = h

	local S = E.Stars or {}
	local colors = S.Colors or { C.Flash }
	for i = 1, S.Count or 80 do
		local az = rng:NextNumber(0, math.pi * 2)
		local el = rng:NextNumber(math.rad(8), math.rad(80))
		local r = rng:NextNumber(320, 600)
		local pos = Vector3.new(math.cos(az) * math.cos(el) * r, 150 + math.sin(el) * r, -60 + math.sin(az) * math.cos(el) * r)
		local col = colors[(i - 1) % #colors + 1]
		local p = part("Star", Vector3.one * rng:NextNumber(1, 2.5), col, Enum.Material.Neon, Enum.PartType.Ball)
		p.CFrame = CFrame.new(pos)
		p.Transparency = 1
		table.insert(stars, p)
		table.insert(starColors, col)
	end

	local M = E.Moon or {}
	local d = M.Diameter or 70
	local moonPos = Vector3.new(270, 300, -330)
	local moon = part("Moon", Vector3.one * d, M.Color or C.Moon, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
	moon.CFrame = CFrame.new(moonPos)
	table.insert(spaceParts, moon)
	-- craters on the face that looks back at the plaza
	local toPlaza = (Vector3.new(0, 120, 60) - moonPos).Unit
	local right = toPlaza:Cross(Vector3.yAxis).Unit
	local up = right:Cross(toPlaza).Unit
	local craters = { { 0.15, 0.2, 14 }, { -0.3, -0.1, 10 }, { 0.35, -0.3, 8 }, { -0.1, 0.45, 9 }, { -0.4, 0.3, 6 } }
	for _, c in craters do
		local dir = (toPlaza + right * c[1] + up * c[2]).Unit
		local cp = part("Crater", Vector3.one * c[3], M.Shade or C.MoonShade, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		cp.CFrame = CFrame.new(moonPos + dir * (d / 2 - c[3] * 0.3))
		table.insert(spaceParts, cp)
	end
	type Spot = { pos: Vector3, size: number, col: Color3 }
	local planetSpots: { Spot } = {
		{ pos = Vector3.new(-320, 340, -300), size = 30, col = C.Violet },
		{ pos = Vector3.new(-120, 420, -460), size = 22, col = C.Pink },
	}
	for _, ps in planetSpots do
		local pos, size, col = ps.pos, ps.size, ps.col
		local ball = part("Planet", Vector3.one * size, col, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		ball.CFrame = CFrame.new(pos)
		local ring = part("PlanetRing", Vector3.new(0.4, size * 1.9, size * 1.9), col:Lerp(C.Flash, 0.4), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
		ring.CFrame = CFrame.new(pos) * CFrame.Angles(0.35, 0.2, math.pi / 2 - 0.3)
		table.insert(spaceParts, ball)
		table.insert(spaceParts, ring)
	end

	local sh = part("ShootingStar", Vector3.new(0.4, 0.4, 0.4), C.Flash, Enum.Material.Neon)
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, 0.3, 0)
	a0.Parent = sh
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, -0.3, 0)
	a1.Parent = sh
	local tr = Instance.new("Trail")
	tr.Attachment0 = a0
	tr.Attachment1 = a1
	tr.Lifetime = 0.6
	tr.LightEmission = 1
	tr.Color = ColorSequence.new(C.Flash)
	tr.Transparency = NumberSequence.new(0, 1)
	tr.WidthScale = NumberSequence.new(1, 0)
	tr.Enabled = false
	tr.Parent = sh
	shooter = sh
	shooterTrail = tr
end

local function stepSpace(dt: number, camY: number, now: number)
	local h = horizon
	if h then
		local want = if camY > ((E.Horizon and E.Horizon.ShowFrom) or 180) then 0 else 1
		if h.Transparency ~= want then
			h.Transparency = want
		end
	end
	local S = E.Stars or {}
	local from, to = S.FadeFrom or 200, S.FadeTo or 240
	local alpha = math.clamp((camY - from) / math.max(to - from, 1), 0, 1)
	-- owner 2026-12-14: the stars give way to heaven above floor 9
	alpha *= math.clamp(((S.HideAbove or 1e9) + 8 - camY) / 8, 0, 1)
	alpha = math.floor(alpha * 20 + 0.5) / 20
	if alpha ~= starAlpha then
		starAlpha = alpha
		for _, s in stars do
			s.Transparency = 1 - alpha
		end
	end
	if alpha > 0 and now - twinkleAt > 0.15 and #stars > 0 then
		twinkleAt = now
		for _ = 1, 3 do
			local i = math.random(1, #stars)
			local s = stars[i]
			s.Color = if s.Color == starColors[i] then starColors[i]:Lerp(C.Backboard, 0.6) else starColors[i]
		end
	end
	local Mo = E.Moon or {}
	setShown(spaceParts, camY >= (Mo.ShowFrom or 200) and camY < (Mo.HideAbove or 1e9), spaceShown)
	-- shooting star
	local sh, tr = shooter, shooterTrail
	if not sh or not tr then
		return
	end
	if shootT < 0 then
		shootNext -= dt
		if shootNext <= 0 and camY >= ((E.Moon and E.Moon.ShowFrom) or 200) and camY < ((E.Moon and E.Moon.HideAbove) or 1e9) then
			shootT = 0
			shootNext = (E.ShootingStarEvery or 12) * (0.7 + math.random() * 0.6)
			local side = if math.random() < 0.5 then -1 else 1
			shootFrom = Vector3.new(-side * (100 + math.random() * 200), 380 + math.random() * 80, -380 - math.random() * 120)
			shootDir = Vector3.new(side * 0.85, -0.5, 0.15).Unit
			sh.CFrame = CFrame.new(shootFrom)
			tr.Enabled = true
		end
		return
	end
	shootT += dt
	if shootT > 1.3 then
		shootT = -1
		tr.Enabled = false
		sh.CFrame = CFrame.new(0, -2000, 0)
		return
	end
	sh.CFrame = CFrame.new(shootFrom + shootDir * 220 * shootT)
end

-- Deep space (floor 9) and heaven (floor 10) (owner 2026-12-14) ---------------------------------------------------------
-- Everything sits outside the board's playfield strip (|x| > 75 or far behind it) and fades by camera height.
type Fader = { part: BasePart, base: number }
local deepFaders: { Fader } = {}
local asteroids: { { part: BasePart, pos: Vector3, vel: Vector3, spin: Vector3, rot: CFrame } } = {}
local nebulae: { { part: BasePart, base: number, phase: number } } = {}
local deepAlpha = -1

local heavenFaders: { Fader } = {}
local rays: { { part: BasePart, ang: number } } = {}
local halos: { { part: BasePart, x: number, z: number, y0: number, speed: number } } = {}
local heavenAlpha = -1
local sunPos = Vector3.new(0, 360, -460)
local sparkHost: BasePart? = nil
local sparkEmitter: ParticleEmitter? = nil

local function fader(list: { Fader }, p: BasePart, base: number)
	p.Transparency = 1
	table.insert(list, { part = p, base = base })
end

local function setAlpha(list: { Fader }, a: number)
	for _, f in list do
		f.part.Transparency = 1 - (1 - f.base) * a
	end
end

local function sideX(rng: Random, minAbs: number, maxAbs: number): number
	local x = rng:NextNumber(minAbs, maxAbs)
	return if rng:NextNumber() < 0.5 then -x else x
end

local function buildDeep(rng: Random)
	local D = E.Deep or {}
	local cols = D.Nebula or { C.Violet, C.Pink, C.Peg }
	-- nebula clouds: big soft neon blobs far behind and around the tower
	for i = 1, 14 do
		local az = rng:NextNumber(-math.pi * 0.95, -math.pi * 0.05) -- behind (negative z) and to the sides
		local r = rng:NextNumber(330, 560)
		local pos = Vector3.new(math.cos(az) * r, rng:NextNumber(200, 420), -60 + math.sin(az) * r)
		local size = rng:NextNumber(70, 160)
		local p = part("Nebula", Vector3.one * size, cols[(i - 1) % #cols + 1], Enum.Material.Neon, Enum.PartType.Ball)
		p.CFrame = CFrame.new(pos)
		local base = rng:NextNumber(0.82, 0.9)
		fader(deepFaders, p, base)
		table.insert(nebulae, { part = p, base = base, phase = rng:NextNumber(0, math.pi * 2) })
	end
	-- a close ringed giant
	local gpos = Vector3.new(-230, 250, -300)
	local giant = part("Giant", Vector3.one * 110, D.Giant or C.Peg, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
	giant.CFrame = CFrame.new(gpos)
	fader(deepFaders, giant, 0)
	for i, w in { 210, 250 } do
		local ring = part("GiantRing", Vector3.new(0.6, w, w), (D.Giant or C.Peg):Lerp(C.Flash, 0.3 + i * 0.15), Enum.Material.Neon, Enum.PartType.Cylinder)
		ring.CFrame = CFrame.new(gpos) * CFrame.Angles(0.3, 0.4, math.pi / 2 - 0.35)
		fader(deepFaders, ring, 0.35)
	end
	-- asteroids tumbling slowly past both sides of the tower, at the climber's height
	for _ = 1, D.AsteroidCount or 16 do
		local s = rng:NextNumber(4, 11)
		local p = part("Asteroid", Vector3.new(s, s * rng:NextNumber(0.6, 0.9), s * rng:NextNumber(0.7, 1)), D.Asteroid or C.Metal, Enum.Material.Slate)
		local pos = Vector3.new(sideX(rng, 85, 240), rng:NextNumber(215, 275), rng:NextNumber(-260, 60))
		fader(deepFaders, p, 0)
		table.insert(asteroids, {
			part = p,
			pos = pos,
			vel = Vector3.new(rng:NextNumber(-3, 3), rng:NextNumber(-0.6, 0.6), rng:NextNumber(-2, 2)),
			spin = Vector3.new(rng:NextNumber(-0.6, 0.6), rng:NextNumber(-0.6, 0.6), rng:NextNumber(-0.6, 0.6)),
			rot = CFrame.Angles(rng:NextNumber(0, 6), rng:NextNumber(0, 6), 0),
		})
		p.CFrame = CFrame.new(pos)
	end
end

local function stepDeep(dt: number, camY: number, now: number)
	local D = E.Deep or {}
	local from, hide = D.ShowFrom or 226, D.HideAbove or 252
	local a = math.clamp((camY - from) / 12, 0, 1) * math.clamp((hide + 8 - camY) / 8, 0, 1)
	a = math.floor(a * 20 + 0.5) / 20
	if a ~= deepAlpha then
		deepAlpha = a
		setAlpha(deepFaders, a)
	end
	if a <= 0 then
		return
	end
	for _, n in nebulae do
		n.part.Transparency = 1 - (1 - n.base) * a * (0.75 + 0.25 * math.sin(now * 0.6 + n.phase))
	end
	local parts, cfs = {}, {}
	for _, ast in asteroids do
		ast.pos += ast.vel * dt
		-- wrap: keep them drifting around the tower sides
		if math.abs(ast.pos.X) > 260 then
			ast.pos = Vector3.new(-math.sign(ast.pos.X) * 90, ast.pos.Y, ast.pos.Z)
		elseif math.abs(ast.pos.X) < 80 then
			ast.pos = Vector3.new(math.sign(ast.pos.X) * 250, ast.pos.Y, ast.pos.Z)
		end
		ast.rot *= CFrame.Angles(ast.spin.X * dt, ast.spin.Y * dt, ast.spin.Z * dt)
		table.insert(parts, ast.part)
		table.insert(cfs, CFrame.new(ast.pos) * ast.rot)
	end
	workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
end

local function buildHeaven(rng: Random)
	local H = E.Heaven or {}
	-- the golden sun behind the summit, with a soft glow shell
	local sun = part("HeavenSun", Vector3.one * 90, H.Sun or C.Gold, Enum.Material.Neon, Enum.PartType.Ball)
	sun.CFrame = CFrame.new(sunPos)
	fader(heavenFaders, sun, 0)
	local glow = part("HeavenGlow", Vector3.one * 150, H.Sun or C.Gold, Enum.Material.Neon, Enum.PartType.Ball)
	glow.CFrame = CFrame.new(sunPos)
	fader(heavenFaders, glow, 0.85)
	-- 10 slow-turning light rays fanning out from the sun
	for i = 1, 10 do
		local r = part("HeavenRay", Vector3.new(420, 7, 1), H.Ray or C.Gold, Enum.Material.Neon)
		fader(heavenFaders, r, 0.7)
		table.insert(rays, { part = r, ang = (i - 1) / 10 * math.pi * 2 })
	end
	-- the cloud floor you have climbed above (below the summit deck, all around)
	for _ = 1, H.CloudCount or 26 do
		local big = rng:NextNumber(26, 50)
		local c = part("HeavenCloud", Vector3.new(big, big * 0.45, big * 0.8), H.Cloud or C.Cloud, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		c.CFrame = CFrame.new(sideX(rng, 70, 330), rng:NextNumber(228, 244), rng:NextNumber(-380, 160))
		fader(heavenFaders, c, 0.05)
	end
	-- golden halos drifting upward around the tower
	for i = 1, H.HaloCount or 8 do
		local h = part("Halo", Vector3.new(0.6, 9, 9), H.Halo or C.Gold, Enum.Material.Neon, Enum.PartType.Cylinder)
		fader(heavenFaders, h, 0.2)
		table.insert(halos, { part = h, x = sideX(rng, 75, 150), z = rng:NextNumber(-150, 20), y0 = rng:NextNumber(0, 60), speed = 4 + i * 0.4 })
	end
	-- gold sparkles that drift around YOU (a host part follows the camera)
	local host = part("HeavenSparkHost", Vector3.one, H.Halo or C.Gold)
	host.Transparency = 1
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(H.Halo or C.Gold, C.Flash)
	e.LightEmission = 1
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(2.5, 4)
	e.Speed = NumberRange.new(0.5, 1.5)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Acceleration = Vector3.new(0, 1.2, 0)
	e.Shape = Enum.ParticleEmitterShape.Box
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	e.Rate = 0
	e.Parent = host
	host.Size = Vector3.new(40, 20, 40)
	sparkHost = host
	sparkEmitter = e
end

local function stepHeaven(_dt: number, camY: number, now: number)
	local H = E.Heaven or {}
	local a = math.clamp((camY - (H.ShowFrom or 250)) / 10, 0, 1)
	a = math.floor(a * 20 + 0.5) / 20
	if a ~= heavenAlpha then
		heavenAlpha = a
		setAlpha(heavenFaders, a)
		local e = sparkEmitter
		if e then
			e.Rate = if a > 0.5 and not Ctx.reducedMotion() then 18 else 0
		end
	end
	if a <= 0 then
		return
	end
	local parts, cfs = {}, {}
	local turn = now * 0.06
	for _, r in rays do
		local ang = r.ang + turn
		table.insert(parts, r.part)
		table.insert(cfs, CFrame.new(sunPos) * CFrame.Angles(0, 0, ang) * CFrame.new(210 + 46, 0, 1))
	end
	for _, h in halos do
		local y = 245 + ((now * h.speed + h.y0) % 70)
		table.insert(parts, h.part)
		table.insert(cfs, CFrame.new(h.x, y, h.z) * CFrame.Angles(0, now * 0.8, math.pi / 2))
	end
	local cam = workspace.CurrentCamera
	local host = sparkHost
	if cam and host then
		table.insert(parts, host)
		table.insert(cfs, CFrame.new(cam.CFrame.Position + cam.CFrame.LookVector * 18))
	end
	workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
end

-- The world's TOP beacon (pulse) and the hidden world backdrop ----------------------------------------------------------
local beacon: BasePart? = nil

local function adoptWorld()
	task.spawn(function()
		local world = workspace:WaitForChild("World", 60)
		if not world then
			return
		end
		-- The Moon, planets and stars are client-side now (style.md): hide the world-built copies here.
		local backdrop = world:WaitForChild("Backdrop", 20)
		if backdrop then
			for _, name in { "Moon", "Planets", "Stars" } do
				local m = backdrop:FindFirstChild(name)
				if m then
					m.Parent = nil
				end
			end
		end
		local b = world:FindFirstChild("Beacon", true)
		if not b then
			task.wait(10)
			b = world:FindFirstChild("Beacon", true)
		end
		if b and b:IsA("BasePart") then
			beacon = b
		end
	end)
end

-- Frame ---------------------------------------------------------------------------------------------------------------
local function camHeight(): number
	local cam = workspace.CurrentCamera
	return if cam then cam.CFrame.Position.Y else 0
end

local function step(dt: number)
	dt = math.min(dt, 0.1)
	local now = os.clock()
	local target = camHeight()
	-- critically damped follow (settles in about Theme.SkyFollow seconds)
	local w = 4 / ((Theme.SkyFollow :: number?) or 1.5)
	local accel = w * w * (target - smoothY) - 2 * w * velY
	velY += accel * dt
	smoothY += velY * dt
	applyAcc += dt
	if applyAcc >= 0.1 then
		applyAcc = 0
		if math.abs(smoothY - appliedY) > 0.05 then
			appliedY = smoothY
			applySky(smoothY)
		end
	end
	local camY = target
	-- clouds: 20 Hz, only while they can be seen
	cloudAcc += dt
	if cloudAcc >= 0.05 then
		if camY > 30 then
			stepClouds(cloudAcc)
		end
		cloudAcc = 0
	end
	local B = E.Birds or {}
	local birdsOn = camY < (B.HideAbove or 120)
	setShown(birdParts, birdsOn, birdShown)
	if birdsOn then
		stepBirds(now)
	end
	local Bl = E.Balloons or {}
	local balloonsOn = camY >= (Bl.ShowFrom or 60) - 30 and camY <= (Bl.HideAbove or 160)
	setShown(balloonParts, balloonsOn, balloonShown)
	if balloonsOn then
		stepBalloons(dt, now)
	end
	stepWind(dt, camY, now)
	stepJet(dt, camY)
	stepSpace(dt, camY, now)
	stepDeep(dt, camY, now)
	stepHeaven(dt, camY, now)
	local bc = beacon
	if bc and bc.Parent then
		local gold = E.Beacon or C.Gold
		bc.Color = gold:Lerp(C.Flash, 0.25 + 0.25 * math.sin(now * 2))
	end
end

function Environment.height(): number
	return smoothY
end

function Environment.Start()
	if started then
		return
	end
	started = true
	local f = Instance.new("Folder")
	f.Name = "MBDClimb"
	f.Parent = workspace
	root = f
	findEffects()
	Lighting.ChildAdded:Connect(function()
		task.defer(findEffects)
	end)
	local rng = Random.new(8)
	buildClouds(rng)
	buildBirds()
	buildBalloons(rng)
	buildWind()
	buildJet()
	buildSpace(rng)
	buildDeep(rng)
	buildHeaven(rng)
	adoptWorld()
	smoothY = camHeight()
	stepClouds(0)
	RunService:BindToRenderStep("MBDClimb", Enum.RenderPriority.Camera.Value + 5, step)
end

return Environment
