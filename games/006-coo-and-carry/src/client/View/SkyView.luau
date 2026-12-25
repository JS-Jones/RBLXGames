--!strict
--[[
	View/SkyView: the special air, drawn on this client (decision 47; Shared/Sky is the same data the server uses).
	  Crumbs   bright golden crumbs on every low route (Sky.crumbs()); only the ones near you are drawn, from a pool
	           (MAX_CRUMBS parts). A crumb you took (GameEvent "crumb" { id, n, back } or GameSync.crumbs { taken })
	           hides until its back time. The pick-up: a gold pop ring, a click whose pitch rises with the streak, and
	           a "+1" / "+2" / "+3" ... over your bird (the streak counts up while you keep collecting).
	  Thermals a soft ThermalCream double spiral turning over each sunflower patch (Sky.thermals()), up to the
	           thermal top, with rising wisps: "lift". Thin and see-through so a hawk or a beacon always shows
	           through; drawn only within THERMAL_RANGE.
	  Lane     during a Big Order (workspace OrderTown / OrderUntil): a faint white haze curtain at Snatch.LaneOuter
	           around the order town (the approach lane, 220-450 studs, where snatching is allowed), plus ONE toast
	           (Content.BigOrder.Lane) the first time you fly into the lane in that order.
	SkyView.Start()
	SkyView.setTaken(list)     { [id]: backAt } (GameSync.crumbs.taken; string or number keys)
	SkyView.state(): { crumbs, taken, thermals, lane: boolean, laneToasted: boolean, streak }   (tests)
	PURE: SkyView.helix(base, top, radius, turns, n, phase): { Vector3 }   SkyView.inLane(pos, center): boolean
]]
local Players = (require(script.Parent.Parent.UI.Ctx) :: any).Players
local RunService = (require(script.Parent.Parent.UI.Ctx) :: any).RunService
local TweenService = game:GetService("TweenService")

local Ctx = require(script.Parent.Parent.UI.Ctx)

local SkyView = {}

local Theme = Ctx.Theme
local Config = Ctx.Config
local Content = Ctx.Content
local C = Theme.Colors

local CR = Config.Crumbs or {}
local SKY = Config.Sky or {}
local SN = Config.Snatch or {}
local MAX_CRUMBS = 90
local CRUMB_RANGE = 420
local CRUMB_SIZE = 2.2 -- big enough to read from a bird's height (Theme's 0.6 is the world prop size)
local THERMAL_RANGE = 900
local STREAK_GAP = 2.5
local LANE_IN = SN.LaneInner or 220
local LANE_OUT = SN.LaneOuter or 450
local LANE_POSTS = 36

local CRUMB_COLOR = ((Theme.Fx and Theme.Fx.Crumbs and Theme.Fx.Crumbs.Color) or C.CoinGold):Lerp(C.CoinGold, 0.55)
local THERMAL_COLOR = C.ThermalCream or Color3.fromRGB(255, 236, 180)

local SkyMod: any = nil
local folder: Folder? = nil
local taken: { [number]: number } = {}
local pool: { BasePart } = {}
local shown: { [number]: { part: BasePart, pos: Vector3, i: number } } = {}
local thermals: { { anchor: BasePart, beams: { Beam }, wisps: ParticleEmitter, on: boolean, base: Vector3 } } = {}
local lane = { model = nil :: Model?, key = "", toasted = "" }
local streak, lastPick = 0, -1e9

------------------------------------------------------------------------------------------------------------- pure
function SkyView.helix(base: Vector3, top: number, radius: number, turns: number, n: number, phase: number): { Vector3 }
	local out = {}
	local h = math.max(1, top - base.Y)
	for k = 0, n do
		local f = k / n
		local a = phase + f * turns * math.pi * 2
		-- a little narrower at the bottom: it reads as air gathering and rising
		local r = radius * (0.55 + 0.45 * f)
		table.insert(out, Vector3.new(math.cos(a) * r, f * h, math.sin(a) * r))
	end
	return out
end

function SkyView.inLane(pos: Vector3, center: Vector3): boolean
	local d = Vector3.new(pos.X - center.X, 0, pos.Z - center.Z).Magnitude
	return d >= LANE_IN and d <= LANE_OUT
end

function SkyView.setTaken(list: any)
	if type(list) ~= "table" then
		return
	end
	for k, v in list do
		local id, back = tonumber(k), tonumber(v)
		if id and back then
			taken[id] = back
		end
	end
end

