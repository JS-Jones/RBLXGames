--!strict
--[[
	Models/Nozzle: K.O. Nozzle, the boxer-quadruped stick-vacuum champ (style.md "The villain"), its bin latch and the
	pure pose rig. Owner: world-builder.

	Nozzle(opts?): Model "KONozzle"
		opts: { scale: number? (default Theme.Nozzle.BuildScale 0.5; statue 1.0, Heavyweight 0.7),
		        anchored: boolean? (default false = welded prop; the RIG NEEDS anchored = true), cframe: CFrame? }
		Built facing -Z at the design numbers, then Model:ScaleTo(scale). Pivot = the floor point under the body centre
		(the same pivot as Den.NozzleRoot / Rules.nozzleGeometry). 40 body parts + Root (invisible PrimaryPart)
		+ BinLatch (3) + 3 hidden knockdown stars.
		Groups (Models): Body, Head (FaceCues inside), ArmUpperL/R, ArmLowerL/R, Wand, WheelL/R, Hatch (BinLatch
		inside), Fx (Star1..3). Named parts: Root, Chest, Canister, DustBin, BinHatch, HandleBar, Skull, EyeL/R,
		GoldTooth, GloveL/R, Wand, FloorHead, LedStrip, TyreL/R. Every part has attributes Role and Joint.
		FaceCues (FaceMarkA/B) is a separate Model under Head: delete it or swap it for a decal plate freely; the
		face still reads (brow, glare, scowl, gold tooth, dome).
	BinLatch(hatch: BasePart?): Model "BinLatch"   Button (gold Neon, BillboardGui "Eject" disabled), Ring, Arrow;
		positioned on the hatch's rear face when given.

	NozzleRig (all pure CFrame setters; they need an ANCHORED Nozzle; call after every PivotTo):
		SetPose(m, pose, t, dur?)   pose: Crawl | Gallop | RearUp | Jab | Haymaker | Uppercut | Suction | Sweep | Sniff |
		                            Gassed | KnockedDown | Flex | Victory (Patrol = Crawl, Hunt/Charge = Gallop,
		                            Bell = Flex). t = seconds since the pose began; dur = the ramp time for one-shot
		                            poses (RearUp: the tell time, default 0.5).
		Blend(m, poseA, tA, poseB, tB, alpha)   alpha 0 = A, 1 = B (smooth transitions)
		SetTell(m, kind)            "white" | "red" | "orange" | "blue" | nil (gloves or LED go Neon + a light)
		SetGauge(m, n, max)         the 3-segment stamina gauge on the handle (n = 0: first segment red)
		SetHatch(m, open)           swings the rear bin hatch open (+100 deg) / shut
		SetBell3(m, on)             the red Highlight outline (Theme.Nozzle.Bell3Highlight)
		SetWheelSpin(m, deg)        wheel roll angle (the client adds speed / 2.8 rad per second)
		SetLatchLit(m, on)          latch ring Neon + pulse-ready, "EJECT!" billboard (someone is binned)
		Geometry(scale)             = Rules.nozzleGeometry(scale): pivot-relative floorHead, gloves, latch, head, bin
		BinCFrame(m): CFrame        the LIVE DustBin CFrame (follows rear-ups; use it for binned avatars)
		Poses: { string }           every pose name
]]

local Theme = require(script.Parent.Parent.Theme)
local Content = require(script.Parent.Parent.Content)
local Rules = require(script.Parent.Parent.Rules)
local Util = require(script.Parent.Util)

local N = Theme.Nozzle
local NC = N.Colors
local NM = N.Materials
local C = Theme.Colors
local add = Util.add
local at = Util.at
local rad = math.rad
local sin = math.sin
local cos = math.cos
local pi = math.pi
local v = Vector3.new

local Models = {}
local Rig = {}

