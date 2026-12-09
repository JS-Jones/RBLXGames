--!strict
--[[
	Machine (client): moves the shared Jackpot Bin and Gold Ring from workspace attributes every frame, shows
	LINED UP, flashes pegs and bins, hides unlocked deck bars, and plays the server-wide ticket fountain.

	Machine.Start()
	Machine.flashPeg(id, color?, own?): Vector3?   flash a peg/kicker white (or `color`); returns its world position
	Machine.pegPos(id): Vector3?
	Machine.flashBin(bin, color?)                   Machine.binPos(bin): Vector3     Machine.binText(bin): string?
	Machine.cupPos(): Vector3                       Machine.cupX(t?): number
	Machine.ringPart(): BasePart?                   Machine.ringLaneX(): number?
	Machine.linedUp(): boolean
	Machine.fountain(seconds)                       ticket rain from the crown (everyone)
	Machine.shatterLock(deck)                       sparkle + hide that deck's lock bar
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local Ctx = require(script.Parent.Ctx)
local FallMath = require(script.Parent.FallMath)

local Theme = Ctx.Theme
local Machine = {}

local model: Instance? = nil
local pegs: { [number]: BasePart } = {}
local pegBase: { [BasePart]: { color: Color3, material: Enum.Material } } = {}
local pegTweens: { [BasePart]: Tween } = {}
local bins: { [number]: BasePart } = {}
local cup: Model? = nil
local cupBase: CFrame? = nil
local ring: Model? = nil
local ringBase: CFrame? = nil
local ringParts: { BasePart } = {}
local lastLaneX: number? = nil
local lined = false
local cupHighlight: Highlight? = nil
local ringHighlight: Highlight? = nil
local hiddenLocks: { [number]: boolean } = {}

local function attrs(): { [string]: any }
	return workspace:GetAttributes()
end

function Machine.cupX(t: number?): number
	local Motion = Ctx.Motion
	local a = attrs()
	local now = t or Ctx.now()
	if Motion and type(a.CupT0) == "number" then
		local ok, x = pcall(Motion.cupAt, a, now)
		if ok and type(x) == "number" then
			return x
		end
	end
	return 0
end

function Machine.cupPos(): Vector3
	return Vector3.new(Machine.cupX(), 9, Ctx.BoardZ)
end

function Machine.ringLaneX(): number?
	return lastLaneX
end

function Machine.ringPart(): BasePart?
	return if ring then ring.PrimaryPart else nil
end

function Machine.linedUp(): boolean
	return lined
end

function Machine.pegPos(id: number): Vector3?
	local p = pegs[id]
	if p then
		return Vector3.new(p.Position.X, p.Position.Y, Ctx.GlassZ)
	end
	local x, y = FallMath.pegPos(id)
	if x and y then
		return Vector3.new(x, y, Ctx.GlassZ)
	end
	return nil
end

function Machine.flashPeg(id: number, color: Color3?): Vector3?
	local p = pegs[id]
	if p then
		local base = pegBase[p]
		if not base then
			base = { color = p.Color, material = p.Material }
			pegBase[p] = base
		end
		local old = pegTweens[p]
		if old then
			old:Cancel()
		end
		local f = Theme.Fall.PegFlash
		p.Color = color or f.Color
		p.Material = Enum.Material.Neon
		local tw = TweenService:Create(p, TweenInfo.new(f.Fade, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, f.Hold), { Color = base.color })
		pegTweens[p] = tw
		tw.Completed:Once(function(state)
			if state == Enum.PlaybackState.Completed then
				p.Material = base.material
				pegTweens[p] = nil
			end
		end)
		tw:Play()
	end
	return Machine.pegPos(id)
end

function Machine.binPos(bin: number): Vector3
	local p = bins[bin]
	if p then
		return Vector3.new(p.Position.X, 4, Ctx.GlassZ)
	end
	return Vector3.new(-60 + 10 * bin, 4, Ctx.GlassZ)
end

function Machine.binText(bin: number): string?
	local p = bins[bin]
	if not p then
		return nil
	end
	local v = p:FindFirstChild("Value", true)
	if v and v:IsA("TextLabel") then
		return v.Text
	end
	return nil
end

function Machine.flashBin(bin: number, color: Color3?)
	local p = bins[bin]
	if not p then
		return
	end
	local c = color or Theme.Bins[bin] or Theme.Colors.Flash
	local baseColor = p.Color
	local baseMat = p.Material
	p.Color = Theme.Colors.Flash
	p.Material = Enum.Material.Neon
	local tw = TweenService:Create(p, TweenInfo.new(0.35), { Color = c })
	tw.Completed:Once(function()
		p.Color = baseColor
		p.Material = baseMat
	end)
	tw:Play()
end

-- A tall neon light beam up a bin's column (the ×25 landing).
function Machine.beam(bin: number)
	local pos = Machine.binPos(bin)
	local b = Instance.new("Part")
	b.Name = "BinBeam"
	b.Anchored = true
	b.CanCollide = false
	b.CanQuery = false
	b.CanTouch = false
	b.CastShadow = false
	b.Material = Enum.Material.Neon
	b.Color = Theme.Bins[bin] or Theme.Colors.Gold
	b.Size = Vector3.new(8, 120, 1)
	b.CFrame = CFrame.new(pos.X, 60, Ctx.BoardZ + 2)
	b.Transparency = 0.25
	b.Parent = workspace
	TweenService:Create(b, TweenInfo.new(0.9, Enum.EasingStyle.Quad), { Transparency = 1, Size = Vector3.new(1, 120, 1) }):Play()
	Debris:AddItem(b, 1)
end

function Machine.fountain(seconds: number)
	local anchor = model and model:FindFirstChild("Fountain", true)
	local origin = if anchor and anchor:IsA("BasePart") then anchor.Position else Vector3.new(0, 128, Ctx.BoardZ)
	local colors = Theme.Fall.Tickets
	local rng = Random.new()
	task.spawn(function()
		local t0 = os.clock()
		while os.clock() - t0 < seconds do
			for _ = 1, 4 do
				local p = Instance.new("Part")
				p.Name = "Ticket"
				p.Size = Vector3.new(1.6, 0.15, 0.9)
				p.Material = Enum.Material.Neon
				p.Color = colors[rng:NextInteger(1, #colors)]
				p.CanCollide = false
				p.CanQuery = false
				p.CanTouch = false
				p.CastShadow = false
				p.CFrame = CFrame.new(origin) * CFrame.Angles(rng:NextNumber(0, 6.28), rng:NextNumber(0, 6.28), 0)
				p.AssemblyLinearVelocity = Vector3.new(rng:NextNumber(-28, 28), rng:NextNumber(45, 75), rng:NextNumber(5, 40))
				p.AssemblyAngularVelocity = Vector3.new(rng:NextNumber(-12, 12), rng:NextNumber(-12, 12), rng:NextNumber(-12, 12))
				p.Parent = workspace
				Debris:AddItem(p, 3.5)
			end
			task.wait(0.06)
		end
	end)
end

local function lockModel(deck: number): Instance?
	local decks = model and model:FindFirstChild("Decks")
	return decks and decks:FindFirstChild("Lock_" .. deck)
end

local function hideLock(deck: number)
	if hiddenLocks[deck] then
		return
	end
	local lock = lockModel(deck)
	if not lock then
		return
	end
	hiddenLocks[deck] = true
	local list = lock:GetDescendants()
	table.insert(list, lock)
	for _, d in list do
		if d:IsA("BasePart") then
			d.Transparency = 1
			d.CanCollide = false
		elseif d:IsA("SurfaceGui") or d:IsA("BillboardGui") or d:IsA("Light") then
			(d :: any).Enabled = false
		end
	end
end

function Machine.shatterLock(deck: number)
	local lock = lockModel(deck)
	local pos: Vector3? = nil
	if lock and lock:IsA("BasePart") then
		pos = lock.Position
	elseif lock and lock:IsA("Model") then
		pos = lock:GetPivot().Position
	end
	if pos then
		local rng = Random.new()
		for _ = 1, 24 do
			local p = Instance.new("Part")
			p.Size = Vector3.new(0.8, 0.8, 0.8)
			p.Material = Enum.Material.Neon
			p.Color = Theme.Colors.Pink
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.CFrame = CFrame.new(pos + Vector3.new(0, rng:NextNumber(-3, 3), rng:NextNumber(-3, 3)))
			p.AssemblyLinearVelocity = Vector3.new(rng:NextNumber(-20, 20), rng:NextNumber(10, 35), rng:NextNumber(-20, 20))
			p.Parent = workspace
			Debris:AddItem(p, 1.6)
		end
	end
	hideLock(deck)
end

local function applyLocks(state: any)
	if type(state) ~= "table" or type(state.decks) ~= "table" then
		return
	end
	for d = 2, 3 do
		if state.decks[d] == true then
			hideLock(d)
		end
	end
end

local function highlight(target: Instance?, color: Color3): Highlight?
	if not target then
		return nil
	end
	local h = Instance.new("Highlight")
	h.FillTransparency = 1
	h.OutlineColor = color
	h.OutlineTransparency = 1
	h.DepthMode = Enum.HighlightDepthMode.Occluded
	h.Adornee = target
	h.Parent = target
	return h
end

local blinkT = 0
local function step(dt: number)
	local now = Ctx.now()
	local Motion = Ctx.Motion
	local a = attrs()
	-- Cup
	local c = cup
	local cb = cupBase
	if c and cb then
		local x = Machine.cupX(now)
		c:PivotTo(CFrame.new(x, cb.Position.Y, cb.Position.Z) * cb.Rotation)
	end
	-- Ring
	local r = ring
	local rb = ringBase
	if r and rb and Motion then
		-- ringAt is nil inside the move window (no pass test); ringDrawX slides the ring between lanes.
		local ok, laneX = pcall(Motion.ringAt, a, now)
		if ok and type(laneX) == "number" then
			lastLaneX = laneX
		end
		local okD, drawX = pcall(Motion.ringDrawX, a, now)
		local x = if okD and type(drawX) == "number" then drawX else (lastLaneX or rb.Position.X)
		r:PivotTo(CFrame.new(x, rb.Position.Y, rb.Position.Z) * rb.Rotation)
		-- Blink during the 3 s warning before a move.
		local moveAt = a.RingMoveAt
		local blinking = type(moveAt) == "number" and now > moveAt - 3 and now < moveAt
		if blinking then
			blinkT += dt
		end
		local mod = if blinking and (blinkT * 6) % 2 < 1 then 0.7 else 0
		for _, part in ringParts do
			part.LocalTransparencyModifier = mod
		end
	end
	-- LINED UP (shared)
	local nowLined = false
	if Motion then
		-- Predictive: the cup where it will be when a ball poured now from your deck arrives.
		local deck = Players.LocalPlayer:GetAttribute("Deck")
		local d = if type(deck) == "number" and deck > 0 then deck else nil
		local ok, v = pcall(Motion.linedUp, now, a, d)
		nowLined = ok and v == true
	end
	if nowLined ~= lined then
		lined = nowLined
		Ctx.emit("LinedUp", lined)
	end
	local pulse = if lined then 0.5 + 0.5 * math.sin(now * 10) else 1
	if cupHighlight then
		cupHighlight.OutlineTransparency = if lined then 1 - pulse else 1
	end
	if ringHighlight then
		ringHighlight.OutlineTransparency = if lined then 1 - pulse else 1
	end
end

local function index(m: Instance)
	local pegFolder = m:FindFirstChild("Pegs")
	if pegFolder then
		for _, p in pegFolder:GetChildren() do
			local id = p:GetAttribute("PegId")
			if p:IsA("BasePart") and type(id) == "number" then
				pegs[id] = p
			end
		end
	end
	local kick = m:FindFirstChild("Kickers")
	if kick then
		for _, p in kick:GetDescendants() do
			local id = p:GetAttribute("PegId")
			if p:IsA("BasePart") and type(id) == "number" then
				pegs[id] = p
			end
		end
	end
	local binFolder = m:FindFirstChild("Bins")
	if binFolder then
		for _, p in binFolder:GetChildren() do
			local b = p:GetAttribute("Bin")
			if p:IsA("BasePart") and type(b) == "number" then
				bins[b] = p
			end
		end
	end
	local jb = m:FindFirstChild("JackpotBin")
	if jb and jb:IsA("Model") then
		cup = jb
		cupBase = jb:GetPivot()
		cupHighlight = highlight(jb, Theme.Colors.Flash)
	end
	local gr = m:FindFirstChild("GoldRing")
	if gr and gr:IsA("Model") then
		ring = gr
		ringBase = gr:GetPivot()
		table.clear(ringParts)
		for _, d in gr:GetDescendants() do
			if d:IsA("BasePart") and (d == gr.PrimaryPart or string.find(d.Name, "Segment", 1, true)) then
				table.insert(ringParts, d)
			end
		end
		ringHighlight = highlight(gr, Theme.Colors.Flash)
	end
end

function Machine.Start()
	task.spawn(function()
		local world = workspace:WaitForChild("World", 60)
		local m = world and world:WaitForChild("Machine", 30)
		if not m then
			warn("[MBD] workspace.World.Machine not found")
			return
		end
		model = m
		-- Pegs and bins may stream in a moment after the model; index a few times.
		for _ = 1, 3 do
			index(m)
			task.wait(1)
		end
		applyLocks(Ctx.state)
	end)
	RunService:BindToRenderStep("MBDMachine", Enum.RenderPriority.Camera.Value - 30, step)
	Ctx.on("State", applyLocks)
	Ctx.on("GE:DeckUnlocked", function(p: any)
		if type(p) == "table" and type(p.deck) == "number" then
			Machine.shatterLock(p.deck)
		end
	end)
	Ctx.on("Fx:Jackpot", function()
		Machine.fountain(3)
	end)
end

return Machine
