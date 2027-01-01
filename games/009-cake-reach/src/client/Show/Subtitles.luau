--!strict
--[[
	Subtitles: Mortimer's lines on a torn paper strip pinned with a brass tack (style.md section 7), one at a time.
	Touch screens put the strip at the top (clear of the thumbs and the GRAB button), mouse screens bottom-left.

	Subtitles.new(gui, slots, touch): Strip
	strip:Show(text, seconds)      pops the strip in with the line; it fades out after `seconds`
	strip:SetSpeaker(name)         whose lines these are
	strip:Hide()
	strip.frame: CanvasGroup
]]

local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Theme: any = require(Shared:WaitForChild("Theme"))
local Content: any = require(Shared:WaitForChild("Content"))
local HudLayout = require(ReplicatedStorage:WaitForChild("Lib"):WaitForChild("Kit"):WaitForChild("UI"):WaitForChild("HudLayout"))

local Subtitles = {}
Subtitles.__index = Subtitles

local P = Theme.Colors or {}
local PAPER: Color3 = P.Paper or Color3.fromRGB(244, 234, 212)
local INK: Color3 = P.Ink or Color3.fromRGB(28, 26, 32)
local BRASS: Color3 = P.Brass or Color3.fromRGB(190, 140, 64)

export type Strip = typeof(setmetatable({} :: {
	frame: CanvasGroup,
	text: TextLabel,
	scale: UIScale,
	token: number,
}, Subtitles))

local function corner(p: GuiObject, r: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r)
	c.Parent = p
end

function Subtitles.new(gui: ScreenGui, slots: { any }, touch: boolean): Strip
	local slotName = if touch then "SubtitleTop" else "Subtitle"
	local holder = Instance.new("CanvasGroup")
	holder.Name = "Subtitle"
	holder.BackgroundTransparency = 1
	holder.GroupTransparency = 1
	holder.Visible = false
	holder.Parent = gui
	HudLayout.bind(holder, slotName, slots)
	-- the strip sits 7 px inside the holder so its torn edges and tilt aren't clipped
	local strip = Instance.new("Frame")
	strip.Name = "Strip"
	strip.AnchorPoint = Vector2.new(0.5, 0.5)
	strip.Position = UDim2.fromScale(0.5, 0.5)
	strip.Size = UDim2.new(1, -18, 1, -16)
	strip.BackgroundColor3 = PAPER
	strip.BorderSizePixel = 0
	strip.Rotation = -1.5
	strip.Parent = holder
	corner(strip, 2)
	local scale = Instance.new("UIScale")
	scale.Parent = strip
	local shadow = Instance.new("Frame")
	shadow.Name = "Shadow"
	shadow.BackgroundColor3 = INK
	shadow.BackgroundTransparency = 0.75
	shadow.BorderSizePixel = 0
	shadow.Position = UDim2.fromOffset(3, 4)
	shadow.Size = UDim2.fromScale(1, 1)
	shadow.ZIndex = 0
	shadow.Parent = strip
	-- torn top and bottom edges: paper diamonds of uneven size along both edges
	local rng = Random.new(9)
	for _, edge in { 0, 1 } do
		local x = 0
		while x < 1 do
			local s = rng:NextInteger(6, 11)
			local d = Instance.new("Frame")
			d.BackgroundColor3 = PAPER
			d.BorderSizePixel = 0
			d.AnchorPoint = Vector2.new(0.5, 0.5)
			d.Rotation = 45 + rng:NextNumber(-12, 12)
			d.Size = UDim2.fromOffset(s, s)
			d.Position = UDim2.new(x, 0, edge, if edge == 0 then rng:NextInteger(0, 2) else -rng:NextInteger(0, 2))
			d.ZIndex = 1
			d.Parent = strip
			x += rng:NextNumber(0.035, 0.06)
		end
	end
	local tack = Instance.new("Frame")
	tack.Name = "Tack"
	tack.AnchorPoint = Vector2.new(0.5, 0.5)
	tack.Position = UDim2.new(0, 14, 0, 8)
	tack.Size = UDim2.fromOffset(14, 14)
	tack.BackgroundColor3 = BRASS
	tack.ZIndex = 4
	tack.Parent = strip
	corner(tack, 7)
	local ts = Instance.new("UIStroke")
	ts.Color = INK
	ts.Thickness = 1.5
	ts.Parent = tack
	local tag = Instance.new("TextLabel")
	tag.Name = "Speaker"
	tag.BackgroundTransparency = 1
	tag.Position = UDim2.new(0, 26, 0, 4)
	tag.Size = UDim2.new(0.24, -26, 1, -8)
	tag.Font = Theme.UI and Theme.UI.FontLabel or Enum.Font.SpecialElite
	tag.Text = string.format(Content.Hud.Speaker, string.upper(Content.Cast.Mortimer.Name))
	tag.TextColor3 = INK
	tag.TextTransparency = 0.25
	tag.TextScaled = true
	tag.TextXAlignment = Enum.TextXAlignment.Left
	tag.ZIndex = 3
	tag.Parent = strip
	local tsc = Instance.new("UITextSizeConstraint")
	tsc.MaxTextSize = 18
	tsc.MinTextSize = 10
	tsc.Parent = tag
	local text = Instance.new("TextLabel")
	text.Name = "Line"
	text.BackgroundTransparency = 1
	text.Position = UDim2.new(0.24, 4, 0, 4)
	text.Size = UDim2.new(0.76, -14, 1, -8)
	text.Font = Theme.UI and Theme.UI.FontBody or Enum.Font.PatrickHand
	text.TextColor3 = INK
	text.TextScaled = true
	text.TextWrapped = true
	text.TextXAlignment = Enum.TextXAlignment.Left
	text.ZIndex = 3
	text.Text = ""
	text.Parent = strip
	local lsc = Instance.new("UITextSizeConstraint")
	lsc.MaxTextSize = 32
	lsc.MinTextSize = 16
	lsc.Parent = text
	return setmetatable({ frame = holder, text = text, scale = scale, token = 0 }, Subtitles)
end

function Subtitles.Show(self: Strip, line: string, seconds: number)
	self.token += 1
	local token = self.token
	self.text.Text = line
	self.frame.Visible = true
	self.scale.Scale = 0.85
	TweenService:Create(self.frame, TweenInfo.new(0.12), { GroupTransparency = 0 }):Play()
	TweenService:Create(self.scale, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	task.delay(seconds, function()
		if self.token == token then
			self:Hide()
		end
	end)
end

function Subtitles.Hide(self: Strip)
	self.token += 1
	local token = self.token
	local tw = TweenService:Create(self.frame, TweenInfo.new(0.3), { GroupTransparency = 1 })
	tw:Play()
	tw.Completed:Once(function()
		if self.token == token then
			self.frame.Visible = false
		end
	end)
end

function Subtitles.SetSpeaker(self: Strip, name: string)
	local tag = self.frame:FindFirstChild("Speaker", true)
	if tag and tag:IsA("TextLabel") then
		tag.Text = string.format(Content.Hud.Speaker, string.upper(name))
	end
end

return Subtitles
