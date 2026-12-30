--!strict
--[[
	Hud: every screen of the duel (ui-engineer). All text from Shared.Content, the look from Style; every always-on
	element is a HudSlots slot placed by Kit.UI.HudLayout.bind.
	  lobby: Objective, Wins          duel: Score (you left, them right, dots out of 3, the cake timer), Status
	  (waiting + bot countdown, or the one-line hint), Leave, Grip; the STAB button (touch only, the jump button's
	  place); a centre banner (3-2-1, pops), a screen flash; the results card (Rematch / Leave); the intro card.

	Hud.new(parent, opts?): Hud      opts { touch: boolean? (nil = detect) }
	Hud.mode(hud, "lobby" | "duel")
	Hud.score(hud, info)     info = { me = side, names = {s1, s2}, bots = {b1, b2}, score = {n1, n2}, clock, phase }
	Hud.status(hud, text?)   Hud.grip(hud, grip, hooked)   Hud.wins(hud, n)   Hud.stab(hud, visible, pressed?)
	Hud.banner(hud, text, color?, scale?, seconds?)   Hud.flash(hud, color, alpha?, seconds?)
	Hud.results(hud, win, mine, theirs, wins)   Hud.resultsWaiting(hud)   Hud.hideResults(hud)
	Hud.intro(hud, seconds?)   Hud.skipIntro(hud)
	hud callbacks (set by App): onLeave(), onRematch()
	hud fields for tests: gui, objective, winsLabel, scoreFrame, names, dots, timer, statusLabel, leave, gripFrame,
	    stabButton, bannerLabel, resultsFrame, resultTitle, rematch, resultLeave, introFrame, modeName
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Style = require(script.Parent.Style)
local HudSlots = require(script.Parent.HudSlots)
local Content: any = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Content"))
local HudLayout: any = require(ReplicatedStorage:WaitForChild("Lib"):WaitForChild("Kit"):WaitForChild("UI"):WaitForChild("HudLayout"))

local Hud = {}

export type Hud = { [string]: any }

local function corner(p: Instance, r: number?)
	local c = Instance.new("UICorner")
	c.CornerRadius = if r then UDim.new(0, r) else UDim.new(0, Style.Radius)
	c.Parent = p
end

local function stroke(p: Instance, color: Color3?, th: number?)
	local s = Instance.new("UIStroke")
	s.Color = color or Style.Ink
	s.Thickness = th or Style.Stroke
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = p
	return s
end

local function panel(parent: Instance, name: string): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundColor3 = Style.Panel
	f.BackgroundTransparency = Style.PanelTransparency
	f.BorderSizePixel = 0
	corner(f)
	stroke(f)
	f.Parent = parent
	return f
end

local function label(parent: Instance, name: string, text: string, props: { [string]: any }?): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = name
	l.BackgroundTransparency = 1
	l.Font = Style.Font
	l.Text = text
	l.TextScaled = true
	l.TextColor3 = Style.Ink
	l.Size = UDim2.fromScale(1, 1)
	if props then
		for k, v in props do
			(l :: any)[k] = v
		end
	end
	l.Parent = parent
	return l
end

local function button(parent: Instance, name: string, text: string, color: Color3, onClick: () -> ()): TextButton
	local b = Instance.new("TextButton")
	b.Name = name
	b.AutoButtonColor = true
	b.BackgroundColor3 = color
	b.Font = Style.Font
	b.Text = text
	b.TextScaled = true
	b.TextColor3 = Style.White
	b.TextStrokeColor3 = Style.Ink
	b.TextStrokeTransparency = 0.3
	corner(b)
	stroke(b)
	local pad = Instance.new("UIPadding")
	pad.PaddingTop, pad.PaddingBottom = UDim.new(0.18, 0), UDim.new(0.18, 0)
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 10), UDim.new(0, 10)
	pad.Parent = b
	b.Activated:Connect(onClick)
	b.Parent = parent
	return b
end

local function pop(obj: GuiObject, scale: number?)
	local sc = obj:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
	sc.Parent = obj
	sc.Scale = scale or 1.25
	TweenService:Create(sc, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end
Hud.pop = pop

function Hud.new(parent: Instance, opts: { [string]: any }?): Hud
	local o = opts or {}
	local touch = if o.touch ~= nil then o.touch else (UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled)
	local gui = Instance.new("ScreenGui")
	gui.Name = "DuelHud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = parent
	local hud: Hud = { gui = gui, touch = touch, modeName = "lobby", onLeave = function() end, onRematch = function() end }
	local slots = HudSlots.slots
	local lo = table.clone(HudSlots.Opts)
	lo.touch = touch
	local function bind(g: GuiObject, name: string)
		HudLayout.bind(g, name, slots, lo)
	end

	-- lobby
	local obj = panel(gui, "Objective")
	label(obj, "Text", Content.Lobby.Objective, { Size = UDim2.new(1, -16, 1, -10), Position = UDim2.fromOffset(8, 5) })
	bind(obj, "Objective")
	hud.objective = obj
	local wins = panel(gui, "Wins")
	hud.winsLabel = label(wins, "Text", string.format(Content.Lobby.Wins, 0), { Size = UDim2.new(1, -12, 1, -8), Position = UDim2.fromOffset(6, 4), TextColor3 = Style.Ink })
	bind(wins, "Wins")
	hud.winsFrame = wins

	-- score: you on the left, them on the right
	local sc = panel(gui, "Score")
	bind(sc, "Score")
	hud.scoreFrame = sc
	hud.names, hud.dots = {}, {}
	for i, side in { "L", "R" } do
		local holder = Instance.new("Frame")
		holder.Name = "Side" .. side
		holder.BackgroundTransparency = 1
		holder.Size = UDim2.fromScale(0.4, 1)
		holder.Position = if i == 1 then UDim2.fromScale(0.02, 0) else UDim2.fromScale(0.58, 0)
		holder.Parent = sc
		hud.names[i] = label(holder, "Name", "", {
			Size = UDim2.fromScale(1, 0.5),
			Position = UDim2.fromScale(0, 0.06),
			TextXAlignment = if i == 1 then Enum.TextXAlignment.Left else Enum.TextXAlignment.Right,
			TextColor3 = if i == 1 then Style.You else Style.Them,
		})
		local dots = {}
		for d = 1, 3 do
			local dot = Instance.new("Frame")
			dot.Name = "Dot" .. d
			dot.Size = UDim2.fromScale(0.16, 0.34)
			dot.SizeConstraint = Enum.SizeConstraint.RelativeYY
			local x = if i == 1 then (d - 1) * 0.22 else 1 - d * 0.22 + 0.06
			dot.Position = UDim2.new(x, 0, 0.58, 0)
			dot.BackgroundColor3 = Style.Cream
			dot.BorderSizePixel = 0
			corner(dot, 99)
			stroke(dot, Style.Ink, 2)
			dot.Parent = holder
			dots[d] = dot
		end
		-- the dots are square: size them from the holder's height
		local function fit()
			local hgt = holder.AbsoluteSize.Y
			for d, dot in dots do
				local s = math.floor(hgt * 0.32)
				dot.Size = UDim2.fromOffset(s, s)
				local gap = s + 6
				dot.Position = if i == 1 then UDim2.new(0, (d - 1) * gap, 0.6, 0) else UDim2.new(1, -s - (d - 1) * gap, 0.6, 0)
			end
		end
		holder:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
		task.defer(fit)
		hud.dots[i] = dots
	end
	local timerBox = Instance.new("Frame")
	timerBox.Name = "Timer"
	timerBox.Size = UDim2.fromScale(0.16, 0.8)
	timerBox.Position = UDim2.fromScale(0.42, 0.1)
	timerBox.BackgroundColor3 = Style.Ink
	timerBox.BorderSizePixel = 0
	corner(timerBox, 10)
	timerBox.Parent = sc
	hud.timer = label(timerBox, "Text", "", { TextColor3 = Style.White, Size = UDim2.new(1, -8, 1, -8), Position = UDim2.fromOffset(4, 4) })

	-- status line
	local stl = panel(gui, "Status")
	hud.statusLabel = label(stl, "Text", "", { Size = UDim2.new(1, -16, 1, -8), Position = UDim2.fromOffset(8, 4), Font = Style.FontBody })
	bind(stl, "Status")
	hud.statusFrame = stl

	-- leave
	local lv = button(gui, "Leave", Content.Hud.Leave, Style.TextDim, function()
		hud.onLeave()
	end)
	bind(lv, "Leave")
	hud.leave = lv

	-- grip (vertical bar)
	local gp = panel(gui, "Grip")
	bind(gp, "Grip")
	hud.gripFrame = gp
	label(gp, "Title", Content.Hud.Grip, { Size = UDim2.new(1, -4, 0, 16), Position = UDim2.fromOffset(2, 4), Font = Style.FontBody })
	local track = Instance.new("Frame")
	track.Name = "Track"
	track.BackgroundColor3 = Style.Cream
	track.BorderSizePixel = 0
	track.Size = UDim2.new(1, -16, 1, -30)
	track.Position = UDim2.fromOffset(8, 22)
	corner(track, 8)
	track.Parent = gp
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.BackgroundColor3 = Style.Good
	fill.BorderSizePixel = 0
	fill.AnchorPoint = Vector2.new(0, 1)
	fill.Position = UDim2.fromScale(0, 1)
	fill.Size = UDim2.fromScale(1, 1)
	corner(fill, 8)
	fill.Parent = track
	hud.gripFill = fill

	-- STAB (touch): where the jump button was
	local stab = Instance.new("TextButton")
	stab.Name = "Stab"
	stab.AutoButtonColor = false
	stab.AnchorPoint = Vector2.new(1, 1)
	stab.BackgroundColor3 = Style.You
	stab.Font = Style.Font
	stab.Text = Content.Hud.Stab
	stab.TextScaled = true
	stab.TextColor3 = Style.White
	stab.TextStrokeColor3 = Style.Ink
	stab.TextStrokeTransparency = 0.2
	corner(stab, 999)
	stroke(stab, Style.Ink, 4)
	local sp = Instance.new("UIPadding")
	sp.PaddingLeft, sp.PaddingRight = UDim.new(0.18, 0), UDim.new(0.18, 0)
	sp.Parent = stab
	stab.Parent = gui
	local function placeStab()
		local s = gui.AbsoluteSize
		local small = math.min(s.X, s.Y + 58) <= 500
		local d = if small then 112 else 140
		stab.Size = UDim2.fromOffset(d, d)
		stab.Position = UDim2.new(1, if small then -24 else -48, 1, if small then -16 else -40)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(placeStab)
	placeStab()
	stab.Visible = false
	hud.stabButton = stab

	-- centre banner + flash
	local flash = Instance.new("Frame")
	flash.Name = "Flash"
	flash.Size = UDim2.fromScale(1, 1)
	flash.BackgroundTransparency = 1
	flash.BorderSizePixel = 0
	flash.ZIndex = 5
	flash.Parent = gui
	hud.flashFrame = flash
	local banner = label(gui, "Banner", "", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.42),
		Size = UDim2.fromScale(0.6, 0.16),
		TextColor3 = Style.White,
		TextStrokeColor3 = Style.Ink,
		TextStrokeTransparency = 0,
		ZIndex = 6,
		Visible = false,
	})
	local bc = Instance.new("UISizeConstraint")
	bc.MaxSize = Vector2.new(900, 150)
	bc.Parent = banner
	hud.bannerLabel = banner
	hud.bannerUntil = 0

	-- results
	local rs = panel(gui, "Results")
	rs.AnchorPoint = Vector2.new(0.5, 0.5)
	rs.Position = UDim2.fromScale(0.5, 0.5)
	rs.Size = UDim2.fromScale(0.5, 0.56)
	rs.ZIndex = 10
	local rc = Instance.new("UISizeConstraint")
	rc.MinSize = Vector2.new(300, 240)
	rc.MaxSize = Vector2.new(560, 380)
	rc.Parent = rs
	hud.resultTitle = label(rs, "Title", "", { Size = UDim2.new(1, -24, 0.26, 0), Position = UDim2.new(0, 12, 0.04, 0), ZIndex = 11, TextStrokeTransparency = 0, TextStrokeColor3 = Style.Ink })
	hud.resultSub = label(rs, "Sub", "", { Size = UDim2.new(1, -24, 0.12, 0), Position = UDim2.new(0, 12, 0.3, 0), ZIndex = 11, Font = Style.FontBody })
	hud.resultScore = label(rs, "ScoreLine", "", { Size = UDim2.new(1, -24, 0.18, 0), Position = UDim2.new(0, 12, 0.43, 0), ZIndex = 11 })
	hud.resultWins = label(rs, "WinsLine", "", { Size = UDim2.new(1, -24, 0.09, 0), Position = UDim2.new(0, 12, 0.62, 0), ZIndex = 11, Font = Style.FontBody, TextColor3 = Style.TextDim })
	local rm = button(rs, "Rematch", Content.Results.Rematch, Style.Good, function()
		hud.onRematch()
	end)
	rm.Size = UDim2.new(0.5, -18, 0.2, 0)
	rm.Position = UDim2.new(0, 12, 0.76, 0)
	rm.ZIndex = 11
	hud.rematch = rm
	local rl = button(rs, "Leave", Content.Results.Leave, Style.TextDim, function()
		hud.onLeave()
	end)
	rl.Size = UDim2.new(0.5, -18, 0.2, 0)
	rl.Position = UDim2.new(0.5, 6, 0.76, 0)
	rl.ZIndex = 11
	hud.resultLeave = rl
	for _, b in { rm, rl } do
		local c = Instance.new("UISizeConstraint")
		c.MinSize = Vector2.new(100, Style.MinTouch)
		c.Parent = b
	end
	rs.Visible = false
	hud.resultsFrame = rs

	Hud.mode(hud, "lobby")
	return hud
