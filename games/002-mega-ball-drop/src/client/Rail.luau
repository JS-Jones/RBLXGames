--!strict
--[[
	Rail (client): drives YOUR character along the Drop Rail of your deck (both ends: the server starts you at the end you
	walked in from) every PreSimulation, from the server's attributes (Deck, RailT0, RailX0, RailDir). The server never
	trusts these positions: it pours at its own railX. The rail is STOPPED while Pouring or when Carry is 0 (server
	Trips rule); a DROP press freezes it locally at once so the line doesn't drift before the server confirms.

	Also draws YOUR drop line (style "Drop line"), predicting with Motion.lineRings:
	- a Neon line from the intake straight down to the bins: white above the first ring it crosses, Gold below it
	- every ring it crosses lights up with a "x2", "x3"... tag (Rings.setLit)
	- a live "xN" tag at the intake (N = 1 + rings the line crosses right now)
	- ring-lane ticks on the deck edge: where to stand NOW to thread each ring below you (gem colours)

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
local heldAt: number? = nil
local heldX: number? = nil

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

local function stopped(): boolean
	return attr("Pouring") == true or num("Carry") <= 0
end

local function computeX(): number?
	local Motion = Ctx.Motion
	local t0 = attr("RailT0")
	if not Motion or type(t0) ~= "number" or Rail.deck() <= 0 then
		return nil
	end
	local x0 = num("RailX0")
	if stopped() then
		heldAt = nil
		return x0
	end
	-- Local prediction: hold where the press happened until the server confirms (Pouring) or 0.6 s pass (refused).
	if heldAt and heldX then
		if os.clock() - heldAt < 0.6 then
			return heldX
		end
		heldAt = nil
	end
	local ok, x = pcall(Motion.railX, x0, attr("RailDir") or 1, Ctx.now() - t0)
	if ok and type(x) == "number" then
		return x
	end
	return nil
end

local function railDir(): number
	local Motion = Ctx.Motion
	local t0 = attr("RailT0")
	if not Motion or type(t0) ~= "number" or stopped() then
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
	end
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
		heldAt = nil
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

	Ctx.on("DropHeld", function(on: boolean)
		if on and Rail.deck() > 0 and not stopped() then
			heldAt = os.clock()
			heldX = currentX
		elseif not on and attr("Pouring") ~= true then
			heldAt = nil
		end
	end)
	RunService.PreSimulation:Connect(step)
end

return Rail
