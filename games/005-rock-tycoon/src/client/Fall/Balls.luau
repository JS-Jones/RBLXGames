--!strict
--[[
	Fall/Balls (Rock Tycoon, forked from 002): replays the server's ball paths (Balls wire rev 005-1, contract §4.3).
	Solo game: every ball on the cliff is yours.

	Balls.Start()
	Balls.on(signal, fn): () -> ()   signals (fired synchronously while rendering):
		"Spawn"    (ball)                 the ball appears (its first event passed)
		"Peg"      (ball, ev)             Peg (2) or side Kicker (4)
		"Element"  (ball, ev, kind)       Bumper 13, Spinner 14, BouncePad 15, CometPeg 18, GoldPeg 21 (ev.id = slot)
		"Wall"     (ball, ev)
		"Splitter" (ball, ev)             Split 16: a Splitter child appears
		"Portal"   (ball, ev, fromX, fromY)
		"VortexIn" (ball, ev) / "VortexOut" (ball, ev)
		"Plunge"   (ball, seconds)        a Cruise (12) segment of at least FallMath.PlungeMin s starts (free fall)
		"Land"     (ball, bin)            Land (8) or Settle (10)
	Ball fields: x, y, vy, hits, w, share (tally so far), comet (value x1.5 after a CometPeg), kind (id), plungeUntil.
	Balls.own(): { Ball }            balls in the air (camera framing)
	Balls.freeze(seconds)            holds render time (the x100 jackpot freeze), then catches up
	Balls.partOf(ball): BasePart?    Balls.renderTime(): number
	Render time = GetServerTimeNow() - Config.Net.RenderDelay (0.12) - freezeLag; a late path plays from event 0 and
	catches up within 0.3 s. Motion.sample is called with ABSOLUTE server time; landT is an offset unless > 1e6.
]]

local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Ctx = require(script.Parent.Parent.Ctx)
local FallMath = require(script.Parent.Parent.FallMath)

local Theme = Ctx.Theme
local Content = Ctx.Content

local Balls = {}

export type Ball = {
	msg: any,
	kind: string,
	vt: number,
	rate: number,
	catching: boolean,
	nextEv: number,
	spawned: boolean,
	landed: boolean,
	landAt: number,
	landOff: number,
	hideAt: number,
	part: BasePart?,
	x: number,
	y: number,
	vy: number,
	hits: number,
	bin: number,
	w: number,
	share: number,
	comet: number,
	firstT: number,
	clearTrail: boolean,
	vortexAt: number?,
	plungeUntil: number,
}

local POOL_SIZE = 48
local POOL_MAX = 160
local CATCHUP = 0.3
local LAND_LINGER = 0.8

local created = 0
local poolFolder: Folder? = nil
local live: { [number]: Ball } = {}
local pool: { BasePart } = {}
local signals: { [string]: { (...any) -> () } } = {}
local freezeLag = 0
local freezeLeft = 0
local started = false

function Balls.on(name: string, fn: (...any) -> ()): () -> ()
	local list = signals[name]
	if not list then
		list = {}
		signals[name] = list
	end
	table.insert(list, fn)
	return function()
		local l = signals[name]
		local i = l and table.find(l, fn)
		if l and i then
			table.remove(l, i)
		end
	end
end

local function fire(name: string, ...: any)
	local list = signals[name]
	if not list then
		return
	end
	for _, fn in list do
		local ok, err = pcall(fn, ...)
		if not ok then
			Ctx.report("Balls." .. name, err)
		end
	end
end

local function makePart(i: number): BasePart
	local p = Instance.new("Part")
	p.Name = "Ball" .. i
	p.Shape = Enum.PartType.Ball
	p.Size = Vector3.one * ((Theme.Ball and Theme.Ball.Diameter) or 5)
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.SmoothPlastic
	p.Transparency = 1
	p.CFrame = CFrame.new(0, -500, 0)
	local a0 = Instance.new("Attachment")
	a0.Name = "A0"
	a0.Position = Vector3.new(-1.3, 0, 0)
	a0.Parent = p
	local a1 = Instance.new("Attachment")
	a1.Name = "A1"
	a1.Position = Vector3.new(1.3, 0, 0)
	a1.Parent = p
	local tr = Instance.new("Trail")
	tr.Attachment0 = a0
	tr.Attachment1 = a1
	tr.Lifetime = 0.22
	tr.FaceCamera = true
	tr.LightEmission = 0.8
	tr.Transparency = NumberSequence.new(0.35, 1)
	tr.Enabled = false
	tr.Parent = p
	local band = Instance.new("Part")
	band.Name = "Band"
	band.Shape = Enum.PartType.Cylinder
	band.Anchored = true
	band.CanCollide = false
	band.CanQuery = false
	band.CanTouch = false
	band.CastShadow = false
	band.Size = Vector3.new(0.8, 5.05, 5.05)
	band.Transparency = 1
	band.Parent = p
	local bb = Instance.new("BillboardGui")
	bb.Name = "Badge"
	bb.Size = UDim2.fromScale(6, 2.6)
	bb.StudsOffsetWorldSpace = Vector3.new(0, 4.2, 0)
	bb.LightInfluence = 0
	bb.AlwaysOnTop = true
	bb.Enabled = false
	bb.Adornee = p
	local l = Instance.new("TextLabel")
	l.Name = "Weight"
	l.BackgroundTransparency = 1
	l.Size = UDim2.fromScale(1, 1)
	l.Font = Theme.UI.Font
	l.TextScaled = true
	l.TextColor3 = Theme.Colors.Flash
	l.TextStrokeTransparency = 0
	l.TextStrokeColor3 = Theme.UI.TextStroke
	l.Parent = bb
	bb.Parent = p
	return p