---------------------------------------------------------------------------------------------------------------------
-- Joints (design studs): parent joint and pivot
---------------------------------------------------------------------------------------------------------------------
local JOINTS: { [string]: { parent: string?, pivot: Vector3 } } = {
	Body = { parent = nil, pivot = v(0, 2.8, 11) }, -- the wheel axle: rear-up and flop pivot here
	Head = { parent = "Body", pivot = v(0, 12.5, -11) },
	ArmUpperL = { parent = "Body", pivot = v(-6, 14, -8.5) },
	ArmUpperR = { parent = "Body", pivot = v(6, 14, -8.5) },
	ArmLowerL = { parent = "ArmUpperL", pivot = v(-6.2, 7.5, -10) },
	ArmLowerR = { parent = "ArmUpperR", pivot = v(6.2, 7.5, -10) },
	Wand = { parent = "Body", pivot = v(0, 5, -4.5) },
	WheelL = { parent = "Body", pivot = v(-5.6, 2.8, 11) },
	WheelR = { parent = "Body", pivot = v(5.6, 2.8, 11) },
	Hatch = { parent = "Body", pivot = v(-4.5, 5.6, 7.4) },
	Fx = { parent = "Head", pivot = v(0, 12.5, -11) },
}
local HEAD_TOP = v(0, 17.6, -13.7)
local STAR_R = 4.4

---------------------------------------------------------------------------------------------------------------------
-- Builder
---------------------------------------------------------------------------------------------------------------------
local function group(parent: Instance, name: string): Model
	local g = Instance.new("Model")
	g.Name = name
	g.Parent = parent
	return g
end

local function jp(g: Model, joint: string, name: string, shape: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?, role: string): BasePart
	local p = add(g, name, shape, size, cf, color, mat, role)
	p:SetAttribute("Joint", joint)
	return p
end

