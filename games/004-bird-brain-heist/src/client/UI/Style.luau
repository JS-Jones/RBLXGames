--!strict
--[[
	Style: the sunny toy-army UI look (design/style.md "UI look"), built from Theme.UI. Client only.

	Style.screen(name, order, ignoreInset?): ScreenGui        ResetOnSpawn = false
	Style.text(parent, text, props?, font?, max?): TextLabel  TextScaled, white with an Ink stroke
	Style.panel(parent, props?): Frame                        PanelNavy, radius 14, 3 px Ink stroke
	Style.corner(inst, r?)  Style.stroke(inst, color?, thick?): UIStroke   Style.round(inst) (a circle)
	Style.button(parent, props?): TextButton                  a bare TextButton (no auto colour) with a UIScale "Scale"
	Style.press(button)                                       press squash feedback on Activated
	Style.stamp(parent, text, color, stroke, props?): TextLabel   a tilted FredokaOne stamp (scale-pop in, hold, fade)
	Style.pop(gui, peak?)                                     0.6 -> peak -> 1 scale pop through a UIScale
	Style.tween(inst, time, props, style?, dir?): Tween
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Ctx = require(script.Parent.Ctx)

local Style = {}

local UI = Ctx.Theme.UI

type Map = { [string]: any }

local function apply(inst: Instance, props: Map?)
	if props then
		for k, v in props do
			(inst :: any)[k] = v
		end
	end
end

function Style.tween(inst: Instance, time: number, props: Map, style: Enum.EasingStyle?, dir: Enum.EasingDirection?): Tween
	local t = TweenService:Create(inst, TweenInfo.new(time, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	t:Play()
	return t
end

function Style.corner(inst: Instance, r: number?): UICorner
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r or UI.Radius)
	c.Parent = inst
	return c
end

function Style.round(inst: Instance): UICorner
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.5, 0)
	c.Parent = inst
	return c
end

function Style.stroke(inst: Instance, color: Color3?, thick: number?): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color or UI.StrokeColor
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

function Style.text(parent: Instance, text: string, props: Map?, font: Enum.Font?, max: number?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Text = text
	l.Font = font or UI.Font
	l.TextScaled = true
	l.TextColor3 = UI.Text
	l.TextStrokeColor3 = UI.TextStroke
	l.TextStrokeTransparency = 0
	l.Size = UDim2.fromScale(1, 1)
	local cap = Instance.new("UITextSizeConstraint")
	cap.MaxTextSize = max or 48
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

function Style.pop(gui: GuiObject, peak: number?)
	local sc = gui:FindFirstChild("Pop")
	if not (sc and sc:IsA("UIScale")) then
		local n = Instance.new("UIScale")
		n.Name = "Pop"
		n.Parent = gui
		sc = n
	end
	local s = sc :: UIScale
	local St = UI.Stamp
	s.Scale = St.PopFrom
	local half = St.PopTime * 0.5
	local t1 = TweenService:Create(s, TweenInfo.new(half, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = peak or St.PopPeak })
	t1.Completed:Once(function()
		TweenService:Create(s, TweenInfo.new(half, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 1 }):Play()
	end)
	t1:Play()
end

function Style.button(parent: Instance, props: Map?): TextButton
	local b = Instance.new("TextButton")
	b.AutoButtonColor = false
	b.BorderSizePixel = 0
	b.Text = ""
	b.Selectable = false
	local sc = Instance.new("UIScale")
	sc.Name = "Scale"
	sc.Parent = b
	apply(b, props)
	b.Parent = parent
	return b
end

function Style.press(button: GuiButton)
	local sc = button:FindFirstChild("Scale")
	if sc and sc:IsA("UIScale") then
		sc.Scale = 0.88
		TweenService:Create(sc, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	end
end

-- a tilted stamp that pops in, holds and fades; destroys itself
function Style.stamp(parent: Instance, text: string, color: Color3, stroke: Color3, props: Map?): TextLabel
	local St = UI.Stamp
	local l = Style.text(parent, text, {
		Name = "Stamp",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.36),
		Size = UDim2.fromScale(0.7, 0.16),
		Rotation = St.Rotation,
		TextColor3 = color,
		TextStrokeColor3 = stroke,
		ZIndex = 20,
	}, UI.Font, UI.TextSizes.Stamp)
	apply(l, props)
	local s = Instance.new("UIStroke")
	s.Color = stroke
	s.Thickness = 3
	s.Parent = l
	Style.pop(l)
	task.delay(St.PopTime + St.Hold, function()
		if l.Parent then
			Style.tween(l, 0.3, { TextTransparency = 1, TextStrokeTransparency = 1 })
			Style.tween(s, 0.3, { Transparency = 1 })
			task.delay(0.32, function()
				l:Destroy()
			end)
		end
	end)
	return l
end

return Style
