--!strict
-- Hunt/Ghosts: revealed (and lantern-lit) ghost models, the world reveal burst, and the own ball's reveal and catch
-- detection (design/contract.md 4.4, GDD 10.4-10.5). Unrevealed ghosts render nothing (only their prints).
local Ghosts = {}

local ctx: any = nil
local Config: any = nil
local F: any = nil

type View = { model: Model, species: number, tier: number, look: string, lantern: boolean, fadeStart: number?, bornAt: number }
local views: { [number]: View } = {}
local pool: { [string]: { Model } } = { Raptor = {}, Trike = {} }
local requested: { [number]: boolean } = {}
local catchAt: { [number]: number } = {}
local folder: Folder? = nil
local fxFolder: Folder? = nil
local HIGHLIGHT_CAP = 24
local BOB_AMP = 0.6
local BOB_HZ = 1.4

local function themeTier(tier: number): any
	local T = ctx.Theme
	return T and T.TiersByIndex and T.TiersByIndex[tier] or nil
end

local function newModel(species: string): Model
	local m = ctx.models(if species == "Trike" then "GhostTrike" else "GhostRaptor")
	if typeof(m) == "Instance" and m:IsA("Model") then
		ctx.prep(m)
		return m
	end
	local body = Config.Species[species] and Config.Species[species].bodyRadius or 5
	return ctx.fallbackModel("Ghost" .. species, Vector3.new(body * 1.6, body * 1.4, body * 2), Color3.fromRGB(200, 230, 220), 0.5)
end

local function acquire(species: string): Model
	local list = pool[species]
	local m = list and table.remove(list)
	if m then
		return m
	end
	return newModel(species)
end

local function release(v: View, speciesName: string)
	local m = v.model
	m.Parent = nil
	ctx.setLocalTransparency(m, 0)
	local list = pool[speciesName]
	if list and #list < 16 then
		table.insert(list, m)
	else
		m:Destroy()
	end
end

local function applyLook(v: View, tier: number, lantern: boolean)
	local key = tostring(tier) .. (if lantern then "L" else "")
	if v.look == key then
		return
	end
	v.look = key
	local look = themeTier(tier)
	if look then
		pcall(ctx.modelFn("ApplyGhostLook") or function() end, v.model, look)
		if lantern and ctx.Theme and ctx.Theme.Lantern then
			pcall(ctx.modelFn("ApplyGhostLook") or function() end, v.model, ctx.Theme.Lantern)
		end
	end
end

---------------------------------------------------------------------------------------------------------------------
-- World bursts (everyone sees them; the lite witness gets half the particles)
---------------------------------------------------------------------------------------------------------------------
local function burstAt(pos: Vector3, tier: number, witness: string)
	local look = themeTier(tier)
	local b = look and look.Burst
	local count = (b and b.Count) or (Config.Reveal[tier] and Config.Reveal[tier].particles) or 20
	local radius = (b and b.Radius) or (Config.Reveal[tier] and Config.Reveal[tier].radius) or 8
	if witness == "lite" then
		count = math.floor(count / 2)
	elseif witness == "none" then
		count = math.floor(count / 3)
	end
	local primary: Color3 = (b and b.Primary) or Color3.fromRGB(220, 240, 255)
	local secondary: Color3 = (b and b.Secondary) or Color3.new(1, 1, 1)
	local p = Instance.new("Part")
	p.Name = "Burst"
	p.Size = Vector3.new(1, 1, 1)
	p.Transparency = 1
	p.CFrame = CFrame.new(pos)
	ctx.prep(p)
	p.Parent = fxFolder
	local e = Instance.new("ParticleEmitter")
	e.Color = ColorSequence.new(primary, secondary)
	e.LightEmission = if b and b.Ink then 0 else 1
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 0) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(0.4, 0.8)
	e.Speed = NumberRange.new(radius * 1.2, radius * 2)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Rate = 0
	e.Parent = p
	e:Emit(count)
	if b and b.Confetti then
		local c = e:Clone()
		local colors = ctx.Theme and ctx.Theme.Fx and ctx.Theme.Fx.Confetti
		if colors and #colors >= 2 then
			c.Color = ColorSequence.new(colors[1], colors[2])
		end
		c.LightEmission = 0.3
		c.Lifetime = NumberRange.new(1, 1.6)
		c.Acceleration = Vector3.new(0, -25, 0)
		c.Parent = p
		c:Emit(math.floor(count / 2))
	end
	if b == nil or b.Ring then
		local ring = Instance.new("Part")
		ring.Name = "Ring"
		ring.Shape = Enum.PartType.Cylinder
		ring.Material = Enum.Material.Neon
		ring.Color = primary
		ring.Transparency = 0.2
		ring.Size = Vector3.new(0.2, 2, 2)
		local L = ctx.Layout
		local up = if L and L.tableCFrame then L.tableCFrame().UpVector else Vector3.yAxis
		ring.CFrame = CFrame.lookAt(pos, pos + up) * CFrame.Angles(0, math.pi / 2, 0)
		ctx.prep(ring)
		ring.Parent = p
		local t0 = os.clock()
		task.spawn(function()
			while os.clock() - t0 < 0.3 and ring.Parent do
				local u = (os.clock() - t0) / 0.3
				ring.Size = Vector3.new(0.2, 2 + radius * 2 * u, 2 + radius * 2 * u)
				ring.Transparency = 0.2 + 0.8 * u
				task.wait()
			end
			ring:Destroy()
		end)
	end
	task.delay(2, function()
		p:Destroy()
	end)
