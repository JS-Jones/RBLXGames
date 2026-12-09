--!strict
--[[
	Lib.Kit.UI.Widgets: themed building blocks for the kit UI, on top of Lib.HudKit (client only). Kit.UI.Start calls
	Widgets.init(ctx) first; game screens may use these too, so they match the kit look.

	Widgets.init(ctx)                         ctx.theme (Kit Theme), ctx.sound(name)?; also sets HudKit's theme
	Widgets.screen(name, order, ignoreInset?): ScreenGui      ResetOnSpawn = false, DisplayOrder = order
	Widgets.text(parent, text, props?, opts?): TextLabel
		opts = { body: boolean? (FontBody), color: Color3?, max: number? (max text px, default 32), stroke: number? }
	Widgets.button(parent, text, onClick, style?, props?): TextButton   at least 44 px; plays sound "Click"
		style = "Accent" (default) | "Accent2" | "Good" | "Bad" | "Dark" | "Gold"
	Widgets.restyle(button, style)            recolours a Widgets.button
	Widgets.panel(parent, props?, dark?): Frame
	Widgets.swatch(parent, look?, props?, shape?): Frame   look.color -> look.color2 gradient; shape "round" | "box"
	                                          | "stripe"; look.image (an rbxassetid string) is drawn over the colour
	Widgets.coinIcon(parent, props?): Frame   a gold coin disc (no image needed)
	Widgets.grid(parent, cell: UDim2, props?): (ScrollingFrame, UIGridLayout)   auto canvas height, touch scrolling
	Widgets.tabs(parent, items: { { key, label } }, onSelect): (key) -> ()   returns select(key)
	Widgets.modal(name, title): Modal          a centred dim-backed card (one open at a time):
		Modal = { root: Frame, card: Frame, body: Frame, header: Frame, title: TextLabel, open(), close(),
		          isOpen(): boolean, onOpen: (fn) -> (), onClose: (fn) -> () }
	Widgets.closeAll()                         Widgets.anyOpen(): boolean
	Widgets.small(): boolean                   true on phone-sized screens (short side <= 500 px)
	Widgets.textOn(color): Color3              a readable text colour for a background
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local HudKit = require(script.Parent.Parent.Parent.HudKit)

local Widgets = {}

type Map = { [string]: any }

local ctx: Map = { theme = {} }
local modalGui: ScreenGui? = nil
local current: Map? = nil

local function colors(): Map
	return ctx.theme.Colors or {}
end

function Widgets.init(c: Map)
	ctx = c
	local C = colors()
	HudKit.SetTheme({
		font = ctx.theme.Font or Enum.Font.FredokaOne,
		text = C.Text,
		panel = C.Panel,
		accent = C.Accent,
		radius = ctx.theme.Radius or 12,
		stroke = C.PanelDark,
		panelTransparency = 0.08,
	})
end

function Widgets.small(): boolean
	local cam = workspace.CurrentCamera
	if not cam then
		return false
	end
	local v = cam.ViewportSize
	return math.min(v.X, v.Y) <= 500
end

function Widgets.textOn(color: Color3): Color3
	local lum = 0.299 * color.R + 0.587 * color.G + 0.114 * color.B
	local C = colors()
	return if lum > 0.55 then (C.PanelDark or Color3.new(0.1, 0.1, 0.15)) else (C.Text or Color3.new(1, 1, 1))
end

function Widgets.screen(name: string, order: number, ignoreInset: boolean?): ScreenGui
	local pg = Players.LocalPlayer:WaitForChild("PlayerGui")
	local old = pg:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	local g = HudKit.screen(name)
	g.DisplayOrder = order
	g.IgnoreGuiInset = ignoreInset == true
	return g
end

function Widgets.text(parent: Instance, text: string, props: Map?, opts: Map?): TextLabel
	local o = opts or {}
	local l = HudKit.label(parent, text, props)
	if o.body then
		l.Font = ctx.theme.FontBody or Enum.Font.GothamBold
	end
	if o.color then
		l.TextColor3 = o.color
	end
	local c = Instance.new("UITextSizeConstraint")
	c.MaxTextSize = o.max or 32
	c.MinTextSize = 8
	c.Parent = l
	local s = l:FindFirstChildOfClass("UIStroke")
	if s and o.stroke ~= nil then
		if o.stroke <= 0 then
			s:Destroy()
		else
			s.Thickness = o.stroke
		end
	end
	return l
end

local function styleColor(style: string?): Color3
	local C = colors()
	if style == "Accent2" then
		return C.Accent2
	elseif style == "Good" then
		return C.Good
	elseif style == "Bad" then
		return C.Bad
	elseif style == "Dark" then
		return C.PanelDark
	elseif style == "Gold" then
		return C.Gold
	end
	return C.Accent
end

function Widgets.restyle(b: TextButton, style: string?)
	local bg = styleColor(style)
	b.BackgroundColor3 = bg
	b.TextColor3 = Widgets.textOn(bg)
	b:SetAttribute("KitStyle", style or "Accent")
end

function Widgets.button(parent: Instance, text: string, onClick: () -> (), style: string?, props: Map?): TextButton
	local b = HudKit.button(parent, text, function()
		local snd = ctx.sound
		if snd then
			snd("Click")
		end
		onClick()
	end, props)
	b.Font = ctx.theme.Font or b.Font
	Widgets.restyle(b, style)
	if props and props.BackgroundColor3 then
		b.BackgroundColor3 = props.BackgroundColor3
		b.TextColor3 = props.TextColor3 or Widgets.textOn(props.BackgroundColor3)
	end
	local tc = Instance.new("UITextSizeConstraint")
	tc.MaxTextSize = 26
	tc.MinTextSize = 10
	tc.Parent = b
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 8)
	pad.PaddingRight = UDim.new(0, 8)
	pad.PaddingTop = UDim.new(0, 6)
	pad.PaddingBottom = UDim.new(0, 6)
	pad.Parent = b
	HudKit.stroke(b, colors().PanelDark, 2, 0.35)
	return b
end

function Widgets.panel(parent: Instance, props: Map?, dark: boolean?): Frame
	local f = HudKit.panel(parent, props)
	if dark then
		f.BackgroundColor3 = colors().PanelDark
	end
	return f
end

function Widgets.swatch(parent: Instance, look: Map?, props: Map?, shape: string?): Frame
	local C = colors()
	local c1: Color3 = (look and typeof(look.color) == "Color3" and look.color) or C.Accent2
	local c2: Color3 = (look and typeof(look.color2) == "Color3" and look.color2) or c1
	local f = Instance.new("Frame")
	f.Name = "Swatch"
	f.BorderSizePixel = 0
	f.BackgroundColor3 = Color3.new(1, 1, 1)
	f.Size = UDim2.fromScale(1, 1)
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(c1, c2)
	g.Rotation = if shape == "stripe" then 0 else 45
	g.Parent = f
	if shape == "round" then
		HudKit.corner(f, 999)
		local a = Instance.new("UIAspectRatioConstraint")
		a.AspectRatio = 1
		a.Parent = f
	elseif shape == "stripe" then
		HudKit.corner(f, 999)
		g.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.6),
			NumberSequenceKeypoint.new(0.6, 0),
			NumberSequenceKeypoint.new(1, 0),
		})
	else
		HudKit.corner(f, ctx.theme.Radius or 12)
	end
	HudKit.stroke(f, C.PanelDark, 2, 0.2)
	local img = look and look.image
	if type(img) == "string" and img ~= "" then
		local il = Instance.new("ImageLabel")
		il.BackgroundTransparency = 1
		il.Size = UDim2.fromScale(0.8, 0.8)
		il.Position = UDim2.fromScale(0.1, 0.1)
		il.ScaleType = Enum.ScaleType.Fit
		il.Image = img
		il.Parent = f
	end
	if props then
		for k, v in props do
			(f :: any)[k] = v
		end
	end
	f.Parent = parent
	return f
