--!strict
--[[
	store/scene.luau: the showcase scene for review and store renders (owner: environment-artist).
	Run by render_map.py --setup after World.Build(). It ships nothing: it only runs inside the render job.
	Ghosts, orbs and avatars are client-rendered in the game, so this places posed copies in workspace.Showcase
	(style.md "What store/scene.luau builds"). Highlights don't render, so ghost bodies are capped at 0.25 transparency.
	Plain Luau in a server context; every group is pcall-guarded so one missing builder never blanks the render.

	Shots (world coordinates; see the render command in the environment-artist report):
		hero (HeroCamera, set here) = Thumb 1, plus thumb2, thumb3, icon, gallery, world (the World.Build hero)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared", 10) :: Instance
local Theme = require(Shared:WaitForChild("Theme", 10) :: ModuleScript) :: any
local Layout = require(Shared:WaitForChild("Layout", 10) :: ModuleScript) :: any
local modelsModule = Shared:FindFirstChild("Models")
local Models: any = nil
if modelsModule then
	local okModels, result = pcall(require, modelsModule)
	if okModels then
		Models = result
	end
end
local C = Theme.Colors

local old = workspace:FindFirstChild("Showcase")
if old then
	old:Destroy()
end
local show = Instance.new("Folder")
show.Name = "Showcase"
show.Parent = workspace

local errors: { string } = {}

local function part(parent: Instance, props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	for k, v in props do
		if k == "Shape" then
			p.Shape = (Enum.PartType :: any)[v]
		else
			(p :: any)[k] = v
		end
	end
	p.Parent = parent
	return p
end

local function build(name: string, ...: any): Model?
	if not Models or type(Models[name]) ~= "function" then
		table.insert(errors, "missing Models." .. name)
		return nil
	end
	local ok, m = pcall(Models[name], ...)
	if ok and typeof(m) == "Instance" and m:IsA("Model") then
		return m
	end
	table.insert(errors, "Models." .. name .. ": " .. tostring(m))
	return nil
end

-- a plain glass orb with a little kid inside (used only if Models.DemoOrb is missing)
local function fallbackOrb(): Model
	local m = Instance.new("Model")
	m.Name = "DemoOrb"
	local shell = part(m, {
		Name = "Shell",
		Shape = "Ball",
		Size = Vector3.one * 8,
		Color = Color3.fromRGB(225, 242, 255),
		Material = Enum.Material.Glass,
		Transparency = 0.55,
	})
	local K = Theme.Mannequin.Kid
	part(m, { Name = "Head", Size = Vector3.one * 1.8, CFrame = CFrame.new(0, 1.2, 0), Color = K.Skin })
	part(m, { Name = "Torso", Size = Vector3.new(1.8, 1.8, 1), CFrame = CFrame.new(0, -0.6, 0), Color = K.Shirt })
	part(m, { Name = "Cap", Size = Vector3.new(1.9, 0.6, 1.9), CFrame = CFrame.new(0, 2.3, 0), Color = K.Cap })
	part(m, { Name = "Sheen", Shape = "Ball", Size = Vector3.one * 1.8, CFrame = CFrame.new(-2, 2, -2.2), Color = C.Moonlight, Material = Enum.Material.Neon, Transparency = 0.25 })
	m.PrimaryPart = shell
	return m
end

local function demoOrb(skin: string?): Model
	return build("DemoOrb", skin) or fallbackOrb()
end

-- Applies a ghost look and caps body transparency for the render (no Highlights headlessly).
local function ghostLook(m: Model, look: any, isCompanion: boolean?)
	if Models and type(Models.ApplyGhostLook) == "function" then
		local ok, err = pcall(Models.ApplyGhostLook, m, look, isCompanion)
		if not ok then
			table.insert(errors, "ApplyGhostLook: " .. tostring(err))
		end
	end
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency > 0.25 and d.Transparency < 0.97 then
			d.Transparency = if d.Material == Enum.Material.Neon then math.min(d.Transparency, 0.25) else 0.25
		end
	end
end

local function at(x: number, y: number, h: number, yaw: number?): CFrame
	return Layout.toWorldCFrame(x, y, h, yaw or 0)
end

-- dinos face local -Z (table +y); yaw 180 turns them to face down-table, at the camera
local FACE_CAMERA = 180

local function group(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if not ok then
		table.insert(errors, name .. ": " .. tostring(err))
	end
end

local tableModel = workspace:FindFirstChild("World") and workspace.World:FindFirstChild("Table")

---------------------------------------------------------------------------------------------------------------------
-- Launch (Thumb 1, hero): the left flipper up, the orb flying off its tip, the Rex bursting out of the fog
---------------------------------------------------------------------------------------------------------------------
group("Launch", function()
	local g = Instance.new("Model")
	g.Name = "Launch"
	g.Parent = show
	local F = Layout.Default.flippers.L
	local fl = tableModel and tableModel:FindFirstChild("FlipperL")
	if fl and fl:IsA("Model") then
		fl:PivotTo(Layout.toWorldCFrame(F.px, F.py, 0, F.upDeg))
	end
	local orb = demoOrb()
	orb:PivotTo(at(-6, 66, 10) * CFrame.Angles(0, math.rad(200), 0))
	orb.Parent = g
	-- a motion streak back along the arc to the flipper tip
	local tip = Vector3.new(-9, 59.8, 4)
	for i, tr in { 0.5, 0.65, 0.8 } do
		local t = i / 4
		local p = Vector3.new(-6, 66, 10):Lerp(tip, t)
		local q = Vector3.new(-6, 66, 10):Lerp(tip, t + 0.2)
		local a, b = Layout.toWorld(p.X, p.Y, p.Z), Layout.toWorld(q.X, q.Y, q.Z)
		part(g, {
			Name = "Streak",
			Size = Vector3.new(4.5 - i, 4.5 - i, (b - a).Magnitude + 1),
			CFrame = CFrame.lookAt((a + b) / 2, b),
			Color = C.Moonlight,
			Material = Enum.Material.Neon,
			Transparency = tr,
			CastShadow = false,
		})
	end
	local rex = build("GhostRex")
	if rex then
		ghostLook(rex, Theme.Rex)
		if type(Models.SetJaw) == "function" then
			pcall(Models.SetJaw, rex, 1)
		end
		rex:ScaleTo(rex:GetScale() * 1.4)
		rex:PivotTo(at(-5, 125, 0, FACE_CAMERA + 10))
		rex.Parent = g
	end
	-- the fog bank the Rex bursts out of (Balls: they render round from every camera)
	local fog = { { -16, 118, 4, 14, 0.72 }, { 6, 116, 3, 13, 0.75 }, { -6, 108, 2, 11, 0.8 }, { 14, 128, 4, 12, 0.78 }, { -22, 130, 5, 10, 0.8 } }
	for i, spec in fog do
		part(g, {
			Name = "Fog" .. i,
			Shape = "Ball",
			Size = Vector3.one * spec[4],
			CFrame = at(spec[1], spec[2], spec[3]),
			Color = C.Mist,
			Transparency = spec[5],
			CastShadow = false,
		})
	end
end)

---------------------------------------------------------------------------------------------------------------------
-- Mythic (Thumb 2): a revealed Shadow Raptor, its burst, the trail of prints leading to it
---------------------------------------------------------------------------------------------------------------------
group("Mythic", function()
	local g = Instance.new("Model")
	g.Name = "Mythic"
	g.Parent = show
	local centre = Vector3.new(20, 165, 0)
	local raptor = build("GhostRaptor")
	if raptor then
		ghostLook(raptor, Theme.Tiers.Shadow)
		raptor:ScaleTo(raptor:GetScale() * 1.5)
		raptor:PivotTo(at(centre.X, centre.Y, 0, FACE_CAMERA + 30))
		raptor.Parent = g
	end
	local rng = Random.new(7)
	for i = 1, 16 do
		local ang = i / 16 * 2 * math.pi + rng:NextNumber(-0.2, 0.2)
		local r = rng:NextNumber(6, 14)
		local pos = at(centre.X + math.cos(ang) * r, centre.Y + math.sin(ang) * r, rng:NextNumber(3, 14))
		if i % 2 == 0 then
			part(g, {
				Name = "Ink",
				Size = Vector3.new(1.6, 1.6, 1.6) * rng:NextNumber(0.7, 1.3),
				CFrame = pos * CFrame.Angles(rng:NextNumber(0, 3), rng:NextNumber(0, 3), 0),
				Color = Color3.fromRGB(20, 0, 35),
				CastShadow = false,
			})
		else
			part(g, {
				Name = "Spark",
				Shape = "Ball",
				Size = Vector3.one * rng:NextNumber(1, 1.8),
				CFrame = pos,
				Color = Color3.fromRGB(235, 140, 255),
				Material = Enum.Material.Neon,
				CastShadow = false,
			})
		end
	end
	-- 6 footprints from (-20, 120) toward the raptor: 3 plain, then 3 warm
	local from = Vector2.new(-20, 120)
	local to = Vector2.new(centre.X, centre.Y)
	local dir = (to - from).Unit
	local yaw = math.deg(math.atan2(dir.Y, dir.X))
	for i = 1, 6 do
		local p = from:Lerp(to, (i - 1) / 7)
		local side = if i % 2 == 0 then 1.6 else -1.6
		local q = p + Vector2.new(-dir.Y, dir.X) * side
		local fp = build("Footprint")
		local col = if i <= 3 then Theme.Footprint.Plain else Theme.Footprint.Warm
		if fp then
			for _, d in fp:GetDescendants() do
				if d:IsA("BasePart") then
					d.Color = col
					d.Transparency = 0.1
				end
			end
			-- the print's toes point along local -Z; yaw so they point toward the raptor
			fp:PivotTo(at(q.X, q.Y, 0.06, yaw - 90))
			fp.Parent = g
		else
			part(g, {
				Name = "Footprint",
				Size = Vector3.new(4.2, 0.15, 4.6),
				CFrame = at(q.X, q.Y, 0.08, yaw - 90),
				Color = col,
				Material = Enum.Material.Neon,
				CastShadow = false,
			})
		end
	end
	local orb = demoOrb("orb_swampglass")
	orb:PivotTo(at(-12, 140, 4) * CFrame.Angles(0, math.rad(150), 0))
	orb.Parent = g
end)

---------------------------------------------------------------------------------------------------------------------
-- Crown (Thumb 3): crowned champions on the Podium; a GIANT orb slams the crowned orb at the lanes
---------------------------------------------------------------------------------------------------------------------
group("Crown", function()
	local g = Instance.new("Model")
	g.Name = "Crown"
	g.Parent = show
	local anchors = workspace:FindFirstChild("World") and workspace.World:FindFirstChild("Anchors")
	local shirts = Theme.Mannequin.StoreShirts
	local kidShirt = Theme.Mannequin.Kid.Shirt
	for i = 1, 3 do
		local spot = anchors and anchors:FindFirstChild("PodiumSpot" .. i)
		if spot and spot:IsA("BasePart") then
			local man = build("Mannequin", "Cheer", "Kid")
			if man then
				for _, d in man:GetDescendants() do
					if d:IsA("BasePart") and d.Color == kidShirt and d.Name ~= "Brim" then
						d.Color = shirts[i]
					end
				end
				man:ScaleTo(man:GetScale() * 3)
				-- face the table (mannequins face local -Z) and stand the feet on the spot
				man:PivotTo(CFrame.new(spot.Position) * CFrame.lookAt(Vector3.zero, spot.CFrame.LookVector))
				local b2, s2 = man:GetBoundingBox()
				man:PivotTo(man:GetPivot() + Vector3.new(0, spot.Position.Y - (b2.Position.Y - s2.Y / 2), 0))
				man.Parent = g
				-- a crown sized for the 3x head (the band is 4.8 across at scale 1; the 3x head is 5.4)
				local head = man:FindFirstChild("Head", true)
				local crown = build("Crown", 1.2)
				if crown and head and head:IsA("BasePart") then
					local cb, cs = crown:GetBoundingBox()
					local headTop = head.Position + Vector3.new(0, head.Size.Y / 2 + 1.2, 0)
					crown:PivotTo(CFrame.new(headTop + Vector3.new(0, cs.Y / 2, 0)) * cb:ToObjectSpace(crown:GetPivot()))
					crown.Parent = g
				end
			end
		end
	end
	-- the crowned orb just above the lanes (style.md says (0, 280), but the x 0 lane guide stands there) and the GIANT orb slamming it
	local crowned = demoOrb("orb_lavalamp")
	crowned:PivotTo(at(26, 308, 4) * CFrame.Angles(0, math.rad(200), 0))
	crowned.Parent = g
	local crown = build("Crown", 1)
	if crown then
		crown:PivotTo(at(26, 308, 8.6))
		crown.Parent = g
	end
	local giant = demoOrb("orb_meteor")
	giant:ScaleTo(giant:GetScale() * 3)
	giant:PivotTo(at(12, 302, 12) * CFrame.Angles(0, math.rad(160), 0))
	giant.Parent = g
	part(g, {
		Name = "GiantHalo",
		Shape = "Ball",
		Size = Vector3.one * 28,
		CFrame = at(12, 302, 12),
		Color = C.Grow,
		Material = Enum.Material.Neon,
		Transparency = 0.8,
		CastShadow = false,
	})
	part(g, {
		Name = "Pillar",
		Size = Vector3.new(4, 120, 4),
		CFrame = CFrame.new(Layout.toWorld(26, 308, 4) + Vector3.new(0, 64, 0)),
		Color = C.Pillar,
		Material = Enum.Material.Neon,
		Transparency = 0.4,
		CastShadow = false,
	})
	-- impact shards at the contact point
	local contact = Vector3.new(21.5, 306.5, 6.3)
	local rng = Random.new(3)
	for i = 1, 8 do
		local a = i / 8 * 2 * math.pi
		local p = Layout.toWorld(contact.X, contact.Y, contact.Z) + Vector3.new(math.cos(a) * 4, math.sin(a) * 4 + 1, rng:NextNumber(-2, 2))
		part(g, {
			Name = "Shard",
			Size = Vector3.new(0.6, 0.6, 3.2),
			CFrame = CFrame.lookAt(p, p + Vector3.new(math.cos(a), math.sin(a), 0)),
			Color = C.White,
			Material = Enum.Material.Neon,
			CastShadow = false,
		})
	end
end)

---------------------------------------------------------------------------------------------------------------------
-- Icon: the face in the orb, inside the Rex's open jaws, at table (0, -330, h 40): behind the first far-valley ring,
-- so no other shot sees it (style.md's (0, -200) shows up behind the gallery)
---------------------------------------------------------------------------------------------------------------------
group("Icon", function()
	local g = Instance.new("Model")
	g.Name = "Icon"
	g.Parent = show
	local orb = demoOrb()
	orb:PivotTo(at(0, -330, 40) * CFrame.Angles(0, math.rad(180), 0))
	orb.Parent = g
	local rex = build("GhostRex")
	if rex then
		ghostLook(rex, Theme.Rex)
		if type(Models.SetJaw) == "function" then
			pcall(Models.SetJaw, rex, 1)
		end
		rex:PivotTo(at(0, -321, 0, FACE_CAMERA))
		rex.Parent = g
		-- frame the orb between the jaws: upper teeth above it, lower teeth below it
		local function centreOf(prefix: string): Vector3?
			local sum, n = Vector3.zero, 0
			for _, d in rex:GetDescendants() do
				if d:IsA("BasePart") and string.sub(d.Name, 1, #prefix) == prefix then
					sum += d.Position
					n += 1
				end
			end
			return if n > 0 then sum / n else nil
		end
		local top, bottom = centreOf("TeethTop"), centreOf("TeethBottom")
		if top and bottom then
			local gap = (top - bottom).Magnitude
			local s = math.clamp(11 / math.max(gap, 0.5), 1, 4.5)
			rex:ScaleTo(rex:GetScale() * s)
			top, bottom = centreOf("TeethTop"), centreOf("TeethBottom")
			if top and bottom then
				local orbCentre = Layout.toWorld(0, -330, 40)
				-- the mouth centre goes 5 studs behind the orb centre, so the teeth frame the orb from behind
				local mouth = (top + bottom) / 2
				local back = Layout.tableCFrame():VectorToWorldSpace(Vector3.new(0, 0, -5))
				rex:PivotTo(rex:GetPivot() + (orbCentre + back - mouth))
			end
		end
	end
	part(g, {
		Name = "Backdrop",
		Size = Vector3.new(90, 70, 2),
		CFrame = at(0, -298, 40),
		Color = C.MossDeep,
	})
end)

---------------------------------------------------------------------------------------------------------------------
-- Gallery (review only): every ghost in every tier, the Rex and Echo, companions, all 14 orb skins, the Statue
---------------------------------------------------------------------------------------------------------------------
group("Gallery", function()
	local g = Instance.new("Model")
	g.Name = "Gallery"
	g.Parent = show
	-- bleachers, so every row reads from the review camera: orbs in front, then raptors, trikes, the Rex row
	local steps = { { -94, -108, 0 }, { -108, -126, 3 }, { -126, -146, 7 }, { -146, -170, 11 } }
	for i, st in steps do
		part(g, {
			Name = "Step" .. i,
			Size = Vector3.new(150, st[3] + 1, st[1] - st[2]),
			CFrame = at(0, (st[1] + st[2]) / 2, (st[3] - 1) / 2),
			Color = if i % 2 == 0 then C.MossDeep else C.Moss,
		})
	end
	local order = Theme.TierOrder or { "Fog", "Moss", "Bone", "Moon", "Ember", "Golden", "Shadow" }
	for _, spec in { { "GhostRaptor", -117, 3 }, { "GhostTrike", -136, 7 } } do
		for i, tierId in order do
			local m = build(spec[1] :: string)
			if m then
				ghostLook(m, Theme.Tiers[tierId])
				m:PivotTo(at(51 - (i - 1) * 17, spec[2] :: number, spec[3] :: number, 0))
				m.Name = tostring(spec[1]) .. "_" .. tierId
				m.Parent = g
			end
		end
	end
	for i, spec in { { Theme.Rex, -22 }, { Theme.RexEcho, 22 } } do
		local rex = build("GhostRex")
		if rex then
			ghostLook(rex, spec[1])
			rex:PivotTo(at(-(spec[2] :: number), -158, 11, 0))
			rex.Name = if i == 1 then "Rex" else "RexEcho"
			rex.Parent = g
		end
	end
	local k = 0
	for _, species in { "CompanionRaptor", "CompanionTrike" } do
		for _, tierId in { "Bone", "Golden" } do
			local m = build(species)
			if m then
				ghostLook(m, Theme.Tiers[tierId], true)
				local x = ({ -56, -48, 48, 56 })[k + 1]
				m:ScaleTo(m:GetScale() * 1.5)
				m:PivotTo(at(-x, -156, 11, 0))
				m.Parent = g
			end
			k += 1
		end
	end
	local skins = {}
	for id in Theme.OrbSkins do
		table.insert(skins, id)
	end
	table.sort(skins)
	for i, id in skins do
		local orb = build("Orb", 4)
		if orb then
			if type(Models.ApplyOrbSkin) == "function" then
				pcall(Models.ApplyOrbSkin, orb, id)
			end
			orb:PivotTo(at(52 - (i - 1) * 8, -101, 4))
			orb.Name = id
			orb.Parent = g
		end
	end
	local statue = build("Mannequin", "Cheer", "Statue")
	if statue then
		statue:ScaleTo(statue:GetScale() * 1.5)
		statue:PivotTo(at(0, -160, 11, 0))
		local b, sz = statue:GetBoundingBox()
		local _, _, hb = Layout.toTable(b.Position - Vector3.new(0, sz.Y / 2, 0))
		statue:PivotTo(statue:GetPivot() + Layout.tableCFrame():VectorToWorldSpace(Vector3.new(0, 11 - hb, 0)))
		statue.Parent = g
	end
end)

-- Thumb 1 is the hero shot for the store
local world = workspace:FindFirstChild("World")
if world then
	world:SetAttribute("HeroCamera", CFrame.lookAt(Layout.toWorld(30, 5, 26), Layout.toWorld(-8, 95, 8)))
end
for _, d in show:GetDescendants() do
	if d:IsA("BasePart") then
		d.Anchored = true
	end
end
if #errors > 0 then
	show:SetAttribute("Errors", table.concat(errors, " | "))
	error(table.concat(errors, " | "))
end
