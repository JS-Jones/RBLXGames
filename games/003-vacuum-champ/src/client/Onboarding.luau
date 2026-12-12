--!strict
--[[
	Onboarding: the first 60 s (ui-engineer; GDD §13).
	- 0-5 s: the intro card over the live fight (3 lines ~0.6 s apart, skippable by a tap / key, gone by 8 s; first
	  session only, else "Welcome back, <name>!"). A bouncing "JUMP IN!" marker over the Corner's ring edge while you
	  are in the Corner during a fight.
	- 5-20 s: leaving the Corner -> "HOLD to blast" tip (the FIRE button pulses until the first shot, Controls).
	- Rookie window: first sight of each tell -> "RED = KO! Get out!" / "BLUE = SUCTION! Run sideways!" /
	  "JUMP the shockwave ring!"; a one-shot that only bonks a rookie -> "BONKED! Next time it's a K.O.!".
	- GASSED -> "He's GASSED! Shoot the glow! x3"; first time targeted -> "Top damage = his target!"; after ~25 s of
	  firing without a CRIT -> "Gold tooth and back vent = CRIT!"; first KO'd -> "K.O.'d! Back in 5. Try again!".
	- The next gun affordable -> "You can buy the Jab Revolver!" + the GUNS tip (the GUNS button pulses, Controls).
	- A server `tip {id}` GameEvent shows Content.Tips[id] (once per session).
	Tips are cards at 66 % height, one at a time (queue of 3), each id once per session.

	Onboarding.Start()   Onboarding.tip(id)
]]

local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Ctx = require(script.Parent.Ctx)
local Style = require(script.Parent.Style)

local Onboarding = {}

local Content = Ctx.Content
local UI = Ctx.Theme.UI
local C = Ctx.Theme.Colors

local shown: { [string]: boolean } = {}
local queue: { string } = {}
local tipBusy = false
local tipScreen: ScreenGui? = nil

