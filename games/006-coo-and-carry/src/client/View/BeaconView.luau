--!strict
--[[
	View/BeaconView: the Big Order's gold beacon (gdd §12; contract §5.3, advice 6: client-side, so streaming never
	hides it). While workspace OrderTown is set, a CoinGold Neon column (Theme.Mail.Beacon: width 12, up to y 600)
	rises from Layout.Towns[T].bell with a soft wide glow round it, a pulsing light at the bell and a ring of light
	sliding up the column; it fades out when the order ends. Visible from anywhere in the world.
	BeaconView.Start()
	BeaconView.town(): string?    the town the beacon stands in now (tests)
]]
local RunService = (require(script.Parent.Parent.UI.Ctx) :: any).RunService
local TweenService = game:GetService("TweenService")

local Ctx = require(script.Parent.Parent.UI.Ctx)

local BeaconView = {}

local Theme = Ctx.Theme
local C = Theme.Colors
local B = (Theme.Mail and Theme.Mail.Beacon) or { Color = C.CoinGold, Height = 600, Width = 12 }

local model: Model? = nil
local core: Part? = nil
local glow: Part? = nil
local ring: Part? = nil
local shownTown: string? = nil
local baseY = 0

local function part(name: string, size: Vector3, transparency: number, shape: Enum.PartType): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = shape
	p.Size = size
	p.Color = B.Color
	p.Material = Enum.Material.Neon
	p.Transparency = transparency
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	return p
end

local function bellPos(town: string): Vector3?
	local L = Ctx.layout()
	local t = L and L.Towns and L.Towns[town]
	local bell = t and t.bell
	if typeof(bell) == "CFrame" then
		return bell.Position
	end
	local ct = Ctx.Config.World and Ctx.Config.World.Towns and Ctx.Config.World.Towns[town]
	return ct and ct.center
end

local function show(town: string)
	local pos = bellPos(town)
	if not pos then
		return
	end
	if model then
		model:Destroy()
	end
	local m = Instance.new("Model")
	m.Name = "CooBeacon"
	local h = math.max(50, B.Height - pos.Y)
	baseY = pos.Y
	local cyl = CFrame.new(pos + Vector3.new(0, h / 2, 0)) * CFrame.Angles(0, 0, math.rad(90))
	local c = part("Core", Vector3.new(h, B.Width * 0.5, B.Width * 0.5), 1, Enum.PartType.Cylinder)
	c.CFrame = cyl
	c.Parent = m
	local g = part("Glow", Vector3.new(h, B.Width * 1.6, B.Width * 1.6), 1, Enum.PartType.Cylinder)
	g.CFrame = cyl
	g.Parent = m
	local r = part("Ring", Vector3.new(1.2, B.Width * 2.4, B.Width * 2.4), 1, Enum.PartType.Cylinder)
	r.CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90))
	r.Parent = m
	local pl = Instance.new("PointLight")
	pl.Color = B.Color
	pl.Range = 40
	pl.Brightness = 0
	pl.Parent = r
	m.Parent = workspace:FindFirstChild("CooClientFx") or workspace
	model, core, glow, ring = m, c, g, r
	shownTown = town
	local info = TweenInfo.new(0.8, Enum.EasingStyle.Quad)
	TweenService:Create(c, info, { Transparency = 0.15 }):Play()
	TweenService:Create(g, info, { Transparency = 0.8 }):Play()
	TweenService:Create(pl, info, { Brightness = 3 }):Play()
end

local function hide()
	local m = model
	if not m then
		return
	end
	model, core, glow, ring = nil, nil, nil, nil
	shownTown = nil
	local info = TweenInfo.new(1.2, Enum.EasingStyle.Quad)
	for _, p in m:GetChildren() do
		if p:IsA("BasePart") then
			TweenService:Create(p, info, { Transparency = 1 }):Play()
		end
	end
	task.delay(1.3, function()
		m:Destroy()
	end)
end

function BeaconView.town(): string?
	return shownTown
end

local started = false
function BeaconView.Start()
	if started then
		return
	end
	started = true
	local acc = 0
	RunService.Heartbeat:Connect(function(dt: number)
		local ok, err = pcall(function()
			acc += dt
			if acc >= 0.25 then
				acc = 0
				local town = Ctx.wattr("OrderTown")
				local untilAt = Ctx.wattr("OrderUntil")
				local on = type(town) == "string" and town ~= "" and type(untilAt) == "number" and untilAt > Ctx.now()
				if on and town ~= shownTown then
					show(town :: string)
				elseif not on and shownTown then
					hide()
				end
			end
			-- the ring of light climbing the column, and a slow breathing glow
			local r, g = ring, glow
			if r and g and core then
				local t = os.clock()
				local h = math.max(50, B.Height - baseY)
				local k = (t * 0.35) % 1
				local cf = r.CFrame
				r.CFrame = CFrame.new(cf.Position.X, baseY + k * h, cf.Position.Z) * CFrame.Angles(0, 0, math.rad(90))
				r.Transparency = 0.25 + 0.7 * k
				g.Transparency = 0.72 + 0.12 * math.sin(t * 3)
			end
		end)
		if not ok then
			Ctx.warnOnce("BeaconView", err)
		end
	end)
end

return BeaconView
