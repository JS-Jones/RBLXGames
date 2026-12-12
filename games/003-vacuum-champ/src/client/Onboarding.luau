--!strict
--[[
	Onboarding: the first 60 seconds (GDD §18; ui-engineer).
	- Intro card on join: the title + 3 lines (0.6 s apart), skippable (tap / click / any key), gone after 9 s (<= 15 s).
	  M1 shows it once per session; M2 reads the saved tutorial flag.
	- One-time tips (Content.Tips, once per session in M1): from the server's GameEvent "tip" and from the client's
	  own triggers (first rear-up, suction, GASSED, crank, armed, binned, friend binned, shrink, sniff), one at a time.
	- The crank arrow: a gold beam from you to the idle glove crank (first 40 s of your round) with a "CRANK"
	  marker; once ARMED, the beam and a "LURE HERE" marker point at the strike zone; nothing once it's DENTED.
	Onboarding.Start()
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Ctx = require(script.Parent.Ctx)
local Style = require(script.Parent.Style)

local Onboarding = {}

local Content = Ctx.Content
local Theme = Ctx.Theme
local UI = Theme.UI
local C = Theme.Colors

local shown: { [string]: boolean } = {}
local queue: { string } = {}
local tipBusy = false
local tipScreen: ScreenGui? = nil

local function showTip(id: string)
	local text = Content.Tips[id]
	local g = tipScreen
	if not text or not g then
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
	bar.BackgroundColor3 = UI.CardRibbon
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
	local g = Style.screen("VCIntro", 30, true)
	local dim = Instance.new("TextButton")
	dim.Name = "Backdrop"
	dim.AutoButtonColor = false
	dim.Text = ""
	dim.BackgroundColor3 = C.Ink
	dim.BackgroundTransparency = 0.25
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
	cons.MinSize = Vector2.new(320, 220)
	cons.MaxSize = Vector2.new(900, 560)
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
			TextColor3 = if i == 1 then C.FightRed elseif i == 3 then C.ChampGold else C.Text,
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
	local function close()
		if closed then
			return
		end
		closed = true
		TweenService:Create(dim, TweenInfo.new(0.3), { BackgroundTransparency = 1 }):Play()
		TweenService:Create(card, TweenInfo.new(0.3), { Position = UDim2.fromScale(0.5, 1.4) }):Play()
		task.delay(0.35, function()
			g:Destroy()
		end)
	end
	dim.Activated:Connect(close)
	local keyConn = UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if not processed and input.UserInputType == Enum.UserInputType.Keyboard then
			close()
		end
	end)
	task.spawn(function()
		for i, l in lines do
			task.wait(if i == 1 then 0.4 else 0.6)
			if closed then
				break
			end
			TweenService:Create(l, TweenInfo.new(0.25), { TextTransparency = 0, TextStrokeTransparency = 0.2 }):Play()
			local sc = Instance.new("UIScale")
			sc.Scale = 1.3
			sc.Parent = l
			TweenService:Create(sc, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Scale = 1 }):Play()
			Ctx.sound("IntroLine", { volume = 0.6 })
		end
		task.wait(7)
		close()
		keyConn:Disconnect()
	end)
	local _ = Players
end

