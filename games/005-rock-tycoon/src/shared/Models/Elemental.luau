--!strict
--[[
	Models/Elemental: the late-game ball producers on the elemental row (owner: world-builder; GDD §6.5).
	Each builder returns a Model at base y 0 whose FRONT is local -Z (World pivots it to Anchors.Elementals[id], a
	CFrame looking south), PrimaryPart "Base" (Marble plinth 10 x 1 x 10). Every producer has a "Lift" pipe rising at
	its front-left to the overhead feeder (y 12.5 ball centre) and an Attachment "Out" at the feeder end, so the client
	can pop a ball there. Attributes: Element, Accent (Color3). Colours from Theme.Elementals.

	Elemental.water(opts?): Model "Water"           Marble well ring, a blue water disc (Reflectance), Wood posts and a
	        Wood gable roof, a crank and a bucket. Drip particles on the water. Parts: 12.
	Elemental.fire(opts?): Model "Fire"             Metal bowl (2 cylinders) on a stepped Marble plinth, 3 Neon flame
	        wedges with Fire particles and a light. Parts: 9.
	Elemental.lightning(opts?): Model "Lightning"   a Metal post with 4 stacked coil rings and a Neon ball top with a
	        light; Attachments "ZapA"/"ZapB" for client zap Beams. Parts: 9.
	Elemental.void(opts?): Model "Void"             a stone arch (2 posts, lintel, 2 corner wedges) framing a dark disc
	        (axis Z) with a violet Neon rim behind it and a violet light; attribute Spin (deg/s) for the client. Parts: 9.
	Elemental.bay(id, opts?): Model "Bay"           the empty foundation the Elemental Altar reveals: a Marble slab with
	        a Gold edge and a name plate in the element colour (Content.Elementals[id].Name). Parts: 3.
	Elemental.build(id, opts?): Model               dispatch by id ("water" | "fire" | "lightning" | "void").
	opts: { anchored: boolean? }
]]

local Mk = require(script.Parent.Mk)
local Shared = script.Parent.Parent
local Content: any = require(Shared:WaitForChild("Content") :: ModuleScript)

type Opts = { anchored: boolean? }

local C, M = Mk.C, Mk.M
local Theme = Mk.Theme
local TE = Theme.Elementals
local UP = CFrame.Angles(0, 0, math.pi / 2)

local Elemental = {}

local FEED_Y = 12.5

local function vcyl(parent: Instance, name: string, h: number, d: number, pos: Vector3, color: Color3, mat: Enum.Material?, solid: boolean?): Part
	return Mk.cyl(parent, name, h, d, CFrame.new(pos) * UP, color, mat, solid)
end

-- the common plinth and the lift pipe up to the feeder
local function base(name: string, accent: Color3): (Model, BasePart)
	local m = Instance.new("Model")
	m.Name = name
	local b = Mk.block(m, "Base", Vector3.new(10, 1, 10), CFrame.new(0, 0.5, 0), C.Marble, M.Marble)
	Mk.block(m, "Edge", Vector3.new(10.4, 0.3, 10.4), CFrame.new(0, 0.15, 0), C.Gold, M.Default)
	local lift = vcyl(m, "Lift", FEED_Y - 1, 1.6, Vector3.new(-4.2, 1 + (FEED_Y - 1) / 2, -4.2), C.Steel, M.Metal)
	Mk.quiet(Mk.neon(m, "LiftBand", Vector3.new(1.8, 0.4, 1.8), CFrame.new(-4.2, FEED_Y - 1.5, -4.2), accent))
	local out = Instance.new("Attachment")
	out.Name = "Out"
	out.Position = lift.CFrame:PointToObjectSpace(Vector3.new(-4.2, FEED_Y + 0.5, -4.2))
	out.Parent = lift
	m:SetAttribute("Accent", accent)
	return m, b
end

local function finish(m: Model, b: BasePart, id: string, opts: Opts?): Model
	m:SetAttribute("Element", id)
	Mk.pivotAt(m, b, CFrame.new())
	return Mk.finish(m, b, opts)