function SkyView.state(): { [string]: any }
	local n, t, th = 0, 0, 0
	for _ in shown do
		n += 1
	end
	local now = Ctx.now()
	for _, b in taken do
		if b > now then
			t += 1
		end
	end
	for _, x in thermals do
		if x.on then
			th += 1
		end
	end
	return { crumbs = n, taken = t, thermals = th, lane = lane.model ~= nil, laneToasted = lane.toasted ~= "", streak = streak }
end

------------------------------------------------------------------------------------------------------------- helpers
local function part(name: string, shape: Enum.PartType, size: Vector3, color: Color3, mat: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = shape
	p.Size = size
	p.Color = color
	p.Material = mat or Enum.Material.Neon
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = folder
	return p
end

local function toast(text: string, kind: string?)
	local ok, F = pcall(function()
		return require(Ctx.Lib.Kit.UI.Feedback) :: any
	end)
	if ok and F and F.screen then
		pcall(F.toast, text, kind)
	end
end

local function myRoot(): BasePart?
	local ch = Players.LocalPlayer and Players.LocalPlayer.Character
	local r = ch and ch:FindFirstChild("HumanoidRootPart")
	return if r and r:IsA("BasePart") then r else nil
end

------------------------------------------------------------------------------------------------------------- crumbs
local function crumbPos(id: number): Vector3?
	local trails = SkyMod and SkyMod.crumbs() or {}
	local tr = trails[id // 100]
	return tr and tr.pts[id % 100]
end

local function popAt(pos: Vector3)
	local ring = part("CrumbPop", Enum.PartType.Ball, Vector3.one * CRUMB_SIZE, CRUMB_COLOR)
	ring.CFrame = CFrame.new(pos)
	local tw = TweenService:Create(ring, TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.one * CRUMB_SIZE * 3.2, Transparency = 1 })
	tw:Play()
	task.delay(0.35, function()
		ring:Destroy()
	end)
end

local streakGui: BillboardGui? = nil
local function streakPop(n: number)
	local root = myRoot()
	if not root then
		return
	end
	local g = streakGui
	if not g or not g.Parent then
		local ng = Instance.new("BillboardGui")
		ng.Name = "CooCrumbStreak"
		ng.Size = UDim2.fromOffset(110, 52)
		ng.StudsOffset = Vector3.new(0, 7, 0)
		ng.AlwaysOnTop = true
		ng.LightInfluence = 0
		ng.MaxDistance = 300
		local l = Instance.new("TextLabel")
		l.Name = "Text"
		l.BackgroundTransparency = 1
		l.Size = UDim2.fromScale(1, 1)
		l.Font = Theme.UI.Font
		l.TextScaled = true
		l.TextColor3 = C.CoinGold
		l.TextStrokeColor3 = C.Ink
		l.TextStrokeTransparency = 0
		local sc = Instance.new("UIScale")
		sc.Parent = l
		l.Parent = ng
		ng.Parent = folder
		g = ng
		streakGui = ng
	end
	local gui = g :: BillboardGui
	gui.Adornee = root
	local l = gui:FindFirstChild("Text") :: TextLabel
	l.Text = "+" .. n
	l.TextTransparency = 0
	l.TextStrokeTransparency = 0
	local sc = l:FindFirstChildOfClass("UIScale") :: UIScale
	sc.Scale = 1.45
	TweenService:Create(sc, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	local mine = n
	task.delay(STREAK_GAP, function()
		if streak == mine and l.Parent then
			TweenService:Create(l, TweenInfo.new(0.4), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		end
	end)
end

local function onCrumb(d: any)
	local id = tonumber(d.id)
	if not id then
		return
	end
	taken[id] = tonumber(d.back) or (Ctx.now() + (CR.Respawn or 90))
	local s = shown[id]
	local pos = (s and s.pos) or crumbPos(id)
	if s then
		s.part.Transparency = 1
		shown[id] = nil
		table.insert(pool, s.part)
	end
	local t = os.clock()
	streak = if t - lastPick < STREAK_GAP then streak + 1 else 1
	lastPick = t
	if pos then
		popAt(pos)
	end
	streakPop(streak)
	pcall(function()
		(require(script.Parent.AudioView) :: any).play("Crumb", { pitch = 1 + 0.06 * math.min(streak - 1, 14) })
	end)
end

local function refreshCrumbs(rootPos: Vector3, now: number)
	local trails = SkyMod.crumbs()
	local want: { [number]: Vector3 } = {}
	local r = Vector3.one * CRUMB_RANGE
	for ti, tr in trails do
		local mn, mx = tr.min - r, tr.max + r
		if rootPos.X >= mn.X and rootPos.X <= mx.X and rootPos.Z >= mn.Z and rootPos.Z <= mx.Z and rootPos.Y >= mn.Y and rootPos.Y <= mx.Y then
			for i, p in tr.pts do
				local id = ti * 100 + i
				if (taken[id] or 0) <= now and (p - rootPos).Magnitude <= CRUMB_RANGE then
					want[id] = p
				end
			end
		end
	end
	for id, s in shown do
		if not want[id] then
			s.part.Transparency = 1
			table.insert(pool, s.part)
			shown[id] = nil
		end
	end
	for id, p in want do
		if not shown[id] then
			local pt = table.remove(pool)
			if not pt then
				break
			end
			pt.Transparency = 0
			shown[id] = { part = pt, pos = p, i = id }
		end
	end
end

------------------------------------------------------------------------------------------------------------- thermals
local function buildThermal(base: Vector3)
	local top = SKY.ThermalTop or 280
	local radius = (SKY.ThermalRadius or 20) * 0.8
	local anchor = part("Thermal", Enum.PartType.Block, Vector3.new(radius * 1.6, 1, radius * 1.6), THERMAL_COLOR, Enum.Material.SmoothPlastic)
	anchor.Transparency = 1
	anchor.CFrame = CFrame.new(base + Vector3.new(0, 4, 0))
	local beams = {}
	local turns, n = 3, 30
	for strand = 0, 1 do
		local pts = SkyView.helix(base, top, radius, turns, n, strand * math.pi)
		local prev: Attachment? = nil
		for k, p in pts do
			local a = Instance.new("Attachment")
			a.Position = p
			a.Parent = anchor
			if prev then
				local b = Instance.new("Beam")
				b.Attachment0 = prev
				b.Attachment1 = a
				b.Color = ColorSequence.new(THERMAL_COLOR)
				-- fades out towards the top: the column dissolves into the sky
				local f = k / #pts
				local tr = 0.55 + 0.4 * f
				b.Transparency = if f > 0.85 then NumberSequence.new(tr, 1) else NumberSequence.new(tr)
				b.Width0 = 1.4
				b.Width1 = 1.4
				b.FaceCamera = true
				b.LightEmission = 0.6
				b.LightInfluence = 0
				b.Segments = 2
				b.Enabled = false
				b.Parent = anchor
				table.insert(beams, b)
			end
			prev = a
		end
	end
	local pe = Instance.new("ParticleEmitter")
	pe.Name = "Wisps"
	pe.Color = ColorSequence.new(THERMAL_COLOR, C.White)
	pe.LightEmission = 0.5
	pe.LightInfluence = 0
	pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(0.5, 1.8), NumberSequenceKeypoint.new(1, 0.4) })
	pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.15, 0.55), NumberSequenceKeypoint.new(1, 1) })
	pe.Speed = NumberRange.new((SKY.ThermalLift or 25) * 0.9, (SKY.ThermalLift or 25) * 1.1)
	pe.EmissionDirection = Enum.NormalId.Top
	pe.SpreadAngle = Vector2.new(6, 6)
	pe.Lifetime = NumberRange.new(math.max(2, (top - base.Y) / (SKY.ThermalLift or 25) * 0.8))
	pe.Rate = 7
	pe.RotSpeed = NumberRange.new(-40, 40)
	pe.Enabled = false
	pe.Parent = anchor
	table.insert(thermals, { anchor = anchor, beams = beams, wisps = pe, on = false, base = base })