end

function Hud.mode(hud: Hud, m: string)
	hud.modeName = m
	local duel = m == "duel"
	hud.objective.Visible = not duel
	hud.winsFrame.Visible = not duel
	hud.scoreFrame.Visible = duel
	hud.statusFrame.Visible = duel and hud.statusLabel.Text ~= ""
	hud.leave.Visible = duel
	hud.gripFrame.Visible = false
	hud.stabButton.Visible = duel and hud.touch
	if not duel then
		hud.resultsFrame.Visible = false
		hud.bannerLabel.Visible = false
	end
end

local function nameOf(names: any, bots: any, side: number): string
	local n = if type(names) == "table" and type(names[side]) == "string" and names[side] ~= "" then names[side] else "?"
	if type(bots) == "table" and bots[side] then
		n = n .. " [" .. Content.Hud.BotTag .. "]"
	end
	return n
end

function Hud.score(hud: Hud, info: { [string]: any })
	local me = info.me or 1
	local them = 3 - me
	hud.names[1].Text = Content.Hud.You
	hud.names[2].Text = nameOf(info.names, info.bots, them)
	hud.names[1].TextColor3 = Style.side(me)
	hud.names[2].TextColor3 = Style.side(them)
	local sc = info.score or { 0, 0 }
	for i, side in { me, them } do
		local n = sc[side] or 0
		for d, dot in hud.dots[i] do
			local on = d <= n
			local col = if on then Style.side(side) else Style.Cream
			if dot.BackgroundColor3 ~= col then
				dot.BackgroundColor3 = col
				if on then
					pop(dot, 1.6)
				end
			end
		end
	end
	local clock = info.clock
	local phase = info.phase
	local txt = ""
	if phase == "play" and type(clock) == "number" then
		txt = string.format(Content.Hud.Timer, math.max(0, math.ceil(clock)))
	end
	if hud.timer.Text ~= txt then
		hud.timer.Text = txt
		if phase == "play" and type(clock) == "number" and clock <= 5 then
			hud.timer.TextColor3 = Style.Warn
			pop(hud.timer, 1.2)
		else
			hud.timer.TextColor3 = Style.White
		end
	end