function Models.BinLatch(hatch: BasePart?): Model
	local L = Theme.Latch
	local m = Instance.new("Model")
	m.Name = "BinLatch"
	-- built at design scale on a hatch whose rear face is at z = 7.8 (centre 0, 5.6)
	local ring = add(m, "Ring", "Cylinder", v(0.2, 4.4, 4.4), Util.zcyl(0, 5.6, 7.9), L.Ring, Theme.Materials.Metal, "LatchRing")
	ring.Transparency = L.IdleTransparency
	local button = add(m, "Button", "Cylinder", v(0.6, 3, 3), Util.zcyl(0, 5.6, 8.1), L.Button, L.ButtonMaterial, "LatchButton")
	-- the arrow: a flat wedge on the hatch above the button, its point aimed down at it
	add(m, "Arrow", "Wedge", v(0.3, 1.8, 1.8), CFrame.new(0, 8.7, 7.95) * CFrame.Angles(0, rad(90), rad(135)), L.Arrow, Theme.Materials.Default, "LatchArrow")
	local bb = Instance.new("BillboardGui")
	bb.Name = "Eject"
	bb.Enabled = false
	bb.AlwaysOnTop = true
	bb.LightInfluence = 0
	bb.Size = UDim2.fromScale(6, 2)
	bb.StudsOffsetWorldSpace = v(0, 4, 0)
	bb.MaxDistance = 140
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(1, 1)
	t.Font = Theme.UI.Font
	t.TextScaled = true
	t.Text = Content.Hud.LatchBillboard
	t.TextColor3 = C.ChampGold
	t.TextStrokeColor3 = C.Ink
	t.TextStrokeTransparency = 0
	t.Parent = bb
	bb.Parent = button
	m.PrimaryPart = button
	if hatch then
		-- move onto a design-scale hatch placed elsewhere (same offset as on the Nozzle's own hatch)
		local shift = hatch.Position - v(0, 5.6, 7.4)
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") then
				d.CFrame = d.CFrame + shift
			end
		end
	end
	return m
end

function Models.Nozzle(opts: Util.Opts?): Model
	local o: Util.Opts = opts or {}
	local m = Instance.new("Model")
	m.Name = "KONozzle"
	m:SetAttribute("KONozzle", true)

	local root = add(m, "Root", "Block", v(12, 14, 30), CFrame.new(0, 8, -3), C.Ink, nil, "Root")
	root.Transparency = 1
	root.CastShadow = false
	root:SetAttribute("Joint", "Root")

	local body = group(m, "Body")
	local head = group(m, "Head")
	local face = group(head, "FaceCues")
	local armUL, armUR = group(m, "ArmUpperL"), group(m, "ArmUpperR")
	local armLL, armLR = group(m, "ArmLowerL"), group(m, "ArmLowerR")
	local wand = group(m, "Wand")
	local wheelL, wheelR = group(m, "WheelL"), group(m, "WheelR")
	local hatchG = group(m, "Hatch")
	local fx = group(m, "Fx")

	local skin, shade, metal, rubber = NC.Skin, NC.SkinShadow, NM.Metal, NM.Rubber
	-- 1-12 body + vacuum
	jp(body, "Body", "Chest", "Block", v(12, 7, 6), at(0, 11.5, -7.5), skin, NM.Skin, "Skin")
	jp(body, "Body", "Canister", "Cylinder", v(12, 6.5, 6.5), Util.zcyl(0, 13, 0), NC.Canister, metal, "Canister")
	jp(body, "Body", "CycloneBand", "Cylinder", v(1.4, 7.2, 7.2), Util.zcyl(0, 13, -3.5), NC.Band, metal, "Band")
	jp(body, "Body", "Belt", "Cylinder", v(2.2, 7.4, 7.4), Util.zcyl(0, 13, 2), NC.Belt, metal, "Belt")
	for _, sx in { -1, 1 } do
		local plate = jp(body, "Body", if sx < 0 then "BeltPlateL" else "BeltPlateR", "Block", v(0.6, 3.4, 4.2), at(sx * 3.8, 13, 2), NC.Belt, metal, "BeltPlate")
		Util.text(plate, if sx < 0 then Enum.NormalId.Left else Enum.NormalId.Right, "K.O.", C.Ink, { stroke = false, ppu = 30 })
	end
	jp(body, "Body", "Trunks", "Block", v(10, 6, 6), at(0, 11, 8.5), NC.Trunks, NM.Skin, "Trunks")
	local bin = jp(body, "Body", "DustBin", "Cylinder", v(12, 8.5, 8.5), Util.zcyl(0, 5.6, 1), NC.Bin, NM.Skin, "Bin")
	bin.Transparency = N.BinTransparency
	bin.CastShadow = false
	local dust = Instance.new("ParticleEmitter")
	dust.Name = "Dust"
	dust.Color = ColorSequence.new(N.DustPuff.Color)
	dust.Size = NumberSequence.new(0.35)
	dust.Rate = 5
	dust.Lifetime = NumberRange.new(1.5, 2.5)
	dust.Speed = NumberRange.new(0.5, 1.5)
	dust.SpreadAngle = Vector2.new(180, 180)
	dust.LockedToPart = true
	dust.LightInfluence = 0.6
	dust.Transparency = NumberSequence.new(0.3)
	dust.Parent = bin
	jp(body, "Body", "HandleGrip", "Block", v(1.6, 6, 1.8), at(0, 18.6, 3, 20), NC.Handle, rubber, "Handle")
	local bar = jp(body, "Body", "HandleBar", "Block", v(1.6, 1.6, 6.5), at(0, 21.4, 0.4), NC.Handle, rubber, "Handle")
	for _, faceId in { Enum.NormalId.Left, Enum.NormalId.Right } do
		local gui = Instance.new("SurfaceGui")
		gui.Name = "Gauge" .. faceId.Name
		gui.Face = faceId
		gui.LightInfluence = 0
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 30
		gui.Parent = bar
		for i = 1, N.Gauge.Segments do
			local f = Util.frame(gui, { (i - 0.5) / N.Gauge.Segments, 0.5 }, { 0.8 / N.Gauge.Segments, 0.6 }, N.Gauge.Lit, { round = 0.25 })
			f.Name = "Seg" .. i
		end
	end
	jp(body, "Body", "Trigger", "Wedge", v(0.8, 1.5, 1.4), at(0, 19.9, 0.2, 0, 180), NC.Trigger, NM.Skin, "Trigger")
	-- 35-36 haunches (rear legs ending in the wheel hubs)
	for _, sx in { -1, 1 } do
		jp(body, "Body", if sx < 0 then "ThighL" else "ThighR", "Block", v(4.4, 7, 5.5), at(sx * 4.8, 8, 9.5, -15), skin, NM.Skin, "Skin")
	end
	local steam = Instance.new("ParticleEmitter")
	steam.Name = "Steam"
	steam.Enabled = false
	steam.Color = ColorSequence.new(N.Steam.Color)
	steam.Rate = N.Steam.Rate
	steam.Speed = NumberRange.new(N.Steam.Speed)
	steam.Lifetime = NumberRange.new(N.Steam.Lifetime)
	steam.Size = NumberSequence.new(N.Steam.Size, N.Steam.Size * 2.5)
	steam.Transparency = NumberSequence.new(0.35, 1)
	steam.EmissionDirection = Enum.NormalId.Top
	steam.SpreadAngle = Vector2.new(25, 25)
	steam.Parent = body:FindFirstChild("CycloneBand")

	-- 13-23 head (low and forward under a heavy brow)
	local skull = jp(head, "Head", "Skull", "Ball", v(6.2, 6.2, 6.2), at(0, 13.3, -13.7), skin, NM.Skin, "Skin")
	skull.Reflectance = N.SkinReflectance
	jp(head, "Head", "Jaw", "Block", v(4.8, 3, 3.6), at(0, 11.6, -14.4), skin, NM.Skin, "Skin")
	jp(head, "Head", "BrowL", "Block", v(2.8, 1.1, 1.6), at(-1.3, 14.55, -16.2, 0, 0, -14), shade, NM.Skin, "Brow")
	jp(head, "Head", "BrowR", "Block", v(2.8, 1.1, 1.6), at(1.3, 14.55, -16.2, 0, 0, 14), shade, NM.Skin, "Brow")
	for _, sx in { -1, 1 } do
		local e = jp(head, "Head", if sx < 0 then "EyeL" else "EyeR", "Block", v(1.2, 0.5, 0.5), at(sx * 1.2, 13.75, -16.45), NC.EyeWhite, NM.Skin, "Eye")
		e:SetAttribute("BaseSize", e.Size)
	end
	jp(head, "Head", "Nose", "Block", v(1.8, 1.3, 1.1), at(0, 12.8, -16.7), shade, NM.Skin, "Skin")
	jp(head, "Head", "Mouth", "Block", v(2.6, 0.4, 0.3), at(0, 11.35, -16.3), NC.Ink, NM.Skin, "Mouth")
	jp(head, "Head", "GoldTooth", "Block", v(0.55, 0.55, 0.3), at(-0.65, 11.5, -16.4), NC.Tooth, NM.Tooth, "Tooth")
	-- FaceCues: our own two-stroke mark over the left brow and temple, laid flat on the dome (swappable group)
	do
		local centre = v(0, 13.3, -13.7)
		local function stroke(name: string, p: Vector3, len: number, roll: number)
			local n = (p - centre).Unit
			local pos = centre + n * 3.12
			local cf = CFrame.lookAt(pos, pos + n) * CFrame.Angles(0, 0, rad(roll))
			jp(face, "Head", name, "Block", v(len, 0.38, 0.12), cf, NC.FaceMark, NM.Skin, "FaceMark")
		end
		stroke("FaceMarkA", v(-1.95, 15.25, -15.7), 1.9, -32)
		stroke("FaceMarkB", v(-2.55, 14.15, -15.35), 1.4, 38)
	end

	-- 24-31 arms (knuckle-walking: the red gloves are planted in front)
	for _, sx in { -1, 1 } do
		local s = if sx < 0 then "L" else "R"
		local up = if sx < 0 then armUL else armUR
		local low = if sx < 0 then armLL else armLR
		jp(up, "ArmUpper" .. s, "Deltoid" .. s, "Ball", v(5.6, 5.6, 5.6), at(sx * 6, 14, -8.5), skin, NM.Skin, "Skin")
		jp(up, "ArmUpper" .. s, "UpperArm" .. s, "Block", v(4.4, 6.5, 4.4), at(sx * 6.2, 10, -9.5, 10), skin, NM.Skin, "Skin")
		jp(low, "ArmLower" .. s, "Forearm" .. s, "Block", v(4.2, 5, 4.2), at(sx * 6.2, 5.5, -10.5), skin, NM.Skin, "Skin")
		local glove = jp(low, "ArmLower" .. s, "Glove" .. s, "Ball", v(6, 6, 6), at(sx * 6.2, 3, -11.2), NC.Glove, NM.Skin, "Glove")
		local l = Instance.new("PointLight")
		l.Name = "Tell"
		l.Enabled = false
		l.Color = Theme.Lights.GloveTell.Color
		l.Brightness = Theme.Lights.GloveTell.Brightness
		l.Range = Theme.Lights.GloveTell.Range
		l.Parent = glove
	end

	-- 32-34 wand, floor head, LED bar
	do
		local a, b = v(0, 5, -4.5), v(0, 1.6, -16)
		local len = (b - a).Magnitude
		jp(wand, "Wand", "Wand", "Cylinder", v(len, 1.3, 1.3), CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, rad(90), 0), NC.Wand, metal, "Wand")
		jp(wand, "Wand", "FloorHead", "Block", v(10, 2, 3.6), at(0, 1, -17), NC.FloorHead, rubber, "FloorHead")
		local led = jp(wand, "Wand", "LedStrip", "Block", v(8.5, 0.5, 0.3), at(0, 0.9, -18.85), N.Led.Idle, Theme.Materials.Neon, "Led")
		local l = Instance.new("PointLight")
		l.Name = "Tell"
		l.Enabled = false
		l.Color = Theme.Lights.SuctionTell.Color
		l.Brightness = Theme.Lights.SuctionTell.Brightness
		l.Range = Theme.Lights.SuctionTell.Range
		l.Parent = led
	end

	-- 37-40 wheels (the back legs end in chunky hubs)
	for _, sx in { -1, 1 } do
		local g = if sx < 0 then wheelL else wheelR
		local s = if sx < 0 then "L" else "R"
		jp(g, "Wheel" .. s, "Tyre" .. s, "Cylinder", v(2.4, 5.6, 5.6), CFrame.new(sx * 5.6, 2.8, 11), NC.Tyre, rubber, "Tyre")
		jp(g, "Wheel" .. s, "Hub" .. s, "Cylinder", v(2.8, 3, 3), CFrame.new(sx * 5.6, 2.8, 11), NC.Hub, metal, "Hub")
	end

	-- 9 hatch + latch
	jp(hatchG, "Hatch", "BinHatch", "Cylinder", v(0.8, 9, 9), Util.zcyl(0, 5.6, 7.4), NC.Hatch, metal, "Hatch")
	local latch = Models.BinLatch(nil)
	latch.Parent = hatchG
	for _, d in latch:GetDescendants() do
		if d:IsA("BasePart") then
			d:SetAttribute("Joint", "Hatch")
		end
	end

	-- knockdown stars (hidden until KnockedDown)
	for i = 1, 3 do
		local st = jp(fx, "Fx", "Star" .. i, "Ball", v(1.4, 1.4, 1.4), CFrame.new(HEAD_TOP), N.KnockdownStars.Color, Theme.Materials.Neon, "Star")
		st.Transparency = 1
	end

	local scale = o.scale or N.BuildScale
	Util.finish(m, root, { scale = scale, anchored = o.anchored })
	Util.storeRest(m)
	if o.cframe then
		m:PivotTo(o.cframe)
	end
	return m
