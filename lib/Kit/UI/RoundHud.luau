--!strict
--[[
	Lib.Kit.UI.RoundHud: the always-on round HUD (client only). Reads the Protocol attributes; never sends anything.
	  top centre   the phase pill and a big M:SS timer (Theme.Phase colours; pulses red in the last seconds), the
	               objective line under it, and a status line (in the next round / OUT)
	  centre       big 3-2-1 numbers at the end of the countdown, "GO!" on RoundStart, phase banners
	  top left     lives as hearts (only while in the round and Catalog.lives > 0); losing one flashes and shakes
	  top right    the round score (pops "+N" on every gain) and the coin balance (pops "+N" too)

	RoundHud.Start(ctx, settings?)
		settings = {
			objective = string | { [phase]: string }?   the always-visible goal line (falls back to ctx.content.Objective)
			lives = true, score = true, coins = true     show those blocks
			bigCountdown = 3                            centre numbers for the last N countdown seconds (0 = off)
			lastSeconds = 10                            the timer pulses red under this many seconds
			goBanner = true                             the "GO!" banner on RoundStart
		}
	RoundHud.setObjective(text | { [phase]: string } | nil)
	RoundHud.screen: ScreenGui?        RoundHud.scoreLabel: TextLabel?     RoundHud.coinChip: Frame?
	RoundHud.heartsFrame: Frame?       (anchors for Feedback.floatAt)
	Sounds (ctx.sound, silent when the game has no such Sfx): Tick, Go, LifeLost, Out, Score, Coin
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Format = require(script.Parent.Format)
local Widgets = require(script.Parent.Widgets)
local HudKit = require(script.Parent.Parent.Parent.HudKit)

local RoundHud = {}
RoundHud.screen = nil :: ScreenGui?
RoundHud.scoreLabel = nil :: TextLabel?
RoundHud.coinChip = nil :: Frame?
RoundHud.heartsFrame = nil :: Frame?

type Map = { [string]: any }

local HEART = utf8.char(0x2665)

local DEFAULTS = {
	objective = nil,
	lives = true,
	score = true,
	coins = true,
	bigCountdown = 3,
	lastSeconds = 10,
	goBanner = true,
}

local ctx: Map = {}
local settings: Map = {}
local objectiveLabel: TextLabel? = nil
local objective: any = nil

local function objectiveText(phase: string): string
	local o = objective
	if type(o) == "table" then
		return tostring(o[phase] or o.Default or "")
	elseif type(o) == "string" then
		return o
	end
	local c = ctx.content.Objective
	if type(c) == "table" then
		return tostring(c[phase] or c.Default or "")
	end
	return if type(c) == "string" then c else ""
end

function RoundHud.setObjective(o: any)
	objective = o
	local l = objectiveLabel
	if l then
		local t = objectiveText(ctx.client.phase())
		l.Text = t
		l.Visible = t ~= ""
	end
end

function RoundHud.Start(c: Map, s: Map?)
	ctx = c
	settings = Format.merge(DEFAULTS, s)
	objective = settings.objective
	local client = ctx.client
	local P = client.Protocol
	local A = P.Attr
	local T = ctx.theme
	local Col = T.Colors
	local words = ctx.content
	local player = Players.LocalPlayer
	local fx = ctx.fx

	local gui = Widgets.screen("KitHud", 5, false)
	RoundHud.screen = gui

	-- top centre column: timer, objective, status
	local top = Instance.new("Frame")
	top.Name = "Top"
	top.BackgroundTransparency = 1
	top.AnchorPoint = Vector2.new(0.5, 0)
	top.Position = UDim2.new(0.5, 0, 0, 6)
	top.Size = UDim2.fromScale(0.46, 0.34)
	top.Parent = gui
	HudKit.list(top, 4)

	local timer = Widgets.panel(top, { Name = "Timer", Size = UDim2.fromScale(0.52, 0.42), LayoutOrder = 1 }, true)
	local tcons = Instance.new("UISizeConstraint")
	tcons.MinSize = Vector2.new(150, 58)
	tcons.MaxSize = Vector2.new(260, 92)
	tcons.Parent = timer
	local timerStroke = timer:FindFirstChildOfClass("UIStroke")
	local phaseLabel = Widgets.text(timer, "", {
		Name = "Phase",
		Position = UDim2.fromScale(0.05, 0.04),
		Size = UDim2.fromScale(0.9, 0.34),
	}, { body = true, max = 20 })
	local timeLabel = Widgets.text(timer, "", {
		Name = "Time",
		Position = UDim2.fromScale(0.05, 0.36),
		Size = UDim2.fromScale(0.9, 0.62),
	}, { max = 56 })
	local timeScale = Instance.new("UIScale")
	timeScale.Parent = timeLabel

	local obj = Widgets.text(top, "", {
		Name = "Objective",
		Size = UDim2.new(1, 0, 0, 28),
		LayoutOrder = 2,
		TextColor3 = Col.Accent,
	}, { max = 24 })
	objectiveLabel = obj
	local status = Widgets.text(top, "", {
		Name = "Status",
		Size = UDim2.new(1, 0, 0, 24),
		LayoutOrder = 3,
		Visible = false,
	}, { body = true, max = 20 })

	-- centre countdown number
	local big = Widgets.text(gui, "", {
		Name = "BigCount",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.42),
		Size = UDim2.fromScale(0.3, 0.26),
		Visible = false,
		TextColor3 = Col.Accent,
	}, { max = 140, stroke = 4 })

	-- top left hearts
	local hearts = Instance.new("Frame")
	hearts.Name = "Hearts"
	hearts.BackgroundTransparency = 1
	hearts.Position = UDim2.fromOffset(12, 8)
	hearts.Size = UDim2.fromOffset(240, 40)
	hearts.Visible = false
	hearts.Parent = gui
	local hl = HudKit.list(hearts, 4, true)
	hl.HorizontalAlignment = Enum.HorizontalAlignment.Left
	RoundHud.heartsFrame = hearts
	local heartLabels: { TextLabel } = {}

	-- top right score + coins
	local right = Instance.new("Frame")
	right.Name = "Right"
	right.BackgroundTransparency = 1
	right.AnchorPoint = Vector2.new(1, 0)
	right.Position = UDim2.new(1, -12, 0, 6)
	right.Size = UDim2.fromOffset(170, 112)
	right.Parent = gui
	local rl = HudKit.list(right, 6)
	rl.HorizontalAlignment = Enum.HorizontalAlignment.Right

	local scorePanel = Widgets.panel(right, { Name = "Score", Size = UDim2.fromOffset(160, 60), LayoutOrder = 1, Visible = false }, true)
	Widgets.text(scorePanel, words.Hud.Score, {
		Position = UDim2.fromScale(0.06, 0.04),
		Size = UDim2.fromScale(0.88, 0.32),
		TextColor3 = Col.TextDim,
	}, { body = true, max = 16 })
	local scoreLabel = Widgets.text(scorePanel, "0", {
		Name = "Value",
		Position = UDim2.fromScale(0.06, 0.36),
		Size = UDim2.fromScale(0.88, 0.6),
	}, { max = 36 })
	RoundHud.scoreLabel = scoreLabel

	local coinChip = Widgets.panel(right, { Name = "Coins", Size = UDim2.fromOffset(160, 40), LayoutOrder = 2 }, true)
	Widgets.coinIcon(coinChip, { Position = UDim2.fromOffset(6, 6), Size = UDim2.fromOffset(28, 28) })
	local coinLabel = Widgets.text(coinChip, "0", {
		Position = UDim2.fromOffset(40, 4),
		Size = UDim2.new(1, -48, 1, -8),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Col.Coin,
	}, { max = 26 })
	coinChip.Visible = settings.coins ~= false
	RoundHud.coinChip = coinChip

	-- state
	local lastPhase = ""
	local lastShown = -1
	local lastBig = -1
	local lastScore = tonumber(player:GetAttribute(A.Score)) or 0
	local lastLives = tonumber(player:GetAttribute(A.Lives)) or 0
	local lastCoins: number? = nil

	local function maxLives(): number
		local cat = client.catalog()
		return if cat then tonumber(cat.lives) or 0 else 0
	end

	local function buildHearts()
		for _, h in heartLabels do
			h:Destroy()
		end
		table.clear(heartLabels)
		for i = 1, math.min(maxLives(), 10) do
			local h = Widgets.text(hearts, HEART, {
				Name = "Heart" .. i,
				Size = UDim2.fromOffset(36, 36),
				LayoutOrder = i,
				TextColor3 = Col.Bad,
			}, { body = true, max = 34, stroke = 2 })
			table.insert(heartLabels, h)
		end
	end

	local function paintHearts()
		local lives = tonumber(player:GetAttribute(A.Lives)) or 0
		for i, h in heartLabels do
			local full = i <= lives
			h.TextColor3 = if full then Col.Bad else Col.PanelDark
			h.TextTransparency = if full then 0 else 0.35
		end
	end

	local function refreshVisibility()
		local inRound = player:GetAttribute(A.InRound) == true
		local phase = client.phase()
		hearts.Visible = settings.lives ~= false and inRound and maxLives() > 0
		scorePanel.Visible = settings.score ~= false and (inRound or (phase == "Results" and lastScore > 0))
		local out = player:GetAttribute(A.Out) == true
		local queued = player:GetAttribute(A.Queued) == true
		if out and inRound then
			status.Text = words.Hud.Out
			status.TextColor3 = Col.Bad
			status.Visible = true
		elseif (phase == "Lobby" or phase == "Countdown") and (queued or inRound) then
			status.Text = words.Hud.Queued
			status.TextColor3 = Col.Good
			status.Visible = true
		else
			status.Visible = false
		end
	end

	local function onPhase()
		local phase = client.phase()
		if phase == lastPhase then
			return
		end
		lastPhase = phase
		local pc = (T.Phase and T.Phase[phase]) or Col.Accent
		phaseLabel.TextColor3 = pc
		if timerStroke then
			timerStroke.Color = pc
			timerStroke.Transparency = 0.1
		end
		HudKit.pop(timer, 1.1)
		local ot = objectiveText(phase)
		obj.Text = ot
		obj.Visible = ot ~= ""
		if phase == "Countdown" then
			fx.banner(words.Phases.Countdown, pc, 1.2, if ot ~= "" then ot else nil)
		end
		refreshVisibility()
	end

	local function updateTimer()
		local phase = client.phase()
		local waiting = workspace:GetAttribute(A.Waiting) == true
		if waiting then
			phaseLabel.Text = words.Waiting
			phaseLabel.Size = UDim2.fromScale(0.9, 0.92)
			timeLabel.Visible = false
			big.Visible = false
			lastShown = -1
			return
		end
		phaseLabel.Size = UDim2.fromScale(0.9, 0.34)
		timeLabel.Visible = true
		phaseLabel.Text = words.Phases[phase] or phase
		local left = client.phaseEndsAt() - client.now()
		if client.phaseEndsAt() <= 0 then
			left = tonumber(workspace:GetAttribute(A.TimeLeft)) or 0
		end
		local whole = math.max(0, math.ceil(left))
		if whole ~= lastShown then
			lastShown = whole
			timeLabel.Text = Format.clock(whole)
			local urgent = phase == "Playing" and whole <= (settings.lastSeconds or 10) and whole > 0
			timeLabel.TextColor3 = if urgent then Col.Bad else Col.Text
			if urgent then
				timeScale.Scale = 1.3
				TweenService:Create(timeScale, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Scale = 1 }):Play()
				ctx.sound("Tick")
			end
		end
		local bigN = settings.bigCountdown or 0
		if phase == "Countdown" and whole > 0 and whole <= bigN then
			big.Visible = true
			if whole ~= lastBig then
				lastBig = whole
				big.Text = tostring(whole)
				big.TextColor3 = (T.Phase and T.Phase.Countdown) or Col.Accent
				HudKit.pop(big, 1.6)
				ctx.sound("Tick")
			end
		else
			big.Visible = false
			lastBig = -1
		end
	end

	local function setCoins(n: number)
		local prev = lastCoins
		lastCoins = n
		if prev ~= nil and n > prev then
			HudKit.countUp(coinLabel, prev, n, 0.5, Format.commas)
			HudKit.pop(coinChip, 1.15)
			fx.floatAt(coinChip, "+" .. Format.commas(n - prev), Col.Coin, 30)
			ctx.sound("Coin")
		else
			coinLabel.Text = Format.commas(n)
		end
	end

	-- attribute wiring
	player:GetAttributeChangedSignal(A.Lives):Connect(function()
		local lives = tonumber(player:GetAttribute(A.Lives)) or 0
		if #heartLabels ~= math.min(maxLives(), 10) then
			buildHearts()
		end
		paintHearts()
		if lives < lastLives and player:GetAttribute(A.InRound) == true then
			local lost = heartLabels[lives + 1]
			if lost then
				HudKit.pop(lost, 1.8)
			end
			fx.flash(Col.Bad, 0.35)
			fx.shake(0.7, 0.35)
			fx.floatAt(hearts, "-1", Col.Bad, 34)
			ctx.sound("LifeLost")
		end
		lastLives = lives
	end)
	player:GetAttributeChangedSignal(A.Score):Connect(function()
		local sc = tonumber(player:GetAttribute(A.Score)) or 0
		scoreLabel.Text = Format.commas(sc)
		if sc > lastScore and player:GetAttribute(A.InRound) == true then
			HudKit.pop(scoreLabel, 1.25)
			fx.floatAt(scorePanel, "+" .. Format.commas(sc - lastScore), Col.Good, 30)
		end
		lastScore = sc
	end)
	player:GetAttributeChangedSignal(A.Coins):Connect(function()
		setCoins(tonumber(player:GetAttribute(A.Coins)) or 0)
	end)
	player:GetAttributeChangedSignal(A.Out):Connect(function()
		if player:GetAttribute(A.Out) == true and player:GetAttribute(A.InRound) == true then
			fx.banner(words.Hud.Out, Col.Bad, 2.2)
			fx.flash(Col.Bad, 0.6)
			ctx.sound("Out")
		end
		refreshVisibility()
	end)
	for _, name in { A.InRound, A.Queued } do
		player:GetAttributeChangedSignal(name):Connect(refreshVisibility)
	end
	workspace:GetAttributeChangedSignal(A.Phase):Connect(onPhase)

	client.on(P.Events.RoundStart, function(payload: Map)
		lastScore = 0
		scoreLabel.Text = "0"
		lastLives = tonumber(payload.lives) or lastLives
		buildHearts()
		paintHearts()
		refreshVisibility()
		if settings.goBanner ~= false then
			fx.banner(words.Phases.Playing, Col.Good, 1.1)
			fx.flash(Col.Good, 0.3)
			ctx.sound("Go")
		end
	end)
	client.on(P.Events.State, function(st: Map)
		if lastCoins == nil and tonumber(st.coins) then
			setCoins(tonumber(st.coins) :: number)
		end
	end)
	client.onReady(function()
		buildHearts()
		paintHearts()
		refreshVisibility()
	end)

	local initialCoins = player:GetAttribute(A.Coins)
	if tonumber(initialCoins) then
		setCoins(tonumber(initialCoins) :: number)
	end
	scoreLabel.Text = Format.commas(lastScore)
	onPhase()
	local acc = 0
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		if acc >= 0.1 then
			acc = 0
			updateTimer()
		end
	end)
	updateTimer()
end

return RoundHud
