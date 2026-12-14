--!strict
--[[
	Cosmetics (client): ball skins and trails for EVERY player's dropped balls (GDD §11; contract §4.3 Wire rev 5).
	A BallMsg carries u8 `skin` and `trail`: 1-based indices into Config.Cosmetics.Skins / .Trails (0 = default / none).
	Until Config.Cosmetics exists the GDD §11 order below is used (the same order the server must index with).
	Looks come from Theme.Skins / Theme.Trails (style.md); an unknown id falls back to its Kit shop colour or the
	default ball, so nothing ever breaks.

	Cosmetics.prepare(part)                      adds the pooled emitters / light once (Balls.makePart)
	Cosmetics.apply(part, skin, trail, own, gem?) styles a pooled ball (gem = last ring k for a gold ball, else nil)
	Cosmetics.clear(part)                        switches the extras off when the part goes back to the pool
	Cosmetics.animate(part, skin, now)           colour cycles (Neon Prism); cheap, call per frame for live balls
	Cosmetics.skinId(index) / trailId(index): string?    Cosmetics.skinIndex(id) / trailIndex(id): number
	Cosmetics.look(id): { Color, Material, ... }?        for previews (Carry stack, shop swatches)
	Cosmetics.carryTrail(part, trail, own)       the equipped trail on a carried stack's top ball (trail = index or id;
	                                             nil / 0 / unknown = no trail). Builds the Trail + emitter once.
]]

local Ctx = require(script.Parent.Ctx)

local Theme = Ctx.Theme
local C = Theme.Colors

local Cosmetics = {}

local FALLBACK_SKINS = {
	"skin_classic", "skin_sky", "skin_beachball", "skin_lime", "skin_watermelon", "skin_lava",
	"skin_disco", "skin_galaxy", "skin_chrome", "skin_prism", "skin_moonrock", "skin_blackhole",
}
local FALLBACK_TRAILS = {
	"trail_sparkle", "trail_cloudpuff", "trail_comet", "trail_rainbow", "trail_lightning", "trail_starfall", "trail_rocketflame",
}
-- shop id suffix -> Theme key
local SKIN_KEY: { [string]: string } = {
	classic = "ClassicRed", sky = "SkyBlue", beachball = "BeachBall", lime = "LimeGlow", watermelon = "Watermelon",
	lava = "Lava", disco = "Disco", galaxy = "Galaxy", chrome = "Chrome", prism = "NeonPrism", moonrock = "MoonRock",
	blackhole = "BlackHole", sunburst = "Sunburst", -- rev 10: the Starter Bundle skin
}
local TRAIL_KEY: { [string]: string } = {
	sparkle = "Sparkle", cloudpuff = "CloudPuff", comet = "Comet", rainbow = "Rainbow", lightning = "Lightning",
	starfall = "Starfall", rocketflame = "RocketFlame",
}
-- looks for ids that have no Theme entry (VIP extras, older shop items)
local EXTRA_SKINS: { [string]: any } = {
	skin_vipgold = { Color = C.Gold, Material = Enum.Material.Neon },
	skin_bubblegum = { Color = C.Pink, Material = Enum.Material.SmoothPlastic },
}
local EXTRA_TRAILS: { [string]: any } = {
	trail_golddust = { Trail = { C.Gold, C.Flash } },
}

local function idList(kind: string, fallback: { string }): { string }
	local cos = Ctx.Config.Cosmetics
	local list = type(cos) == "table" and (cos[kind] or cos[string.lower(kind)])
	if type(list) ~= "table" or #list == 0 then
		return fallback
	end
	local out = {}
	for i, v in list do
		out[i] = if type(v) == "string" then v elseif type(v) == "table" then tostring(v.id or v.Id or "") else ""
	end
	return out
end

local skinIds = idList("Skins", FALLBACK_SKINS)
local trailIds = idList("Trails", FALLBACK_TRAILS)

function Cosmetics.skinId(i: number?): string?
	return if i and i > 0 then skinIds[i] else nil
end

function Cosmetics.trailId(i: number?): string?
	return if i and i > 0 then trailIds[i] else nil
end

function Cosmetics.skinIndex(id: string?): number
	return if id then table.find(skinIds, id) or 0 else 0
end

function Cosmetics.trailIndex(id: string?): number
	return if id then table.find(trailIds, id) or 0 else 0
end

