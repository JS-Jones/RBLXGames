--!strict
--[[
	Platform (client, Rock Tycoon): the balls waiting on the Ball Platform (World.Platform.Dais), drawn client-side.
	- Up to 40 balls in a ring-by-ring pile on the dais (GameState.platform runs give the kinds, oldest first;
	  workspace PlatformCount the total), each new ball drops in with a bounce; a billboard over the dais shows
	  "BALLS 3 / 20" and the value "$30" (PlatformValue). Full = the count turns red.
	- Grabbed: the pile flies to your head (the overhead stack then pops in, Carry).

	Platform.Start()
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Ctx = require(script.Parent.Ctx)
local FallMath = require(script.Parent.FallMath)

local Theme = Ctx.Theme
local Content = Ctx.Content
local Format = Ctx.Format
local C = Theme.Colors
local UI = Theme.UI
local LocalPlayer = Players.LocalPlayer

local Platform = {}

local MAX = 40
local SIZE = ((Theme.Ball and Theme.Ball.Diameter) or 5) * 0.55

local folder: Folder? = nil
local parts: { BasePart } = {}
local kinds: { string } = {}
local board: BillboardGui? = nil
local countL: TextLabel? = nil
local valueL: TextLabel? = nil

local function dais(): BasePart?
	local d = Ctx.find("Platform.Dais")
	if d and d:IsA("BasePart") then
		return d
	end
	local m = Ctx.find("Platform")
	local p = m and m:FindFirstChildWhichIsA("BasePart", true)
	return p
end

-- Slot i on the dais: rings of 1, 6, 12, 18 ..., stacked in a second layer above 30.
local function slotOffset(i: number, radius: number): Vector3
	local layer = if i > 30 then 1 else 0
	local k = if layer == 1 then i - 30 else i
	if k == 1 then
		return Vector3.new(0, layer * SIZE * 0.85, 0)
	end
	local ring, idx, n = 1, k - 1, 6
	while idx > n do
		idx -= n
		ring += 1
		n = 6 * ring
	end
	local r = math.min(ring * SIZE * 1.02, radius - SIZE * 0.5)
	local a = (idx / n) * math.pi * 2 + ring * 0.3
	return Vector3.new(math.cos(a) * r, layer * SIZE * 0.85, math.sin(a) * r)
end

local function kindList(total: number): { string }
	local s = Ctx.state
	local runs = type(s) == "table" and type(s.platform) == "table" and s.platform or {}
	local out = {}
	for _, r in runs do
		if type(r) == "table" then
			for _ = 1, math.max(0, math.floor(tonumber(r.n) or 0)) do
				if #out >= math.min(total, MAX) then
					break
				end
				table.insert(out, Ctx.ballKind(r.k))
			end
		end
	end
	while #out < math.min(total, MAX) do
		table.insert(out, "starter")
	end
	return out
end

local function place(fromGrab: boolean?)
	local d = dais()
	local total = tonumber(workspace:GetAttribute("PlatformCount")) or 0
	local list = kindList(total)
	local f = folder
	if not d or not f then
		return
	end
	local top = d.Position + Vector3.new(0, d.Size.Y * 0.5 + SIZE * 0.5, 0)
	local radius = math.max(d.Size.X, d.Size.Z) * 0.5
	-- shrink: fly to the player when grabbed, else just pop out
	while #parts > #list do
		local p = table.remove(parts) :: BasePart
		table.remove(kinds)
		local char = LocalPlayer.Character
		local head = char and char:FindFirstChild("Head")
		if fromGrab and head and head:IsA("BasePart") then
			TweenService:Create(p, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = head.CFrame + Vector3.new(0, 3, 0), Size = Vector3.one * 0.5 }):Play()
		else
			TweenService:Create(p, TweenInfo.new(0.2), { Size = Vector3.zero }):Play()
		end
		task.delay(0.32, function()
			p:Destroy()
		end)
	end
	for i, kind in list do
		local p = parts[i]
		local cf = CFrame.new(top + slotOffset(i, radius))
		if not p then
			local np = Instance.new("Part")
			np.Name = "PlatBall" .. i
			np.Shape = Enum.PartType.Ball
			np.Size = Vector3.one * SIZE
			np.Anchored = true
			np.CanCollide = false
			np.CanQuery = false
			np.CanTouch = false
			np.CFrame = cf + Vector3.new(0, 6, 0)
			np.Parent = f
			TweenService:Create(np, TweenInfo.new(0.35, Enum.EasingStyle.Bounce), { CFrame = cf }):Play()
			parts[i] = np
			p = np
		end
		if kinds[i] ~= kind then
			kinds[i] = kind
			local look = Ctx.ballLook(kind);
			(p :: BasePart).Color = look.Color or C.Marble;
			(p :: BasePart).Material = look.Material or Enum.Material.SmoothPlastic;
			(p :: BasePart).Reflectance = look.Reflectance or 0
		end
	end
	-- the billboard
	local bb = board
	if bb then
		bb.Adornee = d
		bb.Enabled = total > 0 or (tonumber(workspace:GetAttribute("PlatformCap")) or 0) > 0
	end
	local cap = tonumber(workspace:GetAttribute("PlatformCap")) or 0
	local cl, vl = countL, valueL
	if cl then
		cl.Text = if cap > 0 then FallMath.fill(Content.Signs.TankCount, { total, cap }) else tostring(total)
		cl.TextColor3 = if cap > 0 and total >= cap then C.Unaffordable else C.Flash
	end
	if vl then
		local v = tonumber(workspace:GetAttribute("PlatformValue")) or 0
		vl.Text = if total > 0 then FallMath.fill(Content.Hud.BallWorth, Format.short(v)) else ""
	end
end

local function buildBoard()
	local bb = Instance.new("BillboardGui")
	bb.Name = "RTPlatformCount"
	bb.Size = UDim2.fromOffset(160, 64)
	bb.StudsOffsetWorldSpace = Vector3.new(0, 9, 0)
	bb.MaxDistance = 120
	bb.LightInfluence = 0
	bb.Enabled = false
	local function lab(y: number, h: number, color: Color3): TextLabel
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.Position = UDim2.fromScale(0, y)
		l.Size = UDim2.fromScale(1, h)
		l.Font = UI.Font
		l.TextScaled = true
		l.TextColor3 = color
		l.TextStrokeTransparency = 0
		l.TextStrokeColor3 = UI.TextStroke
		l.Parent = bb
		return l
	end
	countL = lab(0, 0.52, C.Flash)
	valueL = lab(0.52, 0.48, (Theme.BallWorth and Theme.BallWorth.Color) or C.Gold)
	bb.Parent = LocalPlayer:WaitForChild("PlayerGui")
	board = bb
end

function Platform.Start()
	local f = Instance.new("Folder")
	f.Name = "RTClientPlatform"
	f.Parent = workspace
	folder = f
	buildBoard()
	local grabbing = false
	Ctx.on("GE:Grabbed", function()
		grabbing = true
		place(true)
		grabbing = false
	end)
	for _, n in { "PlatformCount", "PlatformCap", "PlatformValue" } do
		workspace:GetAttributeChangedSignal(n):Connect(function()
			place(grabbing or (tonumber(LocalPlayer:GetAttribute("Carry")) or 0) > 0)
		end)
	end
	Ctx.on("State", function()
		place(false)
	end)
	task.spawn(function()
		local world = workspace:WaitForChild("World", 60)
		if world then
			world:WaitForChild("Platform", 60)
		end
		place(false)
	end)
end

return Platform