end

---------------------------------------------------------------------------------------------------------------------
-- Poses (design degrees / studs)
---------------------------------------------------------------------------------------------------------------------
type Params = { [string]: number }

local function ease(x: number): number
	local c = math.clamp(x, 0, 1)
	return 1 - (1 - c) * (1 - c)
end

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

local function crawl(t: number): Params
	local w = 2 * pi * 1.6 * t
	return { lift = 0.4 * sin(w * 2), hp = -5, lp = 18 * sin(w), rp = -18 * sin(w), le = 6 * math.max(0, -sin(w)), re = 6 * math.max(0, sin(w)) }
end

local function guard(e: number, t: number): Params
	local wv = sin(2 * pi * 2 * t)
	return {
		bp = 60 * e,
		br = 8 * wv * e,
		hp = -50 * e,
		hy = 6 * sin(2 * pi * 2 * t + 1) * e,
		lp = 8 * e,
		rp = 8 * e,
		lo = -14 * e,
		ro = -14 * e,
		le = 112 * e,
		re = 112 * e,
		wp = -70 * e,
	}
end

local POSES: { [string]: (t: number, dur: number?) -> Params } = {}

POSES.Crawl = function(t: number)
	return crawl(t)
end

POSES.Gallop = function(t: number)
	local w = 2 * pi * 2.5 * t
	return { bp = 5 * sin(w), lift = 0.6 * math.abs(sin(w)), hp = -10, lp = 30 * sin(w), rp = 30 * sin(w), le = 10, re = 10, wp = 5 }
