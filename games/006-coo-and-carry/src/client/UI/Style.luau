--!strict
--[[
	UI/Style: the paper-panel look from style.md "UI look" (Theme.UI), as small builders shared by every UI module.
	Style.panel(parent, name, opts?): Frame        Cream paper, corner, Ink stroke, soft drop shadow
	Style.text(parent, name, text, opts?): TextLabel   FredokaOne (opts.body = GothamBold), Ink, scaled
	Style.worldText(label)                         white with a 2 px Ink stroke (text over the world)
	Style.round(frame, scale?)                     UICorner; scale 0.5 = a pill / circle
	Style.stroke(gui, color?, thick?): UIStroke
	Style.pop(gui, peak?)                          a quick scale "boing" (UIScale)
	Style.coin(parent, size: UDim2, pos: UDim2): Frame   the coin glyph (CoinGold disc, Ink rim, inner ring)
]]
local TweenService = game:GetService("TweenService")

local Ctx = require(script.Parent.Ctx)

local Style = {}

local Theme = Ctx.Theme
local UI = Theme.UI
local C = Theme.Colors

function Style.round(f: GuiObject, scale: number?)
	local c = Instance.new("UICorner")
	c.CornerRadius = if scale then UDim.new(scale, 0) else UDim.new(0, UI.Radius)
	c.Parent = f
end

function Style.stroke(g: GuiObject, color: Color3?, thick: number?): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color or UI.StrokeColor
	s.Thickness = thick or UI.StrokeThickness
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = g
	return s
end

function Style.panel(parent: Instance, name: string, opts: { [string]: any }?): Frame
	local o = opts or {}
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundColor3 = o.color or UI.PanelColor
	f.BackgroundTransparency = o.transparency or UI.PanelTransparency
	f.BorderSizePixel = 0
	Style.round(f, o.round)
	Style.stroke(f, o.stroke, o.thick)
	if o.shadow ~= false then
		local sh = Instance.new("Frame")
		sh.Name = "Shadow"
		sh.BackgroundColor3 = UI.Shadow.Color
		sh.BackgroundTransparency = UI.Shadow.Transparency
		sh.BorderSizePixel = 0
		sh.Size = UDim2.fromScale(1, 1)
		sh.Position = UDim2.fromOffset(UI.Shadow.Offset.X, UI.Shadow.Offset.Y)
		sh.ZIndex = 0
		Style.round(sh, o.round)
		sh.Parent = f
	end
	f.Parent = parent
	return f
end

function Style.text(parent: Instance, name: string, text: string, opts: { [string]: any }?): TextLabel
	local o = opts or {}
	local l = Instance.new("TextLabel")
	l.Name = name
	l.BackgroundTransparency = 1
	l.Font = if o.body then UI.FontBody else UI.Font
	l.Text = text
	l.TextColor3 = o.color or UI.Text
	l.TextScaled = true
	l.TextXAlignment = o.align or Enum.TextXAlignment.Center
	l.Size = o.size or UDim2.fromScale(1, 1)
	l.Position = o.pos or UDim2.new()
	l.AnchorPoint = o.anchor or Vector2.zero
	l.ZIndex = o.z or 2
	local cap = Instance.new("UITextSizeConstraint")
	cap.MaxTextSize = o.max or 40
	cap.MinTextSize = o.min or 10
	cap.Parent = l
	l.Parent = parent
	return l
end

function Style.worldText(l: TextLabel)
	l.TextColor3 = UI.TextOnWorld
	l.TextStrokeColor3 = UI.TextStroke
	l.TextStrokeTransparency = 0
end

function Style.pop(g: GuiObject, peak: number?)
	local sc = g:FindFirstChild("PopScale") :: UIScale?
	if not sc then
		local s = Instance.new("UIScale")
		s.Name = "PopScale"
		s.Parent = g
		sc = s
	end
	local s = sc :: UIScale
	s.Scale = peak or UI.Stamp.PopPeak
	TweenService:Create(s, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end

function Style.coin(parent: Instance, size: UDim2, pos: UDim2): Frame
	local f = Instance.new("Frame")
	f.Name = "Coin"
	f.BackgroundColor3 = C.CoinGold
	f.Size = size
	f.Position = pos
	f.AnchorPoint = Vector2.new(0, 0.5)
	f.ZIndex = 3
	Style.round(f, 0.5)
	Style.stroke(f, C.Ink, 2)
	local ar = Instance.new("UIAspectRatioConstraint")
	ar.AspectRatio = 1
	ar.Parent = f
	local inner = Instance.new("Frame")
	inner.Name = "Inner"
	inner.BackgroundTransparency = 1
	inner.AnchorPoint = Vector2.new(0.5, 0.5)
	inner.Position = UDim2.fromScale(0.5, 0.5)
	inner.Size = UDim2.fromScale(0.58, 0.58)
	inner.ZIndex = 4
	Style.round(inner, 0.5)
	local s = Style.stroke(inner, C.Ink, 1.5)
	s.Transparency = 0.45
	inner.Parent = f
	f.Parent = parent
	return f
end

return Style
