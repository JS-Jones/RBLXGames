--!strict
--[[
	Style: the fight-poster / ring-card look (design/style.md "UI look"), built from Theme.UI. Client only.

	Style.screen(name, order, ignoreInset?): ScreenGui        ResetOnSpawn = false
	Style.text(parent, text, props?, font?): TextLabel        TextScaled, cream with an Ink stroke by default
	Style.ringCard(parent, ribbon?, props?): (Frame, Frame)   a cream card with a red ribbon header; returns (card, body)
	Style.panel(parent, props?): Frame                        the near-black panel with a 3 px gold stroke
	Style.roundButton(parent, text, color, textColor, props?): (TextButton, TextLabel)
		a round button (3 px Ink stroke) with a small key hint label underneath; returns (button, hint)
	Style.slab(parent, text, good, props?): Frame             a stamp slab (tilted, Bangers; red bad / gold good)
	Style.corner(inst, r?)  Style.stroke(inst, color?, thick?)
]]

local Players = game:GetService("Players")

local Ctx = require(script.Parent.Ctx)

local Style = {}

local UI = Ctx.Theme.UI
local C = Ctx.Theme.Colors

type Map = { [string]: any }

local function apply(inst: Instance, props: Map?)
	if props then
		for k, v in props do
			(inst :: any)[k] = v
		end
	end
end

function Style.corner(inst: Instance, r: number?): UICorner
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r or UI.Radius)
	c.Parent = inst
	return c
end

function Style.stroke(inst: Instance, color: Color3?, thick: number?): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color or UI.ButtonStroke
	s.Thickness = thick or UI.StrokeThickness
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = inst
	return s
end

function Style.screen(name: string, order: number, ignoreInset: boolean?): ScreenGui
	local pg = Players.LocalPlayer:WaitForChild("PlayerGui")
	local old = pg:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	local g = Instance.new("ScreenGui")
	g.Name = name
	g.ResetOnSpawn = false
	g.IgnoreGuiInset = ignoreInset == true
	g.DisplayOrder = order
	g.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	g.Parent = pg
	return g
end

function Style.text(parent: Instance, text: string, props: Map?, font: Enum.Font?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Text = text
	l.Font = font or UI.FontLabel
	l.TextScaled = true
	l.TextColor3 = C.Text
	l.TextStrokeColor3 = UI.TextStroke
	l.TextStrokeTransparency = 0.2
	l.Size = UDim2.fromScale(1, 1)
	local cap = Instance.new("UITextSizeConstraint")
	cap.MaxTextSize = 48
	cap.Parent = l
	apply(l, props)
	l.Parent = parent
	return l
end

function Style.panel(parent: Instance, props: Map?): Frame
	local f = Instance.new("Frame")
	f.BackgroundColor3 = UI.PanelColor
	f.BackgroundTransparency = UI.PanelTransparency
	f.BorderSizePixel = 0
	Style.corner(f)
	Style.stroke(f, UI.StrokeColor, UI.StrokeThickness)
	apply(f, props)
	f.Parent = parent
	return f
end

function Style.ringCard(parent: Instance, ribbon: string?, props: Map?): (Frame, Frame)
	local card = Instance.new("Frame")
	card.BackgroundColor3 = UI.Card
	card.BorderSizePixel = 0
	Style.corner(card, UI.CardRadius)
	Style.stroke(card, UI.ButtonStroke, UI.StrokeThickness)
	apply(card, props)
	card.Parent = parent
	local body = Instance.new("Frame")
	body.Name = "Body"
	body.BackgroundTransparency = 1
	if ribbon then
		local rib = Instance.new("Frame")
		rib.Name = "Ribbon"
		rib.BackgroundColor3 = UI.CardRibbon
		rib.BorderSizePixel = 0
		rib.Size = UDim2.fromScale(1, 0.36)
		Style.corner(rib, UI.CardRadius)
		rib.Parent = card
		Style.text(rib, ribbon, {
			Name = "Label",
			Size = UDim2.fromScale(0.92, 0.86),
			Position = UDim2.fromScale(0.04, 0.07),
			TextColor3 = UI.CardRibbonText,
			TextStrokeTransparency = 1,
		}, UI.FontLabel)
		body.Position = UDim2.fromScale(0, 0.36)
		body.Size = UDim2.fromScale(1, 0.64)
	else
		body.Size = UDim2.fromScale(1, 1)
	end
	body.Parent = card
	return card, body
end

function Style.roundButton(parent: Instance, text: string, color: Color3, textColor: Color3, props: Map?): (TextButton, TextLabel)
	local b = Instance.new("TextButton")
	b.AutoButtonColor = false
	b.BackgroundColor3 = color
	b.BorderSizePixel = 0
	b.Text = ""
	b.Selectable = false
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.5, 0)
	c.Parent = b
	Style.stroke(b, UI.ButtonStroke, UI.ButtonStrokeThickness)
	apply(b, props)
	b.Parent = parent
	local label = Style.text(b, text, {
		Name = "Label",
		Size = UDim2.fromScale(0.84, 0.42),
		Position = UDim2.fromScale(0.08, 0.2),
		TextColor3 = textColor,
		TextStrokeTransparency = 1,
	}, UI.Font)
	label.ZIndex = 2
	local hint = Style.text(b, "", {
		Name = "Hint",
		Size = UDim2.fromScale(0.7, 0.2),
		Position = UDim2.fromScale(0.15, 0.62),
		TextColor3 = textColor,
		TextStrokeTransparency = 1,
	}, UI.FontBody)
	hint.ZIndex = 2
	local scale = Instance.new("UIScale")
	scale.Parent = b
	return b, hint
end

function Style.slab(parent: Instance, text: string, good: boolean, props: Map?): Frame
	local slab = Instance.new("Frame")
	slab.Name = "Stamp"
	slab.AnchorPoint = Vector2.new(0.5, 0.5)
	slab.BackgroundColor3 = if good then UI.StampGoodSlab else UI.StampSlab
	slab.BorderSizePixel = 0
	slab.Rotation = UI.StampRotation
	Style.corner(slab, UI.CardRadius)
	Style.stroke(slab, UI.ButtonStroke, UI.StrokeThickness)
	apply(slab, props)
	slab.Parent = parent
	local l = Style.text(slab, text, {
		Name = "Label",
		Size = UDim2.fromScale(0.94, 0.86),
		Position = UDim2.fromScale(0.03, 0.07),
		TextColor3 = if good then UI.StampGoodText else UI.StampText,
		TextStrokeTransparency = 1,
	}, UI.Font)
	local cap = l:FindFirstChildOfClass("UITextSizeConstraint")
	if cap then
		cap.MaxTextSize = UI.TextSizes.Stamp
	end
	return slab
end

return Style