end

POSES.RearUp = function(t: number, dur: number?)
	return guard(ease(t / (dur or 0.5)), t)
end

POSES.Jab = function(t: number)
	local p = ease(t / 0.12)
	local g = guard(1, t)
	g.bp = 40
	g.hp = -36
	g.lp = lerp(8, 52, p)
	g.le = lerp(112, 0, p)
	g.lo = lerp(-14, -6, p)
	g.fwd = 6 * p
	return g
end

POSES.Haymaker = function(t: number)
	local p = ease(t / 0.35)
	local g = guard(1, t)
	g.bp = lerp(60, 5, p)
	g.hp = lerp(-50, -15, p)
	g.rp = lerp(165, 55, p)
	g.re = lerp(20, 0, p)
	g.ro = lerp(-10, 0, p)
	g.fwd = 4 * p
	return g
end

POSES.Uppercut = function(t: number)
	local p = ease(t / 0.3)
	local g = guard(1, t)
	g.bp = lerp(20, 70, p)
	g.hp = lerp(-20, -55, p)
	g.rp = lerp(-10, 150, p)
	g.re = lerp(110, 20, p)
	return g
end

POSES.Suction = function(t: number)
	local c = crawl(t * 0.3)
	c.bp = -8
	c.hp = -15
	c.lo = 15
	c.ro = 15
	c.lp, c.rp = 6, 6
	c.we = 8
	c.wp = 4
	return c
