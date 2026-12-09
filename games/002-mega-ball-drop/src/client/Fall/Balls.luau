--!strict
--[[
	Fall/Balls: replays EVERY player's balls from the server's path events (contract §1.1, §4.2, §8).

	Balls.Start()
	Balls.on(signal, fn): () -> ()   signals (fired synchronously while rendering):
		"Spawn"    (ball, own)            the ball appears (its t0 passed)
		"Peg"      (ball, ev, own)        a Peg (2) or Kicker (4) event passed
		"Wall"     (ball, ev, own)
		"Gold"     (ball, ev, own)        RingPass (5): the ball turns gold
		"NearMiss" (ball, ev, own)        the first CupRim (6) of a near-miss ball (no jackpot)
		"Jackpot"  (ball, ev, own)        Jackpot (7)
		"Kicked"   (ball, ev, own)        Kicked (12): the cup's open roll failed and kicked the gold ball out
		"Land"     (ball, bin, own)       Land (8) or Settle (10)
	Balls.own(): { Ball }            your own balls not yet landed (camera framing)
	Balls.freeze(seconds)            holds render time (jackpot freeze), then catches up at 2.5x
	Balls.partOf(ball): BasePart?

	Rendering: render time = GetServerTimeNow() - Config.Net.RenderDelay - freezeLag. A path that arrives late
	plays from event 0 and catches up to render time within 0.3 s (time-scaled), never skipping. Motion.sample is
	called with ABSOLUTE server time (the same clock as msg.t0). landT is treated as an offset from t0 unless it is
	already an absolute time (> 1e6).
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Ctx = require(script.Parent.Parent.Ctx)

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
}

local POOL_SIZE = 160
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
			warn("[MBD] Balls." .. name .. ": " .. tostring(err))
		end
	end
end

local function trailColor(): Color3
	return Theme.Colors.Peg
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
	return p
end

local function takePart(): BasePart?
	return table.remove(pool)
end

local function releasePart(b: Ball)
	local p = b.part
	if not p then
		return
	end
	b.part = nil
	p.Transparency = 1
	p.CFrame = CFrame.new(0, -500, 0)
	local tr = p:FindFirstChildOfClass("Trail")
	if tr then
		tr.Enabled = false
	end
	local h = p:FindFirstChildOfClass("Highlight")
	if h then
		h:Destroy()
	end
	table.insert(pool, p)
end

local function styleBall(b: Ball)
	local p = b.part
	if not p then
		return
	end
	if b.golden then
		p.Color = Theme.Ball.Gold.Color
		p.Material = Theme.Ball.Gold.Material
	else
		p.Material = Theme.Ball.Material or Enum.Material.SmoothPlastic
		p.Color = if b.own then trailColor() else Theme.Colors.MegaBall
	end
	local tr = p:FindFirstChildOfClass("Trail")
	if tr then
		local c = if b.golden then Theme.Colors.Gold else trailColor()
		tr.Color = ColorSequence.new(c, Theme.Colors.Flash)
		tr.Enabled = b.own or b.golden
	end
end

function Balls.partOf(b: Ball): BasePart?
	return b.part
end

local function renderNow(): number
	return Ctx.now() - Ctx.cfg("Net.RenderDelay", 0.12) - freezeLag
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
	if live[msg.ballId] then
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
	}
	if now > msg.t0 then
		-- Late: play from event 0 and catch up within 0.3 s.
		b.catching = true
		b.rate = 1 + (now - msg.t0) / CATCHUP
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
		if k == 2 or k == 4 then
			b.hits += 1
			fire("Peg", b, ev, b.own)
		elseif k == 3 then
			fire("Wall", b, ev, b.own)
		elseif k == 5 then
			if not b.golden then
				b.golden = true
				styleBall(b)
				fire("Gold", b, ev, b.own)
			end
		elseif k == 6 then
			if not b.rimSeen and msg.nearMiss and not msg.jackpot and not msg.kicked then
				b.rimSeen = true
				fire("NearMiss", b, ev, b.own)
			end
		elseif k == 7 then
			fire("Jackpot", b, ev, b.own)
		elseif k == 12 then
			fire("Kicked", b, ev, b.own)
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
		if t < b.msg.t0 then
			continue
		end
		if not b.spawned then
			b.spawned = true
			b.part = takePart()
			if b.part then
				b.part.Transparency = 0
			end
			styleBall(b)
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
		if p then
			table.insert(parts, p)
			table.insert(cframes, CFrame.new(b.x, b.y, z))
		end
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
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
	for i = 1, POOL_SIZE do
		local p = makePart(i)
		p.Parent = f
		table.insert(pool, p)
	end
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
