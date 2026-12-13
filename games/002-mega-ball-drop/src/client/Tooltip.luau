--!strict
--[[
	Tooltip (client): hover (PC) and tap (mobile) descriptions that STAY until the pointer leaves or the player taps
	somewhere else (owner playtest #2: "the descriptions fade away too fast").

	Tooltip.attach(target, get, opts?)  get(): (title: string?, body: string?) is read each time the tip opens, so the
	                               text always matches the current ability or event. A non-button target gets a
	                               transparent hit button so taps reach it. Returns a function that removes the hooks.
	                               opts.tap = false (owner patch 5, the height map): no tip on a tap on touch / small
	                               screens (Ctx.noHover); only the PC hover opens it.
	Tooltip.hide()
]]

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local Ctx = require(script.Parent.Ctx)
local HudKit = require(Ctx.Lib:WaitForChild("HudKit")) :: any

local Theme = Ctx.Theme
local UI = Theme.UI

local Tooltip = {}

type Getter = () -> (string?, string?)

local gui: ScreenGui? = nil
local card: Frame? = nil
local titleLabel: TextLabel? = nil
local bodyLabel: TextLabel? = nil
local owner: GuiObject? = nil
local pinned = false -- opened by a tap: stays until a tap elsewhere
local lastTargetTap = 0
local WIDTH = 270

local function build(): Frame
	if card and gui and gui.Parent then
		return card :: Frame
	end
	local g = Instance.new("ScreenGui")
	g.Name = "MBDTooltip"
	g.ResetOnSpawn = false
	g.IgnoreGuiInset = false
	g.DisplayOrder = 60
	g.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	g.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	gui = g
	local f = Instance.new("Frame")
	f.Name = "Tip"
	f.Visible = false
	f.Size = UDim2.fromOffset(WIDTH, 0)
	f.AutomaticSize = Enum.AutomaticSize.Y
	f.BackgroundColor3 = UI.PanelColor
	f.BackgroundTransparency = UI.PanelTransparency or 0.08
	f.ZIndex = 50
	HudKit.corner(f, UI.Radius)
	local st = HudKit.stroke(f, UI.StrokeColor, 2, 0)
	st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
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
	titleLabel = line("Title", UI.Font, UI.TextSizes.Body, Theme.Colors.Gold, 1)
	bodyLabel = line("Body", UI.FontBody, UI.TextSizes.Small, Theme.Colors.Flash, 2)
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
	local h = math.max(f.AbsoluteSize.Y, 40)
	local x: number
	local y: number
	if p.X + s.X / 2 > screen.X / 2 then
		x = p.X - WIDTH - 8 -- target on the right: the tip sits to its left
	else
		x = p.X + s.X + 8
	end
	y = p.Y
	x = math.clamp(x, 4, math.max(4, screen.X - WIDTH - 4))
	y = math.clamp(y, 4, math.max(4, screen.Y - h - 4))
	f.Position = UDim2.fromOffset(x, y)
end

function Tooltip.hide()
	owner = nil
	pinned = false
	local f = card
	if f then
		f.Visible = false
	end
end

local function show(target: GuiObject, get: Getter, pin: boolean)
	local okT, title, body = pcall(get)
	if not okT or ((title == nil or title == "") and (body == nil or body == "")) then
		return
	end
	local f = build()
	local tl, bl = titleLabel, bodyLabel
	if tl then
		tl.Text = title or ""
		tl.Visible = title ~= nil and title ~= ""
	end
	if bl then
		bl.Text = body or ""
		bl.Visible = body ~= nil and body ~= ""
	end
	owner = target
	pinned = pin or pinned
	f.Visible = true
	place(target)
	task.defer(function()
		if owner == target then
			place(target) -- again once AutomaticSize has measured the text
		end
	end)
end

function Tooltip.attach(target: GuiObject, get: Getter, opts: { tap: boolean? }?): () -> ()
	local hit: GuiObject = target
	local tapOk = not (opts and opts.tap == false)
	if not target:IsA("GuiButton") then
		local b = Instance.new("TextButton")
		b.Name = "TipHit"
		b.AutoButtonColor = false
		b.Text = ""
		b.BackgroundTransparency = 1
		b.Size = UDim2.fromScale(1, 1)
		b.ZIndex = target.ZIndex + 10
		b.Parent = target
		hit = b
	end
	local conns = {
		hit.MouseEnter:Connect(function()
			if not Ctx.noHover() then
				show(target, get, false)
			end
		end),
		hit.MouseLeave:Connect(function()
			if owner == target and not pinned then
				Tooltip.hide()
			end
		end),
		hit.InputBegan:Connect(function(input: InputObject)
			if input.UserInputType == Enum.UserInputType.Touch and (tapOk or not Ctx.noHover()) then
				lastTargetTap = os.clock()
				show(target, get, true)
			end
		end),
		target:GetPropertyChangedSignal("Visible"):Connect(function()
			if not target.Visible and owner == target then
				Tooltip.hide()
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
	end
end

-- A tap or click anywhere else closes the tip (the target's own tap re-opens it in the same instant).
UserInputService.InputBegan:Connect(function(input: InputObject)
	local t = input.UserInputType
	if t ~= Enum.UserInputType.Touch and t ~= Enum.UserInputType.MouseButton1 then
		return
	end
	if not owner then
		return
	end
	task.delay(0.06, function()
		if os.clock() - lastTargetTap > 0.12 and pinned then
			Tooltip.hide()
		end
	end)
end)

return Tooltip
