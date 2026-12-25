--!strict
--[[
	World/Sky: sunny-afternoon lighting presets (owner: world-builder; copied from 004).
	Keeps exactly one Atmosphere "Atmosphere", ColorCorrectionEffect "ColorCorrection", BloomEffect "Bloom",
	SunRaysEffect "SunRays" and Sky "Sky" (clients tween these by name). Idempotent. Lighting.Technology (Future) is
	set in default.project.json (scripts can't set it). Also sets Terrain.Clouds from Theme.Clouds (pcall: headless-safe).

	Sky.Apply(preset: string?)   "Base" (default) sets the full Base preset; "HighSky" | "LowSky" | "Delivery" | "BigOrder" | "Home" set Base
	                             and then that preset's partial layer on top (instantly; clients tween if they want).
	Sky.Presets: { string }

	W3/W4 (world-builder 2): the sky, hawk country and the recipients, all at Layout positions.
	Sky.build(world)             never yields. Builds (part fallbacks first, so the world is complete at once):
		World.Solid.HawkCrag     (Persistent) the Crag mesh + nest at Layout.Crag.base, invisible tapered colliders
		World.Ribbons            (Persistent) one invisible anchor part per Shared/Sky.ribbons() lane ("Lane_<id>"),
		                         Beams <= 100 studs along the lane floor (y RibbonY[1] + 8), sawtooth fade = flow direction
		World.Clouds             the puffy Cloud Line: 50 seeded clouds (Atomic models) at y 172-182 along the routes,
		                         clear of towns (200), the plateau, the Scarecrow, the Crag and the ribbon lanes
		World.Washing            Layout.Washing lines (Atomic): 2 poles, a Beam rope, laundry clear of the middle 14-stud gap
		Spot_<id> + Figure       every Layout.Recipients spot gets its figure (Models.Townsfolk.place); a missing spot is
		                         created ("window", or "stand" for the boat/field, "counter" for Gus) under World.Towns.<town>
		                         or World.Folk. Window figures start hidden in the wall.
		Then, on a live server, a task loads the mesh packs (Models.Scenery.loadAll) and swaps the fallbacks for meshes
		(Sky.upgrade); attribute World.MeshLoadSeconds records the load time.
	Sky.upgrade(world)           swaps fallbacks for meshes for every pack that is ready (idempotent)
]]

local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Theme = require(Shared:WaitForChild("Theme") :: ModuleScript)

local Sky = {}

Sky.Presets = { "Base", "HighSky", "LowSky", "Delivery", "BigOrder", "Home" }

local function single(className: string, name: string): Instance
	local keep: Instance? = nil
	for _, child in Lighting:GetChildren() do
		if child.ClassName == className then
			if child.Name == name and not keep then
				keep = child
			else
				child:Destroy()
			end
		end
	end
	if keep then
		return keep
	end
	local inst = Instance.new(className)
	inst.Name = name
	inst.Parent = Lighting
	return inst
end

local function set(inst: Instance, props: { [string]: any }?)
	if not props then
		return
	end
	for key, value in props do
		pcall(function()
			(inst :: any)[key] = value
		end)
	end
end

local function layer(L: { [string]: any })
	set(Lighting, L.Lighting)
	set(single("Atmosphere", "Atmosphere"), L.Atmosphere)
	set(single("ColorCorrectionEffect", "ColorCorrection"), L.ColorCorrection)
	set(single("BloomEffect", "Bloom"), L.Bloom)
	set(single("SunRaysEffect", "SunRays"), L.SunRays)
	set(single("Sky", "Sky"), L.Sky)
end

function Sky.Apply(preset: string?)
	layer(Theme.Lighting.Base)
	if preset and preset ~= "Base" and Theme.Lighting[preset] then
		layer(Theme.Lighting[preset])
	end
	for _, child in Lighting:GetChildren() do
		if child:IsA("DepthOfFieldEffect") or child:IsA("BlurEffect") then
			child:Destroy()
		end
	end
	pcall(function()
		local terrain = workspace.Terrain
		local clouds = terrain:FindFirstChildOfClass("Clouds") or Instance.new("Clouds")
		clouds.Cover = Theme.Clouds.Cover
		clouds.Density = Theme.Clouds.Density
		clouds.Color = Theme.Clouds.Color
		clouds.Parent = terrain
	end)
end

---------------------------------------------------------------- W3/W4: the sky, hawk country, recipients
local function lazy(name: string): any
	return require(Shared:WaitForChild(name) :: ModuleScript)
end

local V = Vector3.new
local C = Theme.Colors

local function anchored(p: BasePart, collide: boolean?)
	p.Anchored = true
	p.CanCollide = collide == true
	p.CanQuery = collide == true
	p.CanTouch = false
end

local function newModel(name: string, parent: Instance, mode: Enum.ModelStreamingMode?): Model
	local m = Instance.new("Model")
	m.Name = name
	if mode then
		m.ModelStreamingMode = mode
	end
	m.Parent = parent
	return m
end

local function part(parent: Instance, name: string, shape: Enum.PartType, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = shape
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	anchored(p)
	p.Parent = parent
	return p
end

-- the Crag: colliders always, fallback slate stack until the Sky pack arrives
local CRAG_TIERS = { { 0, 60, 34 }, { 60, 120, 26 }, { 120, 175, 17 }, { 175, 222, 10 } }

local function crag(world: Model)
	local Layout = lazy("Layout")
	local solid = world:FindFirstChild("Solid") or world
	local m = newModel("HawkCrag", solid, Enum.ModelStreamingMode.Persistent)
	local base = Layout.Crag.base
	for i, t in CRAG_TIERS do
		local h = t[2] - t[1]
		local col = part(m, "Collider" .. i, Enum.PartType.Cylinder, V(h, t[3] * 2, t[3] * 2), CFrame.new(base + V(0, t[1] + h / 2, 0)) * CFrame.Angles(0, 0, math.rad(90)), C.RockDark)
		col.Transparency = 1
		anchored(col, true)
		local vis = part(m, "Fallback" .. i, Enum.PartType.Block, V(t[3] * 1.6, h, t[3] * 1.6), CFrame.new(base + V(0, t[1] + h / 2, 0)) * CFrame.Angles(0, math.rad(i * 23), 0), if i % 2 == 0 then C.Rock else C.RockDark, Enum.Material.Slate)
		vis:SetAttribute("Fallback", true)
	end
	m.PrimaryPart = m:FindFirstChild("Collider1") :: BasePart
	m:SetAttribute("Pack", "Sky")
	return m
end

local function cragUpgrade(world: Model)
	local Models = lazy("Models")
	local m = world:FindFirstChild("HawkCrag", true)
	if not m or m:GetAttribute("Mesh") or not Models.Scenery.ready("Sky") then
		return
	end
	local Layout = lazy("Layout")
	local base = CFrame.new(Layout.Crag.base)
	local rock = Models.Scenery.place("Sky", "Crag", base, { parent = m, name = "Rock" })
	local nest = Models.Scenery.place("Sky", "CragNest", base * CFrame.new(0, 221, 0), { parent = m, name = "Nest" })
	if rock and nest then
		for _, d in m:GetChildren() do
			if d:GetAttribute("Fallback") then
				d:Destroy()
			end
		end
		m:SetAttribute("Mesh", true)
	end
end

-- the tailwind ribbons: drawn from Shared/Sky.ribbons() only (contract §4.2)
local function ribbons(world: Model)
	local SkyRules = lazy("Sky")
	local Config = lazy("Config")
	local ImageIds = lazy("ImageIds")
	local m = world:FindFirstChild("Ribbons") or newModel("Ribbons", world, Enum.ModelStreamingMode.Persistent)
	local T = Theme.Sky.Tailwind
	local y = (Config.Sky.RibbonY and Config.Sky.RibbonY[1] or 200) + 8
	local tex = tonumber(ImageIds.WindChevron) or 0
	for _, lane in SkyRules.ribbons() do
		local a = V(lane.a.X, y, lane.a.Z)
		local b = V(lane.b.X, y, lane.b.Z)
		local anchor = part(m, "Lane_" .. lane.id, Enum.PartType.Block, V(1, 1, 1), CFrame.new((a + b) / 2), C.DashCyan)
		anchor.Transparency = 1
		anchor.CastShadow = false
		anchor:SetAttribute("Lane", lane.id)
		local n = math.max(1, math.ceil((b - a).Magnitude / 100))
		local prev: Attachment? = nil
		for i = 0, n do
			local at = Instance.new("Attachment")
			at.Name = "P" .. i
			at.Parent = anchor
			at.WorldPosition = a:Lerp(b, i / n)
			if prev then
				for _, ly in { { w = lane.width, c0 = T.Edge, c1 = T.Core, t0 = 0.45, t1 = 0.85 }, { w = 3, c0 = T.Core, c1 = T.Core, t0 = 0.2, t1 = 0.7 } } do
					local beam = Instance.new("Beam")
					beam.Attachment0 = prev
					beam.Attachment1 = at
					beam.FaceCamera = true
					beam.Width0 = ly.w
					beam.Width1 = ly.w
					beam.Segments = 1
					beam.LightEmission = 0.6
					beam.LightInfluence = 0.2
					beam.Color = ColorSequence.new(ly.c0, ly.c1)
					-- sawtooth: bright at each segment's start, fading toward the next = the flow direction
					beam.Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0, ly.t0),
						NumberSequenceKeypoint.new(0.7, ly.t1),
						NumberSequenceKeypoint.new(1, math.min(0.95, ly.t1 + 0.08)),
					})
					if tex > 0 then
						beam.Texture = "rbxassetid://" .. tex
						beam.TextureMode = Enum.TextureMode.Wrap
						beam.TextureLength = 10
						beam.TextureSpeed = 1.5
					end
					beam.Parent = anchor
				end
			end
			prev = at
		end
	end
	return m