end

function Widgets.coinIcon(parent: Instance, props: Map?): Frame
	local C = colors()
	local f = Instance.new("Frame")
	f.Name = "Coin"
	f.BackgroundColor3 = C.Coin
	f.BorderSizePixel = 0
	f.Size = UDim2.fromScale(1, 1)
	HudKit.corner(f, 999)
	local a = Instance.new("UIAspectRatioConstraint")
	a.AspectRatio = 1
	a.Parent = f
	HudKit.stroke(f, C.Warn, 3, 0)
	local inner = Instance.new("Frame")
	inner.BackgroundColor3 = C.Gold
	inner.BackgroundTransparency = 0.2
	inner.BorderSizePixel = 0
	inner.AnchorPoint = Vector2.new(0.5, 0.5)
	inner.Position = UDim2.fromScale(0.5, 0.5)
	inner.Size = UDim2.fromScale(0.45, 0.45)
	HudKit.corner(inner, 999)
	inner.Parent = f
	if props then
		for k, v in props do
			(f :: any)[k] = v
		end
	end
	f.Parent = parent
	return f
end

function Widgets.grid(parent: Instance, cell: UDim2, props: Map?): (ScrollingFrame, UIGridLayout)
	local s = Instance.new("ScrollingFrame")
	s.BackgroundTransparency = 1
	s.BorderSizePixel = 0
	s.Size = UDim2.fromScale(1, 1)
	s.ScrollBarThickness = 8
	s.ScrollBarImageColor3 = colors().Accent
	s.ScrollingDirection = Enum.ScrollingDirection.Y
	s.AutomaticCanvasSize = Enum.AutomaticSize.Y
	s.CanvasSize = UDim2.new()
	s.ElasticBehavior = Enum.ElasticBehavior.WhenScrollable
	local layout = Instance.new("UIGridLayout")
	layout.CellSize = cell
	layout.CellPadding = UDim2.fromOffset(10, 10)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Parent = s
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 6)
	pad.PaddingBottom = UDim.new(0, 10)
	pad.PaddingLeft = UDim.new(0, 6)
	pad.PaddingRight = UDim.new(0, 14)
	pad.Parent = s
	if props then
		for k, v in props do
			(s :: any)[k] = v
		end
	end
	s.Parent = parent
	return s, layout