end

local function particles(parent: BasePart, color: Color3, rate: number, speed: number, life: number, size: number, dir: Enum.NormalId)
	local pe = Instance.new("ParticleEmitter")
	pe.Name = "Fx"
	pe.Color = ColorSequence.new(color)
	pe.LightEmission = 0.6
	pe.Rate = rate
	pe.Lifetime = NumberRange.new(life)
	pe.Speed = NumberRange.new(speed)
	pe.SpreadAngle = Vector2.new(20, 20)
	pe.EmissionDirection = dir
	pe.Size = NumberSequence.new(size, 0)
	pe.Parent = parent
end

function Elemental.water(opts: Opts?): Model
	local T = TE.Water
	local m, b = base("Water", T.Accent)
	vcyl(m, "Well", 3, 8, Vector3.new(0, 2.5, 0), T.Body, M.Marble)
	vcyl(m, "WellLip", 0.5, 8.6, Vector3.new(0, 4.25, 0), C.MarbleAlt, M.Marble)
	local water = vcyl(m, "Water", 0.3, 6.6, Vector3.new(0, 3.9, 0), T.Accent, M.Default, false)
	water.Reflectance = 0.3
	particles(water, Color3.fromRGB(170, 220, 255), 4, 2, 0.6, 0.3, Enum.NormalId.Top)
	for _, s in { -1, 1 } do
		Mk.block(m, "Post", Vector3.new(0.8, 9, 0.8), CFrame.new(s * 4, 5.5, 0), T.Roof, M.Default)
		Mk.wedge(m, "Roof", Vector3.new(10, 2.6, 3.6), CFrame.new(0, 11.3, s * 1.8) * CFrame.Angles(0, if s > 0 then math.pi else 0, 0), T.Roof, M.Default)
	end
	Mk.cyl(m, "Crank", 9, 0.5, CFrame.new(0, 8, 0), C.Wood, M.Default)
	Mk.block(m, "Handle", Vector3.new(0.4, 1.6, 0.4), CFrame.new(4.8, 7.4, 0), C.Steel, M.Metal)
	Mk.block(m, "Bucket", Vector3.new(1.4, 1.4, 1.4), CFrame.new(0, 6.2, 0), C.Wood, M.Default, false)
	return finish(m, b, "water", opts)
end

function Elemental.fire(opts: Opts?): Model
	local T = TE.Fire
	local m, b = base("Fire", T.Accent)
	Mk.block(m, "Step", Vector3.new(7, 2, 7), CFrame.new(0, 2, 0), T.Plinth, M.Marble)
	vcyl(m, "Stem", 3, 2.4, Vector3.new(0, 4.5, 0), T.Body, M.Metal)
	vcyl(m, "Bowl", 2, 7, Vector3.new(0, 7, 0), T.Body, M.Metal)
	local coals = vcyl(m, "Coals", 0.4, 6, Vector3.new(0, 8.1, 0), Color3.fromRGB(255, 140, 60), M.Neon, false)
	local first: BasePart? = nil
	for k = 0, 2 do
		local a = k * 2.1
		local h = if k == 0 then 5 else 3.6
		local f = Mk.wedge(m, "Flame", Vector3.new(1.6, h, 1.6), CFrame.new(math.cos(a) * 1.2, 8.2 + h / 2, math.sin(a) * 1.2) * CFrame.Angles(0, a, 0), T.Accent, M.Neon, false)
		f.CastShadow = false
		first = first or f
	end
	local fire = Instance.new("Fire")
	fire.Color = T.Accent
	fire.SecondaryColor = Color3.fromRGB(255, 200, 80)
	fire.Heat = 8
	fire.Size = 5
	fire.Parent = coals
	local l = Mk.Util.light(first :: BasePart, T.Accent, 18, 1.6)
	l.Name = "Glow"
	return finish(m, b, "fire", opts)
end

