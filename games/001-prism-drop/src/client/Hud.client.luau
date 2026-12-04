--!strict
-- Prism Drop: client HUD. Shows round status and the colour call with a countdown bar.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local statusValue = remotes:WaitForChild("Status") :: StringValue
local colorCall = remotes:WaitForChild("ColorCall") :: RemoteEvent

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local gui = Instance.new("ScreenGui")
gui.Name = "PrismHud"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

-- Status pill at the top.
local status = Instance.new("TextLabel")
status.Name = "Status"
status.AnchorPoint = Vector2.new(0.5, 0)
status.Position = UDim2.new(0.5, 0, 0, 10)
status.Size = UDim2.new(0, 420, 0, 40)
status.BackgroundColor3 = Color3.fromRGB(20, 18, 32)
status.BackgroundTransparency = 0.25
status.Font = Enum.Font.GothamBold
status.TextColor3 = Color3.fromRGB(240, 235, 255)
status.TextScaled = true
status.Text = statusValue.Value
status.Parent = gui

local statusCorner = Instance.new("UICorner")
statusCorner.CornerRadius = UDim.new(0, 12)
statusCorner.Parent = status

local statusPad = Instance.new("UIPadding")
statusPad.PaddingLeft = UDim.new(0, 12)
statusPad.PaddingRight = UDim.new(0, 12)
statusPad.PaddingTop = UDim.new(0, 6)
statusPad.PaddingBottom = UDim.new(0, 6)
statusPad.Parent = status

statusValue.Changed:Connect(function(value: string)
	status.Text = value
end)

-- Colour call banner.
local banner = Instance.new("Frame")
banner.Name = "Banner"
banner.AnchorPoint = Vector2.new(0.5, 0)
banner.Position = UDim2.new(0.5, 0, 0, 60)
banner.Size = UDim2.new(0, 320, 0, 90)
banner.BackgroundColor3 = Color3.new(1, 1, 1)
banner.Visible = false
banner.Parent = gui

local bannerCorner = Instance.new("UICorner")
bannerCorner.CornerRadius = UDim.new(0, 16)
bannerCorner.Parent = banner

local bannerStroke = Instance.new("UIStroke")
bannerStroke.Thickness = 3
bannerStroke.Color = Color3.fromRGB(20, 18, 32)
bannerStroke.Parent = banner

local colorName = Instance.new("TextLabel")
colorName.Name = "ColorName"
colorName.BackgroundTransparency = 1
colorName.Position = UDim2.new(0, 0, 0, 6)
colorName.Size = UDim2.new(1, 0, 0, 60)
colorName.Font = Enum.Font.GothamBlack
colorName.TextScaled = true
colorName.TextColor3 = Color3.new(1, 1, 1)
colorName.TextStrokeTransparency = 0.2
colorName.Parent = banner

local barBack = Instance.new("Frame")
barBack.Name = "TimerBack"
barBack.AnchorPoint = Vector2.new(0.5, 1)
barBack.Position = UDim2.new(0.5, 0, 1, -10)
barBack.Size = UDim2.new(1, -24, 0, 10)
barBack.BackgroundColor3 = Color3.fromRGB(20, 18, 32)
barBack.BackgroundTransparency = 0.4
barBack.Parent = banner

local barCorner = Instance.new("UICorner")
barCorner.CornerRadius = UDim.new(1, 0)
barCorner.Parent = barBack

local bar = Instance.new("Frame")
bar.Name = "Timer"
bar.Size = UDim2.fromScale(1, 1)
bar.BackgroundColor3 = Color3.new(1, 1, 1)
bar.Parent = barBack

local barFillCorner = Instance.new("UICorner")
barFillCorner.CornerRadius = UDim.new(1, 0)
barFillCorner.Parent = bar

gui.Parent = playerGui

local currentTween: Tween? = nil

colorCall.OnClientEvent:Connect(function(colorIndex: number, callTime: number, _beat: number)
	if currentTween then
		currentTween:Cancel()
		currentTween = nil
	end
	if not colorIndex or colorIndex == 0 then
		banner.Visible = false
		return
	end

	local entry = Config.COLORS[colorIndex]
	if not entry then
		return
	end

	banner.BackgroundColor3 = entry.Color
	colorName.Text = entry.Name:upper()
	bar.Size = UDim2.fromScale(1, 1)
	banner.Visible = true

	-- Small pop so the call is impossible to miss.
	banner.Size = UDim2.new(0, 360, 0, 100)
	TweenService:Create(banner, TweenInfo.new(0.2, Enum.EasingStyle.Back), { Size = UDim2.new(0, 320, 0, 90) }):Play()

	local tween = TweenService:Create(bar, TweenInfo.new(callTime, Enum.EasingStyle.Linear), { Size = UDim2.fromScale(0, 1) })
	currentTween = tween
	tween:Play()
end)