local function suffix(id: string): string
	return string.lower((string.gsub(id, "^%a+_", "")))
end

function Cosmetics.look(id: string?): any
	if not id then
		return nil
	end
	local key = SKIN_KEY[suffix(id)]
	local t = key and Theme.Skins and Theme.Skins[key]
	return t or EXTRA_SKINS[id]
end

local function trailLook(id: string?): any
	if not id then
		return nil
	end
	local key = TRAIL_KEY[suffix(id)]
	local t = key and Theme.Trails and Theme.Trails[key]
	return t or EXTRA_TRAILS[id]
end

local function emitter(part: BasePart, name: string): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = name
	e.Enabled = false
	e.LightEmission = 0.6
	e.Rate = 10
	e.Lifetime = NumberRange.new(0.4)
	e.Speed = NumberRange.new(0)
	e.Size = NumberSequence.new(0.5, 0)
	e.Transparency = NumberSequence.new(0.1, 1)
	e.Parent = part
	return e
end

function Cosmetics.prepare(part: BasePart)
	emitter(part, "SkinFx")
	emitter(part, "TrailFx")
	local g = emitter(part, "GoldFx")
	g.Rate = 14
	g.Lifetime = NumberRange.new(0.35)
	g.SpreadAngle = Vector2.new(180, 180)
	g.Speed = NumberRange.new(2, 4)
	g.Size = NumberSequence.new(0.45, 0)
	g.LightEmission = 1
	local l = Instance.new("PointLight")
	l.Name = "SkinLight"
	l.Enabled = false
	l.Parent = part
end

local function setEmit(e: Instance?, spec: any, others: boolean)
	if not e or not e:IsA("ParticleEmitter") then
		return
	end
	if type(spec) ~= "table" then
		e.Enabled = false
		return
	end
	local c1: Color3 = spec.color or C.Flash
	local c2: Color3 = spec.color2 or c1
	e.Color = ColorSequence.new(c1, c2)
	e.Rate = (spec.rate or 10) * (if others then 0.5 else 1)
	e.Lifetime = NumberRange.new(spec.life or 0.4)
	local s0 = spec.size or 0.5
	e.Size = NumberSequence.new(s0, spec.sizeEnd or 0)
	e.Speed = NumberRange.new(spec.speed or (if spec.rise then spec.rise else 0))
	e.Acceleration = Vector3.new(0, spec.accel or 0, 0)
	e.EmissionDirection = Enum.NormalId.Top
	e.LockedToPart = spec.locked == true
	e.RotSpeed = if spec.spin then NumberRange.new(-180, 180) else NumberRange.new(0)
	e.Enabled = true
end

-- Shapes (owner 2026-12-13) ------------------------------------------------------------------------------------------
-- Visual only: the server simulates every fall as a ball, so no shape can ever wedge between pegs. A shaped ball is the
-- pooled Part (re-shaped) plus up to 2 anchored "extra" parts that Fall/Balls moves with it (Cosmetics.extras), and a
-- face billboard for the Smiley. tilt = a fixed rotation; spin = the axis it tumbles about while falling.
local shapeIds = idList("Shapes", { "shape_ball", "shape_cube", "shape_oval", "shape_octagon", "shape_smiley", "shape_star", "shape_diamond" })

type Extra = { part: BasePart, off: CFrame }
type ShapeRec = { id: string, extras: { Extra }, tilt: CFrame, spin: Vector3, face: BillboardGui?, d: number }
local shaped: { [BasePart]: ShapeRec } = setmetatable({}, { __mode = "k" }) :: any
local NO_EXTRAS: { Extra } = {}

function Cosmetics.shapeId(i: number?): string?
	return if i and i > 0 then shapeIds[i] else nil
end

function Cosmetics.shapeIndex(id: any): number
	return if type(id) == "string" then table.find(shapeIds, id) or 0 else 0
end

local function extraPart(main: BasePart, size: Vector3): BasePart
	local e = Instance.new("Part")
	e.Name = "ShapeExtra"
	e.Shape = Enum.PartType.Block
	e.Size = size
	e.Anchored = true
	e.CanCollide = false
	e.CanQuery = false
	e.CanTouch = false
	e.CastShadow = false
	e.Color = main.Color
	e.Material = main.Material
	e.Transparency = main.Transparency
	e.CFrame = main.CFrame
	e.Parent = main
	return e
end