end

POSES.Sweep = function(t: number)
	local c = POSES.Suction(t)
	c.by = lerp(-90, 90, math.clamp(t / 1.2, 0, 1))
	return c
end

POSES.Sniff = function(t: number)
	return { bp = -10, hp = -20, hy = 10 * sin(2 * pi * 3 * t), le = -20, re = -20, lp = 10, rp = 10, we = 8, wp = 3 }
end

POSES.Gassed = function(t: number)
	local h = sin(2 * pi * 1.2 * t)
	return {
		bp = -6 + h,
		lift = -1.5 + 0.3 * h,
		hp = -25,
		hr = 4 * sin(2 * pi * 0.6 * t),
		lo = 15,
		ro = 15,
		le = -25,
		re = -25,
		wp = -5,
		squint = 0.25,
		led = N.Led.GassedTransparency,
		steam = 1,
	}
end

POSES.KnockedDown = function(t: number)
	local roll
	if t < 0.3 then
		roll = 105 * ease(t / 0.3)
	elseif t < 0.55 then
		roll = lerp(105, 95, (t - 0.3) / 0.25)
	else
		roll = 95
	end
	local e = roll / 95
	return {
		br = -roll,
		lift = 6.2 * math.min(e, 1),
		hr = -20 * e,
		hp = -10,
		lp = 30 * e,
		rp = 30 * e,
		lo = 40 * e,
		ro = 10 * e,
		wp = -20 * e,
		hatch = if t > 0.5 then 100 * ease((t - 0.5) / 0.3) else 0,
		wheel = 2880 * (1 - math.exp(-t / 1.5)),
		eyeRot = 45,
		stars = 1,
		starA = (t / N.KnockdownStars.Period) * 360,
	}
end

POSES.Flex = function(t: number)
	local e = ease(t / 0.4)
	local pump = 6 * sin(2 * pi * 1.2 * t)
	return { bp = 70 * e, hp = -58 * e, lo = (88 + pump) * e, ro = (88 + pump) * e, le = 100 * e, re = 100 * e, lp = -10 * e, rp = -10 * e, wp = -75 * e }
end

POSES.Victory = function(t: number)
	local f = POSES.Flex(t)
	f.spin = (t * 40) % 360
	return f
end

POSES.Patrol = POSES.Crawl
POSES.Hunt = POSES.Gallop
POSES.Charge = POSES.Gallop
POSES.Bell = POSES.Flex

Rig.Poses = {
	"Crawl",
	"Gallop",
	"RearUp",
	"Jab",
	"Haymaker",
	"Uppercut",
	"Suction",
	"Sweep",
	"Sniff",
	"Gassed",
	"KnockedDown",
	"Flex",
	"Victory",
}

local function params(pose: string, t: number, dur: number?): Params
	local fn = POSES[pose] or POSES.Crawl
	return fn(t, dur)
end

local function g(p: Params, k: string, d: number?): number
	return p[k] or d or 0
end

local function jointCF(pivot: Vector3, rot: CFrame, move: Vector3?): CFrame
	return CFrame.new(pivot + (move or Vector3.zero)) * rot * CFrame.new(-pivot)
end