local function showTip(id: string)
	local text = Content.Tips[id]
	local g = tipScreen
	if not text or not g then
		tipBusy = false
		return
	end
	tipBusy = true
	local card = Instance.new("Frame")
	card.Name = "Tip"
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.66)
	card.Size = UDim2.fromScale(0.42, 0.075)
	card.BackgroundColor3 = UI.Card
	card.BorderSizePixel = 0
	Style.corner(card, UI.CardRadius)
	Style.stroke(card, C.Ink, UI.StrokeThickness)
	local cons = Instance.new("UISizeConstraint")
	cons.MinSize = Vector2.new(260, 40)
	cons.MaxSize = Vector2.new(640, 64)
	cons.Parent = card
	local bar = Instance.new("Frame")
	bar.BackgroundColor3 = if id == "Suction" then C.SuctionBlue elseif id == "Gassed" or id == "WeakSpot" or id == "CanBuy" then C.ChampGold else UI.CardRibbon
	bar.BorderSizePixel = 0
	bar.Size = UDim2.new(0, 10, 1, 0)
	Style.corner(bar, UI.CardRadius)
	bar.Parent = card
	Style.text(card, text, {
		Size = UDim2.new(1, -30, 0.8, 0),
		Position = UDim2.new(0, 20, 0.1, 0),
		TextColor3 = UI.CardText,
		TextStrokeTransparency = 1,
	}, UI.FontLabel)
	local sc = Instance.new("UIScale")
	sc.Scale = 1.25
	sc.Parent = card
	card.Parent = g
	TweenService:Create(sc, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	Ctx.sound("Tip", { volume = 0.5 })
	task.delay(3.4, function()
		TweenService:Create(sc, TweenInfo.new(0.2), { Scale = 0.7 }):Play()
		task.wait(0.22)
		card:Destroy()
		tipBusy = false
		local nextId = table.remove(queue, 1)
		if nextId then
			showTip(nextId)
		end
	end)
end

function Onboarding.tip(id: string)
	if shown[id] or not Content.Tips[id] then
		return
	end
	shown[id] = true
	if tipBusy then
		if #queue < 3 then
			table.insert(queue, id)
		end
	else
		showTip(id)
	end
end

local function intro()
	local g = Style.screen("KOVIntro", 30, true)
	local dim = Instance.new("TextButton")
	dim.Name = "Backdrop"
	dim.AutoButtonColor = false
	dim.Text = ""
	dim.BackgroundColor3 = C.Ink
	dim.BackgroundTransparency = 0.35
	dim.Size = UDim2.fromScale(1, 1)
	dim.Parent = g
	local card = Instance.new("Frame")
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.5)
	card.Size = UDim2.fromScale(0.62, 0.62)
	card.BackgroundColor3 = UI.PanelColor
	card.BorderSizePixel = 0
	Style.corner(card)
	Style.stroke(card, UI.StrokeColor, UI.StrokeThickness)
	local cons = Instance.new("UISizeConstraint")
	cons.MinSize = Vector2.new(300, 200)
	cons.MaxSize = Vector2.new(900, 520)
	cons.Parent = card
	card.Parent = dim
	local rib = Instance.new("Frame")
	rib.BackgroundColor3 = UI.PanelHeader
	rib.BorderSizePixel = 0
	rib.Size = UDim2.fromScale(1, 0.24)
	Style.corner(rib)
	rib.Parent = card
	Style.text(rib, Content.Intro.Title, {
		Size = UDim2.fromScale(0.92, 0.8),
		Position = UDim2.fromScale(0.04, 0.1),
		TextColor3 = C.Cream,
	}, UI.Font)
	local lines: { TextLabel } = {}
	for i, line in Content.Intro.Lines do
		local l = Style.text(card, line, {
			Size = UDim2.fromScale(0.9, 0.15),
			Position = UDim2.fromScale(0.05, 0.28 + (i - 1) * 0.18),
			TextColor3 = if i == 1 then C.Cream elseif i == 2 then C.ChampGold else C.FightRed,
			TextTransparency = 1,
			TextStrokeTransparency = 1,
		}, UI.Font)
		table.insert(lines, l)
	end
	Style.text(card, Content.Intro.Skip, {
		Size = UDim2.fromScale(0.5, 0.08),
		Position = UDim2.fromScale(0.25, 0.88),
		TextColor3 = C.TextDim,
	}, UI.FontBody)
	local closed = false
	local keyConn: RBXScriptConnection? = nil
	local function close()
		if closed then
			return
		end
		closed = true
		if keyConn then
			keyConn:Disconnect()
		end
		TweenService:Create(dim, TweenInfo.new(0.3), { BackgroundTransparency = 1 }):Play()
		TweenService:Create(card, TweenInfo.new(0.3), { Position = UDim2.fromScale(0.5, 1.4) }):Play()
		task.delay(0.35, function()
			g:Destroy()
		end)
		Ctx.emit("IntroDone")
	end
	dim.Activated:Connect(close)
	keyConn = UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		local t = input.UserInputType
		if not processed and (t == Enum.UserInputType.Keyboard or string.sub(t.Name, 1, 7) == "Gamepad") then
			close()
		end
	end)
	task.spawn(function()
		for i, l in lines do
			task.wait(if i == 1 then 0.4 else 0.6)
			if closed then
				return
			end
			TweenService:Create(l, TweenInfo.new(0.25), { TextTransparency = 0, TextStrokeTransparency = 0.2 }):Play()
			local sc = Instance.new("UIScale")
			sc.Scale = 1.3
			sc.Parent = l
			TweenService:Create(sc, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Scale = 1 }):Play()
			Ctx.sound("IntroLine", { volume = 0.6 })
		end
		task.wait(6)
		close()
	end)
end

-- the bouncing JUMP IN! marker over the Corner's ring edge -----------------------------------------------------------
local function jumpInMarker(): BillboardGui?
	local den = Ctx.den()
	local corner = den and den:FindFirstChild("Corner")
	local zone = corner and corner:FindFirstChild("Zone")
	if not (zone and zone:IsA("BasePart")) then
		return nil
	end
	local att = Instance.new("Attachment")
	att.Name = "KOVJumpIn"
	att.WorldPosition = Vector3.new(zone.Position.X - zone.Size.X / 2 - 2, zone.Position.Y + 8, zone.Position.Z)
	att.Parent = workspace.Terrain
	local bb = Instance.new("BillboardGui")
	bb.AlwaysOnTop = true
	bb.LightInfluence = 0
	bb.Size = UDim2.fromOffset(170, 70)
	bb.Adornee = att
	bb.MaxDistance = 200
	bb.Enabled = false
	local l = Instance.new("TextLabel")
	l.BackgroundColor3 = C.ChampGold
	l.BorderSizePixel = 0
	l.Size = UDim2.fromScale(1, 1)
	l.Font = UI.Font
	l.TextScaled = true
	l.TextColor3 = C.Ink
	l.Text = string.split(Content.Signs.JumpIn, "\n")[1]
	Style.corner(l, 8)
	Style.stroke(l, C.Ink, 3)
	l.Parent = bb
	bb.Parent = Ctx.player:WaitForChild("PlayerGui")
	task.spawn(function()
		while bb.Parent do
			local t = os.clock()
			bb.StudsOffsetWorldSpace = Vector3.new(0, math.abs(math.sin(t * 4)) * 1.5, 0)
			task.wait()
		end
	end)
	return bb