local function face(main: BasePart, d: number): BillboardGui
	local bb = Instance.new("BillboardGui")
	bb.Name = "ShapeFace"
	bb.Size = UDim2.fromScale(d * 0.8, d * 0.8) -- studs
	bb.LightInfluence = 0
	bb.Adornee = main
	bb.Enabled = main.Transparency < 1
	bb.Parent = main
	for _, sx in { 0.3, 0.7 } do
		local eye = Instance.new("Frame")
		eye.AnchorPoint = Vector2.new(0.5, 0.5)
		eye.Position = UDim2.fromScale(sx, 0.36)
		eye.Size = UDim2.fromScale(0.14, 0.2)
		eye.BackgroundColor3 = Color3.fromRGB(25, 20, 30)
		eye.BorderSizePixel = 0
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0.5, 0)
		c.Parent = eye
		eye.Parent = bb
	end
	local mouth = Instance.new("TextLabel")
	mouth.BackgroundTransparency = 1
	mouth.AnchorPoint = Vector2.new(0.5, 0.5)
	mouth.Position = UDim2.fromScale(0.5, 0.64)
	mouth.Size = UDim2.fromScale(0.75, 0.45)
	mouth.Text = "◡" -- a smile arc
	mouth.TextScaled = true
	mouth.Font = Enum.Font.GothamBlack
	mouth.TextColor3 = Color3.fromRGB(25, 20, 30)
	mouth.Parent = bb
	return bb
end

local function resetShape(part: BasePart)
	local r = shaped[part]
	if not r then
		return
	end
	for _, e in r.extras do
		e.part:Destroy()
	end
	if r.face then
		r.face:Destroy()
	end
	local m = part:FindFirstChild("ShapeMesh")
	if m then
		m:Destroy()
	end
	shaped[part] = nil
	local d = r.d
	part.Shape = Enum.PartType.Ball
	part.Size = Vector3.one * d
end

-- re-shape a ball part for a shape index (0 / nil / unknown / shape_ball = the plain ball). diameter = the part's ball
-- size (default Theme.Ball.Diameter; the carried stack and the Pile pass their own)
function Cosmetics.shape(part: BasePart, index: number?, diameter: number?)
	local id = Cosmetics.shapeId(index)
	if id == "shape_ball" then
		id = nil
	end
	local cur = shaped[part]
	if (cur and cur.id) == id then
		return
	end
	resetShape(part)
	if not id then
		return
	end
	local d = diameter or (Theme.Ball and Theme.Ball.Diameter) or 5
	local r: ShapeRec = { id = id, extras = {}, tilt = CFrame.identity, spin = Vector3.new(0, 0, 1), d = d }
	local rad = math.rad
	if id == "shape_cube" then
		part.Shape = Enum.PartType.Block
		part.Size = Vector3.one * d * 0.85
		r.spin = Vector3.new(0.4, 0.3, 1).Unit
	elseif id == "shape_oval" then
		local m = Instance.new("SpecialMesh")
		m.Name = "ShapeMesh"
		m.MeshType = Enum.MeshType.Sphere
		m.Scale = Vector3.new(0.82, 1.25, 0.82)
		m.Parent = part
	elseif id == "shape_octagon" then
		part.Shape = Enum.PartType.Block
		local s = Vector3.new(d * 0.82, d * 0.82, d * 0.5)
		part.Size = s
		table.insert(r.extras, { part = extraPart(part, s), off = CFrame.Angles(0, 0, rad(45)) })
	elseif id == "shape_smiley" then
		r.face = face(part, d)
		r.spin = Vector3.zero
	elseif id == "shape_star" then
		part.Shape = Enum.PartType.Block
		local s = Vector3.new(d * 1.1, d * 0.3, d * 0.3)
		part.Size = s
		table.insert(r.extras, { part = extraPart(part, s), off = CFrame.Angles(0, 0, rad(60)) })
		table.insert(r.extras, { part = extraPart(part, s), off = CFrame.Angles(0, 0, rad(120)) })
	elseif id == "shape_diamond" then
		part.Shape = Enum.PartType.Block
		part.Size = Vector3.new(d * 0.72, d * 0.72, d * 0.45)
		r.tilt = CFrame.Angles(0, 0, rad(45))
		r.spin = Vector3.new(0, 1, 0)
	end
	shaped[part] = r
end