end

local function takePart(): BasePart?
	local p = table.remove(pool)
	if not p and created < POOL_MAX and poolFolder then
		created += 1
		p = makePart(created)
		p.Parent = poolFolder
	end
	return p
end

local function releasePart(b: Ball)
	local p = b.part
	if not p then
		return
	end
	b.part = nil
	p.Transparency = 1
	p.CFrame = CFrame.new(0, -500, 0)
	local band = p:FindFirstChild("Band")
	if band and band:IsA("BasePart") then
		band.Transparency = 1
		band.CFrame = p.CFrame
	end
	for _, d in p:GetChildren() do
		if d:IsA("Highlight") or d:IsA("ParticleEmitter") or d:IsA("PointLight") or d:IsA("Sparkles") then
			d:Destroy()
		end
	end
	local tr = p:FindFirstChildOfClass("Trail")
	if tr then
		tr.Enabled = false
		tr:Clear()
	end
	p:SetAttribute("RTCycle", nil)
	local bb = p:FindFirstChild("Badge")
	if bb and bb:IsA("BillboardGui") then
		bb.Enabled = false
	end
	table.insert(pool, p)
end

-- The kind's look (Theme.Balls): colour, material, band, glow, emitter (style.md "Balls").
local function styleBall(b: Ball)
	local p = b.part
	if not p then
		return
	end
	local look = Ctx.ballLook(b.kind)
	p.Color = look.Color or Theme.Colors.Marble
	p.Material = look.Material or Enum.Material.SmoothPlastic
	p.Reflectance = look.Reflectance or 0
	p.Transparency = 0
	local band = p:FindFirstChild("Band")
	if band and band:IsA("BasePart") then
		if type(look.Band) == "table" then
			band.Transparency = 0
			band.Color = look.Band.color or Theme.Colors.Gold
			band.Material = if look.Band.neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
		else
			band.Transparency = 1
		end
	end
	local tr = p:FindFirstChildOfClass("Trail")
	if tr then
		-- the Shop trail (BallTrail) on every ball you drop; else the kind's own streak
		local shop = Ctx.shopLook("BallTrail")
		if shop and typeof(shop.color) == "Color3" then
			local c2 = if typeof(shop.color2) == "Color3" then shop.color2 else shop.color
			tr.Color = ColorSequence.new(shop.color :: Color3, c2 :: Color3)
			tr.Lifetime = 0.5
			tr.WidthScale = NumberSequence.new(1.4, 0.2)
			tr.Transparency = NumberSequence.new(0.1, 1)
		else
			local c = if look.Material == Enum.Material.Neon then look.Color else Theme.Colors.Flash
			tr.Color = ColorSequence.new(c :: Color3)
			tr.Lifetime = 0.22
			tr.WidthScale = NumberSequence.new(1)
			tr.Transparency = NumberSequence.new(0.35, 1)
		end
		tr.Enabled = true
	end
	-- Lightning balls flicker between two yellows (Theme.Balls.Lightning.Cycle)
	if type(look.Cycle) == "table" and typeof(look.Cycle.a) == "Color3" and typeof(look.Cycle.b) == "Color3" then
		local period = tonumber(look.Cycle.period) or 0.25
		local partRef = p
		local token = os.clock()
		partRef:SetAttribute("RTCycle", token)
		task.spawn(function()
			local flip = false
			while partRef.Transparency < 1 and partRef.Parent and partRef:GetAttribute("RTCycle") == token do
				flip = not flip
				partRef.Color = if flip then look.Cycle.b else look.Cycle.a
				task.wait(period)
			end
		end)
	end
	if type(look.Light) == "table" then
		local l = Instance.new("PointLight")
		l.Color = look.Light.color or look.Color
		l.Range = look.Light.range or 6
		l.Brightness = 1.2
		l.Parent = p
	end
	if type(look.Emit) == "table" then
		local e = Instance.new("ParticleEmitter")
		e.Color = ColorSequence.new(look.Emit.color or look.Color)
		e.Rate = look.Emit.rate or 5
		e.Lifetime = NumberRange.new(look.Emit.life or 0.4)
		e.Speed = NumberRange.new(1, 2)
		e.Acceleration = Vector3.new(0, look.Emit.rise or 0, 0)
		e.Size = NumberSequence.new(0.6, 0)
		e.LightEmission = 0.8
		e.Parent = p
	end
	if look.Sparkles then
		local s = Instance.new("Sparkles")
		s.SparkleColor = look.Color
		s.Parent = p
	end
