--!strict
--[[
	StoryCard: the story's paper card, top centre (ui-engineer). One at a time; a tap closes it.
	StoryCard.new(gui): Card
	card:Show(head: string, text: string, seconds)      head = "8 o'clock, Mortimer's cottage"
	card:Hide()      card.open: boolean      card.frame: TextButton
]]
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Theme: any = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Theme"))

local StoryCard = {}
StoryCard.__index = StoryCard

local C = Theme.Colors or {}
local UI = Theme.UI or {}

export type Card = typeof(setmetatable({} :: { frame: TextButton, head: TextLabel, text: TextLabel, scale: UIScale, open: boolean, token: number }, StoryCard))

local function label(parent: Instance, font: Enum.Font, size: number): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = font
	l.TextColor3 = C.Ink or Color3.fromRGB(28, 26, 32)
	l.TextScaled = true
	l.TextWrapped = true
	l.ZIndex = 41
	l.Parent = parent
	local lim = Instance.new("UITextSizeConstraint")
	lim.MaxTextSize = size
	lim.Parent = l
	return l
end

function StoryCard.new(gui: ScreenGui): Card
	local f = Instance.new("TextButton")
	f.Name = "StoryCard"
	f.Text = ""
	f.AutoButtonColor = false
	f.AnchorPoint = Vector2.new(0.5, 0)
	f.Position = UDim2.new(0.5, 0, 0, 62)
	f.Size = UDim2.new(0.62, 0, 0.24, 0)
	f.BackgroundColor3 = C.Paper or Color3.fromRGB(244, 234, 212)
	f.Rotation = -0.6
	f.Visible = false
	f.ZIndex = 40
	f.Parent = gui
	local lim = Instance.new("UISizeConstraint")
	lim.MinSize = Vector2.new(280, 84)
	lim.MaxSize = Vector2.new(600, 130)
	lim.Parent = f
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, UI.Radius or 10)
	corner.Parent = f
	local st = Instance.new("UIStroke")
	st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	st.Color = C.Ink or Color3.fromRGB(28, 26, 32)
	st.Thickness = 2
	st.Parent = f
	local scale = Instance.new("UIScale")
	scale.Parent = f
	local head = label(f, UI.FontLabel or Enum.Font.SpecialElite, 17)
	head.Name = "Head"
	head.Position = UDim2.new(0, 14, 0, 8)
	head.Size = UDim2.new(1, -28, 0.22, 0)
	head.TextTransparency = 0.3
	local text = label(f, UI.FontBody or Enum.Font.PatrickHand, 30)
	text.Name = "Words"
	text.Position = UDim2.new(0, 14, 0.28, 4)
	text.Size = UDim2.new(1, -28, 0.72, -14)
	local self = setmetatable({ frame = f, head = head, text = text, scale = scale, open = false, token = 0 }, StoryCard)
	f.Activated:Connect(function()
		self:Hide()
	end)
	return self
end

function StoryCard.Show(self: Card, head: string, text: string, seconds: number)
	self.token += 1
	local token = self.token
	self.head.Text = head
	self.text.Text = text
	self.open = true
	self.frame.Visible = true
	self.scale.Scale = 0.7
	TweenService:Create(self.scale, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	task.delay(seconds, function()
		if self.token == token then
			self:Hide()
		end
	end)
end

function StoryCard.Hide(self: Card)
	self.token += 1
	self.open = false
	self.frame.Visible = false
end

return StoryCard