end

-- the Cloud Line: seeded, along the town-to-town routes, clear of towns, landmarks and lanes
local function cloudSpots(): { CFrame }
	local Layout = lazy("Layout")
	local SkyRules = lazy("Sky")
	local rng = Random.new(18006)
	local out: { CFrame } = {}
	local order = Layout.TownOrder
	local pairs_ = {}
	for i = 1, #order do
		for j = i + 1, #order do
			table.insert(pairs_, { order[i], order[j] })
		end
	end
	local lanes = SkyRules.ribbons()
	local function clear(p: Vector3): boolean
		for id, t in Layout.Towns do
			local r = if id == "Rindleford" then 300 else 200
			if (V(p.X, 0, p.Z) - V(t.center.X, 0, t.center.Z)).Magnitude < r + 40 then
				return false
			end
		end
		for _, q in { V(0, 0, 0), Layout.Crag.base, Layout.Roost.center, Layout.Intro.hill } do
			if (V(p.X, 0, p.Z) - V(q.X, 0, q.Z)).Magnitude < 150 then
				return false
			end
		end
		for _, l in lanes do
			local rel = V(p.X - l.a.X, 0, p.Z - l.a.Z)
			local along = rel:Dot(l.dir)
			if along > -60 and along < l.len + 60 and math.abs(rel:Dot(l.right)) < 75 then
				return false
			end
		end
		return math.abs(p.X) < 1400 and math.abs(p.Z) < 1400
	end
	local tries = 0
	while #out < 50 and tries < 4000 do
		tries += 1
		local pr = pairs_[(tries - 1) % #pairs_ + 1]
		local ca, cb = Layout.Towns[pr[1]].center, Layout.Towns[pr[2]].center
		local t = rng:NextNumber(0.15, 0.85)
		local p = V(ca.X, 0, ca.Z):Lerp(V(cb.X, 0, cb.Z), t)
		local dir = (V(cb.X, 0, cb.Z) - V(ca.X, 0, ca.Z)).Unit
		local side = dir:Cross(V(0, 1, 0)) * (if rng:NextNumber() < 0.5 then -1 else 1)
		p += side * rng:NextNumber(95, 190)
		local ok = clear(p)
		for _, q in out do
			if ok and (q.Position - V(p.X, q.Position.Y, p.Z)).Magnitude < 150 then
				ok = false
			end
		end
		if ok then
			table.insert(out, CFrame.new(p.X, rng:NextNumber(172, 182), p.Z) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0))
		end
	end
	return out