end

local function setThermal(x: any, on: boolean)
	if x.on == on then
		return
	end
	x.on = on
	for _, b in x.beams do
		b.Enabled = on
	end
	x.wisps.Enabled = on
end

------------------------------------------------------------------------------------------------------------- the lane
local function clearLane()
	if lane.model then
		(lane.model :: Model):Destroy()
		lane.model = nil
	end
	lane.key = ""
end

local function buildLane(center: Vector3)
	clearLane()
	local m = Instance.new("Model")
	m.Name = "ApproachLane"
	local hub = Instance.new("Part")
	hub.Name = "Hub"
	hub.Anchored = true
	hub.CanCollide = false
	hub.CanQuery = false
	hub.CanTouch = false
	hub.Transparency = 1
	hub.Size = Vector3.one
	hub.CFrame = CFrame.new(center)
	hub.Parent = m
	local y0 = (SkyMod and SkyMod.groundY(center.X, center.Z) or 0) - center.Y + 10
	local y1 = (SKY.CloudLineY or 180) + 200 - center.Y
	for i = 1, LANE_POSTS do
		local a = (i / LANE_POSTS) * math.pi * 2
		local off = Vector3.new(math.cos(a) * LANE_OUT, 0, math.sin(a) * LANE_OUT)
		local a0 = Instance.new("Attachment")
		a0.Position = off + Vector3.new(0, y0, 0)
		a0.Parent = hub
		local a1 = Instance.new("Attachment")
		a1.Position = off + Vector3.new(0, y1, 0)
		a1.Parent = hub
		local b = Instance.new("Beam")
		b.Attachment0 = a0
		b.Attachment1 = a1
		b.Color = ColorSequence.new(C.White)
		-- a haze: faint in the middle, gone at both ends
		b.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.25, 0.86),
			NumberSequenceKeypoint.new(0.75, 0.86),
			NumberSequenceKeypoint.new(1, 1),
		})
		b.Width0 = 50
		b.Width1 = 50
		b.FaceCamera = true
		b.LightEmission = 0.2
		b.LightInfluence = 0
		b.Segments = 1
		b.Parent = hub
	end
	m.Parent = folder
	lane.model = m