-- the crank / zone arrow --------------------------------------------------------------------------------------------
local function arrows(): () -> ()
	local folder = Instance.new("Folder")
	folder.Name = "VCGuide"
	folder.Parent = workspace
	local anchor = Instance.new("Part")
	anchor.Name = "GuideTarget"
	anchor.Size = Vector3.new(0.2, 0.2, 0.2)
	anchor.Transparency = 1
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Parent = folder
	local a1 = Instance.new("Attachment")
	a1.Parent = anchor
	local beam = Instance.new("Beam")
	beam.Name = "GuideBeam"
	beam.Attachment1 = a1
	beam.Color = ColorSequence.new(C.ChampGold)
	beam.LightEmission = 0.8
	beam.Width0 = 0.6
	beam.Width1 = 1.4
	beam.FaceCamera = true
	beam.Segments = 12
	beam.CurveSize0 = 6
	beam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.9),
		NumberSequenceKeypoint.new(0.4, 0.35),
		NumberSequenceKeypoint.new(1, 0.15),
	})
	beam.Enabled = false
	beam.Parent = anchor
	local bb = Instance.new("BillboardGui")
	bb.Name = "GuideTag"
	bb.Size = UDim2.fromOffset(130, 44)
	bb.StudsOffset = Vector3.new(0, 6, 0)
	bb.AlwaysOnTop = true
	bb.MaxDistance = 220
	bb.Adornee = anchor
	bb.Enabled = false
	bb.Parent = folder
	local tag = Instance.new("TextLabel")
	tag.Size = UDim2.fromScale(1, 1)
	tag.BackgroundColor3 = C.ChampGold
	tag.TextColor3 = C.Ink
	tag.Font = UI.Font
	tag.TextScaled = true
	local cr = Instance.new("UICorner")
	cr.CornerRadius = UDim.new(0, 6)
	cr.Parent = tag
	local st = Instance.new("UIStroke")
	st.Color = C.Ink
	st.Thickness = 3
	st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	st.Parent = tag
	tag.Parent = bb
	local myAtt: Attachment? = nil
	local roundStartedAt = 0
	local wasInRound = false
	return function()
		local inRound = Ctx.inRound()
		if inRound and not wasInRound then
			roundStartedAt = os.clock()
			Onboarding.tip("FirstArrow")
		end
		wasInRound = inRound
		local den = Ctx.den()
		local glove = den and den:FindFirstChild("Gloves")
		glove = glove and glove:FindFirstChild("Glove1")
		local targetPos: Vector3? = nil
		local text = ""
		local wantBeam = false
		if inRound and glove then
			local state = glove:GetAttribute("State")
			if state == "armed" then
				local zone = glove:FindFirstChild("Zone", true)
				if zone and zone:IsA("BasePart") then
					targetPos = zone.Position
					text = Content.Hud.ArrowZone
					wantBeam = Ctx.free()
				end
			elseif state == nil or state == "idle" then
				local cp = glove:FindFirstChild("CrankPoint", true)
				if cp and cp:IsA("BasePart") then
					targetPos = cp.Position
					text = Content.Hud.ArrowCrank
					wantBeam = Ctx.free() and os.clock() - roundStartedAt < 40
				end
			end
		end
		if not targetPos then
			bb.Enabled = false
			beam.Enabled = false
			return
		end
		anchor.CFrame = CFrame.new(targetPos + Vector3.new(0, 1, 0))
		tag.Text = text
		bb.Enabled = true
		local hrp = Ctx.hrp()
		if hrp and (not myAtt or myAtt.Parent ~= hrp) then
			local att = Instance.new("Attachment")
			att.Name = "VCGuideAtt"
			att.Position = Vector3.new(0, -1, 0)
			att.Parent = hrp
			myAtt = att
			beam.Attachment0 = att
		end
		local near = hrp ~= nil and (hrp.Position - targetPos).Magnitude < 8
		beam.Enabled = wantBeam and hrp ~= nil and not near
		tag.BackgroundColor3 = if text == Content.Hud.ArrowZone and (os.clock() % 0.6) < 0.3 then C.Cream else C.ChampGold
	end
end

-- client-side tip triggers that the server doesn't send
local function friendBinnedWatch()
	local function hook(p: Player)
		if p == Ctx.player then
			return
		end
		p:GetAttributeChangedSignal("Binned"):Connect(function()
			if p:GetAttribute("Binned") == true and Ctx.free() then
				Onboarding.tip("FirstFriendBinned")
			end
		end)
	end
	for _, p in Players:GetPlayers() do
		hook(p)
	end
	Players.PlayerAdded:Connect(hook)
end

function Onboarding.Start()
	tipScreen = Style.screen("VCTips", 14, true)
	Ctx.on("Tip", function(id: any)
		if type(id) == "string" then
			Onboarding.tip(id)
		end
	end)
	task.delay(1, function()
		local ok, err = pcall(intro)
		if not ok then
			Ctx.warnOnce("Intro", err)
		end
	end)
	pcall(friendBinnedWatch)
	local okA, stepA = pcall(arrows)
	if okA then
		local acc = 0
		RunService.Heartbeat:Connect(function(dt: number)
			acc += dt
			if acc < 0.1 then
				return
			end
			acc = 0
			local ok, err = pcall(stepA)
			if not ok then
				Ctx.warnOnce("Onboarding.arrows", err)
			end
		end)
	end
end

return Onboarding
