--!strict
--[[
	Hud: the game HUD on top of the kit RoundHud (ui-engineer). Every always-on element is a HudSlots slot.
	- Binds the kit RoundHud pieces: "Top" (timer + phase + objective) -> RoundCard, hearts -> Lives, the score/coin
	  column -> Score. The phase label reads "ROUND n" during play (Content.Hud.Bell; the bell is the round).
	- Builds: SizeBadge, Knockdowns ring card (glove icons), TeamStrip, NoseMeter, BinTimer, the hunted (red) and
	  binned (blue) edge vignettes and the "HE'S AFTER YOU!" alert.
	Hud.Start()   Hud.screen: ScreenGui?   Hud.setObjective(text?)   (Playing objective override; nil = default)
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Ctx = require(script.Parent.Ctx)
local Style = require(script.Parent.Style)
local HudSlots = require(script.Parent.HudSlots)
local HudMath = require(script.Parent.HudMath)

local Hud = {}
Hud.screen = nil :: ScreenGui?

local Content = Ctx.Content
local Theme = Ctx.Theme
local UI = Theme.UI
local C = Theme.Colors

local HudLayout: any = nil
local RoundHud: any = nil
local HudKit: any = nil

local objectiveOverride: string? = nil

local function bind(gui: GuiObject, name: string)
	HudLayout.bind(gui, name, HudSlots.slots, HudSlots.opts)
end

local function small(): boolean
	local cam = workspace.CurrentCamera
	if not cam then
		return false
	end
	local v = cam.ViewportSize
	return math.min(v.X, v.Y) <= 500
end

local function playingObjective(): string
	if objectiveOverride then
		return objectiveOverride
	end
	return Content.Intro.Lines[3]
end

local function pushObjective()
	if RoundHud and RoundHud.setObjective then
		pcall(RoundHud.setObjective, {
			Lobby = Content.Intro.Lines[2],
			Countdown = Content.Intro.Lines[2],
			Playing = playingObjective(),
			Results = Content.Intro.Lines[3],
		})
	end
end

function Hud.setObjective(text: string?)
	if text == objectiveOverride then
		return
	end
	objectiveOverride = text
	pushObjective()
end

-- the bell drives the kit phase label: "ROUND 2" (Championship Round at 3)
local function setBellLabel(n: number)
	local words = Ctx.kit.content
	if not (words and words.Phases) then
		return
	end
	if n >= 3 then
		words.Phases.Playing = Content.Hud.BellFinal
	elseif n >= 1 then
		words.Phases.Playing = string.format(Content.Hud.Bell, n)
	end
end

local function bindKit()
	local gui = RoundHud.screen
	if not gui then
		return
	end
	local top = gui:FindFirstChild("Top")
	if top and top:IsA("GuiObject") then
		bind(top, "RoundCard")
	end
	local hearts = RoundHud.heartsFrame
	if hearts then
		bind(hearts, "Lives")
	end
	local right = gui:FindFirstChild("Right")
	if right and right:IsA("GuiObject") then
		bind(right, "Score")
	end
end

-- SIZE badge -----------------------------------------------------------------------------------------------------
local function buildSize(screen: ScreenGui): () -> ()
	local card = Style.ringCard(screen, nil, { Name = "SizeBadge", Visible = false })
	bind(card, "SizeBadge")
	local label = Style.text(card, "", {
		Size = UDim2.fromScale(0.9, 0.8),
		Position = UDim2.fromScale(0.05, 0.1),
		TextColor3 = UI.CardText,
		TextStrokeTransparency = 1,
	})
	local dot = Instance.new("Frame")
	dot.Name = "Dot"
	dot.BorderSizePixel = 0
	dot.AnchorPoint = Vector2.new(0, 0.5)
	dot.Position = UDim2.new(0, 6, 0.5, 0)
	dot.Size = UDim2.new(0, 10, 0, 10)
	Style.corner(dot, 5)
	dot.Parent = card
	local last = ""
	return function()
		local inRound = Ctx.player:GetAttribute("KitInRound") == true and Ctx.phase() ~= "Lobby"
		card.Visible = inRound
		local s = Ctx.size()
		if s ~= last then
			local first = last == ""
			last = s
			label.Text = string.upper(Content.Sizes[s] or s)
			dot.BackgroundColor3 = Theme.Sizes[s] or C.Text
			card.BackgroundColor3 = if s == "Normal" then UI.Card else (Theme.Sizes[s] or UI.Card)
			if not first then
				HudKit.pop(card, 1.4)
			end
		end
	end
end

-- KNOCKDOWNS ring card --------------------------------------------------------------------------------------------
local function buildKnockdowns(screen: ScreenGui): () -> ()
	local card, body = Style.ringCard(screen, "", { Name = "Knockdowns", Visible = false })
	bind(card, "Knockdowns")
	local ribbon = card:FindFirstChild("Ribbon")
	local ribLabel = ribbon and ribbon:FindFirstChild("Label") :: TextLabel?
	local icons = Instance.new("Frame")
	icons.Name = "Gloves"
	icons.BackgroundTransparency = 1
	icons.Size = UDim2.fromScale(0.96, 0.86)
	icons.Position = UDim2.fromScale(0.02, 0.07)
	icons.Parent = body
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Padding = UDim.new(0, 6)
	layout.Parent = icons
	local gloves: { Frame } = {}
	local lastN, lastMax = -1, -1
	local function rebuild(max: number)
		for _, g in gloves do
			g:Destroy()
		end
		table.clear(gloves)
		for i = 1, math.clamp(max, 1, 5) do
			local g = Instance.new("Frame")
			g.Name = "Glove" .. i
			g.LayoutOrder = i
			g.Size = UDim2.fromScale(0.22, 0.9)
			g.BorderSizePixel = 0
			local ar = Instance.new("UIAspectRatioConstraint")
			ar.AspectRatio = 1
			ar.Parent = g
			local cr = Instance.new("UICorner")
			cr.CornerRadius = UDim.new(0.45, 0)
			cr.Parent = g
			Style.stroke(g, C.Ink, 2)
			-- a cuff under the glove "fist" so it reads as a glove, not a dot
			local cuff = Instance.new("Frame")
			cuff.Name = "Cuff"
			cuff.BorderSizePixel = 0
			cuff.AnchorPoint = Vector2.new(0.5, 0)
			cuff.Position = UDim2.fromScale(0.5, 0.78)
			cuff.Size = UDim2.fromScale(0.56, 0.26)
			cuff.BackgroundColor3 = C.Ink
			cuff.Parent = g
			g.Parent = icons
			table.insert(gloves, g)
		end
	end
	return function()
		local playing = Ctx.phase() == "Playing" or Ctx.phase() == "Countdown"
		card.Visible = playing
		local n = tonumber(workspace:GetAttribute("Knockdowns")) or 0
		local max = tonumber(workspace:GetAttribute("KnockdownsToWin")) or Ctx.cfg("KnockdownsToWin", 1)
		if max ~= lastMax then
			lastMax = max
			rebuild(max)
			lastN = -1
		end
		if n ~= lastN then
			local grew = lastN >= 0 and n > lastN
			lastN = n
			if ribLabel then
				ribLabel.Text = string.format(Content.Hud.Knockdowns, n, max)
			end
			for i, g in gloves do
				local landed = i <= n
				g.BackgroundColor3 = if landed then C.ChampGold else UI.Card
				g.BackgroundTransparency = 0
				local cuff = g:FindFirstChild("Cuff") :: Frame?
				if cuff then
					cuff.BackgroundColor3 = if landed then C.Brass else C.Ink
				end
				if grew and i == n then
					HudKit.pop(g, 1.8)
				end
			end
			if grew then
				HudKit.pop(card, 1.2)
			end
		end
	end
end

-- TEAM strip ------------------------------------------------------------------------------------------------------
local function buildTeam(screen: ScreenGui): () -> ()
	local panel = Style.panel(screen, { Name = "TeamStrip", Visible = false })
	bind(panel, "TeamStrip")
	local list = Instance.new("Frame")
	list.BackgroundTransparency = 1
	list.Size = UDim2.new(1, -10, 1, -10)
	list.Position = UDim2.fromOffset(5, 5)
	list.Parent = panel
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 2)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list
	local rowsUi: { Frame } = {}
	local function row(i: number): Frame
		local r = rowsUi[i]
		if r then
			return r
		end
		local f = Instance.new("Frame")
		f.Name = "Row" .. i
		f.BackgroundTransparency = 1
		f.LayoutOrder = i
		f.Parent = list
		Style.text(f, "", {
			Name = "Name",
			Size = UDim2.fromScale(0.56, 1),
			TextXAlignment = Enum.TextXAlignment.Left,
		}, UI.FontBody)
		local chip = Instance.new("Frame")
		chip.Name = "Chip"
		chip.BorderSizePixel = 0
		chip.Position = UDim2.fromScale(0.58, 0.08)
		chip.Size = UDim2.fromScale(0.42, 0.84)
		Style.corner(chip, 4)
		chip.Parent = f
		Style.text(chip, "", {
			Name = "Label",
			Size = UDim2.fromScale(0.9, 0.9),
			Position = UDim2.fromScale(0.05, 0.05),
			TextStrokeTransparency = 1,
		}, UI.FontLabel)
		rowsUi[i] = f
		return f
	end
	return function()
		if not (Ctx.player:GetAttribute("KitInRound") == true and Ctx.phase() == "Playing") then
			panel.Visible = false
			return
		end
		local list2 = {}
		for _, p in Players:GetPlayers() do
			table.insert(list2, {
				id = p.UserId,
				name = p.DisplayName,
				inRound = p:GetAttribute("KitInRound") == true,
				binned = p:GetAttribute("Binned") == true,
				binEndsAt = p:GetAttribute("BinEndsAt"),
				out = p:GetAttribute("KitOut") == true or p:GetAttribute("Out") == true,
			})
		end
		local rows = HudMath.teamRows(list2, Ctx.now(), Ctx.player.UserId)
		panel.Visible = #rows >= 2
		if not panel.Visible then
			return
		end
		local maxRows = if small() then 4 else 8
		local h = 1 / maxRows
		for i = 1, math.max(#rows, #rowsUi) do
			local data = rows[i]
			if data and i <= maxRows then
				local f = row(i)
				f.Visible = true
				f.Size = UDim2.new(1, 0, h, -2)
				local nameL = f:FindFirstChild("Name") :: TextLabel
				nameL.Text = Ctx.Format.name(data.name, 10)
				nameL.TextColor3 = if data.you then C.ChampGold else C.Text
				local chip = f:FindFirstChild("Chip") :: Frame
				local cl = chip:FindFirstChild("Label") :: TextLabel
				if data.status == "binned" then
					chip.BackgroundColor3 = C.SuctionBlue
					cl.Text = Content.Hud.TeamBinned .. " " .. data.secs
					cl.TextColor3 = C.Cream
				elseif data.status == "out" then
					chip.BackgroundColor3 = C.Dented
					cl.Text = "OUT"
					cl.TextColor3 = C.Cream
				else
					chip.BackgroundColor3 = C.ChampGold
					cl.Text = Content.Hud.TeamFree
					cl.TextColor3 = C.Ink
				end
			elseif rowsUi[i] then
				rowsUi[i].Visible = false
			end
		end
	end
end

-- NOSE meter ------------------------------------------------------------------------------------------------------
local function buildNose(screen: ScreenGui): () -> ()
	local card = Style.ringCard(screen, nil, { Name = "NoseMeter", Visible = false })
	bind(card, "NoseMeter")
	local label = Style.text(card, Content.Hud.NoseMeter, {
		Size = UDim2.fromScale(0.92, 0.46),
		Position = UDim2.fromScale(0.04, 0.04),
		TextColor3 = UI.CardText,
		TextStrokeTransparency = 1,
	})
	local _ = label
	local bar, set = HudKit.bar(card, {
		Size = UDim2.fromScale(0.9, 0.34),
		Position = UDim2.fromScale(0.05, 0.56),
	}, C.FightRed)
	local _b = bar
	local warned = false
	return function()
		local nose = tonumber(Ctx.player:GetAttribute("Nose")) or 0
		local show = Ctx.free() and nose >= 0.35
		card.Visible = show
		if show then
			set(math.clamp(nose, 0, 1))
			card.BackgroundColor3 = if nose >= 0.8 and (os.clock() % 0.5) < 0.25 then C.FightRed else UI.Card
			if not warned and nose >= 0.6 then
				warned = true
				Ctx.emit("Tip", "FirstSniff")
				if Ctx.kit.fx then
					Ctx.kit.fx.toast(Content.Toasts.SniffWarn, "bad")
				end
			end
		elseif nose < 0.2 then
			warned = false
		end
	end
end

-- BIN timer -------------------------------------------------------------------------------------------------------
local function buildBin(screen: ScreenGui): () -> ()
	local card = Instance.new("Frame")
	card.Name = "BinTimer"
	card.Visible = false
	card.BackgroundColor3 = C.SuctionBlue
	card.BorderSizePixel = 0
	Style.corner(card, UI.CardRadius)
	Style.stroke(card, C.Ink, UI.StrokeThickness)
	card.Parent = screen
	bind(card, "BinTimer")
	local label = Style.text(card, "", {
		Size = UDim2.fromScale(0.92, 0.6),
		Position = UDim2.fromScale(0.04, 0.04),
		TextColor3 = C.Cream,
	}, UI.Font)
	local bar, set = HudKit.bar(card, {
		Size = UDim2.fromScale(0.9, 0.22),
		Position = UDim2.fromScale(0.05, 0.7),
	}, C.Cream)
	local _b = bar
	local full = 15
	local lastSecs = -1
	return function()
		local binned = Ctx.binned() and Ctx.player:GetAttribute("KitInRound") == true
		card.Visible = binned
		if not binned then
			lastSecs = -1
			return
		end
		local left = (tonumber(Ctx.player:GetAttribute("BinEndsAt")) or 0) - Ctx.now()
		local secs = math.max(0, math.ceil(left))
		if lastSecs < 0 then
			full = math.max(secs, 1)
		end
		set(math.clamp(left / full, 0, 1))
		if secs ~= lastSecs then
			lastSecs = secs
			label.Text = string.format(Content.Hud.YouBinned, secs)
			if secs <= 3 and secs > 0 then
				HudKit.pop(card, 1.15)
				Ctx.sound("Tick")
			end
		end
	end
end

-- edge vignettes + hunted alert (full-screen, transient) -------------------------------------------------------------
local function buildVignettes(): () -> ()
	local g = Style.screen("VCVignette", 3, true)
	local function edges(color: Color3): { Frame }
		local out = {}
		local specs = {
			{ UDim2.fromScale(1, 0.16), UDim2.fromScale(0, 0), 90 },
			{ UDim2.fromScale(1, 0.16), UDim2.fromScale(0, 0.84), -90 },
			{ UDim2.fromScale(0.1, 1), UDim2.fromScale(0, 0), 0 },
			{ UDim2.fromScale(0.1, 1), UDim2.fromScale(0.9, 0), 180 },
		}
		for _, sp in specs do
			local f = Instance.new("Frame")
			f.BorderSizePixel = 0
			f.BackgroundColor3 = color
			f.Size = sp[1]
			f.Position = sp[2]
			f.BackgroundTransparency = 1
			local grad = Instance.new("UIGradient")
			grad.Rotation = sp[3]
			grad.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0),
				NumberSequenceKeypoint.new(1, 1),
			})
			grad.Parent = f
			f.Parent = g
			table.insert(out, f)
		end
		return out
	end
	local red = edges(UI.Vignette.Hunted)
	local blue = edges(UI.Vignette.Binned)
	local alert = Style.slab(g, Content.Hud.Target, false, {
		Name = "Hunted",
		Position = UDim2.fromScale(0.5, 0.3),
		Size = UDim2.fromScale(0.26, 0.06),
		Visible = false,
		Rotation = -3,
	})
	local ar = Instance.new("UISizeConstraint")
	ar.MinSize = Vector2.new(170, 30)
	ar.MaxSize = Vector2.new(380, 60)
	ar.Parent = alert
	local redOn, blueOn = false, false
	local alertAt = 0
	local function fade(list: { Frame }, t: number)
		for _, f in list do
			TweenService:Create(f, TweenInfo.new(0.35), { BackgroundTransparency = t }):Play()
		end
	end
	return function()
		local root = Ctx.root()
		local hunted = false
		if root and Ctx.free() then
			local st = root:GetAttribute("State")
			hunted = root:GetAttribute("TargetId") == Ctx.player.UserId
				and (st == "HUNT" or st == "WINDUP" or st == "ATTACK")
		end
		if hunted ~= redOn then
			redOn = hunted
			fade(red, if hunted then UI.Vignette.HuntedT else 1)
			if hunted and os.clock() - alertAt > 8 then
				alertAt = os.clock()
				alert.Visible = true
				HudKit.pop(alert, 1.3)
				task.delay(1.6, function()
					alert.Visible = false
				end)
			end
		end
		local b = Ctx.binned() and Ctx.player:GetAttribute("KitInRound") == true
		if b ~= blueOn then
			blueOn = b
			fade(blue, if b then UI.Vignette.BinnedT else 1)
		end
	end
