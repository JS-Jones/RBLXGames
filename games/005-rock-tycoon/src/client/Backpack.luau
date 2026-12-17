--!strict
--[[
	Backpack (client, Rock Tycoon): the HUD backpack row (HudSlots "pack"). A bag icon, one slot per rock tinted by
	its ore (Theme.Ores, GameState.pack; empty slots dark) up to 12 slots, a fill bar beyond 12, and "3/5" (FULL in
	red, pulsing, when the pack is full). A new rock pops its slot; emptying at the tank slides them out.

	Backpack.Start()
	Backpack.frame: Frame?    (the mined-rock fly-in aims here)
]]

local Players = game:GetService("Players")

local Ctx = require(script.Parent.Ctx)
local FallMath = require(script.Parent.FallMath)
local Hud = require(script.Parent.Hud)
local HudKit = require(Ctx.Lib:WaitForChild("HudKit")) :: any
local Tooltip = require(Ctx.Lib:WaitForChild("Kit"):WaitForChild("UI"):WaitForChild("Tooltip")) :: any

local Theme = Ctx.Theme
local Content = Ctx.Content
local C = Theme.Colors
local UI = Theme.UI
local BP = Theme.Backpack
local LocalPlayer = Players.LocalPlayer

local Backpack = {}
Backpack.frame = nil :: Frame?

local MAX_SLOTS = 12

local slotsHolder: Frame? = nil
local bar: Frame? = nil
local barFill: Frame? = nil
local countL: TextLabel? = nil
local slots: { Frame } = {}
local lastN = -1
local lastCap = -1
local lastKey = ""
local stopPulse: (() -> ())? = nil

local function num(name: string): number
	local v = LocalPlayer:GetAttribute(name)
	return if type(v) == "number" then v else 0
end

local function corner(f: GuiObject, r: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r)
	c.Parent = f
end

