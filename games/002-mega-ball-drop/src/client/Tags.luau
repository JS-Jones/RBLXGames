--!strict
--[[
	Tags (client): one small overhead tag per player (build rating gap 4), drawn by every client for everyone.
	One compact row over the head: [VIP] [S3] [EXTRA HIGH]
	- the top floor's name (player attribute OwnedFloor, else TopFloor) in that floor's gem colour (Ctx.gem)
	- a Supersize badge "S3" (attribute Supersize, Content.Hud.SupersizeBadge) in the tier colour (Theme.Ball.Tiers),
	  only from S1
	- a gold VIP chip (attribute VIP)
	Readable at range (scale-based BillboardGui, fixed pixel size, MaxDistance 160), hidden for nothing to show.

	Tags.Start()
]]

local Players = game:GetService("Players")

local Ctx = require(script.Parent.Ctx)
local FallMath = require(script.Parent.FallMath)
local HudKit = require(Ctx.Lib:WaitForChild("HudKit")) :: any

local Theme = Ctx.Theme
local Content = Ctx.Content
local UI = Theme.UI
local C = Theme.Colors

local Tags = {}

local WATCH = { "OwnedFloor", "TopFloor", "Supersize", "VIP" }

local function chip(parent: Instance, name: string, text: string, bg: Color3, fg: Color3, order: number, w: number)
	local l = Instance.new("TextLabel")
	l.Name = name
	l.LayoutOrder = order
	l.Size = UDim2.new(0, w, 1, 0)
	l.AutomaticSize = Enum.AutomaticSize.X
	l.BackgroundColor3 = bg
	l.BackgroundTransparency = 0.1
	l.Text = text
	l.Font = UI.Font
	l.TextSize = 20
	l.TextColor3 = fg
	l.TextStrokeColor3 = UI.TextStroke
	l.TextStrokeTransparency = if fg == UI.TextStroke then 1 else 0.3
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 6)
	pad.PaddingRight = UDim.new(0, 6)
	pad.Parent = l
	HudKit.corner(l, 8)
	l.Parent = parent
end

local function paint(plr: Player)
	local char = plr.Character
	local head = char and char:FindFirstChild("Head")
	if not head or not head:IsA("BasePart") then
		return
	end
	local old = head:FindFirstChild("MBDTag")
	if old then
		old:Destroy()
	end
	local floor = tonumber(plr:GetAttribute("OwnedFloor")) or tonumber(plr:GetAttribute("TopFloor")) or 0
	local S = tonumber(plr:GetAttribute("Supersize")) or 0
	local vip = plr:GetAttribute("VIP") == true
	if floor < 1 and S < 1 and not vip then
		return
	end
	local bb = Instance.new("BillboardGui")
	bb.Name = "MBDTag"
	bb.Size = UDim2.fromOffset(260, 26)
	bb.StudsOffset = Vector3.new(0, 3.6, 0)
	bb.MaxDistance = 160
	bb.LightInfluence = 0
	bb.AlwaysOnTop = true -- reads over the carried Mega Ball stack
	local row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	row.Size = UDim2.fromScale(1, 1)
	row.Parent = bb
	local l = HudKit.list(row, 4, true)
	l.HorizontalAlignment = Enum.HorizontalAlignment.Center
	l.VerticalAlignment = Enum.VerticalAlignment.Center
	if vip then
		chip(row, "Vip", "VIP", C.Gold, UI.TextStroke, 1, 36)
	end
	if S >= 1 then
		local tiers = Theme.Ball.Tiers
		local col = tiers[math.clamp(S + 1, 1, #tiers)] or C.Gold
		chip(row, "Supersize", FallMath.fill(Content.Hud.SupersizeBadge, S), UI.PanelColor, col, 2, 30)
	end
	if floor >= 1 then
		chip(row, "Floor", string.upper(Ctx.floorName(floor)), UI.PanelColor, Ctx.gem(floor), 3, 40)
	end
	bb.Parent = head
end

local function watch(plr: Player)
	for _, a in WATCH do
		plr:GetAttributeChangedSignal(a):Connect(function()
			paint(plr)
		end)
	end
	plr.CharacterAdded:Connect(function(char: Model)
		char:WaitForChild("Head", 10)
		paint(plr)
	end)
	if plr.Character then
		task.spawn(paint, plr)
	end
end

function Tags.Start()
	for _, plr in Players:GetPlayers() do
		watch(plr)
	end
	Players.PlayerAdded:Connect(watch)
end

return Tags