-- place a (possibly shaped) ball at cf: the part gets cf * tilt, its extras cf * tilt * off (static uses: the carried
-- stack, the Pile)
function Cosmetics.place(part: BasePart, cf: CFrame)
	local r = shaped[part]
	if not r then
		part.CFrame = cf
		return
	end
	local c = cf * r.tilt
	part.CFrame = c
	for _, e in r.extras do
		e.part.CFrame = c * e.off
	end
end

function Cosmetics.isShaped(part: BasePart): boolean
	return shaped[part] ~= nil
end

-- the extra parts Fall/Balls moves with a shaped ball (world cf * off), its fixed tilt and its tumble axis
function Cosmetics.extras(part: BasePart): ({ Extra }, CFrame?, Vector3?)
	local r = shaped[part]
	if not r then
		return NO_EXTRAS, nil, nil
	end
	return r.extras, r.tilt, r.spin
end

-- show / hide a ball with its shape extras and face (Fall/Balls uses this instead of setting Transparency)
function Cosmetics.visible(part: BasePart, on: boolean)
	part.Transparency = if on then 0 else 1
	local r = shaped[part]
	if r then
		for _, e in r.extras do
			e.part.Transparency = part.Transparency
		end
		if r.face then
			r.face.Enabled = on
		end
	end
end

-- copy the skin's colour / material onto the extras (Cosmetics.apply calls it)
local function syncExtras(part: BasePart)
	local r = shaped[part]
	if r then
		for _, e in r.extras do
			e.part.Color = part.Color
			e.part.Material = part.Material
			e.part.Reflectance = part.Reflectance
		end
	end
end