end

local function clouds(world: Model)
	local f = newModel("Clouds", world)
	local rng = Random.new(42)
	for i, cf in cloudSpots() do
		local m = newModel("Cloud" .. i, f, Enum.ModelStreamingMode.Atomic)
		local s = rng:NextNumber(0.75, 1.25)
		m:SetAttribute("Variant", (i - 1) % 3 + 1)
		m:SetAttribute("Scale", s)
		for k, off in { V(0, 14, 0), V(-30, 9, 6), V(30, 8, -4) } do
			local d = (if k == 1 then 44 else 30) * s
			local b = part(m, "Puff", Enum.PartType.Ball, V(d, d, d), cf * CFrame.new(off * s), C.Cloud)
			b.CastShadow = false
			b:SetAttribute("Fallback", true)
		end
		m.WorldPivot = cf
		m.PrimaryPart = m:FindFirstChildOfClass("Part")
	end
end

local function cloudUpgrade(world: Model)
	local Models = lazy("Models")
	local f = world:FindFirstChild("Clouds")
	if not f or not Models.Scenery.ready("Sky") then
		return
	end
	for _, m in f:GetChildren() do
		if m:IsA("Model") and not m:GetAttribute("Mesh") then
			local cf = m.WorldPivot
			local s = tonumber(m:GetAttribute("Scale")) or 1
			local p = Models.Scenery.place("Sky", "Cloud" .. tostring(m:GetAttribute("Variant") or 1), cf, { parent = m, scale = s, shadow = false, name = "Cloud" })
			if p then
				for _, d in m:GetChildren() do
					if d:GetAttribute("Fallback") then
						d:Destroy()
					end
				end
				m.PrimaryPart = p
				m:SetAttribute("Mesh", true)
			end
		end
	end
