--!strict
--[[
	Tutorial (client, Rock Tycoon): the intro card (GDD §4 step 1: 3 lines, <= 6 s, tap anywhere / any key to skip).
	Shown on a fresh save (GameState.guide == "grab" with no drops yet) once per session; behind it the camera glides
	from the world's HeroCamera (workspace.World attribute) back to you. Closing sends GuideSeen("intro"). A returning
	player gets "Welcome back, <name>!" instead.

	Tutorial.Start()
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Ctx = require(script.Parent.Ctx)
local FallMath = require(script.Parent.FallMath)
local Audio = require(script.Parent.Fall.Audio)
local Feedback = require(Ctx.Lib:WaitForChild("Kit"):WaitForChild("UI"):WaitForChild("Feedback")) :: any
local Widgets = require(Ctx.Lib:WaitForChild("Kit"):WaitForChild("UI"):WaitForChild("Widgets")) :: any

local Theme = Ctx.Theme
local Content = Ctx.Content
local C = Theme.Colors
local UI = Theme.UI
local LocalPlayer = Players.LocalPlayer

local Tutorial = {}

local decided = false
local LENGTH = 6

local function heroCF(): CFrame?
	local w = Ctx.world()
	local cf = w and w:GetAttribute("HeroCamera")
	return if typeof(cf) == "CFrame" then cf else nil
end

local function showCard()
	local g = Widgets.screen("RTIntro", 50, true)
	local dim = Instance.new("TextButton")
	dim.Name = "Dim"
	dim.Text = ""
	dim.AutoButtonColor = false
	dim.Size = UDim2.fromScale(1, 1)
	dim.BackgroundColor3 = C.PanelDark
	dim.BackgroundTransparency = 0.45
	dim.Parent = g
	local card = Instance.new("Frame")
	card.Name = "Card"
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.5)
	card.Size = UDim2.new(0.6, 0, 0.5, 0)
	card.BackgroundTransparency = 1
	card.Parent = dim
	local ar = Instance.new("UISizeConstraint")
	ar.MaxSize = Vector2.new(760, 380)
	ar.Parent = card
	local function line(text: string, y: number, h: number, color: Color3, font: Enum.Font, max: number): TextLabel
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.Position = UDim2.fromScale(0, y)
		l.Size = UDim2.fromScale(1, h)
		l.Font = font
		l.TextScaled = true
		l.Text = text
		l.TextColor3 = color
		l.TextStrokeTransparency = 0
		l.TextStrokeColor3 = UI.TextStroke
		l.TextTransparency = 1
		l.TextStrokeTransparency = 1
		local tc = Instance.new("UITextSizeConstraint")
		tc.MaxTextSize = max
		tc.Parent = l
		l.Parent = card
		return l
	end
	local title = line(Content.Intro.Title, 0, 0.32, C.Gold, UI.Font, 96)
	local lines = {}
	for i, t in Content.Intro.Lines do
		lines[i] = line(t, 0.34 + (i - 1) * 0.16, 0.14, C.Flash, UI.Font, 40)
	end
	local skip = line(Content.Intro.Skip, 0.88, 0.1, C.TextDim, UI.FontBody, 22)
	-- the camera glides from the hero shot back to the player
	local cam = workspace.CurrentCamera
	local hero = heroCF()
	local closed = false
	local camConn: RBXScriptConnection? = nil
	local t0 = os.clock()
	if cam and hero then
		cam.CameraType = Enum.CameraType.Scriptable
		cam.CFrame = hero
		camConn = RunService.RenderStepped:Connect(function()
			local u = math.clamp((os.clock() - t0) / LENGTH, 0, 1)
			cam.CFrame = hero * CFrame.new(0, 0, -u * 20) * CFrame.Angles(0, math.rad(u * 6), 0)
		end)
	end
	local function close()
		if closed then
			return
		end
		closed = true
		if camConn then
			camConn:Disconnect()
		end
		if cam then
			cam.CameraType = Enum.CameraType.Custom
		end
		Ctx.send("GuideSeen", "intro")
		local tw = TweenService:Create(dim, TweenInfo.new(0.3), { BackgroundTransparency = 1 })
		for _, l in card:GetChildren() do
			if l:IsA("TextLabel") then
				TweenService:Create(l, TweenInfo.new(0.25), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
			end
		end
		tw.Completed:Once(function()
			g:Destroy()
		end)
		tw:Play()
		Audio.play("Whoosh", 1.1, 0.4)
	end
	dim.Activated:Connect(close)
	local keyConn: RBXScriptConnection
	keyConn = UserInputService.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Keyboard or string.find(input.UserInputType.Name, "Gamepad") then
			keyConn:Disconnect()
			close()
		end
	end)
	local function show(l: TextLabel, delay: number)
		task.delay(delay, function()
			if closed then
				return
			end
			TweenService:Create(l, TweenInfo.new(0.25), { TextTransparency = 0, TextStrokeTransparency = 0 }):Play()
			local sc = Instance.new("UIScale")
			sc.Scale = 1.3
			sc.Parent = l
			TweenService:Create(sc, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Scale = 1 }):Play()
			Audio.play("Plink", FallMath.plinkPitch(math.floor(delay / 0.6) + 3), 0.5)
		end)
	end
	show(title, 0.1)
	for i, l in lines do
		show(l, 0.7 + (i - 1) * 0.6)
	end
	show(skip, 2.6)
	task.delay(LENGTH, function()
		if keyConn.Connected then
			keyConn:Disconnect()
		end
		close()
	end)
end

local function decide()
	if decided then
		return
	end
	local s = Ctx.state
	if type(s) ~= "table" then
		return
	end
	decided = true
	local drops = type(s.stats) == "table" and tonumber(s.stats.drops) or 0
	if s.guide == "grab" and (drops or 0) == 0 then
		showCard()
	else
		Feedback.toast(FallMath.fill(Content.Intro.WelcomeBack, LocalPlayer.DisplayName), "gold", 3)
	end
end

function Tutorial.Start()
	Ctx.on("State", decide)
	decide()
end

return Tutorial