end

local function stepLane(rootPos: Vector3?, now: number)
	local town = workspace:GetAttribute("OrderTown")
	local untilT = tonumber(workspace:GetAttribute("OrderUntil")) or 0
	if type(town) ~= "string" or town == "" or untilT <= now then
		if lane.model then
			clearLane()
		end
		return
	end
	local center = SkyMod and SkyMod.center(town)
	if not center then
		return
	end
	local key = town .. "@" .. tostring(untilT)
	if lane.key ~= key then
		buildLane(center)
		lane.key = key
	end
	if rootPos and lane.toasted ~= key and SkyView.inLane(rootPos, center) then
		lane.toasted = key
		local name = if Content.Towns[town] then Content.Towns[town].Name else town
		toast(Ctx.fmt(Content.BigOrder.Lane, { town = name }), "info")
	end
end

------------------------------------------------------------------------------------------------------------- start
local started = false
function SkyView.Start()
	if started then
		return
	end
	started = true
	local ok, m = pcall(function()
		return require(Ctx.Shared:WaitForChild("Sky", 10) :: any)
	end)
	SkyMod = if ok and type(m) == "table" then m else nil
	if not SkyMod then
		return
	end
	local f = Instance.new("Folder")
	f.Name = "CooSky"
	f.Parent = workspace
	folder = f
	for i = 1, MAX_CRUMBS do
		local p = part("Crumb" .. i, Enum.PartType.Ball, Vector3.one * CRUMB_SIZE, CRUMB_COLOR)
		p.Transparency = 1
		p.CFrame = CFrame.new(0, -500, 0)
		table.insert(pool, p)
	end
	for _, b in SkyMod.thermals() do
		if typeof(b) == "Vector3" then
			buildThermal(b)
		end
	end
	Ctx.on("crumb", onCrumb)
	Ctx.on("crumbs", function(d: any)
		SkyView.setTaken(d.taken)
	end)
	local acc = 0
	RunService.RenderStepped:Connect(function(dt: number)
		local okS, err = pcall(function()
			local t = os.clock()
			-- the drawn crumbs bob and twinkle every frame (only the pooled, near ones)
			for id, s in shown do
				local bob = math.sin(t * 2.4 + id * 0.7) * 0.6
				s.part.CFrame = CFrame.new(s.pos + Vector3.new(0, bob, 0))
				s.part.Size = Vector3.one * CRUMB_SIZE * (1 + 0.12 * math.sin(t * 5 + id))
			end
			for _, x in thermals do
				if x.on then
					x.anchor.CFrame = CFrame.new(x.base + Vector3.new(0, 4, 0)) * CFrame.Angles(0, t * 0.6, 0)
				end
			end
			acc += dt
			if acc < 0.2 then
				return
			end
			acc = 0
			local now = Ctx.now()
			local root = myRoot()
			local pos = root and root.Position
			if pos then
				refreshCrumbs(pos, now)
				for _, x in thermals do
					setThermal(x, (Vector3.new(x.base.X, 0, x.base.Z) - Vector3.new(pos.X, 0, pos.Z)).Magnitude <= THERMAL_RANGE)
				end
			end
			stepLane(pos, now)
		end)
		if not okS then
			Ctx.warnOnce("SkyView", err)
		end
	end)
end

return SkyView
