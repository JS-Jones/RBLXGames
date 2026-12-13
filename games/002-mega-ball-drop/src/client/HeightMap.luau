--!strict
--[[
	HeightMap (client): the tower at a glance on the right side of the screen (GDD rev 8 §9; style.md "Height map HUD").
	- A slim 72 px track flush to the RIGHT edge, vertically centred (owner 2026-12-11), up to 60% of the screen height
	  on touch (52% on desktop), sized by HudLayout so it clears SHOP / UPGRADES and the phone jump button. A sky gradient
	  inside mirrors the climb; "TOP" in Gold marks the goal at the top.
	- 10 ticks at each deck's height: a 16 x 4 bar in the gem colour plus the short name. Locked floors are grey with a
	  lock and the cost in Gold; your highest owned floor has a white outline; the next floor pulses Gold when you can
	  afford it. Each tick has a 44 px hit area: hover / tap -> tooltip (name, xmult, owned or cost, its new element);
	  a locked tick also opens the BUY card (FloorBuy).
	- YOU: a 24 px dot in your ball-skin colour with a "YOU" tag; others: 12 px dots with initials (up to 24). Updated
	  at 5 Hz from each character's height (on a rail = that deck's tick), eased over 0.2 s.

	HeightMap.Start()
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Ctx = require(script.Parent.Ctx)
local Tooltip = require(script.Parent.Tooltip)
local FloorBuy = require(script.Parent.FloorBuy)
local Kit = Ctx.Lib:WaitForChild("Kit")
local Widgets = require(Kit:WaitForChild("UI"):WaitForChild("Widgets")) :: any
local HudKit = require(Ctx.Lib:WaitForChild("HudKit")) :: any
local HudLayout = require(script.Parent.HudLayout)

local Theme = Ctx.Theme
local Content = Ctx.Content
local Format = Ctx.Format
local UI = Theme.UI
local C = Theme.Colors
local HM = Theme.HeightMap or {}
local W = Content.HeightMap
local LocalPlayer = Players.LocalPlayer

local HeightMap = {}

-- The new element per floor (GDD rev 8 §8), keys into Content.Elements. Config.Floors[k].Element wins when present.
local ELEMENTS = { "peg", "peg", "bumper", "spinner", "pad", "gold", "splitter", "portal", "comet", "vortex" }

type Tick = { k: number, bar: Frame, label: TextLabel, stopPulse: (() -> ())?, outline: UIStroke }
type Dot = { frame: Frame, text: TextLabel, y: number }

local track: Frame? = nil
local ticks: { Tick } = {}
local you: Frame? = nil
local youY = -1
local dots: { Dot } = {}
local topY = 290

local function frac(y: number): number
	return math.clamp(y / topY, 0, 1)
end

local function skinColor(p: Player): Color3
	local id = p:GetAttribute("BallSkin")
	local skins = Theme.Skins or {}
	if type(id) == "string" then
		local s = skins[id]
		if not s then
			local short = string.lower((string.gsub(id, "^skin_", "")))
			for k, v in skins do
				if string.lower(k) == short then
					s = v
					break
				end
			end
		end
		if type(s) == "table" and typeof(s.Color) == "Color3" then
			return s.Color
		end
	end
	return if p == LocalPlayer then C.Pink else C.Peg
end

local function elementOf(k: number): any
	local f = Ctx.Config.Floors and Ctx.Config.Floors[k]
	local id = if type(f) == "table" and type(f.Element) == "string" then f.Element else ELEMENTS[k]
	local e = id and Content.Elements and Content.Elements[id]
	return if type(e) == "table" then e else nil
end

local function multText(k: number): string
	local f = Ctx.Config.Floors and Ctx.Config.Floors[k]
	local m = if type(f) == "table" then tonumber(f.Mult) or 1 else 1
	return if m == math.floor(m) then string.format("%d", m) else tostring(m)
end

local function tipFor(k: number): (string?, string?)
	local owned = FloorBuy.owned()
	local status = if k <= owned then Content.FloorGate.Owned else string.format(W.Cost, Format.short(FloorBuy.cost(k) or 0))
	local body = string.format(W.Tip, Ctx.floorName(k), multText(k), status)
	local e = elementOf(k)
	if e and k >= 3 then
		body ..= "\n" .. string.format(W.Element, e.Name or "") .. "\n" .. (e.Tip or "")
	end
	return string.upper(Ctx.floorName(k)), body
end

local function shortName(k: number): string
	local list = Content.FloorShort
	return if type(list) == "table" and type(list[k]) == "string" then list[k] else Ctx.floorName(k)
end

local function goldHex(): string
	local g = C.Gold
	return string.format("#%02X%02X%02X", math.floor(g.R * 255), math.floor(g.G * 255), math.floor(g.B * 255))
end

local function paintTicks()
	local owned = FloorBuy.owned()
	local coins = FloorBuy.coins()
	local gh = goldHex()
	for _, t in ticks do
		local k = t.k
		local locked = k > owned
		t.bar.BackgroundColor3 = if locked then (HM.Locked or C.Metal) else Ctx.gem(k)
		t.outline.Enabled = k == owned
		if locked then
			t.label.Text = string.format('🔒 %s <font color="%s">%s</font>', shortName(k), gh, Format.short(FloorBuy.cost(k) or 0))
		else
			t.label.Text = shortName(k)
		end
		local pulse = k == owned + 1 and coins >= (FloorBuy.cost(k) or math.huge)
		if pulse and not t.stopPulse then
			t.stopPulse = HudKit.pulse(t.bar, C.Gold)
		elseif not pulse and t.stopPulse then
			(t.stopPulse :: () -> ())()
			t.stopPulse = nil
		end
	end
end

local function charY(p: Player): number?
	local deck = p:GetAttribute("Deck")
	if type(deck) == "number" and deck > 0 then
		return Ctx.deckTop(deck)
	end
	local char = p.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if hrp and hrp:IsA("BasePart") then
		return math.max(0, hrp.Position.Y - 3)
	end
	return nil
end

local function initials(name: string): string
	local a = string.sub(name, 1, 1)
	local b = string.match(name, "[%u%d]", 2) or ""
	return string.upper(a) .. b
end

local EASE = TweenInfo.new(HM.Ease or 0.2, Enum.EasingStyle.Quad)

local function place(obj: GuiObject, y: number)
	TweenService:Create(obj, EASE, { Position = UDim2.new(obj.Position.X.Scale, obj.Position.X.Offset, 1 - frac(y), 0) }):Play()
end

local function newDot(parent: Instance): Dot
	local size = HM.OtherSize or 12
	local f = Instance.new("Frame")
	f.Name = "Other"
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Size = UDim2.fromOffset(size, size)
	f.Position = UDim2.new(0.62, 0, 1, 0)
	f.BorderSizePixel = 0
	f.Visible = false
	f.ZIndex = 4
	HudKit.corner(f, size)
	local s = Instance.new("UIStroke")
	s.Color = UI.TextStroke
	s.Thickness = 1.5
	s.Parent = f
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.AnchorPoint = Vector2.new(0, 0.5)
	t.Position = UDim2.new(1, 2, 0.5, 0)
	t.Size = UDim2.fromOffset(22, 12)
	t.Font = UI.FontBody
	t.TextSize = 11
	t.TextColor3 = C.Flash
	t.TextStrokeTransparency = 0.2
	t.TextXAlignment = Enum.TextXAlignment.Left
	t.ZIndex = 4
	t.Parent = f
	f.Parent = parent
	return { frame = f, text = t, y = -1 }
end

local function refreshDots()
	local tr = track
	if not tr then
		return
	end
	local y = charY(LocalPlayer)
	local yf = you
	if yf and y and math.abs(y - youY) > 0.3 then
		youY = y
		place(yf, y)
	end
	if yf then
		yf.BackgroundColor3 = skinColor(LocalPlayer)
	end
	local i = 0
	for _, p in Players:GetPlayers() do
		if p == LocalPlayer then
			continue
		end
		local py = charY(p)
		if not py then
			continue
		end
		i += 1
		if i > (HM.MaxOthers or 24) then
			break
		end
		local d = dots[i]
		if not d then
			d = newDot(tr)
			dots[i] = d
		end
		d.frame.Visible = true
		d.frame.BackgroundColor3 = skinColor(p)
		d.text.Text = initials(p.DisplayName)
		if math.abs(py - d.y) > 0.3 then
			d.y = py
			place(d.frame, py)
		end
	end
	for j = i + 1, #dots do
		dots[j].frame.Visible = false
	end
end

local function build()
	local gui = Widgets.screen("MBDHeightMap", 6, false)
	local touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	local hScale = if touch then (HM.HeightScale or 0.6) else (HM.HeightScaleDesktop or 0.52)
	local width = HM.Width or 72
	-- matches HudLayout's map footprint; owner patch 5: no floor names on small screens (HudLayout.PhoneLabelW = 0)
	local labelW = if Widgets.small() then HudLayout.PhoneLabelW else 110
	topY = Ctx.deckTop(Ctx.floors()) + 24

	local holder = Instance.new("Frame")
	holder.Name = "HeightMap"
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(1, 0.5)
	-- owner 2026-12-11: flush to the RIGHT edge, centred vertically; HudLayout sizes it under the corner buttons
	holder.Position = UDim2.new(1, 0, 0.5, 0)
	holder.Size = UDim2.new(0, width, hScale, 0)
	holder.Parent = gui
	HudLayout.bind(holder, "map")

	local t = Instance.new("Frame")
	t.Name = "Track"
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundColor3 = C.Backboard
	t.BackgroundTransparency = 0.1
	HudKit.corner(t, 14)
	local st = HudKit.stroke(t, C.Cabinet, 3, 0)
	st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	local g = Instance.new("UIGradient")
	local stops = {}
	for _, s in (HM.Sky or {}) :: { any } do
		table.insert(stops, ColorSequenceKeypoint.new(s[1], s[2]))
	end
	if #stops >= 2 then
		g.Color = ColorSequence.new(stops)
	end
	g.Rotation = 270 -- offset 0 at the bottom (the plaza), 1 at the top (space)
	g.Parent = t
	t.Parent = holder
	track = t

	-- TOP: the goal
	local top = Widgets.text(holder, W.Top, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 0, -2),
		Size = UDim2.fromOffset(width, 22),
		TextColor3 = C.Gold,
	}, { max = UI.TextSizes.Small })
	top.Font = UI.Font
	local crown = Instance.new("Frame")
	crown.Name = "Goal"
	crown.AnchorPoint = Vector2.new(0.5, 0)
	crown.Position = UDim2.new(0.5, 0, 0, 3)
	crown.Size = UDim2.new(1, -16, 0, 4)
	crown.BackgroundColor3 = C.Gold
	crown.BorderSizePixel = 0
	HudKit.corner(crown, 2)
	crown.Parent = t

	for k = 1, Ctx.floors() do
		local y = 1 - frac(Ctx.deckTop(k))
		local bar = Instance.new("Frame")
		bar.Name = "Tick_" .. k
		bar.AnchorPoint = Vector2.new(0, 0.5)
		bar.Position = UDim2.new(0, 4, y, 0)
		bar.Size = UDim2.fromOffset(16, 4)
		bar.BorderSizePixel = 0
		bar.ZIndex = 3
		HudKit.corner(bar, 2)
		local outline = Instance.new("UIStroke")
		outline.Color = C.Flash
		outline.Thickness = 2
		outline.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		outline.Enabled = false
		outline.Parent = bar
		bar.Parent = t
		local label = Instance.new("TextLabel")
		label.Name = "Name_" .. k
		label.BackgroundTransparency = 1
		label.AnchorPoint = Vector2.new(1, 0.5)
		label.Position = UDim2.new(0, -6, y, 0)
		label.Size = UDim2.fromOffset(labelW, 16)
		label.Font = UI.FontBody
		label.TextSize = 14
		label.RichText = true
		label.TextColor3 = C.Flash
		label.TextStrokeColor3 = UI.TextStroke
		label.TextStrokeTransparency = 0
		label.TextXAlignment = Enum.TextXAlignment.Right
		label.ZIndex = 3
		label.Visible = labelW > 0
		if labelW > 0 and labelW < 110 then
			-- phones: a narrower name column (HudLayout); long names shrink instead of clipping
			label.TextScaled = true
			local tc = Instance.new("UITextSizeConstraint")
			tc.MaxTextSize = 14
			tc.Parent = label
		end
		label.Parent = t
		-- 44 px hit area over the name and the tick
		local hit = Instance.new("TextButton")
		hit.Name = "Hit_" .. k
		hit.Text = ""
		hit.AutoButtonColor = false
		hit.BackgroundTransparency = 1
		hit.AnchorPoint = Vector2.new(1, 0.5)
		hit.Position = UDim2.new(0, 22, y, 0)
		hit.Size = UDim2.fromOffset(labelW + 22, HM.TickHit or UI.MinTouch)
		hit.ZIndex = 5
		hit.Parent = t
		-- owner patch 5: no tooltip pop when the map is TAPPED on touch / small screens (hover on PC only)
		Tooltip.attach(hit, function()
			return tipFor(k)
		end, { tap = false })
		hit.Activated:Connect(function()
			if k > FloorBuy.owned() then
				FloorBuy.open(k)
			end
		end)
		table.insert(ticks, { k = k, bar = bar, label = label, stopPulse = nil, outline = outline })
	end

	-- YOU
	local ys = HM.YouSize or 24
	local yf = Instance.new("Frame")
	yf.Name = "You"
	yf.AnchorPoint = Vector2.new(0.5, 0.5)
	yf.Position = UDim2.new(0.62, 0, 1, 0)
	yf.Size = UDim2.fromOffset(ys, ys)
	yf.BackgroundColor3 = C.Pink
	yf.ZIndex = 6
	HudKit.corner(yf, ys)
	local ystroke = Instance.new("UIStroke")
	ystroke.Color = C.Flash
	ystroke.Thickness = 3
	ystroke.Parent = yf
	local ytag = Instance.new("TextLabel")
	ytag.BackgroundTransparency = 1
	ytag.AnchorPoint = Vector2.new(0.5, 1)
	ytag.Position = UDim2.new(0.5, 0, 0, -1)
	ytag.Size = UDim2.fromOffset(40, 16)
	ytag.Font = UI.Font
	ytag.TextSize = 14
	ytag.Text = W.You
	ytag.TextColor3 = C.Gold
	ytag.TextStrokeColor3 = UI.TextStroke
	ytag.TextStrokeTransparency = 0
	ytag.ZIndex = 6
	ytag.Parent = yf
	yf.Parent = t
	you = yf
end

function HeightMap.Start()
	build()
	paintTicks()
	local acc = 0
	local paintAcc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		paintAcc += dt
		if acc >= 0.2 then -- 5 Hz
			acc = 0
			refreshDots()
		end
		if paintAcc >= 1 then
			paintAcc = 0
			paintTicks()
		end
	end)
	Ctx.on("State", paintTicks)
	Ctx.on("FloorBought", paintTicks)
	Ctx.on("GE:FloorUnlocked", function()
		task.defer(paintTicks)
	end)
	LocalPlayer:GetAttributeChangedSignal("OwnedFloor"):Connect(paintTicks)
	LocalPlayer:GetAttributeChangedSignal("KitCoins"):Connect(paintTicks)
end

return HeightMap