end
Ghosts.burstAt = burstAt

local function shimmer(pos: Vector3)
	local s = ctx.Theme and ctx.Theme.RevealShimmer
	local p = Instance.new("Part")
	p.Size = Vector3.new(1, 1, 1)
	p.Transparency = 1
	p.CFrame = CFrame.new(pos)
	ctx.prep(p)
	p.Parent = fxFolder
	local e = Instance.new("ParticleEmitter")
	e.Color = ColorSequence.new((s and s.Color) or Color3.fromRGB(220, 235, 255))
	e.LightEmission = 1
	e.Size = NumberSequence.new(0.6, 0)
	e.Lifetime = NumberRange.new(0.15, 0.3)
	e.Speed = NumberRange.new(4, 8)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Rate = 0
	e.Parent = p
	e:Emit((s and s.Count) or 10)
	task.delay(1, function()
		p:Destroy()
	end)
end

---------------------------------------------------------------------------------------------------------------------
-- Rendering
---------------------------------------------------------------------------------------------------------------------
local function visibleTier(e: any, lantern: boolean): (boolean, boolean)
	if ctx.has(e, F.Rex) then
		return false, false
	end
	local revealed = ctx.has(e, F.Revealed)
	if revealed then
		return true, false
	end
	if lantern and e.tier > 0 then
		return true, true
	end
	return false, false
end

local function render(now: number)
	local lantern = ctx.serverNow() < ctx.lanternUntil
	local seen: { [number]: boolean } = {}
	local ball = ctx.ball()
	local list = {}
	for id, e in ctx.entities do
		local show, lit = visibleTier(e, lantern)
		if show and e.species > 0 and e.tier > 0 then
			seen[id] = true
			local speciesName = ctx.speciesName(e.species) or "Raptor"
			local v = views[id]
			if not v then
				local m = acquire(speciesName)
				v = { model = m, species = e.species, tier = 0, look = "", lantern = false, fadeStart = nil, bornAt = now }
				views[id] = v
				m.Parent = folder
			end
			local view = v :: View
			applyLook(view, e.tier, lit)
			view.tier = e.tier
			if ctx.has(e, F.Fading) and not view.fadeStart then
				view.fadeStart = now
			end
			local bob = math.sin((now - view.bornAt) * math.pi * 2 * BOB_HZ) * BOB_AMP
			if ctx.has(e, F.Frozen) then
				bob = math.sin(now * 60) * 0.15 -- the shriek shiver
			end
			view.model:PivotTo(ctx.dinoCFrame(e.x, e.y, 1 + bob, e.heading))
			if view.fadeStart then
				local u = math.clamp((now - view.fadeStart) / Config.Ghost.FadeTime, 0, 1)
				ctx.setLocalTransparency(view.model, u)
			end
			if ball then
				table.insert(list, { v = view, d = (e.x - ball.x) ^ 2 + (e.y - ball.y) ^ 2 })
			else
				table.insert(list, { v = view, d = 0 })
			end
		end
	end
	for id, v in views do
		if not seen[id] then
			views[id] = nil
			release(v, ctx.speciesName(v.species) or "Raptor")
		end
	end
	-- The Highlight budget: the 24 nearest revealed ghosts keep theirs.
	table.sort(list, function(a, b)
		return a.d < b.d
	end)
	local setHl = ctx.modelFn("SetGhostHighlight")
	if setHl then
		for i, item in list do
			pcall(setHl, item.v.model, i <= HIGHLIGHT_CAP)
		end
	end
end

