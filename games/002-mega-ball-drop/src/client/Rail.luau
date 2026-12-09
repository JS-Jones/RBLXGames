--!strict
--[[
	Rail: drives YOUR character along the Drop Rail (Motion.railX) and down the slide (Motion.slidePos) every
	PreSimulation, from the server's attributes (Deck, RailT0, RailX0, RailDir / SlideT0, SlideDeck). The server
	never trusts these positions: it pours at its own railX(now) and PivotTo's you at the slide exit.
	Also draws your drop line (a dashed neon column) where your balls will enter.

	Rail.Start()
	Rail.x(): number?        your current rail x (nil when not on a deck)
	Rail.deck(): number
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")

local Ctx = require(script.Parent.Ctx)

local Theme = Ctx.Theme
local LocalPlayer = Players.LocalPlayer

local Rail = {}

local DASHES = 7
local dashes: { BasePart } = {}
local marker: BasePart? = nil
local onRail = false
local sliding = false
local lastSlidePos: Vector3? = nil
local currentX: number? = nil

local function attr(name: string): any
	return LocalPlayer:GetAttribute(name)
end

function Rail.deck(): number
	local d = attr("Deck")
	return if type(d) == "number" then d else 0
end

function Rail.x(): number?
	return currentX
end

local function computeX(): number?
	local Motion = Ctx.Motion
	local t0 = attr("RailT0")
	if not Motion or type(t0) ~= "number" or Rail.deck() <= 0 then
		return nil
	end
	local ok, x = pcall(Motion.railX, attr("RailX0") or 0, attr("RailDir") or 1, Ctx.now() - t0)
	if ok and type(x) == "number" then
		return x
	end
	return nil
end

local function railDir(): number
	-- Direction of travel right now: sample a moment ahead.
	local Motion = Ctx.Motion
	local t0 = attr("RailT0")
	if not Motion or type(t0) ~= "number" then
		return 1
	end
	local ok, d = pcall(Motion.railDir, attr("RailX0") or 0, attr("RailDir") or 1, Ctx.now() - t0)
	return if ok and type(d) == "number" and d < 0 then -1 else 1
end

local function setStand(hum: Humanoid?, on: boolean)
	if hum and hum.PlatformStand ~= on then
		hum.PlatformStand = on
	end
end

local function makeDash(i: number): BasePart
	local p = Instance.new("Part")
	p.Name = "DropLine" .. i
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Color = Theme.Colors.Pink
	p.Size = Vector3.new(0.5, 2.2, 0.5)
	p.Transparency = 1
	p.Parent = workspace
	return p
end

local function showLine(x: number?, deck: number, t: number)
	local visible = x ~= nil and deck > 0 and (attr("Carry") or 0) > 0
	local spawnY = Ctx.deckTop(deck) + 2.5
	for i, p in dashes do
		if visible and x then
			-- Dashes scroll downward: a living dashed line from the intake into the board.
			local off = ((t * 6) % 4)
			p.Position = Vector3.new(x, spawnY - (i - 1) * 4 - off, Ctx.GlassZ + 0.4)
			p.Transparency = 0.15 + 0.1 * i
		else
			p.Transparency = 1
		end
	end
	local m = marker
	if m then
		if visible and x then
			m.Position = Vector3.new(x, spawnY, Ctx.GlassZ + 0.4)
			m.Transparency = 0.2
		else
			m.Transparency = 1
		end
	end
end

local function slideStep(hrp: BasePart)
	local Motion = Ctx.Motion
	local t0 = attr("SlideT0")
	local deck = attr("SlideDeck")
	if not Motion or type(t0) ~= "number" or type(deck) ~= "number" or deck <= 0 then
		return false
	end
	local ok, pos = pcall(Motion.slidePos, deck, Ctx.now() - t0)
	if not ok or typeof(pos) ~= "Vector3" then
		return false
	end
	local p = pos :: Vector3
	local prev = lastSlidePos or p
	local dir = p - prev
	local look = if dir.Magnitude > 0.05 then dir.Unit else hrp.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude < 0.05 then
		flat = hrp.CFrame.LookVector
	end
	-- slidePos is already the rider's HRP position.
	hrp.CFrame = CFrame.lookAt(p, p + flat.Unit)
	hrp.AssemblyLinearVelocity = Vector3.zero
	lastSlidePos = p
	return true
end

local function step(_dt: number)
	local char = LocalPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hrp or not hrp:IsA("BasePart") then
		currentX = nil
		return
	end
	local deck = Rail.deck()
	local x = computeX()
	currentX = x
	showLine(x, deck, os.clock())
	-- Slide
	local sd = attr("SlideDeck")
	if type(sd) == "number" and sd > 0 then
		if not sliding then
			sliding = true
			lastSlidePos = nil
			Ctx.emit("Sliding", true)
		end
		setStand(hum, true)
		slideStep(hrp)
		return
	elseif sliding then
		sliding = false
		lastSlidePos = nil
		setStand(hum, false)
		Ctx.emit("Sliding", false)
		-- Landing puff
		for _ = 1, 10 do
			local p = Instance.new("Part")
			p.Shape = Enum.PartType.Ball
			p.Size = Vector3.one * 1.5
			p.Material = Enum.Material.SmoothPlastic
			p.Color = Theme.Colors.Cloud
			p.Anchored = true
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.Position = hrp.Position + Vector3.new(math.random(-2, 2), -2, math.random(-2, 2))
			p.Parent = workspace
			TweenService:Create(p, TweenInfo.new(0.5), { Size = Vector3.one * 4, Transparency = 1, Position = p.Position + Vector3.new(0, 2, 0) }):Play()
			Debris:AddItem(p, 0.6)
		end
	end
	-- Rail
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
		-- Face the board (-Z), leaning slightly into the direction of travel.
		hrp.CFrame = CFrame.lookAt(pos, pos + Vector3.new(railDir() * 0.15, 0, -1))
		hrp.AssemblyLinearVelocity = Vector3.new(railDir() * Ctx.cfg("Rail.Speed", 14), 0, 0)
	elseif onRail then
		onRail = false
		setStand(hum, false)
	end
end

function Rail.Start()
	for i = 1, DASHES do
		dashes[i] = makeDash(i)
	end
	local m = Instance.new("Part")
	m.Name = "DropMarker"
	m.Shape = Enum.PartType.Ball
	m.Size = Vector3.one * 2
	m.Anchored = true
	m.CanCollide = false
	m.CanQuery = false
	m.CanTouch = false
	m.Material = Enum.Material.Neon
	m.Color = Theme.Colors.Gold
	m.Transparency = 1
	m.Parent = workspace
	marker = m
	RunService.PreSimulation:Connect(step)
end

return Rail