-- solve every joint and move the parts (BulkMoveTo)
local function apply(m: Model, p: Params)
	local root = m.PrimaryPart
	if not root then
		return
	end
	local s = m:GetScale()
	local pivot = m:GetPivot()
	local hatchOpen = if m:GetAttribute("HatchOpen") == true then 100 else 0
	local wheelBase = (m:GetAttribute("WheelSpin") :: number?) or 0
	local J: { [string]: CFrame } = {}
	local spin = CFrame.Angles(0, rad(g(p, "spin")), 0)
	J.Root = spin
	J.Body = spin
		* jointCF(JOINTS.Body.pivot, CFrame.Angles(rad(g(p, "bp")), rad(g(p, "by")), rad(g(p, "br"))), v(0, g(p, "lift"), -g(p, "fwd")))
	J.Head = J.Body * jointCF(JOINTS.Head.pivot, CFrame.Angles(rad(g(p, "hp")), rad(g(p, "hy")), rad(g(p, "hr"))))
	J.ArmUpperL = J.Body * jointCF(JOINTS.ArmUpperL.pivot, CFrame.Angles(rad(g(p, "lp")), 0, rad(-g(p, "lo"))))
	J.ArmUpperR = J.Body * jointCF(JOINTS.ArmUpperR.pivot, CFrame.Angles(rad(g(p, "rp")), 0, rad(g(p, "ro"))))
	J.ArmLowerL = J.ArmUpperL * jointCF(JOINTS.ArmLowerL.pivot, CFrame.Angles(rad(g(p, "le")), 0, 0))
	J.ArmLowerR = J.ArmUpperR * jointCF(JOINTS.ArmLowerR.pivot, CFrame.Angles(rad(g(p, "re")), 0, 0))
	J.Wand = J.Body * jointCF(JOINTS.Wand.pivot, CFrame.Angles(rad(g(p, "wp")), 0, 0), v(0, 0, -g(p, "we")))
	local wheel = CFrame.Angles(rad(g(p, "wheel") + wheelBase), 0, 0)
	J.WheelL = J.Body * jointCF(JOINTS.WheelL.pivot, wheel)
	J.WheelR = J.Body * jointCF(JOINTS.WheelR.pivot, wheel)
	J.Hatch = J.Body * jointCF(JOINTS.Hatch.pivot, CFrame.Angles(0, rad(-math.max(g(p, "hatch"), hatchOpen)), 0))
	J.Fx = J.Head

	local squint = g(p, "squint", 1)
	local eyeRot = g(p, "eyeRot")
	local stars = g(p, "stars") > 0
	local starA = g(p, "starA")
	local parts: { BasePart } = {}
	local cfs: { CFrame } = {}
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			local rest = d:GetAttribute("Rest")
			local joint = d:GetAttribute("Joint")
			if typeof(rest) == "CFrame" and type(joint) == "string" then
				local j = J[joint] or J.Root
				local local_ = j * rest
				local role = d:GetAttribute("Role")
				if role == "Eye" then
					local base = d:GetAttribute("BaseSize")
					if typeof(base) == "Vector3" then
						local want = v(base.X, base.Y * squint, base.Z) * s
						if (d.Size - want).Magnitude > 1e-3 then
							d.Size = want
						end
					end
					local_ = local_ * CFrame.Angles(0, 0, rad(if d.Name == "EyeL" then eyeRot else -eyeRot))
				elseif role == "Star" then
					local i = tonumber(string.sub(d.Name, 5)) or 1
					local a = rad(starA + (i - 1) * 120)
					local_ = j * CFrame.new(HEAD_TOP + v(cos(a) * STAR_R, 0.6 * sin(a * 2), sin(a) * STAR_R))
					local want = if stars then 0 else 1
					if d.Transparency ~= want then
						d.Transparency = want
					end
				elseif role == "Led" then
					local want = g(p, "led")
					if d.Transparency ~= want then
						d.Transparency = want
					end
				end
				table.insert(parts, d)
				table.insert(cfs, pivot * Util.scaled(local_, s))
			end
		end
	end
	workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	local band = m:FindFirstChild("CycloneBand", true)
	local steam = band and band:FindFirstChild("Steam")
	if steam and steam:IsA("ParticleEmitter") then
		local on = g(p, "steam") > 0
		if steam.Enabled ~= on then
			steam.Enabled = on
		end
	end
end

local function reapply(m: Model)
	local pose = m:GetAttribute("Pose")
	local t = m:GetAttribute("PoseT")
	apply(m, params(if type(pose) == "string" then pose else "Crawl", if type(t) == "number" then t else 0, m:GetAttribute("PoseDur") :: number?))
end

function Rig.SetPose(m: Model, pose: string, t: number, dur: number?)
	m:SetAttribute("Pose", pose)
	m:SetAttribute("PoseT", t)
	m:SetAttribute("PoseDur", dur)
	apply(m, params(pose, t, dur))
end