function Cosmetics.apply(part: BasePart, skin: number?, trail: number?, own: boolean, gem: number?)
	local look = Cosmetics.look(Cosmetics.skinId(skin))
	local B = Theme.Ball or {}
	if look then
		part.Color = look.Color
		part.Material = look.Material or Enum.Material.SmoothPlastic
		part.Reflectance = look.Reflectance or 0
	elseif gem and gem > 0 and B.Gold then
		-- default ball that threaded a ring: the classic gold ball
		part.Color = B.Gold.Color
		part.Material = B.Gold.Material
		part.Reflectance = 0
	else
		part.Color = if own then C.Peg else C.MegaBall
		part.Material = B.Material or Enum.Material.SmoothPlastic
		part.Reflectance = 0
	end
	setEmit(part:FindFirstChild("SkinFx"), look and look.Emit, not own)
	local light = part:FindFirstChild("SkinLight")
	if light and light:IsA("PointLight") then
		local L = look and look.Light
		light.Enabled = L ~= nil
		if L then
			light.Color = L.color or C.Violet
			light.Range = L.range or 6
			light.Brightness = 1.5
		end
	end
	-- A gold ball keeps its skin and sparkles in the colour of the last ring it threaded.
	local gf = part:FindFirstChild("GoldFx")
	if gf and gf:IsA("ParticleEmitter") then
		gf.Enabled = gem ~= nil and gem > 0
		if gem and gem > 0 then
			gf.Color = ColorSequence.new(Ctx.gem(gem), C.Flash)
		end
	end
	syncExtras(part)
	-- Trail
	local TD = Theme.TrailDefaults or {}
	local tl = trailLook(Cosmetics.trailId(trail))
	local tr = part:FindFirstChildOfClass("Trail")
	setEmit(part:FindFirstChild("TrailFx"), tl and tl.Emit, not own)
	if tr then
		local a0 = tr.Attachment0
		local a1 = tr.Attachment1
		if tl then
			local stops = tl.Trail
			local width = (tl.Width0 or TD.Width0 or 1.5) / 2
			if a0 and a1 then
				a0.Position = Vector3.new(-width, 0, 0)
				a1.Position = Vector3.new(width, 0, 0)
			end
			if type(stops) == "table" and #stops > 0 then
				local kps = {}
				for i, c in stops do
					table.insert(kps, ColorSequenceKeypoint.new(if #stops == 1 then 0 else (i - 1) / (#stops - 1), c))
				end
				if #kps == 1 then
					table.insert(kps, ColorSequenceKeypoint.new(1, stops[1]))
				end
				tr.Color = ColorSequence.new(kps)
				tr.Lifetime = TD.Lifetime or 0.35
				tr.LightEmission = tl.LightEmission or TD.LightEmission or 0.6
				local base = if own then 0.2 else 1 - (1 - 0.2) * (TD.OthersOpacity or 0.5)
				tr.Transparency = NumberSequence.new(base, 1)
				tr.WidthScale = NumberSequence.new(1, (TD.Width1 or 0) / math.max(TD.Width0 or 1.5, 0.01))
				tr.Enabled = true
			else
				tr.Enabled = false -- a particle-only trail (Sparkle, Cloud Puff, Starfall)
			end
		else
			if a0 and a1 then
				a0.Position = Vector3.new(-1.3, 0, 0)
				a1.Position = Vector3.new(1.3, 0, 0)
			end
			local c = if gem and gem > 0 then Ctx.gem(gem) else C.Peg
			tr.Color = ColorSequence.new(c, C.Flash)
			tr.Lifetime = 0.22
			tr.LightEmission = 0.8
			tr.Transparency = NumberSequence.new(0.35, 1)
			tr.WidthScale = NumberSequence.new(1)
			tr.Enabled = own or (gem ~= nil and gem > 0)
		end
	end
end

function Cosmetics.carryTrail(part: BasePart, trail: any, own: boolean)
	local id: string? = if type(trail) == "number" then Cosmetics.trailId(trail) elseif type(trail) == "string" and trail ~= "" then trail else nil
	local tl = trailLook(id)
	local tr = part:FindFirstChild("CarryTrail")
	local fx = part:FindFirstChild("TrailFx")
	if not tl then
		if tr and tr:IsA("Trail") then
			tr.Enabled = false
		end
		if fx and fx:IsA("ParticleEmitter") then
			fx.Enabled = false
		end
		return
	end
	if not tr then
		local half = part.Size.X * 0.3
		local a0 = Instance.new("Attachment")
		a0.Name = "TrailA0"
		a0.Position = Vector3.new(-half, 0, 0)
		a0.Parent = part
		local a1 = Instance.new("Attachment")
		a1.Name = "TrailA1"
		a1.Position = Vector3.new(half, 0, 0)
		a1.Parent = part
		local t = Instance.new("Trail")
		t.Name = "CarryTrail"
		t.Attachment0 = a0
		t.Attachment1 = a1
		t.FaceCamera = true
		t.Parent = part
		tr = t
	end
	if not fx then
		fx = emitter(part, "TrailFx")
	end
	local TD = Theme.TrailDefaults or {}
	local t = tr :: Trail
	local stops = tl.Trail
	if type(stops) == "table" and #stops > 0 then
		local kps = {}
		for i, c in stops do
			table.insert(kps, ColorSequenceKeypoint.new(if #stops == 1 then 0 else (i - 1) / (#stops - 1), c))
		end
		if #kps == 1 then
			table.insert(kps, ColorSequenceKeypoint.new(1, stops[1]))
		end
		t.Color = ColorSequence.new(kps)
		t.Lifetime = (TD.Lifetime or 0.35) * 1.5
		t.LightEmission = tl.LightEmission or TD.LightEmission or 0.6
		t.Transparency = NumberSequence.new(if own then 0.2 else 0.6, 1)
		t.Enabled = true
	else
		t.Enabled = false
	end
	setEmit(fx, tl.Emit, not own)
end

function Cosmetics.clear(part: BasePart)
	resetShape(part)
	for _, name in { "SkinFx", "TrailFx", "GoldFx" } do
		local e = part:FindFirstChild(name)
		if e and e:IsA("ParticleEmitter") then
			e.Enabled = false
			e:Clear()
		end
	end
	local l = part:FindFirstChild("SkinLight")
	if l and l:IsA("PointLight") then
		l.Enabled = false
	end
	local tr = part:FindFirstChildOfClass("Trail")
	if tr then
		tr.Enabled = false
		tr:Clear()
	end
	part.Reflectance = 0
end

function Cosmetics.animate(part: BasePart, skin: number?, now: number)
	local look = Cosmetics.look(Cosmetics.skinId(skin))
	local cyc = look and look.Cycle
	if type(cyc) ~= "table" or not cyc.a then
		return
	end
	local t = 0.5 + 0.5 * math.sin(now * math.pi * 2 / (cyc.period or 2))
	part.Color = (cyc.a :: Color3):Lerp(cyc.b, t)
end

function Cosmetics.hasCycle(skin: number?): boolean
	local look = Cosmetics.look(Cosmetics.skinId(skin))
	return look ~= nil and type(look.Cycle) == "table"
end

return Cosmetics