end

function Widgets.tabs(parent: Instance, items: { Map }, onSelect: (string) -> ()): (string) -> ()
	local row = Instance.new("Frame")
	row.Name = "Tabs"
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, 0, 0, 46)
	row.Parent = parent
	local layout = HudKit.list(row, 8, true)
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	local buttons: { [string]: TextButton } = {}
	local function choose(key: string)
		for k, b in buttons do
			Widgets.restyle(b, if k == key then "Accent" else "Dark")
		end
	end
	for i, it in items do
		local key = tostring(it.key)
		local b = Widgets.button(row, tostring(it.label), function()
			choose(key)
			onSelect(key)
		end, "Dark", {
			Size = UDim2.new(1 / math.max(#items, 3), -8, 1, 0),
			LayoutOrder = i,
		})
		buttons[key] = b
	end
	return choose
end

function Widgets.anyOpen(): boolean
	return current ~= nil
end

function Widgets.closeAll()
	local m = current
	if m then
		m.close()
	end
end

local function getModalGui(): ScreenGui
	local g = modalGui
	if g and g.Parent then
		return g
	end
	local ng = Widgets.screen("KitModal", 10, true)
	modalGui = ng
	return ng
end

function Widgets.modal(name: string, title: string): Map
	local C = colors()
	local gui = getModalGui()
	local root = Instance.new("Frame")
	root.Name = name
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundColor3 = Color3.new(0, 0, 0)
	root.BackgroundTransparency = 0.45
	root.BorderSizePixel = 0
	root.Active = true
	root.Visible = false
	root.Parent = gui
	local dimClose = Instance.new("TextButton")
	dimClose.Name = "Backdrop"
	dimClose.Text = ""
	dimClose.BackgroundTransparency = 1
	dimClose.Size = UDim2.fromScale(1, 1)
	dimClose.AutoButtonColor = false
	dimClose.Parent = root

	local card = Widgets.panel(root, {
		Name = "Card",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.52),
		Size = UDim2.fromScale(0.9, 0.86),
		Active = true,
	})
	card.BackgroundTransparency = 0
	local sc = Instance.new("UISizeConstraint")
	sc.MaxSize = Vector2.new(820, 600)
	sc.Parent = card
	local cardStroke = card:FindFirstChildOfClass("UIStroke")
	if cardStroke then
		cardStroke.Color = C.Accent
		cardStroke.Thickness = 3
		cardStroke.Transparency = 0.1
	end
	local scale = Instance.new("UIScale")
	scale.Parent = card

	local header = Instance.new("Frame")
	header.Name = "Header"
	header.BackgroundColor3 = C.PanelDark
	header.BorderSizePixel = 0
	header.Size = UDim2.new(1, 0, 0, 54)
	HudKit.corner(header, ctx.theme.Radius or 12)
	header.Parent = card
	local titleLabel = Widgets.text(header, title, {
		Name = "Title",
		Position = UDim2.fromOffset(16, 6),
		Size = UDim2.new(0.6, -16, 1, -12),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = C.Accent,
	}, { max = 34 })

	local body = Instance.new("Frame")
	body.Name = "Body"
	body.BackgroundTransparency = 1
	body.Position = UDim2.fromOffset(12, 62)
	body.Size = UDim2.new(1, -24, 1, -72)
	body.Parent = card

	local openFns: { () -> () } = {}
	local closeFns: { () -> () } = {}
	local m: Map = { root = root, card = card, body = body, header = header, title = titleLabel }

	function m.isOpen(): boolean
		return root.Visible
	end
	function m.close()
		if not root.Visible then
			return
		end
		root.Visible = false
		if current == m then
			current = nil
		end
		for _, fn in closeFns do
			task.spawn(fn)
		end
	end
	function m.open()
		if current and current ~= m then
			current.close()
		end
		current = m
		if not root.Visible then
			root.Visible = true
			scale.Scale = 0.85
			TweenService:Create(scale, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
			for _, fn in openFns do
				task.spawn(fn)
			end
		end
	end
	function m.onOpen(fn: () -> ())
		table.insert(openFns, fn)
	end
	function m.onClose(fn: () -> ())
		table.insert(closeFns, fn)
	end

	Widgets.button(header, "X", function()
		m.close()
	end, "Bad", {
		Name = "Close",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -5, 0.5, 0),
		Size = UDim2.fromOffset(46, 46),
	})
	dimClose.Activated:Connect(function()
		m.close()
	end)
	return m
end

return Widgets
