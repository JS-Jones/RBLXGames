--!strict
--[[
	Hud: the always-on HUD (mobile first; built on Kit Widgets/Feedback and lib/HudKit).
	- Tickets (top centre, a gold ticket that counts up when the slam's ticket burst arrives)
	- the objective line under it (Hud.setObjective)
	- Strength / Speed levels with XP bars, "+N" pops, level-up popups and the speed-lines puff (top left)
	- UPGRADES (top right, pulses when something is affordable)
	- the DROP button: a 132 px circle on the right, above the mobile jump button; hold = Pour(true), release =
	  Pour(false). Desktop: hold E or the button; gamepad: R2. Label: HOLD E / HOLD / HOLD R2, or the tutorial's
	  WAIT... / NOW!
	- "Hold DROP to pour!" deck hint, "Machine busy!", server toasts (GameEvent Toast), level-ups, the floor-unlock
	  ribbon (GameEvent FloorUnlocked: gem-coloured, slides in 0.15 s, holds 2.5 s) and others' Fx FloorReached toasts
	Hud.Start()    Hud.setObjective(text?, color?)    Hud.setDropMode("wait" | "now" | nil, left?)    Hud.dropButton
	(left = seconds until the trip 1-2 gate opens anyway: the label reads "NOW in 7...")
]]

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Ctx = require(script.Parent.Ctx)
local FallMath = require(script.Parent.FallMath)
local Audio = require(script.Parent.Fall.Audio)
local Fx = require(script.Parent.Fall.Fx)
local Carry = require(script.Parent.Carry)
local Upgrades = require(script.Parent.Upgrades)
local HudLayout = require(script.Parent.HudLayout)
local Kit = Ctx.Lib:WaitForChild("Kit")
local Widgets = require(Kit:WaitForChild("UI"):WaitForChild("Widgets")) :: any
local Feedback = require(Kit:WaitForChild("UI"):WaitForChild("Feedback")) :: any
local HudKit = require(Ctx.Lib:WaitForChild("HudKit")) :: any

local Theme = Ctx.Theme
local Content = Ctx.Content
local Format = Ctx.Format
local UI = Theme.UI
local LocalPlayer = Players.LocalPlayer

local Hud = {}
Hud.dropButton = nil :: TextButton?
Hud.upgradesButton = nil :: TextButton? -- the HUD UPGRADES button (Guide points at it)
Hud.shopButton = nil :: GuiButton? -- the HUD SHOP button (set by Abilities; Guide's "shape" step points at it)

local busyEvent = false
local ticketLabel: TextLabel? = nil
local shownTickets = 0
local fallActive = false
local objective: TextLabel? = nil
local objectiveFrame: Frame? = nil
local statRows: { [string]: { label: TextLabel, setBar: (number) -> (), bar: Frame, extra: TextLabel } } = {}
local lastXp: { [string]: number } = {}
local lastLevel: { [string]: number } = {}
local upgradesBtn: TextButton? = nil
local stopUpgPulse: (() -> ())? = nil
local dropBtn: TextButton? = nil
local dropSub: TextLabel? = nil
local dropRing: UIStroke? = nil
local dropHint: TextLabel? = nil
local busyLabel: TextLabel? = nil
local holding = 0
local holdStart = 0
local dropMode: string? = nil
local dropLeft: number? = nil
local pressedThisTrip = false
local pourRemote: RemoteEvent? = nil
local lastInput = "Keyboard"

local function coins(): number
	local c = LocalPlayer:GetAttribute("KitCoins")
	return if type(c) == "number" then c else 0
end

local function setTickets(n: number, animate: boolean)
	local l = ticketLabel
	if not l then
		return
	end
	if animate and n > shownTickets then
		HudKit.countUp(l, shownTickets, n, 0.6, function(v: number): string
			return Format.short(math.floor(v + 0.5))
		end)
		Feedback.pop(l, UI.PopScale)
	else
		l.Text = Format.short(n)
	end
	shownTickets = n
end

function Hud.setObjective(text: string?, color: Color3?)
	local o = objective
	local f = objectiveFrame
	if not o or not f then
		return
	end
	if not text or text == "" then
		f.Visible = false
		return
	end
	if o.Text ~= text then
		o.Text = text
		f.Visible = true
		Feedback.pop(f, 1.1)
	end
	o.TextColor3 = color or Theme.Colors.Flash
end

local function inputLabel(): string
	local words = Content.Input.Drop
	return words[lastInput] or words.Keyboard
end

local function refreshDropLabel()
	local s = dropSub
	if not s then
		return
	end
	if dropMode == "wait" then
		-- rev 5: "NOW in 7..." when the server says how long the gate can still hold, else "WAIT..."
		s.Text = if dropLeft and dropLeft > 0 and Content.Onboarding.NowIn
			then FallMath.fill(Content.Onboarding.NowIn, math.ceil(dropLeft))
			else Content.Onboarding.Wait
		s.TextColor3 = Theme.Colors.Flash
	elseif dropMode == "now" then
		s.Text = Content.Onboarding.Now
		s.TextColor3 = Theme.Colors.Gold
	else
		s.Text = inputLabel()
		s.TextColor3 = Theme.Colors.Flash
	end
end

function Hud.setDropMode(mode: string?, left: number?)
	if mode == dropMode then
		if left ~= dropLeft then
			dropLeft = left
			refreshDropLabel()
		end
		return
	end
	dropLeft = left
	local was = dropMode
	dropMode = mode
	refreshDropLabel()
	local b = dropBtn
	if b and mode == "now" and was == "wait" then
		Feedback.pop(b, 1.35)
		Audio.play("Now", 1, 0.8)
	end
end

-- DROP --------------------------------------------------------------------------------------------------------------
local function sendPour(on: boolean)
	local r = pourRemote
	if r then
		r:FireServer(on)
	end
end

local function press()
	holding += 1
	if holding > 1 then
		return
	end
	holdStart = os.clock()
	pressedThisTrip = true
	if dropMode ~= "wait" then
		Carry.predictPop()
	end
	sendPour(true)
	Ctx.emit("DropHeld", true)
	local b = dropBtn
	if b then
		Feedback.pop(b, 0.9)
	end
end

local function release()
	if holding <= 0 then
		return
	end
	holding = 0
	sendPour(false)
	Ctx.emit("DropHeld", false)
end

local function canDrop(): boolean
	local d = LocalPlayer:GetAttribute("Deck")
	local c = LocalPlayer:GetAttribute("Carry")
	return type(d) == "number" and d > 0 and type(c) == "number" and c > 0
end

local function buildDrop(gui: ScreenGui)
	local size = UI.DropButton
	local b = Instance.new("TextButton")
	b.Name = "Drop"
	b.AutoButtonColor = false
	b.Text = ""
	b.AnchorPoint = Vector2.new(1, 1)
	b.Size = UDim2.fromOffset(size, size)
	-- Above the mobile jump button (bottom-right corner); lower on desktop.
	b.Position = if UserInputService.TouchEnabled then UDim2.new(1, -24, 1, -170) else UDim2.new(1, -40, 1, -60)
	b.BackgroundColor3 = UI.Primary
	b.Visible = false
	HudKit.corner(b, size)
	local ring = HudKit.stroke(b, Theme.Colors.Gold, 4, 0.5)
	ring.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	dropRing = ring
	local main = Widgets.text(b, Content.Buttons.Drop, {
		Position = UDim2.fromScale(0.1, 0.2),
		Size = UDim2.fromScale(0.8, 0.4),
		TextColor3 = Theme.Colors.Flash,
	}, { max = UI.TextSizes.Big })
	main.Font = UI.Font
	local sub = Widgets.text(b, inputLabel(), {
		Position = UDim2.fromScale(0.15, 0.6),
		Size = UDim2.fromScale(0.7, 0.2),
		TextColor3 = Theme.Colors.Flash,
	}, { max = UI.TextSizes.Small })
	dropSub = sub
	b.InputBegan:Connect(function(input: InputObject)
		local t = input.UserInputType
		if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
			press()
		end
	end)
	b.InputEnded:Connect(function(input: InputObject)
		local t = input.UserInputType
		if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
			release()
		end
	end)
	b.Parent = gui
	dropBtn = b
	Hud.dropButton = b
	HudLayout.bind(b, "drop")

	local hint = Widgets.text(gui, Content.Onboarding.HoldDrop, {
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -16, 1, if UserInputService.TouchEnabled then -170 - size - 8 else -60 - size - 8),
		Size = UDim2.fromOffset(260, 36),
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = Theme.Colors.Gold,
		Visible = false,
	}, { max = UI.TextSizes.Body })
	dropHint = hint
	HudLayout.bind(hint, "dropHint")
	local busy = Widgets.text(gui, Content.Hud.Busy, {
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -16, 1, if UserInputService.TouchEnabled then -170 - size - 46 else -60 - size - 46),
		Size = UDim2.fromOffset(260, 32),
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = Theme.Colors.Bad,
		Visible = false,
	}, { max = UI.TextSizes.Body })
	busyLabel = busy
	HudLayout.bind(busy, "busy")

	ContextActionService:BindAction("MBDDrop", function(_name, state, _input)
		if not canDrop() then
			if state == Enum.UserInputState.End then
				release()
			end
			return Enum.ContextActionResult.Pass
		end
		if state == Enum.UserInputState.Begin then
			press()
		elseif state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
			release()
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.KeyCode.E, Enum.KeyCode.ButtonR2)
end