end

-- washing lines (Layout.Washing): poles, a Beam rope, laundry clear of the middle gap
local LAUNDRY = { { -16, "Shirt" }, { -10.5, "Sock" }, { 10.5, "Towel" }, { 16, "Sock" } }

local function washing(world: Model)
	local Layout = lazy("Layout")
	local f = newModel("Washing", world)
	for i, w in Layout.Washing do
		local m = newModel("Washing" .. i, f, Enum.ModelStreamingMode.Atomic)
		local roof = if w.town and Theme.Towns[w.town] then Theme.Towns[w.town].Roof else C.Toast
		m:SetAttribute("Town", w.town or "")
		local ats = {}
		for k, top in { w.a, w.b } do
			local gy = Layout.groundY(top.X, top.Z)
			local h = math.max(2, top.Y - gy)
			local pole = part(m, "Pole" .. k, Enum.PartType.Cylinder, V(h + 1, 0.9, 0.9), CFrame.new(top.X, gy + (h + 1) / 2, top.Z) * CFrame.Angles(0, 0, math.rad(90)), C.Bark, Enum.Material.WoodPlanks)
			pole:SetAttribute("Fallback", true)
			pole:SetAttribute("Height", h)
			pole:SetAttribute("Dir", (V(w.b.X - w.a.X, 0, w.b.Z - w.a.Z)).Unit)
			anchored(pole, true)
			local at = Instance.new("Attachment")
			at.Name = "Rope"
			at.Parent = pole
			at.WorldPosition = top
			ats[k] = at
		end
		local rope = Instance.new("Beam")
		rope.Name = "Rope"
		rope.Attachment0 = ats[1]
		rope.Attachment1 = ats[2]
		rope.FaceCamera = true
		rope.Width0 = 0.3
		rope.Width1 = 0.3
		rope.Color = ColorSequence.new(C.Cream)
		rope.LightInfluence = 1
		rope.Parent = ats[1].Parent
		local dir = (w.b - w.a).Unit
		local mid = (w.a + w.b) / 2
		local half = (w.b - w.a).Magnitude / 2
		local frame = CFrame.lookAt(mid, mid + dir:Cross(V(0, 1, 0)))
		for j, l in LAUNDRY do
			local x = l[1] * half / 22
			local col = if j % 2 == 1 then roof else C.Cream
			local cf = CFrame.new(mid + dir * x) * frame.Rotation
			local size = if l[2] == "Shirt" then V(4.2, 4, 0.3) elseif l[2] == "Towel" then V(4, 5, 0.25) else V(1.1, 2.8, 0.4)
			local p = part(m, l[2], Enum.PartType.Block, size, cf * CFrame.new(0, -size.Y / 2 - 0.2, 0), col)
			p:SetAttribute("Fallback", true)
			p:SetAttribute("Kind", l[2])
			p:SetAttribute("Hang", cf)
		end
		m.PrimaryPart = m:FindFirstChild("Pole1") :: BasePart
	end
end