end

local function setBadge(b: Ball, pop: boolean?)
	local p = b.part
	local bb = p and p:FindFirstChild("Badge")
	if not bb or not bb:IsA("BillboardGui") then
		return
	end
	local wl = bb:FindFirstChild("Weight") :: TextLabel?
	local show = b.w > 1.0001
	bb.Enabled = show
	if wl and show then
		wl.Text = FallMath.fill(Content.Hud.Carry, math.floor(b.w + 0.5))
		if pop then
			local sc = wl:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
			sc.Parent = wl;
			(sc :: UIScale).Scale = 1.6
			TweenService:Create(sc :: UIScale, TweenInfo.new(0.2, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		end
	end
end

function Balls.partOf(b: Ball): BasePart?
	return b.part
end

local function renderNow(): number
	return Ctx.now() - Ctx.cfg("Net.RenderDelay", 0.12) - freezeLag
end

function Balls.renderTime(): number
	return renderNow()
end

local function flag(msg: any, bit: number, name: string): boolean
	if msg[name] == true then
		return true
	end
	local f = tonumber(msg.flags)
	return f ~= nil and bit32.band(f, bit) ~= 0
end
Balls.flag = flag

local function add(msg: any)
	if type(msg) ~= "table" or type(msg.ballId) ~= "number" or type(msg.t0) ~= "number" then
		return
	end
	if live[msg.ballId] then
		return
	end
	local lt = tonumber(msg.landT) or 0
	local landOff = if lt > 1e6 then lt - msg.t0 else lt
	local events = msg.events or {}
	local now = renderNow()
	local b: Ball = {
		msg = msg,
		kind = Ctx.ballKind(msg.kind),
		vt = msg.t0,
		rate = 1,
		catching = false,
		nextEv = 1,
		spawned = false,
		landed = false,
		landAt = msg.t0 + landOff,
		landOff = landOff,
		hideAt = math.huge,
		part = nil,
		x = 0,
		y = Ctx.SpawnY,
		vy = 0,
		hits = 0,
		bin = tonumber(msg.bin) or 1,
		w = math.max(tonumber(msg.w) or tonumber(msg.weight) or 1, 1),
		share = 0,
		comet = 1,
		firstT = msg.t0 + (if events[1] then events[1].t else 0),
		clearTrail = false,
		vortexAt = nil,
		plungeUntil = 0,
	}
	b.vt = b.firstT
	if now > b.firstT then
		b.catching = true
		b.rate = 1 + (now - b.firstT) / CATCHUP
	end
	live[msg.ballId] = b
end

local function onPacket(packet: any)
	local Wire = Ctx.Wire
	if not Wire then
		return
	end
	local ok, list = pcall(Wire.decode, packet)
	if not ok or type(list) ~= "table" then
		return
	end
	for _, msg in list do
		add(msg)
	end
end

function Balls.freeze(seconds: number)
	freezeLeft = math.max(freezeLeft, seconds)
end

function Balls.own(): { Ball }
	local out = {}
	for _, b in live do
		if b.spawned and not b.landed then
			table.insert(out, b)
		end
	end
	return out
end

function Balls.count(): number
	local n = 0
	for _ in live do
		n += 1
	end
	return n
end

local function runEvents(b: Ball, t: number)
	local msg = b.msg
	local events = msg.events or {}
	while b.nextEv <= #events do
		local i = b.nextEv
		local ev = events[i]
		if msg.t0 + ev.t > t then
			break
		end
		b.nextEv += 1
		local k = ev.kind
		if k == 2 or k == 4 then
			b.hits += 1
			fire("Peg", b, ev)
		elseif k == 13 or k == 14 or k == 15 or k == 18 or k == 21 then
			b.hits += 1
			fire("Element", b, ev, k)
			if k == 18 then
				b.comet *= Ctx.cfg("Elements.CometPeg.Mult", 1.5)
			end
		elseif k == 3 then
			fire("Wall", b, ev)
		elseif k == 12 then
			local left = FallMath.cruiseLeft(events, i, msg.t0, b.landOff)
			if left >= FallMath.PlungeMin then
				b.plungeUntil = msg.t0 + ev.t + left
				fire("Plunge", b, left)
			end
		elseif k == 16 then
			fire("Splitter", b, ev)
		elseif k == 17 then
			local p = b.part
			local tr = p and p:FindFirstChildOfClass("Trail")
			if tr then
				tr.Enabled = false
				tr:Clear()
				b.clearTrail = true
			end
			b.hits += 1
			fire("Portal", b, ev, b.x, b.y)
		elseif k == 19 then
			b.vortexAt = msg.t0 + ev.t
			b.hits += 1
			fire("VortexIn", b, ev)
		elseif k == 20 then
			b.vortexAt = nil
			fire("VortexOut", b, ev)
		elseif k == 8 or k == 10 then
			if not b.landed then
				b.landed = true
				b.bin = if ev.id and ev.id > 0 then ev.id else b.bin
				b.hideAt = t + LAND_LINGER
				fire("Land", b, b.bin)
			end
		end
	end
end

local parts: { BasePart } = {}
local cframes: { CFrame } = {}

local function step(dt: number)
	if freezeLeft > 0 then
		freezeLeft -= dt
		freezeLag += dt
	elseif freezeLag > 0 then
		freezeLag = math.max(0, freezeLag - dt * 1.5)
	end
	local now = renderNow()
	local Motion = Ctx.Motion
	local z = Ctx.BoardZ
	table.clear(parts)
	table.clear(cframes)
	for id, b in live do
		local t: number
		if b.catching then
			b.vt += dt * b.rate
			if b.vt >= now then
				b.vt = now
				b.catching = false
			end
			t = b.vt
		else
			t = now
			b.vt = now
		end
		if t < b.firstT then
			continue
		end
		if not b.spawned then
			b.spawned = true
			b.part = takePart()
			styleBall(b)
			setBadge(b)
			fire("Spawn", b)
		end
		runEvents(b, t)
		if not b.landed and t >= b.landAt then
			b.landed = true
			b.hideAt = t + LAND_LINGER
			fire("Land", b, b.bin)
		end
		if t >= b.hideAt then
			releasePart(b)
			live[id] = nil
			continue
		end
		if Motion then
			local ok, x, y = pcall(Motion.sample, b.msg, math.min(t, b.landAt))
			if ok and type(x) == "number" and type(y) == "number" then
				if dt > 0 then
					b.vy = (y - b.y) / dt
				end
				b.x = x
				b.y = y
			end
		end
		local p = b.part
		if p then
			local dx, dy = 0, 0
			local va = b.vortexAt
			if va then
				local hold = Ctx.cfg("Elements.Vortex.Hold", 0.8)
				local u = math.clamp((t - va) / hold, 0, 1)
				local r = 2.2 * (1 - u)
				local ang = (t - va) * math.pi * 2 * 2.5
				dx, dy = math.cos(ang) * r, math.sin(ang) * r
			end
			local cf = CFrame.new(b.x + dx, b.y + dy, z) * CFrame.Angles(0, 0, -b.x * 0.4)
			table.insert(parts, p)
			table.insert(cframes, cf)
			local band = p:FindFirstChild("Band")
			if band and band:IsA("BasePart") and band.Transparency < 1 then
				table.insert(parts, band)
				table.insert(cframes, cf)
			end
		end
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
	end
	for _, b in live do
		if b.clearTrail then
			b.clearTrail = false
			local p = b.part
			local tr = p and p:FindFirstChildOfClass("Trail")
			if tr then
				tr:Clear()
				tr.Enabled = true
			end
		end
	end
end

function Balls.Start()
	if started then
		return
	end
	started = true
	local f = Instance.new("Folder")
	f.Name = "RTClientBalls"
	f.Parent = workspace
	poolFolder = f
	for i = 1, POOL_SIZE do
		local p = makePart(i)
		p.Parent = f
		table.insert(pool, p)
	end
	created = POOL_SIZE
	RunService:BindToRenderStep("RTBalls", Enum.RenderPriority.Camera.Value - 20, step)
	task.spawn(function()
		local remote = Ctx.remote("Balls")
		if remote and (remote:IsA("RemoteEvent") or remote:IsA("UnreliableRemoteEvent")) then
			(remote :: any).OnClientEvent:Connect(onPacket)
		else
			warn("[RT] Remotes.Balls not found")
		end
	end)
end

return Balls