end

function Hud.Start()
	local KitUI = Ctx.Lib:WaitForChild("Kit"):WaitForChild("UI")
	HudLayout = require(KitUI:WaitForChild("HudLayout")) :: any
	RoundHud = require(KitUI:WaitForChild("RoundHud")) :: any
	HudKit = require(Ctx.Lib:WaitForChild("HudKit")) :: any

	local screen = Style.screen("VCHud", 6, false)
	Hud.screen = screen

	-- the kit round HUD (timer, countdown numbers, GO banner, hearts, score, coins), bound into our slots
	local ok, err = pcall(function()
		RoundHud.Start(Ctx.kit, { lives = true, score = true, coins = true, bigCountdown = 3, lastSeconds = 10 })
		bindKit()
	end)
	if not ok then
		warn("[VC] RoundHud: " .. tostring(err))
	end
	pushObjective()
	setBellLabel(math.max(1, tonumber(workspace:GetAttribute("Bell")) or 1))
	workspace:GetAttributeChangedSignal("Bell"):Connect(function()
		local n = tonumber(workspace:GetAttribute("Bell")) or 0
		if n >= 1 then
			setBellLabel(n)
		end
	end)

	local steps: { () -> () } = {}
	local function add(name: string, fn: (ScreenGui) -> () -> ())
		local okB, res = pcall(fn, screen)
		if okB then
			table.insert(steps, res)
		else
			warn("[VC] Hud." .. name .. ": " .. tostring(res))
		end
	end
	add("size", buildSize)
	add("knockdowns", buildKnockdowns)
	add("team", buildTeam)
	add("nose", buildNose)
	add("bin", buildBin)
	local okV, vig = pcall(buildVignettes)
	if okV then
		table.insert(steps, vig)
	end

	-- the coin chip hides in a round on phones (the Score slot is one panel tall there)
	local function coins()
		local chip = RoundHud.coinChip
		if chip then
			chip.Visible = not (small() and Ctx.inRound())
		end
	end
	table.insert(steps, coins)

	local acc = 0
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		if acc < 0.1 then
			return
		end
		acc = 0
		for _, fn in steps do
			local okS, e = pcall(fn)
			if not okS then
				Ctx.warnOnce("Hud step", e)
			end
		end
	end)
end

return Hud
