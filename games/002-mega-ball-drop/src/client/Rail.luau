--!strict
--[[
	Rail (client): drives YOUR character along the Drop Rail of your deck (both ends: the server starts you at the end you
	walked in from) every PreSimulation, from the server's attributes (Deck, RailT0, RailX0, RailDir). The server never
	trusts these positions: it pours at its own railX. Rev 8 (owner): the rail NEVER stops while you're on a deck
	(Deck > 0, from RailT0/RailX0/RailDir), whatever Carry or Pouring say, so you keep sliding during and after the pour.

	Also draws YOUR drop line (style "Drop line"), predicting with Motion.lineRings:
	- a Neon line from the intake straight down to the bins: white above the first ring it crosses, Gold below it
	- every ring it crosses lights up with a "x2", "x3"... tag (Rings.setLit)
	- a live "xN" tag at the intake (N = 1 + rings the line crosses right now)
	- ring-lane ticks on the deck edge: where to stand NOW to thread each ring below you (gem colours)
	- the HOME RING (the ring right under your deck, x2): a bigger marker with a "HOME x2" tag, placed where your line
	  must be at the middle of a pour started now
	- the sweep band: a translucent strip over the rail x your pour would cover if you started now (Reps balls, one
	  per Pour.Gap = 0.2 s: 3.2 s of rail travel). Start pouring when it covers the HOME marker.

	Rail.Start()
	Rail.x(): number?        your current rail x (nil when not on a deck)
	Rail.deck(): number
	Rail.lit(): { number }   the rings the line crosses right now (top first)
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Ctx = require(script.Parent.Ctx)
local FallMath = require(script.Parent.FallMath)
local Rings = require(script.Parent.Rings)

local Theme = Ctx.Theme
local Content = Ctx.Content
local LocalPlayer = Players.LocalPlayer

local Rail = {}
local drawHome: (x: number, deck: number, now: number, list: { number }) -> ()

local BEADS = 6
local beads: { BasePart } = {}
local lineTop: BasePart? = nil
local lineBottom: BasePart? = nil
local marker: BasePart? = nil
local tagGui: BillboardGui? = nil
local tagText: TextLabel? = nil
local ticks: { [number]: BasePart } = {}
local onRail = false
local currentX: number? = nil
local litList: { number } = {}
local lastLitCount = 0
local homeTick: BasePart? = nil
local homeTag: BillboardGui? = nil
local band: BasePart? = nil
local bandTag: BillboardGui? = nil

local function attr(name: string): any
	return LocalPlayer:GetAttribute(name)
end

local function num(name: string): number
	local v = attr(name)
	return if type(v) == "number" then v else 0
end

function Rail.deck(): number
	return num("Deck")
end

function Rail.x(): number?
	return currentX
end

function Rail.lit(): { number }
	return litList
end

-- Rev 8 owner note: keep sliding while releasing. The server decrements Carry per released ball (contract §1.4), so
-- Carry hits 0 at the end of every pour while you're still on the deck (until you're sent down). The rail therefore
-- NEVER stops while Deck > 0: no Carry, Pouring or PauseRail check (computeX / railDir below).


-- Seconds a full pour takes: Reps balls, one every Pour.Gap (0.2 s, owner) -> 3.2 s.
local function pourSeconds(): number
	local reps = Ctx.cfg("Pour.Reps", 16)
	local gap = Ctx.cfg("Pour.Gap", 0.2)
	return math.max(1, reps - 1) * gap + gap
end

local function computeX(): number?
	local Motion = Ctx.Motion
	local t0 = attr("RailT0")
	if not Motion or type(t0) ~= "number" or Rail.deck() <= 0 then
		return nil
	end
	local x0 = num("RailX0")
	local ok, x = pcall(Motion.railX, x0, attr("RailDir") or 1, Ctx.now() - t0)
	if ok and type(x) == "number" then
		return x
	end
	return nil
end

local function railDir(): number
	local Motion = Ctx.Motion
	local t0 = attr("RailT0")
	if not Motion or type(t0) ~= "number" or Rail.deck() <= 0 then
		return 0
	end
	local ok, d = pcall(Motion.railDir, num("RailX0"), attr("RailDir") or 1, Ctx.now() - t0)
	return if ok and type(d) == "number" then (if d < 0 then -1 else 1) else 0
end

local function setStand(hum: Humanoid?, on: boolean)
	if hum and hum.PlatformStand ~= on then
		hum.PlatformStand = on
	end
end

local function neon(name: string, size: Vector3, color: Color3): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Color = color
	p.Size = size
	p.Transparency = 1
	p.CFrame = CFrame.new(0, -400, 0)
	p.Parent = workspace
	return p
end

local function hideAll()
	for _, p in beads do
		p.Transparency = 1
	end
	for _, p in ticks do
		p.Transparency = 1
	end
	if lineTop then
		lineTop.Transparency = 1
	end
	if lineBottom then
		lineBottom.Transparency = 1
	end
	if marker then
		marker.Transparency = 1
	end
	if homeTick then
		homeTick.Transparency = 1
	end
	if homeTag then
		homeTag.Enabled = false
	end
	if band then
		band.Transparency = 1
	end
	if bandTag then
		bandTag.Enabled = false
	end
	if tagGui then
		tagGui.Enabled = false
	end
	if #litList > 0 then
		litList = {}
		Rings.setLit(litList)
	end
	lastLitCount = 0
end

local function column(p: BasePart?, x: number, yTop: number, yBot: number, z: number, t: number)
	if not p then
		return
	end
	if yTop - yBot < 0.1 then
		p.Transparency = 1
		return
	end
	local w = (Theme.DropLine and Theme.DropLine.Width) or 0.3
	p.Size = Vector3.new(w, yTop - yBot, w)
	p.CFrame = CFrame.new(x, (yTop + yBot) / 2, z)
	p.Transparency = t
end

local function ringY(k: number): number
	local r = Ctx.lay("Rings." .. k, nil)
	if type(r) == "table" and type(r.y) == "number" then
		return r.y
	end
	return Rings.pos(k).Y
end

-- The HOME RING marker and the predicted sweep band (rev 8b; owner: 0.2 s per ball, so a 3.2 s band).
local function railAt(dt: number): number?
	local Motion = Ctx.Motion
	local t0 = attr("RailT0")
	if not Motion or type(t0) ~= "number" then
		return nil
	end
	local ok, x = pcall(Motion.railX, num("RailX0"), attr("RailDir") or 1, Ctx.now() + dt - t0)
	return if ok and type(x) == "number" then x else nil
end

drawHome = function(x: number, deck: number, now: number, list: { number })
	local Motion = Ctx.Motion
	local ht, hg, b, bg = homeTick, homeTag, band, bandTag
	if not ht or not hg or not b or not bg then
		return
	end
	local deckY = Ctx.deckTop(deck)
	local z = Ctx.GlassZ + 1.2
	local dur = pourSeconds()
	-- the band: every rail x a pour started now would release from (ping-pong aware)
	local lo, hi = x, x
	if attr("Pouring") ~= true then
		for i = 1, 8 do
			local rx = railAt(dur * i / 8)
			if rx then
				lo = math.min(lo, rx)
				hi = math.max(hi, rx)
			end
		end
	else
		lo, hi = x - 0.5, x + 0.5
	end
	local w = math.max(hi - lo, 1)
	b.Size = Vector3.new(w, 0.2, 2.6)
	b.CFrame = CFrame.new((lo + hi) / 2, deckY + 0.22, z)
	b.Transparency = if attr("Pouring") == true then 1 else 0.55
	bg.Enabled = attr("Pouring") ~= true
	-- the home marker: where the line must be at the middle of that pour to thread the ring under this deck
	local okA, arr = false, nil
	if Motion and type(Motion.arrive) == "function" then
		okA, arr = pcall(Motion.arrive, deck, deck)
	end
	local tx = if okA and type(arr) == "number" then Rings.x(deck, now + dur / 2 + arr) else nil
	local R = Ctx.Config.Rings
	if not tx or (R and (tx < (R.XMin or -45) - 1 or tx > (R.XMax or 45) + 1)) then
		ht.Transparency = 1
		hg.Enabled = false
		return
	end
	local covered = tx >= lo and tx <= hi
	local lit = table.find(list, deck) ~= nil
	ht.Color = Ctx.gem(deck)
	ht.Size = if lit or covered then Vector3.new(2.2, 0.7, 3) else Vector3.new(1.6, 0.55, 2.4)
	ht.CFrame = CFrame.new(tx, deckY + 0.4, z)
	ht.Transparency = 0
	hg.Enabled = true
	b.Color = if covered then Theme.Colors.Gold else Theme.Colors.Flash
end

local function drawLine(x: number, deck: number, t: number)
	local Motion = Ctx.Motion
	local spawnY = Ctx.deckTop(deck) + 2.5
	local z = Ctx.GlassZ + 0.35
	local a = workspace:GetAttributes()
	local now = Ctx.now()
	local reach = 0
	local s = Ctx.state
	if type(s) == "table" and type(s.ringReach) == "number" then
		reach = s.ringReach
	end
	local list: { number } = {}
	if Motion then
		local ok, res = pcall(Motion.lineRings, deck, x, now, a, reach)
		if ok and type(res) == "table" then
			list = res
		end
	end
	litList = list
	Rings.setLit(list)
	local DL = Theme.DropLine or { Above = Theme.Colors.Flash, Below = Theme.Colors.Gold }
	local firstY = if list[1] then ringY(list[1]) else nil
	local bottomY = 6
	if firstY then
		column(lineTop, x, spawnY, firstY, z, 0.1)
		column(lineBottom, x, firstY, bottomY, z, 0)
	else
		column(lineTop, x, spawnY, bottomY, z, 0.35)
		if lineBottom then
			lineBottom.Transparency = 1
		end
	end
	if lineTop then
		lineTop.Color = DL.Above
	end
	if lineBottom then
		lineBottom.Color = DL.Below
	end
	-- Beads scroll downward over the top part so the line feels alive.
	local span = math.max(4, spawnY - (firstY or bottomY))
	for i, p in beads do
		local off = ((t * 14) + (i - 1) * span / BEADS) % span
		p.CFrame = CFrame.new(x, spawnY - off, z + 0.05)
		p.Transparency = 0.15
		p.Color = if firstY then Theme.Colors.Gold else Theme.Colors.Flash
	end
	local m = marker
	if m then
		m.CFrame = CFrame.new(x, spawnY, z)
		m.Transparency = 0.15
		m.Color = if firstY then Ctx.gem(list[1]) else Theme.Colors.Flash
	end
	-- The live xN tag at the intake.
	local g, tt = tagGui, tagText
	if g and tt then
		g.Enabled = true
		local n = FallMath.ringMult(#list)
		tt.Text = FallMath.fill(Content.Hud.RingMult, n)
		tt.TextColor3 = if list[1] then Ctx.gem(list[#list]) else Theme.Colors.TextDim
		if #list > lastLitCount then
			local sc = tt:FindFirstChildOfClass("UIScale")
			if sc then
				sc.Scale = 1.45
				TweenService:Create(sc, TweenInfo.new(0.18, Enum.EasingStyle.Back), { Scale = 1 }):Play()
			end
			Ctx.emit("LineLit", #list)
		end
	end
	lastLitCount = #list
	-- Ring-lane ticks: x where the line must be NOW to thread ring k (its arrival time ahead).
	local R = Ctx.Config.Rings
	for k = 1, Ctx.floors() do
		local tick = ticks[k]
		if not tick then
			continue
		end
		if k > deck or not Motion or type(Motion.arrive) ~= "function" then
			tick.Transparency = 1
			continue
		end
		local okA, arr = pcall(Motion.arrive, deck, k)
		local tx = if okA and type(arr) == "number" then Rings.x(k, now + arr) else nil
		if not tx or (R and (tx < R.XMin - 1 or tx > R.XMax + 1)) then
			tick.Transparency = 1
			continue
		end
		local lit = table.find(list, k) ~= nil
		tick.Size = if lit then Vector3.new(1.2, 0.5, 2) else Vector3.new(0.8, 0.35, 1.4)
		tick.CFrame = CFrame.new(tx, Ctx.deckTop(deck) + 0.3 + 0.08 * k, Ctx.GlassZ + 1.2)
		tick.Transparency = if lit then 0 else 0.3
		if k == deck then
			tick.Transparency = 1 -- the home ring has its own, bigger marker
		end
	end
	drawHome(x, deck, now, list)
end

local function step(_dt: number)
	local char = LocalPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hrp or not hrp:IsA("BasePart") then
		currentX = nil
		hideAll()
		return
	end
	local deck = Rail.deck()
	local x = computeX()
	currentX = x
	if x and deck > 0 and num("Carry") > 0 then
		drawLine(x, deck, os.clock())
	else
		hideAll()
	end
	if x and deck > 0 then
		onRail = true
		setStand(hum, true)
		local pos = Vector3.new(x, Ctx.deckTop(deck) + 3, Ctx.deckZ(deck))
		local Layout = Ctx.Layout
		if type(Layout.railPos) == "function" then
			local ok, p = pcall(Layout.railPos, deck, x)
			if ok and typeof(p) == "Vector3" then
				pos = p
			end
		end
		local dir = railDir()
		-- Face the board (-Z), leaning slightly into the direction of travel.
		hrp.CFrame = CFrame.lookAt(pos, pos + Vector3.new(dir * 0.15, 0, -1))
		hrp.AssemblyLinearVelocity = Vector3.new(dir * Ctx.cfg("Rail.Speed", 14), 0, 0)
	elseif onRail then
		onRail = false
		setStand(hum, false)
	end
end

function Rail.Start()
	for i = 1, BEADS do
		beads[i] = neon("DropLineBead" .. i, Vector3.new(0.55, 1.4, 0.55), Theme.Colors.Flash)
	end
	lineTop = neon("DropLineTop", Vector3.new(0.3, 1, 0.3), Theme.Colors.Flash)
	lineBottom = neon("DropLineBottom", Vector3.new(0.3, 1, 0.3), Theme.Colors.Gold)
	local m = neon("DropMarker", Vector3.one * 2, Theme.Colors.Flash)
	m.Shape = Enum.PartType.Ball
	marker = m
	for k = 1, Ctx.floors() do
		ticks[k] = neon("RingLaneTick" .. k, Vector3.new(0.8, 0.35, 1.4), Ctx.gem(k))
	end
	local bb = Instance.new("BillboardGui")
	bb.Name = "LineTag"
	bb.Size = UDim2.fromOffset(110, 56)
	bb.StudsOffsetWorldSpace = Vector3.new(0, 3.2, 0)
	bb.AlwaysOnTop = true
	bb.LightInfluence = 0
	bb.Enabled = false
	bb.Adornee = m
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(1, 1)
	t.Font = Theme.UI.Font
	t.TextScaled = true
	t.TextColor3 = Theme.Colors.Flash
	t.TextStrokeTransparency = 0
	t.TextStrokeColor3 = Theme.UI.TextStroke
	local sc = Instance.new("UIScale")
	sc.Parent = t
	t.Parent = bb
	bb.Parent = m
	tagGui = bb
	tagText = t

	-- Home marker + sweep band
	local ht = neon("HomeRingMarker", Vector3.new(1.6, 0.55, 2.4), Theme.Colors.Gold)
	homeTick = ht
	local function tag(adornee: BasePart, text: string, color: Color3, offset: Vector3): BillboardGui
		local g = Instance.new("BillboardGui")
		g.Size = UDim2.fromOffset(120, 30)
		g.StudsOffsetWorldSpace = offset
		g.AlwaysOnTop = true
		g.LightInfluence = 0
		g.Enabled = false
		g.Adornee = adornee
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.Size = UDim2.fromScale(1, 1)
		l.Font = Theme.UI.Font
		l.TextScaled = true
		l.Text = text
		l.TextColor3 = color
		l.TextStrokeTransparency = 0
		l.TextStrokeColor3 = Theme.UI.TextStroke
		l.Parent = g
		g.Parent = adornee
		return g
	end
	homeTag = tag(ht, Content.Hud.HomeMarker, Theme.Colors.Gold, Vector3.new(0, 1.6, 0))
	local bd = neon("SweepBand", Vector3.new(16, 0.2, 2.6), Theme.Colors.Flash)
	band = bd
	bandTag = tag(bd, Content.Hud.SweepBand, Theme.Colors.Flash, Vector3.new(0, -1.4, 0))
	RunService.PreSimulation:Connect(step)
end

return Rail