---------------------------------------------------------------------------------------------------------------------
-- Detection (own ball only, distances from the ball's surface)
---------------------------------------------------------------------------------------------------------------------
local function detect(now: number)
	local ball = ctx.liveBall()
	if not ball then
		return
	end
	local r = ctx.radius()
	local G = Config.Ghost
	for id, e in ctx.entities do
		if ctx.has(e, F.Rex) or ctx.has(e, F.Fading) then
			continue
		end
		local dx, dy = e.nx - ball.x, e.ny - ball.y
		local dist = math.sqrt(dx * dx + dy * dy)
		if not ctx.has(e, F.Revealed) then
			if not requested[id] and dist - r <= G.RevealRange then
				requested[id] = true
				ctx.fire("RevealAnticipation", { id = id })
				shimmer(ctx.toWorld(e.x, e.y, 3))
				ctx.play("RevealRequest", id, ball.x, ball.y, ctx.serverNow())
			end
		elseif e.species > 0 then
			local name = ctx.speciesName(e.species)
			local body = name and Config.Species[name] and Config.Species[name].bodyRadius or 5
			if dist <= r + body and now - (catchAt[id] or -10) > 0.35 then
				catchAt[id] = now
				ctx.play("GhostCatch", id, ball.x, ball.y, ctx.serverNow())
			end
		end
	end
end

---------------------------------------------------------------------------------------------------------------------
-- rev 4 (gdd 26.7): beacons. An unrevealed ghost of tier >= Ghost.BeaconMinTier carries a tier-coloured Beam pillar,
-- 40 studs tall, Width0 3 -> Width1 0.5, LightEmission 1, Transparency 0.4, until it's revealed or gone.
---------------------------------------------------------------------------------------------------------------------
type Beacon = { part: BasePart, a0: Attachment, a1: Attachment, beam: Beam, tier: number }
local beacons: { [number]: Beacon } = {}

local function newBeacon(tier: number): Beacon
	local part = Instance.new("Part")
	part.Name = "GhostBeacon"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Size = Vector3.new(0.2, 0.2, 0.2)
	local a0 = Instance.new("Attachment")
	a0.Parent = part
	local a1 = Instance.new("Attachment")
	a1.Parent = part
	local beam = Instance.new("Beam")
	beam.Attachment0 = a0
	beam.Attachment1 = a1
	beam.Width0 = 3
	beam.Width1 = 0.5
	beam.LightEmission = 1
	beam.Transparency = NumberSequence.new(0.4)
	beam.FaceCamera = true
	beam.Segments = 1
	local look = themeTier(tier)
	beam.Color = ColorSequence.new(if look then look.HighlightOutline else Color3.fromRGB(255, 220, 120))
	beam.Parent = part
	part.Parent = fxFolder
	return { part = part, a0 = a0, a1 = a1, beam = beam, tier = tier }
end

local function stepBeacons()
	local minTier = Config.Ghost.BeaconMinTier or 5
	local seen: { [number]: boolean } = {}
	for id, e in ctx.entities do
		if not ctx.has(e, F.Rex) and not ctx.has(e, F.Revealed) and type(e.tier) == "number" and e.tier >= minTier then
			seen[id] = true
			local b = beacons[id]
			if b and b.tier ~= e.tier then
				b.part:Destroy()
				b = nil
			end
			if not b then
				b = newBeacon(e.tier)
				beacons[id] = b
			end
			local bb = b :: Beacon
			local base = ctx.toWorld(e.x, e.y, 1)
			bb.part.CFrame = CFrame.new(base)
			bb.a0.WorldPosition = base
			bb.a1.WorldPosition = ctx.toWorld(e.x, e.y, 41)
		end
	end
	for id, b in beacons do
		if not seen[id] then
			b.part:Destroy()
			beacons[id] = nil
		end
	end
end

function Ghosts.Step(_dt: number)
	stepBeacons()
	local now = os.clock()
	render(now)
	detect(now)
end

function Ghosts.Start(c: any)
	ctx = c
	Config = c.Config
	F = c.Flag
	folder = c.fxFolder("Ghosts")
	fxFolder = c.fxFolder("Fx")
	c.on("GhostReveal", function(p)
		if p.private == true and p.tutorial == true then
			return -- the tutorial's own juice
		end
		local tier = if type(p.tier) == "number" then math.clamp(math.floor(p.tier), 1, 7) else 1
		if type(p.x) == "number" and type(p.y) == "number" then
			burstAt(c.toWorld(p.x, p.y, 3), tier, if type(p.witness) == "string" then p.witness else "none")
		end
		local e = type(p.id) == "number" and c.entities[p.id]
		if e then
			e.tier = tier
			local code = table.find(Config.SpeciesOrder, p.species)
			if code then
				e.species = code
			end
			e.flags = bit32.bor(e.flags, F.Revealed, F.Frozen)
		end
	end)
	c.on("GhostGone", function(p)
		if type(p.id) == "number" then
			requested[p.id] = nil
			catchAt[p.id] = nil
			local v = views[p.id]
			if v and p.reason == "Catch" then
				local pos = v.model:GetPivot().Position
				burstAt(pos, v.tier, "lite")
			end
		end
	end)
	c.on("GhostFade", function(p)
		if type(p.id) == "number" then
			requested[p.id] = nil -- a Lure re-hides and can be revealed again
		end
	end)
	c.on("GameStart", function()
		table.clear(requested)
		table.clear(catchAt)
	end)
end

return Ghosts