function Elemental.lightning(opts: Opts?): Model
	local T = TE.Lightning
	local m, b = base("Lightning", T.Accent)
	local post = vcyl(m, "Post", 14, 1.6, Vector3.new(0, 8, 0), T.Body, M.Metal)
	for k = 0, 3 do
		vcyl(m, "Coil", 0.8, 5 - k * 0.7, Vector3.new(0, 3.5 + k * 3, 0), if k % 2 == 0 then C.Forge else T.Body, M.Metal)
	end
	local top = Mk.ball(m, "Orb", 3.4, CFrame.new(0, 16.4, 0), T.Accent, M.Neon, false)
	top.CastShadow = false
	local l = Mk.Util.light(top, T.Accent, 20, 1.8)
	l.Name = "Glow"
	for i, p in { Vector3.new(0, 16.4, 0), Vector3.new(-4.2, FEED_Y + 0.5, -4.2) } do
		local a = Instance.new("Attachment")
		a.Name = if i == 1 then "ZapA" else "ZapB"
		a.Position = post.CFrame:PointToObjectSpace(p)
		a.Parent = post
	end
	return finish(m, b, "lightning", opts)
end

function Elemental.void(opts: Opts?): Model
	local T = TE.Void
	local m, b = base("Void", T.Accent)
	for _, s in { -1, 1 } do
		Mk.block(m, "Pillar", Vector3.new(1.8, 12, 1.8), CFrame.new(s * 4.4, 7, 0), T.Body, M.Rock)
		Mk.wedge(m, "Corner", Vector3.new(1.8, 2.4, 2.6), CFrame.new(s * 3.2, 11.8, 0) * CFrame.Angles(0, s * math.pi / 2, 0), T.Body, M.Rock, false)
	end
	Mk.block(m, "Lintel", Vector3.new(10.6, 1.8, 2), CFrame.new(0, 13.9, 0), T.Body, M.Rock)
	local rim = Mk.cyl(m, "Rim", 0.3, 8.4, CFrame.new(0, 7.6, 0.35) * CFrame.Angles(0, math.pi / 2, 0), T.Accent, M.Neon, false)
	rim.CastShadow = false
	local disc = Mk.cyl(m, "Disc", 0.4, 7.6, CFrame.new(0, 7.6, 0) * CFrame.Angles(0, math.pi / 2, 0), T.Disc, M.Default, false)
	local l = Mk.Util.light(disc, T.Accent, 16, 1.4)
	l.Name = "Glow"
	m:SetAttribute("Spin", T.DegPerSec)
	return finish(m, b, "void", opts)
end

local BUILD: { [string]: (Opts?) -> Model } = {
	water = Elemental.water,
	fire = Elemental.fire,
	lightning = Elemental.lightning,
	void = Elemental.void,
}

function Elemental.build(id: string, opts: Opts?): Model
	return (BUILD[id] or Elemental.water)(opts)
end

function Elemental.bay(id: string, opts: Opts?): Model
	local key = string.upper(string.sub(id, 1, 1)) .. string.sub(id, 2)
	local T = TE[key] or TE.Water
	local m = Instance.new("Model")
	m.Name = "Bay"
	local slab = Mk.block(m, "Slab", Vector3.new(12, 0.4, 11), CFrame.new(0, 0.2, 0), C.MarbleAlt, M.Marble)
	Mk.block(m, "Trim", Vector3.new(12.4, 0.2, 11.4), CFrame.new(0, 0.1, 0), C.Gold, M.Default)
	local plate = Mk.block(m, "Plate", Vector3.new(9, 2, 0.4), CFrame.new(0, 2.2, 5.3), C.Board, M.Default)
	local info = Content.Elementals and Content.Elementals[id]
	local name = if type(info) == "table" and type(info.Name) == "string" then string.upper(info.Name) else T.Name
	Mk.surface(plate, Enum.NormalId.Front, { name }, { T.Accent })
	m:SetAttribute("Element", id)
	Mk.pivotAt(m, slab, CFrame.new())
	return Mk.finish(m, slab, opts)
end

return Elemental
