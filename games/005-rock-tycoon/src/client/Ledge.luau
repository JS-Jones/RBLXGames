--!strict
--[[
	Ledge (client, Rock Tycoon): the aim aid on the Drop Ledge (GDD §5.7 "readable hidden info").
	- The BEST LANE: an 8-stud Neon strip laid over World.Ledge.DropLine at workspace BestLaneX, pulsing gold, with a
	  small "BEST LANE" tag; it glides to a new x when the board changes (the server re-measures).
	- Lane ticks: workspace LaneMeans (JSON, 14 lanes over x -56..56) as faint ticks along the line, coloured by rank
	  with the bin tier ramp (blue = worst .. red = best).
	- While you stand on the ledge with balls (after your first drop) the aim tip shows once per session.

	Ledge.Start()
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Ctx = require(script.Parent.Ctx)
local Feedback = require(Ctx.Lib:WaitForChild("Kit"):WaitForChild("UI"):WaitForChild("Feedback")) :: any

local Theme = Ctx.Theme
local Content = Ctx.Content
local C = Theme.Colors
local UI = Theme.UI
local LocalPlayer = Players.LocalPlayer

local Ledge = {}

local LANES = 14
local LANE_W = 8
local X0 = -56

local glow: Part? = nil
local tag: BillboardGui? = nil
local ticks: { Part } = {}
local glowX: number? = nil
local tipShown = false

local function dropLine(): BasePart?
	local d = Ctx.find("Ledge.DropLine")
	return if d and d:IsA("BasePart") then d else nil
end

local function mk(name: string): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Parent = workspace
	return p
end

local function lineTop(line: BasePart): (number, number)
	return line.Position.Y + line.Size.Y * 0.5, line.Position.Z
end

local function refreshTicks()
	local line = dropLine()
	if not line then
		return
	end
	local raw = workspace:GetAttribute("LaneMeans")
	local means: { number } = {}
	if type(raw) == "string" and raw ~= "" then
		local ok, v = pcall(HttpService.JSONDecode, HttpService, raw)
		if ok and type(v) == "table" then
			for i, m in v do
				if type(m) == "number" then
					means[i] = m
				end
			end
		end
	end
	local y, z = lineTop(line)
	local sorted = table.clone(means)
	table.sort(sorted)
	for i = 1, LANES do
		local p = ticks[i]
		if not p then
			p = mk("LaneTick" .. i)
			ticks[i] = p
		end
		local m = means[i]
		if not m or #sorted < 2 then
			p.Transparency = 1
			continue
		end
		local rank = (table.find(sorted, m) or 1) - 1
		local tier = 1 + math.floor(rank / math.max(1, #sorted - 1) * 5 + 0.5)
		p.Color = Theme.BinTierColors[math.clamp(tier, 1, 6)]
		p.Transparency = 0.55
		p.Size = Vector3.new(LANE_W - 1.2, 0.12, 0.5)
		p.CFrame = CFrame.new(X0 + (i - 0.5) * LANE_W, y + 0.06, z + 0.9)
	end
end

local function step(dt: number)
	local line = dropLine()
	local g, t = glow, tag
	if not line or not g or not t then
		return
	end
	local x = workspace:GetAttribute("BestLaneX")
	if type(x) ~= "number" then
		g.Transparency = 1
		t.Enabled = false
		return
	end
	glowX = if glowX then glowX + (x - glowX) * math.min(1, dt * 4) else x
	local y, z = lineTop(line)
	local pulse = 0.5 + 0.5 * math.sin(os.clock() * 4)
	g.Size = Vector3.new(LANE_W, 0.2, math.max(0.6, line.Size.Z) + 0.3)
	g.CFrame = CFrame.new(glowX :: number, y + 0.1, z)
	g.Transparency = 0.1 + 0.3 * pulse
	t.Enabled = true
	t.Adornee = g
	-- the aim tip, once, on the ledge with balls after the first drop
	if not tipShown and LocalPlayer:GetAttribute("OnLedge") == true and (tonumber(LocalPlayer:GetAttribute("Carry")) or 0) > 0 then
		local s = Ctx.state
		local drops = type(s) == "table" and type(s.stats) == "table" and tonumber(s.stats.drops) or 0
		if (drops or 0) >= 1 then
			tipShown = true
			Feedback.toast(Content.Guide.AimTip, "gold", 4)
		end
	end
end

function Ledge.Start()
	local g = mk("RTBestLane")
	g.Color = C.Gold
	g.Transparency = 1
	glow = g
	local bb = Instance.new("BillboardGui")
	bb.Name = "BestLaneTag"
	bb.Size = UDim2.fromOffset(120, 26)
	bb.StudsOffsetWorldSpace = Vector3.new(0, 2.4, 0)
	bb.MaxDistance = 90
	bb.LightInfluence = 0
	bb.Enabled = false
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = UDim2.fromScale(1, 1)
	l.Font = UI.Font
	l.TextScaled = true
	l.TextColor3 = C.Gold
	l.TextStrokeTransparency = 0
	l.TextStrokeColor3 = UI.TextStroke
	l.Text = Content.Signs.BestLane
	l.Parent = bb
	bb.Parent = LocalPlayer:WaitForChild("PlayerGui")
	tag = bb
	workspace:GetAttributeChangedSignal("LaneMeans"):Connect(refreshTicks)
	task.spawn(function()
		local world = workspace:WaitForChild("World", 60)
		local ledge = world and world:WaitForChild("Ledge", 60)
		if ledge then
			ledge:WaitForChild("DropLine", 30)
		end
		refreshTicks()
	end)
	RunService.RenderStepped:Connect(step)
end

return Ledge