end

function Hud.status(hud: Hud, text: string?)
	local t = text or ""
	if hud.statusLabel.Text ~= t then
		hud.statusLabel.Text = t
		if t ~= "" then
			pop(hud.statusFrame, 1.08)
		end
	end
	hud.statusFrame.Visible = hud.modeName == "duel" and t ~= ""
end

function Hud.grip(hud: Hud, grip: number, hooked: boolean)
	hud.gripFrame.Visible = hud.modeName == "duel" and hooked
	local g = math.clamp(grip, 0, 1)
	hud.gripFill.Size = UDim2.fromScale(1, g)
	hud.gripFill.BackgroundColor3 = if g > 0.5 then Style.Good:Lerp(Style.Warn, (1 - g) * 2) else Style.Warn:Lerp(Style.Bad, (0.5 - g) * 2)
end

function Hud.wins(hud: Hud, n: number)
	local t = string.format(Content.Lobby.Wins, n)
	if hud.winsLabel.Text ~= t then
		hud.winsLabel.Text = t
		pop(hud.winsFrame, 1.15)
	end
end

function Hud.stab(hud: Hud, visible: boolean, pressed: boolean?)
	local b = hud.stabButton
	b.Visible = visible and hud.touch
	b.BackgroundColor3 = if pressed then Style.Gold else Style.You
	local sc = b:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
	sc.Parent = b
	sc.Scale = if pressed then 0.92 else 1
