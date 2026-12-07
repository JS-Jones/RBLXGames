--!strict
--[[
	Lib.HudKit: quick, consistent, mobile-friendly UI building blocks (client).

	HudKit.SetTheme({ font = Enum.Font.GothamBold, text = Color3, panel = Color3, accent = Color3,
	                   radius = 12, stroke = Color3?, panelTransparency = 0.15 })
	HudKit.screen(name): ScreenGui                       -- ResetOnSpawn = false, under PlayerGui
	HudKit.panel(parent, props?): Frame                  -- rounded, themed, with optional UIStroke
	HudKit.label(parent, text, props?): TextLabel        -- TextScaled, themed
	HudKit.button(parent, text, onClick, props?): TextButton   -- ≥ 44 px, press animation
	HudKit.list(parent, padding?, horizontal?): UIListLayout
	HudKit.pop(guiObject, scale?)                        -- a quick "boing" for feedback
	HudKit.toast(screen, text, seconds?, color?)         -- a temporary message at the top centre
	HudKit.flash(screen, color, seconds?)                -- a full-screen colour flash
	HudKit.floatText(screen, worldPos, text, color?)     -- a number or text pop-up that rises from a world position

	props tables set any properties on the created instance (Position, Size, AnchorPoint...).
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local HudKit = {}

local theme = {
	font = Enum.Font.GothamBold,
	text = Color3.fromRGB(245, 245, 250),
	panel = Color3.fromRGB(25, 25, 35),
	accent = Color3.fromRGB(255, 200, 60),
	radius = 12,
	stroke = Color3.fromRGB(0, 0, 0) :: Color3?,
	panelTransparency = 0.15,
}

function HudKit.SetTheme(t: { [string]: any })
	for k, v in t do
		(theme :: any)[k] = v
	end
end

local function apply(inst: Instance, props: { [string]: any }?)
	if props then
		for k, v in props do
			(inst :: any)[k] = v
		end
	end
end

local function corner(parent: Instance, radius: number?)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius or theme.radius)
	c.Parent = parent
end

function HudKit.screen(name: string): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	return gui
end

function HudKit.panel(parent: Instance, props: { [string]: any }?): Frame
	local f = Instance.new("Frame")
	f.BackgroundColor3 = theme.panel
	f.BackgroundTransparency = theme.panelTransparency
	f.BorderSizePixel = 0
	corner(f)
	if theme.stroke then
		local s = Instance.new("UIStroke")
		s.Color = theme.stroke :: Color3
		s.Thickness = 2
		s.Transparency = 0.3
		s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		s.Parent = f
	end
	apply(f, props)
	f.Parent = parent
	return f
end

function HudKit.label(parent: Instance, text: string, props: { [string]: any }?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = theme.font
	l.TextColor3 = theme.text
	l.TextScaled = true
	l.TextWrapped = true
	l.Text = text
	l.Size = UDim2.fromScale(1, 1)
	local s = Instance.new("UIStroke")
	s.Thickness = 1.5
	s.Transparency = 0.4
	s.Parent = l
	apply(l, props)
	l.Parent = parent
	return l
end

function HudKit.pop(obj: GuiObject, scale: number?)
	local uiScale = obj:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
	uiScale.Parent = obj
	uiScale.Scale = scale or 1.15
	TweenService:Create(uiScale, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end

function HudKit.button(parent: Instance, text: string, onClick: () -> (), props: { [string]: any }?): TextButton
	local b = Instance.new("TextButton")
	b.AutoButtonColor = true
	b.BackgroundColor3 = theme.accent
	b.Font = theme.font
	b.TextColor3 = theme.panel
	b.TextScaled = true
	b.Text = text
	b.Size = UDim2.new(0, 160, 0, 52)
	corner(b)
	local c = Instance.new("UISizeConstraint")
	c.MinSize = Vector2.new(44, 44)
	c.Parent = b
	apply(b, props)
	b.Activated:Connect(function()
		HudKit.pop(b, 0.9)
		onClick()
	end)
	b.Parent = parent
	return b
end

function HudKit.list(parent: Instance, padding: number?, horizontal: boolean?): UIListLayout
	local l = Instance.new("UIListLayout")
	l.Padding = UDim.new(0, padding or 8)
	l.FillDirection = if horizontal then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical
	l.HorizontalAlignment = Enum.HorizontalAlignment.Center
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Parent = parent
	return l
end

function HudKit.toast(screen: ScreenGui, text: string, seconds: number?, color: Color3?)
	local p = HudKit.panel(screen, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 70),
		Size = UDim2.new(0.5, 0, 0, 48),
	})
	local c = Instance.new("UISizeConstraint")
	c.MaxSize = Vector2.new(520, 48)
	c.Parent = p
	HudKit.label(p, text, { TextColor3 = color or theme.text, Size = UDim2.new(1, -16, 1, -8), Position = UDim2.fromOffset(8, 4) })
	HudKit.pop(p)
	task.delay(seconds or 2.5, function()
		local t = TweenService:Create(p, TweenInfo.new(0.3), { BackgroundTransparency = 1 })
		t:Play()
		t.Completed:Wait()
		p:Destroy()
	end)
end

function HudKit.flash(screen: ScreenGui, color: Color3, seconds: number?)
	local f = Instance.new("Frame")
	f.Size = UDim2.fromScale(1, 1)
	f.BackgroundColor3 = color
	f.BackgroundTransparency = 0.4
	f.BorderSizePixel = 0
	f.ZIndex = 50
	f.Parent = screen
	local t = TweenService:Create(f, TweenInfo.new(seconds or 0.4), { BackgroundTransparency = 1 })
	t.Completed:Once(function()
		f:Destroy()
	end)
	t:Play()
end

function HudKit.floatText(screen: ScreenGui, worldPos: Vector3, text: string, color: Color3?)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local point, onScreen = camera:WorldToViewportPoint(worldPos)
	if not onScreen then
		return
	end
	local l = HudKit.label(screen, text, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(point.X, point.Y),
		Size = UDim2.fromOffset(160, 40),
		TextColor3 = color or theme.accent,
		ZIndex = 40,
	})
	local t = TweenService:Create(l, TweenInfo.new(0.9, Enum.EasingStyle.Quad), {
		Position = UDim2.fromOffset(point.X, point.Y - 70),
		TextTransparency = 1,
	})
	t.Completed:Once(function()
		l:Destroy()
	end)
	t:Play()
end

return HudKit
