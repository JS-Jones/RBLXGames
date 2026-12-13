--!strict
--[[
	Fall/Balls: replays EVERY player's balls from the server's path events (contract §1.1, §4.2, §8).

	Balls.Start()
	Balls.on(signal, fn): () -> ()   signals (fired synchronously while rendering):
		"Spawn"    (ball, own)            the ball appears (its t0 passed)
		"Peg"      (ball, ev, own)        a Peg (2) or Kicker (4) event passed
		"Wall"     (ball, ev, own)
		"Ring"     (ball, ev, own, k, n)  RingPass (5) with id k <= 100: the ball threaded ring k (n = its rings so far)
		"Gold"     (ball, ev, own)        the ball's first ring: it turns gold
		"Split"    (ball, w, own)         Mega Split: the ball's weight doubled on a scoring hit (w = new weight)
		"NearMiss" (ball, ev, own)        the first CupRim (6) of a near-miss ball (no jackpot)
		"Jackpot"  (ball, ev, own)        Jackpot (7)
		"Land"     (ball, bin, own)       Land (8) or Settle (10)
		rev 8 (Wire rev 5):
		"Element"  (ball, ev, own, kind)  Bumper 13, Spinner 14, BouncePad 15, CometPeg 18, GoldPeg 21 (ev.id = the slot)
		"Splitter" (ball, ev, own)        Split 16: a Splitter child appears at the splitter (ev.id = the slot)
		"Portal"   (ball, ev, own, fromX, fromY)  Portal 17: teleported to (ev.x, ev.y); its trail is cleared
		"VortexIn" (ball, ev, own) / "VortexOut" (ball, ev, own)   the 0.8 s hold (the ball spirals in, drawn here)
	A ball (and a Splitter child, which starts mid-path) stays hidden until its FIRST event. Every ball wears its
	owner's skin and trail from the BallMsg header (Cosmetics), so everyone sees everyone's skins.
	Ball fields for listeners: x, y, golden, hits, rings, w (live weight), share (tally contributed), gem (last ring k).
	A message with a ballId already live REPLACES it (Ring Slow re-score): the path is the same, so replay continues
	from the current time and the ring count is re-read from the new markers.
	Every ball with weight > 1 or a ring wears a small world badge ("x12" weight, gem-coloured "x3" ring multiplier).
	Balls.own(): { Ball }            your own balls not yet landed (camera framing)
	Balls.freeze(seconds)            holds render time (jackpot freeze), then catches up at 2.5x
	Balls.partOf(ball): BasePart?
	Balls.renderTime(): number       the replay clock (rings are drawn on it too)
	Balls.othersHidden(): boolean    owner patch 3: true while YOUR drop is falling (first ball .. last landed); other
	                                 players' balls are then invisible on your screen and their signals muted (except
	                                 Jackpot). Up to 75 real balls per pour: the part pool grows to PerServer + 80, your
	                                 balls' particle rates scale down past 24 in the air, others' trails go past 120.

	Rendering: render time = GetServerTimeNow() - Config.Net.RenderDelay - freezeLag. A path that arrives late
	plays from event 0 and catches up to render time within 0.3 s (time-scaled), never skipping. Motion.sample is
	called with ABSOLUTE server time (the same clock as msg.t0). landT is treated as an offset from t0 unless it is
	already an absolute time (> 1e6).
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Ctx = require(script.Parent.Parent.Ctx)
local Cosmetics = require(script.Parent.Parent.Cosmetics)

local Balls = {}

export type Ball = {
	msg: any,
	own: boolean,
	vt: number,
	rate: number,
	catching: boolean,
	nextEv: number,
	spawned: boolean,
	landed: boolean,
	landAt: number,
	hideAt: number,
	part: BasePart?,
	x: number,
	y: number,
	golden: boolean,
	hits: number,
	bin: number,
	rimSeen: boolean,
	rings: number,
	gem: number,
	w: number,
	splits: number,
	share: number,
	firstT: number,
	clearTrail: boolean,
	vortexAt: number?,
	cycle: boolean,
	hidden: boolean,
}

-- owner patch 3: up to 75 REAL balls per pour (Config.Balls.Reps) and PerServer live balls. The pool starts at 220
-- parts and grows on demand up to PerServer + lingering landed balls, so nothing is ever drawn without a part.
local POOL_SIZE = 220
local POOL_MAX = math.max(POOL_SIZE, Ctx.cfg("Balls.PerServer", 200) + 80)
local created = 0
local poolFolder: Folder? = nil
-- Effects load: with many of YOUR balls in the air, each ball's particle rates are scaled so the total stays about
-- what OWN_FX_FULL balls would emit (trails stay: they're cheap); others' trails turn off above OTHER_TRAIL_MAX live.
local OWN_FX_FULL = 24
local OTHER_TRAIL_MAX = 120
local CATCHUP = 0.3
local LAND_LINGER = 0.8

local LocalPlayer = Players.LocalPlayer
local live: { [number]: Ball } = {}
local pool: { BasePart } = {}
local signals: { [string]: { (...any) -> () } } = {}
local freezeLag = 0
local freezeLeft = 0
local started = false

local Theme = Ctx.Theme
local Content = Ctx.Content
local FallMath = require(script.Parent.Parent.FallMath)
local SPLIT_MAX = Ctx.cfg("Pay.SplitMax", 6)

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

-- owner patch 3: while YOUR drop is falling (first ball spawned .. last ball landed / settled), other players' balls
-- are hidden on your screen (and their signals muted, except the server-wide Jackpot catch).
local ownActive = false
function Balls.othersHidden(): boolean
	return ownActive
end

local function fire(name: string, ...: any)
	if ownActive and name ~= "Jackpot" then
		local b = select(1, ...)
		if type(b) == "table" and b.own == false then
			return
		end
	end
	local list = signals[name]
	if not list then
		return
	end
	for _, fn in list do
		local ok, err = pcall(fn, ...)
		if not ok then
			warn("[MBD] Balls." .. name .. ": " .. tostring(err))
		end
	end
end

local function makePart(i: number): BasePart
	local p = Instance.new("Part")
	p.Name = "Ball" .. i
	p.Shape = Enum.PartType.Ball
	p.Size = Vector3.one * (Theme.Ball.Diameter or 5)
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Theme.Ball.Material or Enum.Material.SmoothPlastic
	p.Color = Theme.Colors.MegaBall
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
	local bb = Instance.new("BillboardGui")
	bb.Name = "Badge"
	bb.Size = UDim2.fromScale(7, 3.2)
	bb.StudsOffsetWorldSpace = Vector3.new(0, 4.2, 0)
	bb.LightInfluence = 0
	bb.Enabled = false
	bb.Adornee = p
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.Padding = UDim.new(0.04, 0)
	list.Parent = bb
	for order, name in { "Weight", "Ring" } do
		local l = Instance.new("TextLabel")
		l.Name = name
		l.LayoutOrder = order
		l.BackgroundTransparency = 1
		l.Size = UDim2.fromScale(0.48, 1)
		l.Font = Theme.UI.Font
		l.TextScaled = true
		l.TextColor3 = if name == "Weight" then Theme.Colors.Flash else Theme.Colors.Gold
		l.TextStrokeTransparency = 0
		l.TextStrokeColor3 = Theme.UI.TextStroke
		l.Visible = false
		local sc = Instance.new("UIScale")
		sc.Parent = l
		l.Parent = bb
	end
	bb.Parent = p
	Cosmetics.prepare(p)
	return p
end

local makePartRef: (number) -> BasePart

local function muteFx(p: BasePart)
	for _, e in p:GetDescendants() do
		if e:IsA("ParticleEmitter") or e:IsA("Trail") or e:IsA("PointLight") or e:IsA("Highlight") then
			(e :: any).Enabled = false
		elseif e:IsA("BillboardGui") then
			e.Enabled = false
		end
	end
end

local function takePart(): BasePart?
	local p = table.remove(pool)
	if not p and created < POOL_MAX and poolFolder then
		created += 1
		p = makePartRef(created)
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
	Cosmetics.clear(p)
	for _, h in p:GetChildren() do
		if h:IsA("Highlight") then
			h:Destroy()
		end
	end
	local bb = p:FindFirstChild("Badge")
	if bb and bb:IsA("BillboardGui") then
		bb.Enabled = false
	end
	table.insert(pool, p)
end

local function styleBall(b: Ball)
	local p = b.part
	if not p then
		return
	end
	-- Shape (owner 2026-12-13; visual only), then skin + trail from the header (everyone's balls); a gold ball
	-- sparkles in its last ring's colour.
	Cosmetics.shape(p, tonumber(b.msg.shape))
	Cosmetics.apply(p, tonumber(b.msg.skin), tonumber(b.msg.trail), b.own, if b.golden then b.gem else nil)
	b.cycle = Cosmetics.hasCycle(tonumber(b.msg.skin))
	-- load scaling (owner patch 3: 75 balls per pour)
	local own, others = 0, 0
	for _, o in live do
		if o.spawned and not o.landed then
			if o.own then
				own += 1
			else
				others += 1
			end
		end
	end
	if b.own and own > OWN_FX_FULL then
		local f = OWN_FX_FULL / own
		for _, n in { "SkinFx", "TrailFx", "GoldFx" } do
			local e = p:FindFirstChild(n)
			if e and e:IsA("ParticleEmitter") then
				e.Rate *= f
			end
		end
	end
	if not b.own then
		local tr = p:FindFirstChildOfClass("Trail")
		if tr and others > OTHER_TRAIL_MAX then
			tr.Enabled = false
		end
		if b.hidden then
			muteFx(p)
		end
	end
end

local function setBadge(b: Ball, pop: string?)
	local p = b.part
	local bb = p and p:FindFirstChild("Badge")
	if not bb or not bb:IsA("BillboardGui") then
		return
	end
	local wl = bb:FindFirstChild("Weight") :: TextLabel?
	local rl = bb:FindFirstChild("Ring") :: TextLabel?
	local showW = b.w > 1.0001
	local showR = b.rings > 0
	bb.Enabled = (showW or showR) and not b.hidden
	-- Other players' badges stay smaller so a busy machine doesn't drown in numbers.
	bb.Size = if b.own then UDim2.fromScale(7, 3.2) else UDim2.fromScale(5, 2.2)
	if wl then
		wl.Visible = showW
		if showW then
			wl.Text = FallMath.fill(Content.Hud.Weight, FallMath.mult(b.w))
		end
	end
	if rl then
		rl.Visible = showR
		if showR then
			rl.Text = FallMath.fill(Content.Hud.RingMult, FallMath.ringMult(b.rings))
			rl.TextColor3 = Ctx.gem(b.gem)
		end
	end
	local target = if pop == "Weight" then wl elseif pop == "Ring" then rl else nil
	local sc = target and target:FindFirstChildOfClass("UIScale")
	if sc then
		sc.Scale = 1.6
		game:GetService("TweenService"):Create(sc, TweenInfo.new(0.2, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	end
end

function Balls.partOf(b: Ball): BasePart?
	return b.part
end

-- The jackpot ball pulses gold for everyone while the cup races to it (the message may become a jackpot on a re-send).
local function jackpotGlow(b: Ball)
	local part = b.part
	if not part or not b.msg.jackpot or part:FindFirstChild("JackpotGlow") then
		return
	end
	local h = Instance.new("Highlight")
	h.Name = "JackpotGlow"
	h.FillColor = Theme.Colors.Gold
	h.FillTransparency = 0.5
	h.OutlineColor = Theme.Colors.Flash
	h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	h.Adornee = part
	h.Parent = part
	game:GetService("TweenService"):Create(h, TweenInfo.new(0.3, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { FillTransparency = 0.95 }):Play()
end

local function renderNow(): number
	return Ctx.now() - Ctx.cfg("Net.RenderDelay", 0.12) - freezeLag
end

function Balls.renderTime(): number
	return renderNow()
end

local function absLand(msg: any): number
	local lt = tonumber(msg.landT) or 0
	if lt > 1e6 then
		return lt
	end
	return msg.t0 + lt
end

local function add(msg: any)
	if type(msg) ~= "table" or type(msg.ballId) ~= "number" or type(msg.t0) ~= "number" then
		return
	end
	local old = live[msg.ballId]
	if old then
		-- Ring Slow re-score: same path, new RingPass markers / rings / pay. Continue from where the replay is.
		old.msg = msg
		old.landAt = absLand(msg)
		old.bin = tonumber(msg.bin) or old.bin
		local t = old.vt
		local idx = 1
		local rings, gem = 0, 0
		for i, ev in msg.events or {} do
			if msg.t0 + ev.t > t then
				break
			end
			idx = i + 1
			if ev.kind == 5 and ev.id >= 1 and ev.id <= 100 then
				rings += 1
				gem = ev.id
			end
		end
		if old.spawned then
			old.nextEv = idx
			old.rings = rings
			old.gem = gem
			old.golden = rings > 0
			styleBall(old)
			setBadge(old)
			jackpotGlow(old)
		end
		return
	end
	local now = renderNow()
	local own = msg.owner == LocalPlayer.UserId
	local b: Ball = {
		msg = msg,
		own = own,
		vt = msg.t0,
		rate = 1,
		catching = false,
		nextEv = 1,
		spawned = false,
		landed = false,
		landAt = absLand(msg),
		hideAt = math.huge,
		part = nil,
		x = 0,
		y = 200,
		golden = false,
		hits = 0,
		bin = tonumber(msg.bin) or 6,
		rimSeen = false,
		rings = 0,
		gem = 0,
		w = math.max(tonumber(msg.weight) or 1, 1),
		splits = 0,
		share = 0,
		firstT = msg.t0 + (if msg.events and msg.events[1] then msg.events[1].t else 0),
		clearTrail = false,
		vortexAt = nil,
		cycle = false,
		hidden = false,
	}
	-- A child starts mid-path: its replay clock starts at its first event.
	b.vt = b.firstT
	if now > b.firstT then
		-- Late: play from event 0 and catch up within 0.3 s.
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
		if b.own and b.spawned and not b.landed then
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
		local ev = events[b.nextEv]
		if msg.t0 + ev.t > t then
			break
		end
		b.nextEv += 1
		local k = ev.kind
		if k == 2 or k == 4 or k == 13 or k == 14 or k == 15 or k == 18 or k == 21 then
			b.hits += 1
			if k == 2 or k == 4 then
				fire("Peg", b, ev, b.own)
			else
				fire("Element", b, ev, b.own, k)
			end
			-- Mega Split: each scoring hit doubles this ball's weight, at most SplitMax times (x64).
			if msg.split and b.splits < SPLIT_MAX then
				b.splits += 1
				b.w *= 2
				setBadge(b, "Weight")
				fire("Split", b, b.w, b.own)
			end
		elseif k == 3 then
			fire("Wall", b, ev, b.own)
		elseif k == 5 then
			local ring = ev.id
			if ring >= 1 and ring <= 100 then
				b.rings += 1
				b.gem = ring
				local first = not b.golden
				b.golden = true
				styleBall(b)
				setBadge(b, "Ring")
				fire("Ring", b, ev, b.own, ring, b.rings)
				if first then
					fire("Gold", b, ev, b.own)
				end
			end
		elseif k == 6 then
			if not b.rimSeen and msg.nearMiss and not msg.jackpot then
				b.rimSeen = true
				fire("NearMiss", b, ev, b.own)
			end
		elseif k == 7 then
			fire("Jackpot", b, ev, b.own)
		elseif k == 16 then
			fire("Splitter", b, ev, b.own)
		elseif k == 17 then
			-- Portal: no streak across the board. The trail is cleared and re-enabled after this frame's move.
			local p = b.part
			local tr = p and p:FindFirstChildOfClass("Trail")
			if tr then
				tr.Enabled = false
				tr:Clear()
				b.clearTrail = true
			end
			fire("Portal", b, ev, b.own, b.x, b.y)
		elseif k == 19 then
			b.vortexAt = msg.t0 + ev.t
			fire("VortexIn", b, ev, b.own)
		elseif k == 20 then
			b.vortexAt = nil
			fire("VortexOut", b, ev, b.own)
		elseif k == 8 or k == 10 then
			if not b.landed then
				b.landed = true
				b.bin = if ev.id and ev.id > 0 then ev.id else b.bin
				b.hideAt = t + LAND_LINGER
				fire("Land", b, b.bin, b.own)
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
	-- your drop is falling while any of your balls is spawned and not yet landed / settled
	local active = false
	for _, b in live do
		if b.own and not b.landed then
			active = true
			break
		end
	end
	ownActive = active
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
			continue -- hidden until its first event (children start mid-path)
		end
		if not b.spawned then
			b.spawned = true
			b.part = takePart()
			if b.part then
				Cosmetics.visible(b.part, true)
			end
			styleBall(b)
			setBadge(b)
			jackpotGlow(b)
			fire("Spawn", b, b.own)
		end
		runEvents(b, t)
		if not b.landed and t >= b.landAt then
			-- Safety: the path ended without a Land event.
			b.landed = true
			b.hideAt = t + LAND_LINGER
			fire("Land", b, b.bin, b.own)
		end
		if t >= b.hideAt then
			releasePart(b)
			live[id] = nil
			continue
		end
		if Motion then
			local ok, x, y = pcall(Motion.sample, b.msg, math.min(t, b.landAt))
			if ok and type(x) == "number" and type(y) == "number" then
				b.x = x
				b.y = y
			end
		end
		local p = b.part
		if p and not b.own then
			if active ~= b.hidden then
				b.hidden = active
				Cosmetics.visible(p, not active)
				local bb = p:FindFirstChild("Badge")
				if bb and bb:IsA("BillboardGui") then
					bb.Enabled = false
				end
				if active then
					muteFx(p)
				else
					local tr = p:FindFirstChildOfClass("Trail")
					if tr then
						tr:Clear()
					end
					styleBall(b)
					setBadge(b)
					jackpotGlow(b)
					for _, h in p:GetChildren() do
						if h:IsA("Highlight") then
							h.Enabled = true
						end
					end
				end
			end
			if active then
				continue -- hidden: no move (cheap)
			end
		end
		if p then
			local dx, dy = 0, 0
			local va = b.vortexAt
			if va then
				-- Vortex: the held ball spirals into the centre over the hold (0.8 s)
				local hold = Ctx.cfg("Elements.Vortex.Hold", 0.8)
				local u = math.clamp((t - va) / hold, 0, 1)
				local r = 2.2 * (1 - u)
				local ang = (t - va) * math.pi * 2 * 2.5
				dx, dy = math.cos(ang) * r, math.sin(ang) * r
			end
			local cf = CFrame.new(b.x + dx, b.y + dy, z)
			local extras, tilt, spin = Cosmetics.extras(p)
			if tilt and spin then
				-- shapes tumble as they fall (a ball-shaped sim underneath, so they never wedge)
				if spin.Magnitude > 0 then
					cf *= CFrame.fromAxisAngle(spin, t * 2.6 + (tonumber(b.msg.ballId) or 0) * 0.7)
				end
				cf *= tilt
			end
			table.insert(parts, p)
			table.insert(cframes, cf)
			for _, e in extras do
				table.insert(parts, e.part)
				table.insert(cframes, cf * e.off)
			end
			if b.cycle then
				Cosmetics.animate(p, tonumber(b.msg.skin), os.clock())
			end
		end
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
	end
	-- Portal: after the teleport move, start a fresh trail at the exit.
	for _, b in live do
		if b.clearTrail then
			b.clearTrail = false
			local p = b.part
			local tr = p and p:FindFirstChildOfClass("Trail")
			if tr then
				tr:Clear()
				styleBall(b)
			end
		end
	end
end

local function dropOwner(userId: number)
	for id, b in live do
		if b.msg.owner == userId then
			releasePart(b)
			live[id] = nil
		end
	end
end

function Balls.Start()
	if started then
		return
	end
	started = true
	local f = Instance.new("Folder")
	f.Name = "ClientBalls"
	f.Parent = workspace
	poolFolder = f
	makePartRef = makePart
	for i = 1, POOL_SIZE do
		local p = makePart(i)
		p.Parent = f
		table.insert(pool, p)
	end
	created = POOL_SIZE
	RunService:BindToRenderStep("MBDBalls", Enum.RenderPriority.Camera.Value - 20, step)
	Players.PlayerRemoving:Connect(function(plr)
		dropOwner(plr.UserId)
	end)
	task.spawn(function()
		local remote = Ctx.remote("Balls")
		if remote and (remote:IsA("RemoteEvent") or remote:IsA("UnreliableRemoteEvent")) then
			(remote :: any).OnClientEvent:Connect(onPacket)
		else
			warn("[MBD] Remotes.Balls not found")
		end
	end)
end

return Balls