end

function Onboarding.Start()
	tipScreen = Style.screen("KOVTips", 11, true)
	local player = Ctx.player
	local T = Content.Toasts

	-- intro: first session (the server's Rookie / Grace attribute), else a welcome back
	task.spawn(function()
		local t0 = os.clock()
		while os.clock() - t0 < 4 and player:GetAttribute("Rookie") == nil and player:GetAttribute("Grace") == nil do
			task.wait(0.2)
		end
		local rookieKnown = player:GetAttribute("Rookie") ~= nil or player:GetAttribute("Grace") ~= nil
		if Ctx.rookie() or not rookieKnown then
			intro()
		else
			Ctx.toast(string.format(Content.Intro.WelcomeBack, player.DisplayName), "gold")
		end
		if Ctx.playing() then
			Ctx.toast(T.JoinedMid, "info")
		end
	end)

	-- JUMP IN while in the Corner during a fight, until you've left it once
	local leftOnce = false
	task.spawn(function()
		local marker: BillboardGui? = nil
		while not leftOnce do
			task.wait(0.3)
			if not marker then
				marker = jumpInMarker()
			end
			local inFight = Ctx.playing() and Ctx.inCorner()
			if marker then
				marker.Enabled = inFight
			end
			if inFight then
				Onboarding.tip("JumpIn")
			end
		end
		if marker then
			marker:Destroy()
		end
	end)
	player:GetAttributeChangedSignal("InCorner"):Connect(function()
		if not Ctx.inCorner() and Ctx.playing() and not leftOnce then
			leftOnce = true
			Onboarding.tip("HoldFire")
		end
	end)

	-- rookie window: first sight of each tell
	local function teach(): boolean
		return Ctx.rookie() or (player:GetAttribute("Rookie") == nil and player:GetAttribute("Grace") == nil)
	end
	Ctx.on("Tell", function(attack: any)
		if not teach() then
			return
		end
		if attack == "Haymaker" then
			Onboarding.tip("Haymaker")
		elseif attack == "Slam" then
			Onboarding.tip("Slam")
		elseif attack == "Suction" then
			Onboarding.tip("Suction")
		end
	end)
	Ctx.on("Shock", function()
		if teach() then
			Onboarding.tip("Slam")
		end
	end)
	Ctx.on("GE:bonked", function()
		Ctx.toast(T.RookieBonk, "bad")
	end)
	Ctx.on("GE:gassed", function()
		Onboarding.tip("Gassed")
	end)
	Ctx.on("Targeted", function()
		Onboarding.tip("Aggro")
	end)
	local firstKo = true
	Ctx.on("GE:koPlayer", function(d: any)
		if firstKo then
			firstKo = false
			local back = if type(d) == "table" then tonumber(d.back) or 0 else 0
			local secs = math.max(1, math.ceil(back - Ctx.now()))
			Ctx.toast(string.format(T.KOdHint, secs), "bad")
			Onboarding.tip("FirstKOd")
		end
	end)
	Ctx.on("GE:tip", function(d: any)
		local id = if type(d) == "table" then d.id else nil
		if type(id) == "string" then
			Onboarding.tip(id)
		end
	end)
	-- weak spots: after ~25 s of firing without a CRIT
	local hits, crit = 0, false
	Ctx.on("Hit", function(_box: any, kind: any)
		hits += 1
		if kind ~= "hit" then
			crit = true
		elseif not crit and hits >= 40 then
			Onboarding.tip("WeakSpot")
		end
	end)
	-- the next gun
	local toldTier = 0
	Ctx.on("CanBuy", function(tier: any)
		local t = tonumber(tier) or 0
		if t > toldTier then
			toldTier = t
			Ctx.toast(string.format(T.CanBuy, Ctx.gunName(t)), "gold")
			Onboarding.tip("CanBuy")
		end
	end)
end

return Onboarding