local STATS = { "strength", "speed" } -- rev 8: Jump removed (owner playtest #2)
local function statColor(stat: string): Color3
	local S = Theme.Stats or {}
	if stat == "strength" then
		return S.Strength or Theme.Colors.Pink
	elseif stat == "speed" then
		return S.Speed or Theme.Colors.Peg
	end
	return Theme.Colors.Mint
end

-- Stats -----------------------------------------------------------------------------------------------------------
local function buildStats(gui: ScreenGui)
	local panel = Widgets.panel(gui, {
		Name = "Stats",
		Position = UDim2.fromOffset(12, 8),
		Size = UDim2.fromOffset(210, 112),
	})
	panel.BackgroundColor3 = UI.PanelColor
	panel.BackgroundTransparency = UI.PanelTransparency
	for i, stat in STATS do
		local y = 8 + (i - 1) * 52
		local label = Widgets.text(panel, "", {
			Position = UDim2.fromOffset(10, y),
			Size = UDim2.new(0.62, -10, 0, 24),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = statColor(stat),
		}, { max = 22 })
		label.Font = UI.Font
		local extra = Widgets.text(panel, "", {
			Position = UDim2.new(0.62, 0, 0, y),
			Size = UDim2.new(0.38, -10, 0, 24),
			TextXAlignment = Enum.TextXAlignment.Right,
		}, { body = true, max = 16, color = Theme.Colors.TextDim })
		local bar, setBar = HudKit.bar(panel, {
			Position = UDim2.fromOffset(10, y + 28),
			Size = UDim2.new(1, -20, 0, 12),
		}, statColor(stat))
		statRows[stat] = { label = label, setBar = setBar, bar = bar, extra = extra }
	end
	-- Phones (owner patch 4): a compact panel, one line per stat (name left, bar right, the extra over the bar).
	HudLayout.bind(panel, "stats", function(obj: GuiObject, rect: any, L: any)
		obj.AnchorPoint = Vector2.zero
		obj.Position = UDim2.fromOffset(rect.x, rect.y)
		obj.Size = UDim2.fromOffset(rect.w, rect.h)
		for i, stat in STATS do
			local row = statRows[stat]
			if not row then
				continue
			end
			if L.small then
				local pitch = (rect.h - 4) / 2
				local y = 2 + (i - 1) * pitch
				row.label.Position = UDim2.fromOffset(8, y + 1)
				row.label.Size = UDim2.new(0.5, -8, 0, pitch - 2)
				row.bar.Position = UDim2.new(0.5, 2, 0, y + pitch / 2 - 5)
				row.bar.Size = UDim2.new(0.5, -10, 0, 10)
				row.extra.Position = UDim2.new(0.5, 2, 0, y + 2)
				row.extra.Size = UDim2.new(0.5, -12, 0, pitch - 4)
				row.extra.ZIndex = row.bar.ZIndex + 2
			else
				local y = 8 + (i - 1) * 52
				row.label.Position = UDim2.fromOffset(10, y)
				row.label.Size = UDim2.new(0.62, -10, 0, 24)
				row.bar.Position = UDim2.fromOffset(10, y + 28)
				row.bar.Size = UDim2.new(1, -20, 0, 12)
				row.extra.Position = UDim2.new(0.62, 0, 0, y)
				row.extra.Size = UDim2.new(0.38, -10, 0, 24)
			end
		end
	end)
end

local function feetPos(): Vector3?
	local char = LocalPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if hrp and hrp:IsA("BasePart") then
		return hrp.Position - Vector3.new(0, 2.5, 0)
	end
	return nil
end

local function applyStats(s: any)
	for _, stat in STATS do
		local row = statRows[stat]
		local v = s[stat]
		if not row or type(v) ~= "table" then
			continue
		end
		local level = tonumber(v.level) or 1
		local xp = tonumber(v.xp) or 0
		local need = math.max(tonumber(v.need) or 1, 1)
		local fmt = if stat == "strength" then Content.Hud.Strength else Content.Hud.Speed
		row.label.Text = FallMath.fill(fmt, level)
		row.setBar(xp / need)
		local pumped = s.pumped and tonumber(s.pumped[stat]) or 0
		if pumped > 0 then
			row.extra.Text = FallMath.fill(Content.Hud.Pumped, pumped)
			row.extra.TextColor3 = Theme.Colors.Stairs
		elseif stat == "strength" then
			row.extra.Text = FallMath.fill(Content.Hud.Carry, tonumber(s.balls) or level)
			row.extra.TextColor3 = Theme.Colors.TextDim
		else
			row.extra.Text = ""
		end
		-- "+N" pops on the bar and at your feet while you climb.
		local prevXp = lastXp[stat]
		local prevLevel = lastLevel[stat]
		if prevXp and prevLevel == level and xp > prevXp then
			local gain = math.floor(xp - prevXp + 0.5)
			if gain > 0 then
				local txt = FallMath.fill(Content.Fall.Peg, tostring(gain))
				local color = statColor(stat)
				Feedback.floatAt(row.bar, txt, color, 22)
				local fp = feetPos()
				if fp and stat == "speed" then
					Feedback.float(fp, txt, color)
				end
			end
		end
		lastXp[stat] = xp
		lastLevel[stat] = level
	end
end

local function updateUpgradePulse()
	local b = upgradesBtn
	if not b then
		return
	end
	local can = Upgrades.affordable(Ctx.state, coins())
	if can and not stopUpgPulse then
		stopUpgPulse = HudKit.pulse(b, Theme.Colors.Flash)
	elseif not can and stopUpgPulse then
		stopUpgPulse()
		stopUpgPulse = nil
	end
end

-- Toasts from the server ------------------------------------------------------------------------------------------
local function resolve(key: string): string?
	local cur: any = Content
	if string.find(key, ".", 1, true) then
		for part in string.gmatch(key, "[^%.]+") do
			if type(cur) ~= "table" then
				return nil
			end
			cur = cur[part]
		end
		return if type(cur) == "string" then cur else nil
	end
	for _, section in Content do
		if type(section) == "table" and type(section[key]) == "string" then
			return section[key]
		end
	end
	return nil
end

local function onToast(p: any)
	if type(p) ~= "table" or type(p.key) ~= "string" then
		return
	end
	local template = resolve(p.key)
	if not template then
		return
	end
	local params = p.params
	if type(params) == "table" then
		local out = {}
		for i, v in params do
			out[i] = if type(v) == "number" and math.abs(v) >= 1000 then Format.short(v) else v
		end
		params = out
	end
	if string.sub(p.key, 1, 7) == "Invite." then
		-- friend-joined / welcome gift: a gold reward toast with a sparkle
		Feedback.toast(FallMath.fill(template, params), "gold", 4)
		Audio.play("Sparkle", 1, 0.6)
		return
	end
	Feedback.toast(FallMath.fill(template, params), "info")
end

-- The floor-unlock ribbon (style "Floor-unlock banner"): full width, top third, the floor's gem colour.
local ribbonToken = 0
local function floorRibbon(gui: ScreenGui, floor: number)
	ribbonToken += 1
	local token = ribbonToken
	local old = gui:FindFirstChild("FloorRibbon")
	if old then
		old:Destroy()
	end
	local B = Theme.FloorBanner or { SlideIn = 0.15, Hold = 2.5, EdgeFlash = Theme.Colors.Flash }
	local color = Ctx.gem(floor)
	local f = Instance.new("Frame")
	f.Name = "FloorRibbon"
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(-0.6, 0.3)
	f.Size = UDim2.new(1, 0, 0, 120)
	f.BackgroundColor3 = UI.PanelColor
	f.BackgroundTransparency = 0.1
	f.BorderSizePixel = 0
	f.ZIndex = 20
	local stroke = HudKit.stroke(f, color, 4, 0)
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	local name = string.upper(Ctx.floorName(floor))
	local top = Widgets.text(f, FallMath.fill(Content.Training.FloorUnlocked, name), {
		Position = UDim2.new(0.05, 0, 0, 6),
		Size = UDim2.new(0.9, 0, 0, 62),
		TextColor3 = color,
		ZIndex = 21,
	}, { max = UI.TextSizes.Big + 16 })
	top.Font = UI.Font
	local mult = Ctx.Config.Floors and Ctx.Config.Floors[floor] and Ctx.Config.Floors[floor].Mult or floor
	local sub = Widgets.text(f, FallMath.fill(Content.Fall.Bin, FallMath.mult(mult)), {
		Position = UDim2.new(0.05, 0, 0, 70),
		Size = UDim2.new(0.9, 0, 0, 42),
		TextColor3 = Theme.Colors.Flash,
		ZIndex = 21,
	}, { max = UI.TextSizes.Big })
	sub.Font = UI.Font
	f.Parent = gui
	TweenService:Create(f, TweenInfo.new(B.SlideIn, Enum.EasingStyle.Quad), { Position = UDim2.fromScale(0.5, 0.3) }):Play()
	Fx.edgeFlash(B.EdgeFlash or Theme.Colors.Flash, 0.4, 0.25)
	local fxGui = Fx.screen
	if fxGui then
		HudKit.confetti(fxGui, 50, { color, Theme.Colors.Gold, Theme.Colors.Flash })
	end
	task.delay(B.SlideIn + B.Hold, function()
		if token ~= ribbonToken or not f.Parent then
			return
		end
		local out = TweenService:Create(f, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = UDim2.fromScale(1.6, 0.3) })
		out.Completed:Once(function()
			f:Destroy()
		end)
		out:Play()
	end)