end

function Hud.banner(hud: Hud, text: string, color: Color3?, scale: number?, seconds: number?)
	local b = hud.bannerLabel
	b.Text = text
	b.TextColor3 = color or Style.White
	b.Visible = true
	b.TextTransparency = 0
	b.TextStrokeTransparency = 0
	pop(b, scale or 1.5)
	local token = (hud.bannerToken or 0) + 1
	hud.bannerToken = token
	task.delay(seconds or 0.9, function()
		if hud.bannerToken == token then
			b.Visible = false
		end
	end)
end

function Hud.flash(hud: Hud, color: Color3, alpha: number?, seconds: number?)
	local f = hud.flashFrame
	f.BackgroundColor3 = color
	f.BackgroundTransparency = 1 - (alpha or 0.35)
	TweenService:Create(f, TweenInfo.new(seconds or 0.3), { BackgroundTransparency = 1 }):Play()
end

function Hud.results(hud: Hud, win: boolean, mine: number, theirs: number, wins: number)
	local R = Content.Results
	hud.resultTitle.Text = if win then R.Win else R.Lose
	hud.resultTitle.TextColor3 = if win then Style.Gold else Style.Them
	hud.resultSub.Text = if win then R.WinSub else R.LoseSub
	hud.resultScore.Text = string.format(R.Score, mine, theirs)
	hud.resultWins.Text = string.format(R.Wins, wins)
	hud.rematch.Text = R.Rematch
	hud.rematch.Active = true
	hud.rematch.AutoButtonColor = true
	hud.rematch.BackgroundColor3 = Style.Good
	hud.resultsFrame.Visible = true
	pop(hud.resultsFrame, 0.6)
	hud.stabButton.Visible = false
