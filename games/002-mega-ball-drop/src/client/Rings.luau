--!strict
--[[
	Rings (client): renders the 10 moving gem rings from Shared/Motion every frame (contract §1.2-§1.3, style "Gem rings").
	Uses the world-builder's Machine.Rings.Ring_<k> models (PrimaryPart "Ring", built at x 0); any ring that isn't in
	the world gets a client-only stand-in so the game always reads. Rings are drawn at the balls' replay time, so a
	ball visibly threads the ring the server scored. Ring Slow and the events come from workspace attributes
	(Motion.tau incl. the Ring Rush warp / Motion.ringRadius), so they need no extra wiring.

	Rings.Start()
	Rings.x(k, t?): number                  ring k's centre x at server time t (default: now)
	Rings.pos(k): Vector3                   ring k's drawn centre
	Rings.setLit(list: { number })          the drop line's rings, top first: each lights and shows "x2", "x3", ...
	Rings.burst(k, own, n?)                 a ball threaded ring k (n = that ball's ring count, for the tag pop)
	Rings.slowed(t?): boolean               a Ring Slow warp is running
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local Ctx = require(script.Parent.Ctx)
local FallMath = require(script.Parent.FallMath)

local Theme = Ctx.Theme
local Content = Ctx.Content
local LocalPlayer = Players.LocalPlayer

local Rings = {}

type PartRec = { part: BasePart, offset: CFrame, size: Vector3, transparency: number }
type Ring = {
	k: number,
	model: Instance?,
	y: number,
	z: number,
	rot: CFrame,
	parts: { PartRec },
	primary: BasePart?,
	scale: number,
	lit: number, -- 0 = not lit, else the tag's multiplier
	light: PointLight?,
	tag: BillboardGui?,
	tagText: TextLabel?,
	slowHl: Highlight?,
	flashUntil: number,
	drawnX: number,
}

local rings: { [number]: Ring } = {}
local renderClock: (() -> number)? = nil
local slowShown = false
local announcedSlow: number? = nil

local function attrs(): { [string]: any }
	return workspace:GetAttributes()
end

local function ringY(k: number): number
	local r = Ctx.lay("Rings." .. k, nil)
	if type(r) == "table" then
		local y = r.y or r.Y
		if type(y) == "number" then
			return y
		end
	end
	return if k == 1 then 34 elseif k == 2 then 58 else Ctx.deckTop(k) - 11
end

function Rings.x(k: number, t: number?): number
	local Motion = Ctx.Motion
	if not Motion then
		return 0
	end
	local ok, x = pcall(function()
		return Motion.ringX(k, Motion.tau(attrs(), t or Ctx.now()))
	end)
	return if ok and type(x) == "number" then x else 0
end

function Rings.pos(k: number): Vector3
	local r = rings[k]
	if r then
		return Vector3.new(r.drawnX, r.y, r.z)
	end
	return Vector3.new(Rings.x(k), ringY(k), Ctx.BoardZ)
end

function Rings.slowed(t: number?): boolean
	local a = attrs()
	local now = t or Ctx.now()
	local from, untilT = a.SlowFrom, a.SlowUntil
	return type(from) == "number" and type(untilT) == "number" and now >= from and now < untilT
end

-- Client stand-in (only when the world has no Ring_<k>) ----------------------------------------------------------------
local function standIn(k: number, parent: Instance): Model
	local R = Theme.Ring
	local gem = Theme.Gems[k] or Theme.Gems[1]
	local m = Instance.new("Model")
	m.Name = "ClientRing_" .. k
	local y = ringY(k)
	local core = Instance.new("Part")
	core.Name = "Ring"
	core.Anchored = true
	core.CanCollide = false
	core.CanQuery = false
	core.CanTouch = false
	core.Transparency = 1
	core.Size = Vector3.new(0.2, 0.2, 0.2)
	core.CFrame = CFrame.new(0, y, Ctx.BoardZ)
	core.Parent = m
	m.PrimaryPart = core
	local n = R.Segments or 12
	local a, b = R.Width / 2, math.min(R.MaxHeight, R.Width) / 2
	for i = 1, n do
		local t0 = (i - 1) / n * math.pi * 2
		local t1 = i / n * math.pi * 2
		local p0 = Vector3.new(a * math.cos(t0), b * math.sin(t0), 0)
		local p1 = Vector3.new(a * math.cos(t1), b * math.sin(t1), 0)
		local seg = Instance.new("Part")
		seg.Name = "Segment"
		seg.Anchored = true
		seg.CanCollide = false
		seg.CanQuery = false
		seg.CanTouch = false
		seg.CastShadow = false
		seg.Material = gem.Material
		seg.Color = gem.Color
		seg.Transparency = 0 -- solid: the cabinet's Glass front hides any semi-transparent part behind it
		seg.Size = Vector3.new((p1 - p0).Magnitude + R.Tube * 0.6, R.Tube, R.Depth or 1)
		local mid = (p0 + p1) / 2
		seg.CFrame = CFrame.new(0, y, Ctx.BoardZ) * CFrame.new(mid) * CFrame.Angles(0, 0, math.atan2(p1.Y - p0.Y, p1.X - p0.X))
		seg.Parent = m
	end
	local bb = Instance.new("BillboardGui")
	bb.Name = "Nameplate"
	bb.Size = UDim2.fromScale(8, 1.6)
	bb.StudsOffsetWorldSpace = Vector3.new(0, -b - 1.4, 0)
	bb.LightInfluence = 0
	bb.Adornee = core
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = UDim2.fromScale(1, 1)
	l.Font = Theme.UI.Font
	l.TextScaled = true
	l.Text = string.upper(Ctx.ringName(k))
	l.TextColor3 = Ctx.gem(k)
	l.TextStrokeTransparency = 0
	l.TextStrokeColor3 = Theme.UI.TextStroke
	l.Parent = bb
	bb.Parent = core
	m.Parent = parent
	return m
end

local function adopt(k: number, model: Instance)
	local primary: BasePart? = nil
	if model:IsA("Model") then
		primary = model.PrimaryPart
	end
	if not primary then
		local r = model:FindFirstChild("Ring", true)
		primary = if r and r:IsA("BasePart") then r else nil
	end
	if not primary then
		return
	end
	local pivot = primary.CFrame
	local parts: { PartRec } = {}
	local list = model:GetDescendants()
	for _, d in list do
		if d:IsA("BasePart") then
			-- Roblox never draws a semi-transparent part behind a Glass-material part, and the cabinet's front pane is
			-- Glass: a ring at its 0.25 "rest" transparency vanished from every view. The gem body is drawn solid.
			if d ~= primary and (d.Name == "Segment" or d.Name == "Inner") then
				d.Transparency = 0
				d.LocalTransparencyModifier = 0
				d.CastShadow = false
			end
			table.insert(parts, { part = d, offset = pivot:ToObjectSpace(d.CFrame), size = d.Size, transparency = d.Transparency })
		end
	end
	local ring: Ring = {
		k = k,
		model = model,
		y = pivot.Position.Y,
		z = pivot.Position.Z,
		rot = pivot.Rotation,
		parts = parts,
		primary = primary,
		scale = 1,
		lit = 0,
		light = nil,
		tag = nil,
		tagText = nil,
		slowHl = nil,
		flashUntil = 0,
		drawnX = pivot.Position.X,
	}
	local light = Instance.new("PointLight")
	light.Name = "LineLight"
	light.Color = Ctx.gem(k)
	light.Range = (Theme.DropLine and Theme.DropLine.LitRange) or 10
	light.Brightness = (Theme.DropLine and Theme.DropLine.LitLight) or 1.5
	light.Enabled = false
	light.Parent = primary
	ring.light = light
	local bb = Instance.new("BillboardGui")
	bb.Name = "LineTag"
	bb.Size = UDim2.fromOffset(84, 44)
	bb.StudsOffsetWorldSpace = Vector3.new(6.5, 1.5, 0)
	bb.AlwaysOnTop = true
	bb.LightInfluence = 0
	bb.Enabled = false
	bb.Adornee = primary
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(1, 1)
	t.Font = Theme.UI.Font
	t.TextScaled = true
	t.TextColor3 = Ctx.gem(k)
	t.TextStrokeTransparency = 0
	t.TextStrokeColor3 = Theme.Colors.Flash
	local stroke = Instance.new("UIStroke")
	stroke.Color = Theme.UI.TextStroke
	stroke.Thickness = 2
	stroke.Parent = t
	t.Parent = bb
	bb.Parent = primary
	ring.tag = bb
	ring.tagText = t
	rings[k] = ring
end

local function index(machine: Instance?)
	local folder = machine and machine:FindFirstChild("Rings")
	for k = 1, Ctx.floors() do
		if rings[k] then
			continue
		end
		local m = folder and folder:FindFirstChild("Ring_" .. k)
		if m then
			adopt(k, m)
		end
	end
end

local function fillMissing()
	local holder: Instance? = workspace:FindFirstChild("MBDClientRings")
	for k = 1, Ctx.floors() do
		if rings[k] then
			continue
		end
		if not holder then
			local f = Instance.new("Folder")
			f.Name = "MBDClientRings"
			f.Parent = workspace
			holder = f
		end
		adopt(k, standIn(k, holder :: Instance))
	end
end

-- Lighting the drop line's rings ------------------------------------------------------------------------------------
local function setPartsTransparency(r: Ring, lit: boolean)
	for _, rec in r.parts do
		if rec.transparency < 0.99 then
			rec.part.Transparency = if lit then 0 else rec.transparency
		end
	end
end

function Rings.setLit(list: { number })
	local want: { [number]: number } = {}
	for i, k in list do
		want[k] = FallMath.ringMult(i) -- x2, x4, x8 ... (owner patch 3)
	end
	for k, r in rings do
		local n = want[k] or 0
		if n == r.lit then
			continue
		end
		local was = r.lit
		r.lit = n
		setPartsTransparency(r, n > 0)
		if r.light then
			r.light.Enabled = n > 0
		end
		local tag = r.tag
		local tt = r.tagText
		if tag and tt then
			tag.Enabled = n > 0
			if n > 0 then
				tt.Text = FallMath.fill(Content.Hud.RingMult, n)
				if was == 0 then
					local sc = tt:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
					sc.Parent = tt
					sc.Scale = 1.5
					TweenService:Create(sc, TweenInfo.new(0.18, Enum.EasingStyle.Back), { Scale = 1 }):Play()
				end
			end
		end
	end
end

-- A ball threaded ring k: a white flash, a gem-coloured shockwave and (own) the tag pop.
function Rings.burst(k: number, own: boolean, _n: number?)
	local r = rings[k]
	if not r then
		return
	end
	local now = os.clock()
	if now < r.flashUntil - 0.05 then
		return -- already flashing (a swarm threads many balls at once)
	end
	r.flashUntil = now + 0.1
	for _, rec in r.parts do
		if rec.transparency < 0.99 then
			local p = rec.part
			local base = p.Color
			p.Color = Theme.Colors.Flash
			task.delay(0.1, function()
				p.Color = base
			end)
		end
	end
	if not own then
		return
	end
	local w = Instance.new("Part")
	w.Name = "RingWave"
	w.Shape = Enum.PartType.Cylinder
	w.Anchored = true
	w.CanCollide = false
	w.CanQuery = false
	w.CanTouch = false
	w.CastShadow = false
	w.Material = Enum.Material.Neon
	w.Color = Ctx.gem(k)
	w.Transparency = 0.2
	w.Size = Vector3.new(0.2, 8, 8)
	w.CFrame = CFrame.new(r.drawnX, r.y, r.z + 0.6) * CFrame.Angles(0, math.rad(90), 0)
	w.Parent = workspace
	TweenService:Create(w, TweenInfo.new(0.35, Enum.EasingStyle.Quad), { Size = Vector3.new(0.2, 20, 20), Transparency = 1 }):Play()
	Debris:AddItem(w, 0.4)
end

-- HOME RING (rev 9: x3, +2-stud catch): a wide glowing halo at the catch radius around the ring under your deck,
-- plus a "HOME x3" tag, so the special ring reads from the rail and in the fall.
local halo: { BasePart } = {}
local haloOffs: { CFrame } = {}
local haloTag: BillboardGui? = nil
local haloK = 0

local function buildHalo()
	local R = Theme.Ring
	local catch = Ctx.cfg("HomeRing.Catch", 2)
	local n = 16
	local a, b = R.Width / 2 + catch, R.MaxHeight / 2 + catch
	local holder = Instance.new("Folder")
	holder.Name = "MBDHomeHalo"
	for i = 1, n do
		local t0 = (i - 1) / n * math.pi * 2
		local t1 = i / n * math.pi * 2
		local p0 = Vector3.new(a * math.cos(t0), b * math.sin(t0), 0)
		local p1 = Vector3.new(a * math.cos(t1), b * math.sin(t1), 0)
		local seg = Instance.new("Part")
		seg.Name = "HomeHalo"
		seg.Anchored = true
		seg.CanCollide = false
		seg.CanQuery = false
		seg.CanTouch = false
		seg.CastShadow = false
		seg.Material = Enum.Material.Neon
		seg.Size = Vector3.new((p1 - p0).Magnitude + 0.25, 0.35, 0.4)
		seg.Transparency = 1
		seg.CFrame = CFrame.new(0, -500, 0)
		seg.Parent = holder
		table.insert(halo, seg)
		table.insert(haloOffs, CFrame.new((p0 + p1) / 2 + Vector3.new(0, 0, 0.7)) * CFrame.Angles(0, 0, math.atan2(p1.Y - p0.Y, p1.X - p0.X)))
	end
	local bb = Instance.new("BillboardGui")
	bb.Name = "HomeTag"
	bb.Size = UDim2.fromOffset(130, 40)
	bb.StudsOffsetWorldSpace = Vector3.new(-(a + 4), 0, 0) -- beside the ring (its own x2/x3 line tag sits to the right)
	bb.AlwaysOnTop = true
	bb.LightInfluence = 0
	bb.Enabled = false
	bb.Adornee = halo[1]
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = UDim2.fromScale(1, 1)
	l.Font = Theme.UI.Font
	l.TextScaled = true
	l.Text = Content.Hud.HomeMarker
	l.TextColor3 = Theme.Colors.Gold
	l.TextStrokeColor3 = Theme.UI.TextStroke
	l.TextStrokeTransparency = 0
	l.Parent = bb
	bb.Parent = holder
	haloTag = bb
	holder.Parent = workspace
end

local function setHalo(k: number)
	if k == haloK then
		return
	end
	haloK = k
	local color = if k > 0 then Ctx.gem(k) else Theme.Colors.Gold
	for _, p in halo do
		p.Transparency = if k > 0 then 0.35 else 1
		p.Color = color
		if k <= 0 then
			p.CFrame = CFrame.new(0, -500, 0)
		end
	end
	local t = haloTag
	if t then
		t.Enabled = k > 0 -- adorned to that ring's centre part in step()
	end
end

-- Frame ------------------------------------------------------------------------------------------------------------
local moveParts: { BasePart } = {}
local moveCFs: { CFrame } = {}

local function setScale(r: Ring, s: number)
	if math.abs(r.scale - s) < 1e-3 then
		return
	end
	r.scale = s
	for _, rec in r.parts do
		if rec.part ~= r.primary then
			rec.part.Size = Vector3.new(rec.size.X * s, rec.size.Y * (if s > 1 then 1.15 else 1), rec.size.Z)
		end
	end
end

local function step(_dt: number)
	local Motion = Ctx.Motion
	if not Motion then
		return
	end
	local a = attrs()
	local t = if renderClock then renderClock() else Ctx.now()
	local ok, tau = pcall(Motion.tau, a, t)
	if not ok or type(tau) ~= "number" then
		return
	end
	-- Event scale (Golden Hour x1.5, Ring Rush x1.25) straight from Motion.ringRadius, so it matches the server.
	local baseR = Ctx.Config.Rings and Ctx.Config.Rings.Radius
	local okR, rr = pcall(Motion.ringRadius, a, t)
	local gscale = if okR and type(rr) == "number" and type(baseR) == "number" and baseR > 0 then rr / baseR else 1
	local rush = Motion.event(a, t) == "RingRush"
	if rush then
		gscale *= 1 + 0.03 * math.sin(os.clock() * 6) -- Ring Rush: the rings pulse
	end
	local slow = Rings.slowed(t)
	local glow = slow or rush
	local glowColor = if slow then Theme.Colors.Peg else Theme.Colors.Violet
	table.clear(moveParts)
	table.clear(moveCFs)
	for k, r in rings do
		local okX, x = pcall(Motion.ringX, k, tau)
		if not okX or type(x) ~= "number" then
			continue
		end
		r.drawnX = x
		setScale(r, gscale)
		local base = CFrame.new(x, r.y, r.z) * r.rot
		for _, rec in r.parts do
			local off = rec.offset
			if r.scale ~= 1 then
				off = CFrame.new(off.Position * Vector3.new(r.scale, r.scale, 1)) * off.Rotation
			end
			table.insert(moveParts, rec.part)
			table.insert(moveCFs, base * off)
		end
		-- Ring Slow: a calm cyan outline on every ring while the warp runs.
		if glow and not r.slowHl and r.model then
			local h = Instance.new("Highlight")
			h.Name = "SlowGlow"
			h.FillTransparency = 1
			h.OutlineColor = glowColor
			h.OutlineTransparency = 0.2
			h.DepthMode = Enum.HighlightDepthMode.Occluded
			h.Adornee = r.model
			h.Parent = r.primary
			r.slowHl = h
		elseif not glow and r.slowHl then
			r.slowHl:Destroy()
			r.slowHl = nil
		elseif glow and r.slowHl then
			r.slowHl.OutlineColor = glowColor
			r.slowHl.OutlineTransparency = 0.2 + 0.3 * (0.5 + 0.5 * math.sin(os.clock() * 3))
		end
	end
	-- the HOME RING halo follows the ring under your deck, pulsing gently
	local deck = LocalPlayer:GetAttribute("Deck")
	local hk = if type(deck) == "number" and rings[deck] then deck else 0
	setHalo(hk)
	local hr = rings[hk]
	if hr and #halo > 0 then
		local base = CFrame.new(hr.drawnX, hr.y, hr.z)
		local pulse = 1 + 0.06 * math.sin(os.clock() * 4)
		for i, p in halo do
			local off = haloOffs[i]
			table.insert(moveParts, p)
			table.insert(moveCFs, base * CFrame.new(off.Position * Vector3.new(pulse * hr.scale, pulse * hr.scale, 1)) * off.Rotation)
		end
		local tag = haloTag
		if tag and tag.Adornee ~= hr.primary then
			tag.Adornee = hr.primary
		end
	end
	if #moveParts > 0 then
		workspace:BulkMoveTo(moveParts, moveCFs, Enum.BulkMoveMode.FireCFrameChanged)
	end
	-- Slow-mo announcements come from the attributes, so they work for everyone without an extra event.
	local now = Ctx.now()
	local nowSlow = Rings.slowed(now)
	if nowSlow ~= slowShown then
		slowShown = nowSlow
		Ctx.emit("RingSlow", nowSlow)
	end
	local from = a.SlowFrom
	if type(from) == "number" and from ~= announcedSlow and now < from and from - now < 5 then
		announcedSlow = from
		Ctx.emit("RingSlowSoon", from)
	end
end

function Rings.setClock(fn: () -> number)
	renderClock = fn
end

function Rings.Start()
	task.spawn(function()
		local world = workspace:WaitForChild("World", 60)
		local m = world and world:WaitForChild("Machine", 30)
		if m then
			m:WaitForChild("Rings", 6)
		end
		for _ = 1, 3 do
			index(m)
			task.wait(1)
		end
		fillMissing()
	end)
	buildHalo()
	RunService:BindToRenderStep("MBDRings", Enum.RenderPriority.Camera.Value - 25, step)
	LocalPlayer:GetAttributeChangedSignal("Deck"):Connect(function()
		if (LocalPlayer:GetAttribute("Deck") or 0) == 0 then
			Rings.setLit({})
		end
	end)
end

return Rings
