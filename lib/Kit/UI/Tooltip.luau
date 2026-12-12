--!strict
--[[
	Lib.Kit.UI.Tooltip (Kit v2): hover (PC) and tap (mobile) descriptions that STAY until the pointer leaves or the
	player taps elsewhere (game 002 owner playtest: "the descriptions fade away too fast"). Client only.

	Tooltip.init(theme?)               optional: a Kit Theme (Theme.merge) for the card's colours and fonts
	Tooltip.attach(target, get): () -> ()
		get(): (title: string?, body: string?) is read each time the tip opens, so the text is always current.
		A non-button target gets a transparent hit button so taps reach it. Returns a function that removes it.
	Tooltip.hide()
]]
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local HudKit = require(script.Parent.Parent.Parent.HudKit)
local KitTheme = require(script.Parent.Parent.Shared.Theme)

local Tooltip = {}

type Getter = () -> (string?, string?)

local theme: { [string]: any } = KitTheme.merge()
local gui: ScreenGui? = nil
local card: Frame? = nil
local titleLabel: TextLabel? = nil
local bodyLabel: TextLabel? = nil
local owner: GuiObject? = nil
local pinned = false
local lastTap = 0
local WIDTH = 270

function Tooltip.init(t: { [string]: any }?)
	theme = KitTheme.merge(t)
end

local function build(): Frame
	if card and gui and gui.Parent then
		return card :: Frame
	end
	local C = theme.Colors
	local g = Instance.new("ScreenGui")
	g.Name = "KitTooltip"
	g.ResetOnSpawn = false
	g.DisplayOrder = 60
	g.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	g.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	gui = g
	local f = Instance.new("Frame")
	f.Name = "Tip"
	f.Visible = false
	f.Size = UDim2.fromOffset(WIDTH, 0)
	f.AutomaticSize = Enum.AutomaticSize.Y
	f.BackgroundColor3 = C.PanelDark
	f.BackgroundTransparency = 0.06
	f.ZIndex = 50
	HudKit.corner(f, theme.Radius)
	HudKit.stroke(f, C.Accent, 2, 0)
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 8)
	pad.PaddingBottom = UDim.new(0, 10)
	pad.PaddingLeft = UDim.new(0, 12)
	pad.PaddingRight = UDim.new(0, 12)
	pad.Parent = f
	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, 4)
	list.Parent = f
	local function line(name: string, font: Enum.Font, size: number, color: Color3, order: number): TextLabel
		local l = Instance.new("TextLabel")
		l.Name = name
		l.BackgroundTransparency = 1
		l.Size = UDim2.new(1, 0, 0, 0)
		l.AutomaticSize = Enum.AutomaticSize.Y
		l.Font = font
		l.TextSize = size
		l.TextWrapped = true
		l.TextXAlignment = Enum.TextXAlignment.Left
		l.TextColor3 = color
		l.LayoutOrder = order
		l.ZIndex = 51
		l.Parent = f
		return l
	end
	titleLabel = line("Title", theme.Font, 20, C.Gold, 1)
	bodyLabel = line("Body", theme.FontBody, 16, C.Text, 2)
	f.Parent = g
	card = f
	return f
end

local function place(target: GuiObject)
	local f, g = card, gui
	if not f or not g then
		return
	end
	local screen = g.AbsoluteSize
	local p, s = target.AbsolutePosition, target.AbsoluteSize
	local hgt = math.max(f.AbsoluteSize.Y, 40)
	local x = if p.X + s.X / 2 > screen.X / 2 then p.X - WIDTH - 8 else p.X + s.X + 8
	x = math.clamp(x, 4, math.max(4, screen.X - WIDTH - 4))
	local y = math.clamp(p.Y, 4, math.max(4, screen.Y - hgt - 4))
	f.Position = UDim2.fromOffset(x, y)
end

function Tooltip.hide()
	owner = nil
	pinned = false
	if card then
		card.Visible = false
	end
end

local function show(target: GuiObject, get: Getter, pin: boolean)
	local ok, title, body = pcall(get)
	if not ok or ((title == nil or title == "") and (body == nil or body == "")) then
		return
	end
	local f = build()
	if titleLabel then
		titleLabel.Text = title or ""
		titleLabel.Visible = title ~= nil and title ~= ""
	end
	if bodyLabel then
		bodyLabel.Text = body or ""
		bodyLabel.Visible = body ~= nil and body ~= ""
	end
	owner = target
	pinned = pin or pinned
	f.Visible = true
	place(target)
	task.defer(function()
		if owner == target then
			place(target)
		end
	end)
end

function Tooltip.attach(target: GuiObject, get: Getter): () -> ()
	local hit: GuiObject = target
	if not target:IsA("GuiButton") then
		local b = Instance.new("TextButton")
		b.Name = "TipHit"
		b.Text = ""
		b.BackgroundTransparency = 1
		b.Size = UDim2.fromScale(1, 1)
		b.ZIndex = target.ZIndex + 10
		b.Parent = target
		hit = b
	end
	local conns = {
		hit.MouseEnter:Connect(function()
			if not UserInputService.TouchEnabled or UserInputService.MouseEnabled then
				show(target, get, false)
			end
		end),
		hit.MouseLeave:Connect(function()
			if owner == target and not pinned then
				Tooltip.hide()
			end
		end),
		hit.InputBegan:Connect(function(input: InputObject)
			if input.UserInputType == Enum.UserInputType.Touch then
				lastTap = os.clock()
				if owner == target and pinned then
					Tooltip.hide()
				else
					show(target, get, true)
				end
			end
		end),
	}
	return function()
		for _, c in conns do
			c:Disconnect()
		end
		if owner == target then
			Tooltip.hide()
		end
		if hit ~= target then
			hit:Destroy()
		end
	end
end

UserInputService.InputBegan:Connect(function(input: InputObject)
	if input.UserInputType == Enum.UserInputType.Touch and pinned and os.clock() - lastTap > 0.15 then
		task.defer(function()
			if os.clock() - lastTap > 0.15 then
				Tooltip.hide()
			end
		end)
	end
end)

return Tooltip