function Rig.Blend(m: Model, poseA: string, tA: number, poseB: string, tB: number, alpha: number)
	local a = params(poseA, tA)
	local b = params(poseB, tB)
	local out: Params = {}
	for k, va in a do
		local dflt = if k == "squint" then 1 else 0
		out[k] = lerp(va, b[k] or dflt, alpha)
	end
	for k, vb in b do
		if a[k] == nil then
			local dflt = if k == "squint" then 1 else 0
			out[k] = lerp(dflt, vb, alpha)
		end
	end
	m:SetAttribute("Pose", if alpha >= 0.5 then poseB else poseA)
	m:SetAttribute("PoseT", if alpha >= 0.5 then tB else tA)
	apply(m, out)
end

local TELL_COLORS: { [string]: Color3 } = {
	white = N.Tell.Jab.Color,
	red = N.Tell.Haymaker.Color,
	orange = N.Tell.Uppercut.Color,
	blue = N.Led.Suction,
}

function Rig.SetTell(m: Model, kind: string?)
	local col = if kind then TELL_COLORS[kind] else nil
	local gloveOn = col ~= nil and kind ~= "blue"
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			local role = d:GetAttribute("Role")
			if role == "Glove" then
				d.Material = if gloveOn then Theme.Materials.Neon else NM.Skin
				d.Color = if gloveOn and col then col else NC.Glove
				local l = d:FindFirstChild("Tell")
				if l and l:IsA("PointLight") then
					l.Enabled = gloveOn
					if col then
						l.Color = col
					end
				end
			elseif role == "Led" then
				d.Color = if kind == "blue" then N.Led.Suction else N.Led.Idle
				local l = d:FindFirstChild("Tell")
				if l and l:IsA("PointLight") then
					l.Enabled = kind == "blue"
				end
			end
		end
	end
end

function Rig.SetGauge(m: Model, n: number, max: number)
	local bar = m:FindFirstChild("HandleBar", true)
	if not bar then
		return
	end
	local segs = N.Gauge.Segments
	local lit = if max > 0 then math.ceil(math.clamp(n / max, 0, 1) * segs - 1e-6) else 0
	for _, gui in bar:GetChildren() do
		if gui:IsA("SurfaceGui") then
			for i = 1, segs do
				local f = gui:FindFirstChild("Seg" .. i)
				if f and f:IsA("Frame") then
					f.BackgroundColor3 = if i <= lit then N.Gauge.Lit elseif lit == 0 and i == 1 then N.Gauge.Blink else N.Gauge.Empty
				end
			end
		end
	end
end

function Rig.SetHatch(m: Model, open: boolean)
	m:SetAttribute("HatchOpen", open)
	reapply(m)
end

function Rig.SetWheelSpin(m: Model, deg: number)
	m:SetAttribute("WheelSpin", deg % 360)
	reapply(m)
end

function Rig.SetBell3(m: Model, on: boolean)
	local h = m:FindFirstChild("Bell3Outline")
	if on and not h then
		local hl = Instance.new("Highlight")
		hl.Name = "Bell3Outline"
		hl.OutlineColor = N.Bell3Highlight.OutlineColor
		hl.FillColor = N.Bell3Highlight.FillColor
		hl.FillTransparency = N.Bell3Highlight.FillTransparency
		hl.OutlineTransparency = N.Bell3Highlight.OutlineTransparency
		hl.DepthMode = Enum.HighlightDepthMode.Occluded
		hl.Parent = m
	elseif h and h:IsA("Highlight") then
		h.Enabled = on
	end
end

function Rig.SetLatchLit(m: Model, on: boolean)
	local latch = m:FindFirstChild("BinLatch", true)
	if not latch then
		return
	end
	local ring = latch:FindFirstChild("Ring")
	if ring and ring:IsA("BasePart") then
		ring.Material = if on then Theme.Materials.Neon else Theme.Materials.Metal
		ring.Transparency = if on then 0 else Theme.Latch.IdleTransparency
	end
	local button = latch:FindFirstChild("Button")
	local bb = button and button:FindFirstChild("Eject")
	if bb and bb:IsA("BillboardGui") then
		bb.Enabled = on
	end
end

function Rig.Geometry(scale: number?): Rules.Geometry
	return Rules.nozzleGeometry(scale)
end

function Rig.BinCFrame(m: Model): CFrame
	local bin = m:FindFirstChild("DustBin", true)
	if bin and bin:IsA("BasePart") then
		return bin.CFrame
	end
	return m:GetPivot()
end

Models.NozzleRig = Rig
return Models