end

function Hud.resultsWaiting(hud: Hud)
	hud.rematch.Text = Content.Results.WaitingRematch
	hud.rematch.Active = false
	hud.rematch.AutoButtonColor = false
	hud.rematch.BackgroundColor3 = Style.TextDim
end

-- the results card's live line: the rematch countdown and what the other side did
function Hud.resultsInfo(hud: Hud, secondsLeft: number?, theyWant: boolean, theyLeft: boolean)
	local R = Content.Results
	if hud.rematch.Active then
		hud.rematch.Text = if secondsLeft and secondsLeft > 0 then string.format(R.RematchIn, secondsLeft) else R.Rematch
	end
	if theyLeft then
		hud.rematch.Visible = false
		hud.resultSub.Text = R.TheyLeft
	elseif theyWant then
		hud.rematch.Visible = true
		if hud.resultSub.Text ~= R.TheyWant then
			hud.resultSub.Text = R.TheyWant
			pop(hud.rematch, 1.2)
		end
	else
		hud.rematch.Visible = true
	end
end

function Hud.hideResults(hud: Hud)
	hud.resultsFrame.Visible = false
	hud.stabButton.Visible = hud.modeName == "duel" and hud.touch
end

-- the intro card: <= 15 s, any click or tap skips it ---------------------------------------------------------------