local function refresh()
	local n, cap = num("Pack"), num("PackCap")
	local s = Ctx.state
	local tiers = type(s) == "table" and type(s.pack) == "table" and s.pack or {}
	local key = table.concat(tiers, ",")
	local holder, l = slotsHolder, countL
	if not holder or not l then
		return
	end
	local frame = Backpack.frame
	if frame then
		frame.Visible = cap > 0
	end
	if cap ~= lastCap then
		lastCap = cap
		for _, f in slots do
			f:Destroy()
		end
		table.clear(slots)
		local useSlots = cap <= MAX_SLOTS
		holder.Visible = useSlots
		if bar then
			bar.Visible = not useSlots
		end
		if useSlots then
			for i = 1, cap do
				local f = Instance.new("Frame")
				f.Name = "Slot" .. i
				f.LayoutOrder = i
				f.Size = UDim2.new(1 / math.max(cap, 5), -4, 0.8, 0)
				f.BackgroundColor3 = BP.Empty
				f.BackgroundTransparency = BP.EmptyTransparency
				corner(f, 6)
				local st = Instance.new("UIStroke")
				st.Color = C.StrokeSlate
				st.Thickness = 1.5
				st.Parent = f
				f.Parent = holder
				slots[i] = f
			end
		end
	end
	if n ~= lastN or key ~= lastKey then
		for i, f in slots do
			if i <= n then
				local tier = if type(tiers[i]) == "string" then tiers[i] else "stone"
				local look = Ctx.oreLook(tier)
				f.BackgroundColor3 = look.Ore or C.Marble
				f.BackgroundTransparency = 0
				if i > lastN and lastN >= 0 then
					HudKit.pop(f, 1.35)
				end
			else
				f.BackgroundColor3 = BP.Empty
				f.BackgroundTransparency = BP.EmptyTransparency
			end
		end
		local bf = barFill
		if bf then
			bf.Size = UDim2.fromScale(if cap > 0 then math.clamp(n / cap, 0, 1) else 0, 1)
			local last = tiers[math.max(1, #tiers)]
			bf.BackgroundColor3 = if type(last) == "string" then (Ctx.oreLook(last).Ore or C.Gold) else C.Gold
		end
		local full = cap > 0 and n >= cap
		l.Text = if full then Content.Hud.BackpackFull else FallMath.fill(Content.Hud.Backpack, { n, cap })
		l.TextColor3 = if full then C.Unaffordable else C.Flash
		if full and not stopPulse and frame then
			stopPulse = HudKit.pulse(frame, C.Unaffordable)
		elseif not full and stopPulse then
			stopPulse()
			stopPulse = nil
		end
		if n ~= lastN and lastN >= 0 then
			HudKit.pop(l, 1.2)
		end
		lastN = n
		lastKey = key
	end
end

function Backpack.Start()
	local f = Instance.new("Frame")
	f.Name = "Backpack"
	f.BackgroundColor3 = UI.PanelColor
	f.BackgroundTransparency = UI.PanelTransparency
	f.Visible = false
	corner(f, UI.Radius)
	local st = Instance.new("UIStroke")
	st.Color = BP.Stroke
	st.Thickness = 2
	st.Parent = f
	f.Parent = Hud.screen
	Backpack.frame = f
	-- bag icon
	local bag = Instance.new("Frame")
	bag.Name = "Bag"
	bag.AnchorPoint = Vector2.new(0, 0.5)
	bag.Position = UDim2.new(0, 8, 0.5, 0)
	bag.Size = UDim2.fromScale(0.7, 0.7)
	bag.SizeConstraint = Enum.SizeConstraint.RelativeYY
	bag.BackgroundColor3 = (Theme.Backpacks and Theme.Backpacks[1] and Theme.Backpacks[1].Body) or C.Wood
	corner(bag, 6)
	bag.Parent = f
	local strap = Instance.new("Frame")
	strap.BackgroundColor3 = Theme.BackpackStrap or C.Rubber
	strap.BorderSizePixel = 0
	strap.Position = UDim2.fromScale(0.15, 0.35)
	strap.Size = UDim2.fromScale(0.7, 0.14)
	strap.Parent = bag
	-- slots
	local holder = Instance.new("Frame")
	holder.Name = "Slots"
	holder.BackgroundTransparency = 1
	holder.Position = UDim2.new(0, 44, 0, 0)
	holder.Size = UDim2.new(0.72, -44, 1, 0)
	holder.Parent = f
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.Padding = UDim.new(0, 4)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = holder
	slotsHolder = holder
	local b = Instance.new("Frame")
	b.Name = "Bar"
	b.BackgroundColor3 = BP.Empty
	b.AnchorPoint = Vector2.new(0, 0.5)
	b.Position = UDim2.new(0, 44, 0.5, 0)
	b.Size = UDim2.new(0.72, -44, 0.45, 0)
	b.Visible = false
	corner(b, 8)
	b.Parent = f
	local bf = Instance.new("Frame")
	bf.Name = "Fill"
	bf.BackgroundColor3 = C.Gold
	bf.Size = UDim2.fromScale(0, 1)
	corner(bf, 8)
	bf.Parent = b
	bar, barFill = b, bf
	local l = Instance.new("TextLabel")
	l.Name = "Count"
	l.BackgroundTransparency = 1
	l.AnchorPoint = Vector2.new(1, 0)
	l.Position = UDim2.new(1, -8, 0, 0)
	l.Size = UDim2.new(0.28, -8, 1, 0)
	l.Font = UI.Font
	l.TextScaled = true
	l.TextColor3 = C.Flash
	l.TextStrokeTransparency = 0
	l.TextStrokeColor3 = UI.TextStroke
	l.TextXAlignment = Enum.TextXAlignment.Right
	local tc = Instance.new("UITextSizeConstraint")
	tc.MaxTextSize = 30
	tc.Parent = l
	l.Parent = f
	countL = l
	Hud.slot(f, "pack")
	Tooltip.attach(f, function()
		return FallMath.fill(Content.Hud.Backpack, { num("Pack"), num("PackCap") }), Content.Tooltip.Backpack
	end)
	LocalPlayer:GetAttributeChangedSignal("Pack"):Connect(refresh)
	LocalPlayer:GetAttributeChangedSignal("PackCap"):Connect(refresh)
	Ctx.on("State", refresh)
	refresh()
end

return Backpack