local function washingUpgrade(world: Model)
	local Models = lazy("Models")
	local f = world:FindFirstChild("Washing")
	if not f or not Models.Scenery.ready("Nature") then
		return
	end
	for _, m in f:GetChildren() do
		if m:IsA("Model") and not m:GetAttribute("Mesh") then
			for _, d in m:GetChildren() do
				if d:IsA("BasePart") and d:GetAttribute("Fallback") then
					local kind = d:GetAttribute("Kind")
					if kind then
						local hang = d:GetAttribute("Hang")
						if typeof(hang) == "CFrame" and Models.Scenery.place("Nature", kind, hang, { parent = m, color = d.Color, shadow = false }) then
							d:Destroy()
						end
					else
						-- pole: the mesh is 40 long (top at y 0); stretch it to this pole's height
						local t = Models.Scenery.template("Nature", "WashPole")
						local h = tonumber(d:GetAttribute("Height")) or 30
						if t then
							local top = (d:FindFirstChild("Rope") :: Attachment).WorldPosition
							local p = t:Clone()
							local k = (h + 0.6) / 40.6
							p.Size = V(t.Size.X, t.Size.Y * k, t.Size.Z)
							local dir = d:GetAttribute("Dir")
							local vx = if typeof(dir) == "Vector3" then dir else V(1, 0, 0)
							p.CFrame = CFrame.fromMatrix(top + V(0, t.Position.Y * k, 0), vx, V(0, 1, 0))
							p.Parent = m
							d.Transparency = 1
						end
					end
				end
			end
			m:SetAttribute("Mesh", true)
		end
	end
end

-- recipients: a figure in every spot
local SPOT_KIND = { FarmerOats = "stand", CaptainFlounder = "stand", PostmasterGus = "counter" }

local function folk(world: Model)
	local Layout = lazy("Layout")
	local Models = lazy("Models")
	local T = Models.Townsfolk
	for id, r in Layout.Recipients do
		local spot = world:FindFirstChild("Spot_" .. id, true)
		if not (spot and spot:IsA("Model")) then
			local towns = world:FindFirstChild("Towns")
			local parent = (towns and towns:FindFirstChild(r.town)) or world:FindFirstChild("Folk") or newModel("Folk", world)
			local s = T.spot(SPOT_KIND[id] or "window", if r.town == "Roost" then "Crumbsby" else r.town, { anchored = true })
			s.Name = "Spot_" .. id
			s.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
			s:PivotTo(r.spot)
			s.Parent = parent
			spot = s
		end
		T.place(spot :: Model, id)
	end
end

local function folkUpgrade(world: Model)
	local Models = lazy("Models")
	if not Models.Scenery.ready("Folk") then
		return
	end
	for _, d in world:GetDescendants() do
		if d:IsA("Model") and d.Name == "Figure" and d:GetAttribute("Source") == "fallback" then
			local spot = d.Parent
			local id = d:GetAttribute("Recipient")
			if spot and spot:IsA("Model") and type(id) == "string" then
				Models.Townsfolk.place(spot, id)
			end
		end
	end
end

-- W5: Roost Row meshes + recipient window sills/shutters (Roost pack)
local function roostUpgrade(world: Model)
	local Models = lazy("Models")
	if not Models.Scenery.ready("Roost") then
		return
	end
	local r = world:FindFirstChild("Roost")
	if r then
		Models.Roost.upgrade(r)
	end
	for _, d in world:GetDescendants() do
		if d:IsA("Model") and d:GetAttribute("Kind") == "window" and string.sub(d.Name, 1, 5) == "Spot_" then
			Models.Townsfolk.dressSpot(d)
		end
	end
end

function Sky.upgrade(world: Model)
	for _, fn in { cragUpgrade, cloudUpgrade, washingUpgrade, folkUpgrade, roostUpgrade } do
		pcall(fn, world)
	end
end

function Sky.build(world: Model)
	crag(world)
	ribbons(world)
	clouds(world)
	washing(world)
	folk(world)
	local Models = lazy("Models")
	Sky.upgrade(world) -- packs already loaded (a second Build after a reset) swap at once
	if RunService:IsServer() and RunService:IsRunning() then
		task.spawn(function()
			local ok, secs = pcall(Models.Scenery.loadAll)
			if ok then
				world:SetAttribute("MeshLoadSeconds", math.floor((secs :: number) * 100) / 100)
			end
			Sky.upgrade(world)
		end)
	end
end

return Sky