function Hud.intro(hud: Hud, seconds: number?)
	if hud.introFrame then
		return
	end
	local I = Content.Intro
	local card = Instance.new("TextButton")
	card.Name = "Intro"
	card.AutoButtonColor = false
	card.Text = ""
	card.Size = UDim2.fromScale(1, 1)
	card.BackgroundColor3 = Style.Ink
	card.BackgroundTransparency = 0.35
	card.ZIndex = 20
	card.Parent = hud.gui
	local box = panel(card, "Box")
	box.AnchorPoint = Vector2.new(0.5, 0.5)
	box.Position = UDim2.fromScale(0.5, 0.5)
	box.Size = UDim2.fromScale(0.86, 0.8)
	box.ZIndex = 21
	local cs = Instance.new("UISizeConstraint")
	cs.MaxSize = Vector2.new(620, 420)
	cs.Parent = box
	label(box, "Title", I.Title, { Size = UDim2.new(1, -24, 0.22, 0), Position = UDim2.new(0, 12, 0.04, 0), TextColor3 = Style.You, TextStrokeColor3 = Style.Ink, TextStrokeTransparency = 0, ZIndex = 22 })
	for i, step in I.Steps do
		local row = Instance.new("Frame")
		row.Name = "Step" .. i
		row.BackgroundTransparency = 1
		row.Size = UDim2.new(1, -40, 0.13, 0)
		row.Position = UDim2.new(0, 20, 0.28 + (i - 1) * 0.15, 0)
		row.ZIndex = 22
		row.Parent = box
		local n = Instance.new("TextLabel")
		n.Name = "Num"
		n.BackgroundColor3 = if i == 2 then Style.Them else Style.You
		n.Size = UDim2.fromScale(1, 1)
		n.SizeConstraint = Enum.SizeConstraint.RelativeYY
		n.Font = Style.Font
		n.Text = tostring(i)
		n.TextScaled = true
		n.TextColor3 = Style.White
		n.ZIndex = 23
		corner(n, 999)
		n.Parent = row
		label(row, "Text", step, { Size = UDim2.new(1, -60, 1, 0), Position = UDim2.new(0, 60, 0, 0), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 23 })
	end
	label(box, "Goal", I.Goal, { Size = UDim2.new(1, -24, 0.12, 0), Position = UDim2.new(0, 12, 0.74, 0), TextColor3 = Style.Ink, ZIndex = 22 })
	label(box, "Skip", I.Skip, { Size = UDim2.new(1, -24, 0.07, 0), Position = UDim2.new(0, 12, 0.89, 0), Font = Style.FontBody, TextColor3 = Style.TextDim, ZIndex = 22 })
	hud.introFrame = card
	pop(box, 0.7)
	card.Activated:Connect(function()
		Hud.skipIntro(hud)
	end)
	task.delay(math.min(seconds or 8, 15), function()
		Hud.skipIntro(hud)
	end)
end

function Hud.skipIntro(hud: Hud)
	local f = hud.introFrame
	if f and f.Parent then
		f:Destroy()
	end
end

-- the local player's PlayerGui, or nil on a server (tests pass their own parent)
function Hud.playerGui(): Instance?
	local lp = Players.LocalPlayer
	return if lp then lp:WaitForChild("PlayerGui", 10) else nil
end

return Hud
