--!strict
--[[
	UI.Intro: the title card over the intro swoop (story.md "Intro", GDD 18.2). Table/Intro owns the camera swoop and
	fires IntroSwoop; this module shows the text.
	  - First game: "BE THE PINBALL!" / "Ghost Rex", then 3 lines ~1 s apart. "Tap to skip" appears at
	    Onboarding.IntroSkipAfter (3.0 s); only then does a tap dismiss the card. It leaves on GameStart, on a skip,
	    or after IntroTime + 1.5 s at most (well inside 15 s).
	  - Returning players: "Welcome back, NAME!" for the 2 s swoop.

	Intro.Start()
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Content = require(Shared:WaitForChild("Content"))
local Theme = require(Shared:WaitForChild("Theme"))

local Ctx = require(script.Parent.Ctx)
local Format = require(script.Parent.Format)
local Kit = require(script.Parent.Kit)

local UI = Theme.UI
local C = UI.Colors

local Intro = {}

local screen: ScreenGui
local card: CanvasGroup? = nil
local token = 0
local shown = false

local function close()
	token += 1
	local g = card
	card = nil
	if g then
		local t = TweenService:Create(g, TweenInfo.new(0.35), { GroupTransparency = 1 })
		t.Completed:Once(function()
			g:Destroy()
		end)
		t:Play()
	end
end

local function fadeIn(label: TextLabel, delay: number, myToken: number)
	label.TextTransparency = 1
	local st = label:FindFirstChildOfClass("UIStroke")
	if st then
		st.Transparency = 1
	end
	task.delay(delay, function()
		if myToken ~= token then
			return
		end
		TweenService:Create(label, TweenInfo.new(0.35), { TextTransparency = 0 }):Play()
		if st then
			TweenService:Create(st, TweenInfo.new(0.35), { Transparency = 0.1 }):Play()
		end
	end)
end

local function showFirst()
	token += 1
	local myToken = token
	local g = Instance.new("CanvasGroup")
	g.Name = "IntroCard"
	g.BackgroundTransparency = 1
	g.Size = UDim2.fromScale(1, 1)
	g.Parent = screen
	card = g

	-- soft dark band behind the text so it reads over the moving camera
	local band = Instance.new("Frame")
	band.AnchorPoint = Vector2.new(0.5, 0)
	band.Position = UDim2.fromScale(0.5, 0.06)
	band.Size = UDim2.fromScale(1, 0.5)
	band.BackgroundColor3 = C.Panel
	band.BorderSizePixel = 0
	local grad = Instance.new("UIGradient")
	grad.Rotation = 90
	grad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.2, 0.35),
		NumberSequenceKeypoint.new(0.8, 0.35),
		NumberSequenceKeypoint.new(1, 1),
	})
	grad.Parent = band
	band.Parent = g

	local title = Kit.text(g, Content.Intro.Title, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.08),
		Size = UDim2.fromScale(0.86, 0.17),
	}, { size = 96, stroke = 4, color = C.Accent })
	local sub = Kit.text(g, Content.Intro.Subtitle, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.245),
		Size = UDim2.fromScale(0.6, 0.08),
	}, { size = 48, color = Theme.Colors.RexBody })
	local sc = Instance.new("UIScale")
	sc.Scale = 1.6
	sc.Parent = title
	TweenService:Create(sc, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	fadeIn(sub, 0.3, myToken)

	for i, line in Content.Intro.Lines do
		local l = Kit.text(g, line, {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromScale(0.5, 0.33 + (i - 1) * 0.065),
			Size = UDim2.fromScale(0.8, 0.06),
		}, { size = 34 })
		fadeIn(l, 0.6 + (i - 1) * 0.9, myToken)
	end

	local skip = Kit.text(g, Content.Intro.Skip, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 0.56),
		Size = UDim2.fromScale(0.4, 0.045),
		Visible = false,
	}, { size = 22, color = C.TextDim, body = true })

	local skipAfter = Config.Onboarding.IntroSkipAfter
	local skippable = false
	task.delay(skipAfter, function()
		if myToken == token then
			skippable = true
			skip.Visible = true
		end
	end)
	local conn: RBXScriptConnection? = nil
	conn = UserInputService.InputBegan:Connect(function(input)
		if myToken ~= token then
			if conn then
				conn:Disconnect()
			end
			return
		end
		local t = input.UserInputType
		local isTap = t == Enum.UserInputType.Touch
			or t == Enum.UserInputType.MouseButton1
			or input.KeyCode == Enum.KeyCode.Space
			or input.KeyCode == Enum.KeyCode.ButtonA
		if isTap and skippable then
			if conn then
				conn:Disconnect()
			end
			close()
		end
	end)
	task.delay(Config.Onboarding.IntroTime + 1.5, function()
		if myToken == token then
			close()
		end
	end)
end

local function showWelcome()
	token += 1
	local myToken = token
	local g = Instance.new("CanvasGroup")
	g.Name = "WelcomeCard"
	g.BackgroundTransparency = 1
	g.Size = UDim2.fromScale(1, 1)
	g.Parent = screen
	card = g
	local l = Kit.text(g, Format.fill(Content.Intro.WelcomeBack, Format.name(Ctx.Player.DisplayName)), {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.14),
		Size = UDim2.fromScale(0.8, 0.11),
	}, { size = 64, stroke = 4, color = C.Accent })
	local sc = Instance.new("UIScale")
	sc.Scale = 1.4
	sc.Parent = l
	TweenService:Create(sc, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	task.delay(Config.Onboarding.ReturnSwoopTime + 0.4, function()
		if myToken == token then
			close()
		end
	end)
end

function Intro.Start()
	screen = Kit.screen("BTP_Intro", 15, false)
	Ctx.on("IntroSwoop", function()
		if shown then
			return
		end
		shown = true
		if Ctx.isGame1() or Ctx.gamesPlayed() == 0 then
			showFirst()
		else
			showWelcome()
		end
	end)
	Ctx.on("GameStart", function()
		if card then
			close()
		end
	end)
	Ctx.on("ShowHub", function()
		-- the welcome card may stay for its 2 s; the full intro never overlaps the hub
		if card and card.Name == "IntroCard" then
			close()
		end
	end)
end

return Intro