end

-- Build -----------------------------------------------------------------------------------------------------------
function Hud.Start()
	local gui = Widgets.screen("MBDHud", 6, false)

	-- Tickets: a gold ticket with notched ends
	local ticket = Instance.new("Frame")
	ticket.Name = "Tickets"
	ticket.AnchorPoint = Vector2.new(0.5, 0)
	ticket.Position = UDim2.new(0.5, 0, 0, 6)
	ticket.Size = UDim2.fromOffset(200, 54)
	ticket.BackgroundColor3 = Theme.Colors.Gold
	HudKit.corner(ticket, 10)
	HudKit.stroke(ticket, Theme.Colors.Flash, 3, 0.4)
	for _, x in { 0, 1 } do
		local notch = Instance.new("Frame")
		notch.AnchorPoint = Vector2.new(0.5, 0.5)
		notch.Position = UDim2.fromScale(x, 0.5)
		notch.Size = UDim2.fromOffset(18, 18)
		notch.BackgroundColor3 = UI.PanelColor
		HudKit.corner(notch, 9)
		notch.Parent = ticket
	end
	local cap = Widgets.text(ticket, Content.Hud.Tickets, {
		Position = UDim2.new(0, 16, 0, 2),
		Size = UDim2.new(1, -32, 0, 16),
		TextColor3 = UI.TextStroke,
	}, { body = true, max = 14, stroke = 0 })
	cap.TextStrokeTransparency = 1
	local num = Widgets.text(ticket, "0", {
		Position = UDim2.new(0, 16, 0, 16),
		Size = UDim2.new(1, -32, 1, -18),
		TextColor3 = Theme.Colors.Flash,
	}, { max = 34 })
	num.Font = UI.Font
	ticket.Parent = gui
	ticketLabel = num
	HudLayout.bind(ticket, "tickets")
	Ctx.ticketsGui = ticket

	-- Objective line
	local of = Instance.new("Frame")
	of.Name = "Objective"
	of.AnchorPoint = Vector2.new(0.5, 0)
	of.Position = UDim2.new(0.5, 0, 0, 82)
	of.Size = UDim2.new(0.5, 0, 0, 34)
	of.BackgroundColor3 = UI.PanelColor
	of.BackgroundTransparency = 1 -- owner patch 4: no bar behind the line, just outlined text (hidden when empty)
	of.Visible = false
	HudKit.corner(of, 10)
	local ofc = Instance.new("UISizeConstraint")
	ofc.MinSize = Vector2.new(120, 30) -- HudLayout sets the width (240..520 where it fits)
	ofc.MaxSize = Vector2.new(520, 40)
	ofc.Parent = of
	objective = Widgets.text(of, "", {
		Position = UDim2.fromOffset(10, 3),
		Size = UDim2.new(1, -20, 1, -6),
	}, { max = 22 })
	local ost = objective:FindFirstChildOfClass("UIStroke")
	if ost then
		ost.Thickness = 2 -- readable over the world without the bar behind it
		ost.Transparency = 0
	end
	-- The next-goal line is tappable ("tap = go there", GDD §10): Tutorial decides where.
	local tap = Instance.new("TextButton")
	tap.Name = "Tap"
	tap.Text = ""
	tap.BackgroundTransparency = 1
	tap.Position = UDim2.new(0, 0, 0, -7)
	tap.Size = UDim2.new(1, 0, 1, 14) -- >= 44 px tall touch target
	tap.ZIndex = 3
	tap.Activated:Connect(function()
		Feedback.pop(of, 1.08)
		Ctx.emit("ObjectiveTap")
	end)
	tap.Parent = of
	of.Parent = gui
	objectiveFrame = of
	Ctx.objectiveFrame = of -- Fall/Tally sits under it on phones while it shows (patch 5)
	HudLayout.bind(of, "objective")

	buildStats(gui)

	local ub = Widgets.button(gui, Content.Buttons.Upgrades, function()
		Ctx.emit("OpenUpgrades")
	end, "Gold", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 8),
		Size = UDim2.fromOffset(160, UI.ButtonHeight),
	})
	HudLayout.bind(ub, "upgrades")
	upgradesBtn = ub
	Hud.upgradesButton = ub

	buildDrop(gui)

	-- Wiring ------------------------------------------------------------------------------------------------------
	task.spawn(function()
		local r = Ctx.remote("Pour")
		if r and r:IsA("RemoteEvent") then
			pourRemote = r
		end
	end)
	setTickets(coins(), false)
	LocalPlayer:GetAttributeChangedSignal("KitCoins"):Connect(function()
		if not fallActive then
			setTickets(coins(), true)
		end
		updateUpgradePulse()
	end)
	Ctx.on("TicketsArrive", function(balance: any)
		setTickets(if type(balance) == "number" then math.max(balance, coins()) else coins(), true)
		Audio.play("CoinRoll", 1.2, 0.5)
	end)
	Ctx.on("FallActive", function(on: boolean)
		fallActive = on
		if not on then
			task.delay(0.5, function()
				if not fallActive and shownTickets ~= coins() then
					setTickets(coins(), true)
				end
			end)
		end
	end)
	Ctx.on("State", function(s: any)
		if type(s) == "table" then
			applyStats(s)
			updateUpgradePulse()
		end
	end)
	-- rev 5 milestones: every 5th level of any stat pays a bonus. The amount comes with LevelUp (milestone) or as
	-- GameEvent Milestone { stat, level, amount }; shown once per stat level.
	local milestoneShown: { [string]: boolean } = {}
	local function milestone(stat: any, level: number, amount: number)
		local k = tostring(stat) .. ":" .. level
		if milestoneShown[k] or amount <= 0 then
			return
		end
		milestoneShown[k] = true
		task.delay(1.6, function()
			Feedback.banner(FallMath.fill(Content.Training.Milestone, Format.short(amount)), Theme.Colors.Gold, 2.2)
			Audio.play("Fanfare", 1.2, 0.7)
			local fxGui = Fx.screen
			if fxGui then
				HudKit.confetti(fxGui, 40, { Theme.Colors.Gold, statColor(tostring(stat)), Theme.Colors.Flash })
			end
			Ctx.emit("TicketsArrive", nil)
		end)
	end
	Ctx.on("GE:Milestone", function(p: any)
		if type(p) == "table" then
			milestone(p.stat, tonumber(p.level) or 0, tonumber(p.amount) or 0)
		end
	end)
	Ctx.on("GE:LevelUp", function(p: any)
		if type(p) ~= "table" then
			return
		end
		local lv = tonumber(p.level) or 0
		local bonus = tonumber(p.milestone) or tonumber(p.bonus)
		if lv > 0 and lv % 5 == 0 and bonus then
			milestone(p.stat, lv, bonus)
		end
		local level = tonumber(p.level) or 0
		local row = statRows[p.stat]
		if p.stat == "strength" then
			local sub = FallMath.fill(Content.Training.StrengthEffect, tonumber(p.effect) or level)
			Feedback.banner(FallMath.fill(Content.Training.StrengthUp, level), Theme.Colors.Pink, 2, sub)
		elseif p.stat ~= "speed" then
			return -- rev 8: only Strength and Speed level up
		else
			-- QA-30: "Walk speed 26 -> 27!" (Formula.walkSpeed, the server's own curve)
			local sub = Content.Training.SpeedEffect
			local F = Ctx.Formula
			if F and type(F.walkSpeed) == "function" and Content.Training.SpeedWalk and level > 1 then
				local ok1, a = pcall(F.walkSpeed, level - 1)
				local ok2, b = pcall(F.walkSpeed, level)
				if ok1 and ok2 and type(a) == "number" and type(b) == "number" then
					sub = string.format(Content.Training.SpeedWalk, math.floor(a + 0.5), math.floor(b + 0.5))
				end
			end
			Feedback.banner(FallMath.fill(Content.Training.SpeedUp, level), Theme.Colors.Peg, 2.5, sub)
			Fx.speedLines()
		end
		if row then
			Feedback.pop(row.bar, 1.3)
			Feedback.pop(row.label, 1.4)
		end
		Audio.play("LevelUp", if p.stat == "speed" then 1.12 else 1, 0.8)
	end)
	Ctx.on("GE:FloorUnlocked", function(p: any)
		if type(p) == "table" and type(p.floor) == "number" then
			floorRibbon(gui, p.floor)
			if Audio.has("FloorUnlock") then
				Audio.play("FloorUnlock", 1, 0.8)
			else
				Audio.play("Unlock", 1, 0.8)
				Audio.play("Fanfare", 1, 0.6)
			end
		end
	end)
	Ctx.on("Fx:FloorReached", function(p: any)
		if type(p) ~= "table" or p.userId == LocalPlayer.UserId or type(p.floor) ~= "number" then
			return
		end
		local who = Format.name(tostring(p.name or ""), 12)
		Feedback.toast(FallMath.fill(Content.Announce.FloorReached, { who, string.upper(Ctx.floorName(p.floor)) }), "gold", 3)
	end)
	Ctx.on("GE:Toast", onToast)
	Ctx.on("GE:Busy", function(p: any)
		busyEvent = type(p) == "table" and p.on == true
	end)
	Ctx.on("GE:Pumped", function(p: any)
		if type(p) == "table" and (tonumber(p.trips) or 0) > 0 then
			Feedback.toast(Content.Training.Pumped, "gold")
		end
	end)

	UserInputService.LastInputTypeChanged:Connect(function(t: Enum.UserInputType)
		if t == Enum.UserInputType.Touch then
			lastInput = "Touch"
		elseif t == Enum.UserInputType.Gamepad1 then
			lastInput = "Gamepad"
		elseif t == Enum.UserInputType.Keyboard or t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.MouseMovement then
			lastInput = "Keyboard"
		end
		refreshDropLabel()
	end)
	lastInput = if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then "Touch" else "Keyboard"
	refreshDropLabel()

	RunService.RenderStepped:Connect(function()
		local can = canDrop()
		local b = dropBtn
		if b then
			if b.Visible ~= can then
				b.Visible = can
				if can then
					pressedThisTrip = false
					Feedback.pop(b, 1.2)
				else
					release()
				end
			end
			local ring = dropRing
			if ring then
				if holding > 0 then
					local k = math.clamp((os.clock() - holdStart) / 1, 0, 1)
					ring.Transparency = 0.5 - 0.5 * k
					ring.Thickness = 4 + 6 * k
				elseif dropMode == "now" then
					ring.Transparency = 0
					ring.Thickness = 5 + 3 * math.abs(math.sin(os.clock() * 8))
				else
					ring.Transparency = 0.5
					ring.Thickness = 4
				end
			end
		end
		local h = dropHint
		if h then
			h.Visible = can and not pressedThisTrip and dropMode ~= "wait"
		end
		local bl = busyLabel
		if bl then
			bl.Visible = can and (busyEvent or LocalPlayer:GetAttribute("Busy") == true)
		end
	end)
end

return Hud
