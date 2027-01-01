--!strict
--[[
	Hud: the small always-on HUD (HudSlots) and the win card (ui-engineer). Words from Content, look from Theme.
	  Log tag (tries as a joke tally), the level's luggage tag, a round brass Reset button, a sound on / off button,
	  the first-minute hint chip, and the win card (Served!, pulls used, Once more).

	Hud.new(gui, slots, handlers): Hud     handlers = { onReset: () -> (), onSound: (muted: boolean) -> (),
	                                                    onAgain: () -> () }
	hud:SetLog(tries)
	hud:Hint(text?, seconds?)              nil hides the chip
	hud:ShowWin(pulls, button?) / hud:HideWin()   hud.winOpen; button = the card button's words (default Once more)
	hud:SetLevel(n)                        the luggage tag's text; hud.levelButton: TextButton (opens the picker)
	hud:SetMuted(on)
]]

local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Theme: any = require(Shared:WaitForChild("Theme"))
local Content: any = require(Shared:WaitForChild("Content"))
local HudLayout = require(ReplicatedStorage:WaitForChild("Lib"):WaitForChild("Kit"):WaitForChild("UI"):WaitForChild("HudLayout"))

local Hud = {}
Hud.__index = Hud

local C = Theme.Colors or {}
local PAPER: Color3 = C.Paper or Color3.fromRGB(244, 234, 212)
local INK: Color3 = C.Ink or Color3.fromRGB(28, 26, 32)
local BRASS: Color3 = C.Brass or Color3.fromRGB(190, 140, 64)
local NAVY: Color3 = C.Navy or Color3.fromRGB(40, 52, 78)
local CAKE: Color3 = C.CakePink or Color3.fromRGB(240, 170, 180)
local CHERRY: Color3 = C.Cherry or Color3.fromRGB(190, 40, 50)
local UI = Theme.UI or {}
local F_TITLE: Enum.Font = UI.Font or Enum.Font.PermanentMarker
local F_BODY: Enum.Font = UI.FontBody or Enum.Font.PatrickHand
local F_LABEL: Enum.Font = UI.FontLabel or Enum.Font.SpecialElite

export type Hud = typeof(setmetatable({} :: {
	gui: ScreenGui,
	logText: TextLabel,
	tally: Frame,
	hint: Frame,
	hintText: TextLabel,
	hintToken: number,
	soundBars: { Frame },
	soundX: { Frame },
	win: Frame,
	winScale: UIScale,
	winPulls: TextLabel,
	winOpen: boolean,
	winButton: TextLabel,
	levelText: TextLabel,
	levelButton: TextButton,
}, Hud))

local function corner(p: GuiObject, r: UDim)
	local c = Instance.new("UICorner")
	c.CornerRadius = r
	c.Parent = p
end

local function stroke(p: GuiObject, thick: number?)
	local s = Instance.new("UIStroke")
	s.Color = INK
	s.Thickness = thick or UI.Stroke or 2
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = p
end

local function label(parent: Instance, font: Enum.Font, text: string, maxSize: number): TextLabel
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Font = font
	t.Text = text
	t.TextColor3 = INK
	t.TextScaled = true
	t.TextWrapped = true
	t.Size = UDim2.fromScale(1, 1)
	t.Parent = parent
	local c = Instance.new("UITextSizeConstraint")
	c.MaxTextSize = maxSize
	c.Parent = t
	return t
end

-- a press pop on every button (juice)
local function pop(b: GuiButton)
	local sc = Instance.new("UIScale")
	sc.Parent = b
	b.MouseButton1Down:Connect(function()
		TweenService:Create(sc, TweenInfo.new(0.06), { Scale = 0.9 }):Play()
	end)
	local function up()
		TweenService:Create(sc, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	end
	b.MouseButton1Up:Connect(up)
	b.MouseLeave:Connect(up)
end

local function roundButton(gui: Instance, name: string): TextButton
	local b = Instance.new("TextButton")
	b.Name = name
	b.Text = ""
	b.AutoButtonColor = true
	b.BackgroundColor3 = BRASS
	b.Parent = gui
	corner(b, UDim.new(1, 0))
	stroke(b)
	pop(b)
	return b
end

function Hud.new(gui: ScreenGui, slots: { any }, handlers: { [string]: any }): Hud
	-- the logbook tag: "Log 3" and tally marks
	local log = Instance.new("Frame")
	log.Name = "Log"
	log.BackgroundColor3 = PAPER
	log.Rotation = -2
	log.Parent = gui
	corner(log, UDim.new(0, UI.Radius or 10))
	stroke(log)
	HudLayout.bind(log, "Log", slots)
	local lt = label(log, F_LABEL, "", 26)
	lt.Name = "Text"
	lt.Size = UDim2.new(0.5, -6, 1, -8)
	lt.Position = UDim2.fromOffset(8, 4)
	lt.TextXAlignment = Enum.TextXAlignment.Left
	local tally = Instance.new("Frame")
	tally.Name = "Tally"
	tally.BackgroundTransparency = 1
	tally.Position = UDim2.new(0.5, 0, 0.2, 0)
	tally.Size = UDim2.new(0.5, -8, 0.6, 0)
	tally.Parent = log
	-- the level's luggage tag (level 1 until the level chain is in)
	local lvl = Instance.new("Frame")
	lvl.Name = "Level"
	lvl.BackgroundColor3 = PAPER
	lvl.Rotation = 1.5
	lvl.Parent = gui
	corner(lvl, UDim.new(0, 6))
	stroke(lvl, 1.5)
	HudLayout.bind(lvl, "Level", slots)
	local hole = Instance.new("Frame")
	hole.BackgroundColor3 = NAVY
	hole.AnchorPoint = Vector2.new(0.5, 0.5)
	hole.Position = UDim2.new(0, 12, 0.5, 0)
	hole.Size = UDim2.fromOffset(8, 8)
	hole.Parent = lvl
	corner(hole, UDim.new(1, 0))
	local lvt = label(lvl, F_BODY, "", 22)
	lvt.Position = UDim2.fromOffset(22, 2)
	lvt.Size = UDim2.new(1, -28, 1, -4)
	lvt.TextXAlignment = Enum.TextXAlignment.Left
	local lvb = Instance.new("TextButton")
	lvb.Name = "Open"
	lvb.Text = ""
	lvb.BackgroundTransparency = 1
	lvb.Size = UDim2.fromScale(1, 1)
	lvb.ZIndex = 3
	lvb.Parent = lvl
	-- Reset
	local reset = roundButton(gui, "Reset")
	HudLayout.bind(reset, "Reset", slots)
	local rt = label(reset, F_LABEL, Content.Buttons.Reset, 18)
	rt.Size = UDim2.new(1, -8, 1, -8)
	rt.Position = UDim2.fromOffset(4, 4)
	reset.Activated:Connect(function()
		handlers.onReset()
	end)
	-- sound on / off: a little speaker, bars for on, a cross for off
	local snd = roundButton(gui, "Sound")
	snd.BackgroundColor3 = PAPER
	HudLayout.bind(snd, "Sound", slots)
	local function bit(x: number, y: number, w: number, h: number, rot: number?): Frame
		local f = Instance.new("Frame")
		f.BackgroundColor3 = INK
		f.BorderSizePixel = 0
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Position = UDim2.fromScale(x, y)
		f.Size = UDim2.fromScale(w, h)
		f.Rotation = rot or 0
		f.Parent = snd
		return f
	end
	bit(0.3, 0.5, 0.12, 0.2)
	bit(0.41, 0.5, 0.1, 0.38)
	local bars = { bit(0.58, 0.5, 0.06, 0.18), bit(0.69, 0.5, 0.06, 0.32) }
	local cross = { bit(0.66, 0.5, 0.05, 0.3, 45), bit(0.66, 0.5, 0.05, 0.3, -45) }
	for _, c in cross do
		c.BackgroundColor3 = CHERRY
		c.Visible = false
	end
	-- the hint chip
	local hint = Instance.new("Frame")
	hint.Name = "Hint"
	hint.BackgroundColor3 = PAPER
	hint.BackgroundTransparency = 0.05
	hint.Visible = false
	hint.Parent = gui
	corner(hint, UDim.new(1, 0))
	stroke(hint, 1.5)
	HudLayout.bind(hint, "Hint", slots)
	local ht = label(hint, F_BODY, "", 28)
	ht.Size = UDim2.new(1, -24, 1, -6)
	ht.Position = UDim2.fromOffset(12, 3)
	-- the win card (a modal: the level is over)
	local win = Instance.new("Frame")
	win.Name = "WinCard"
	win.AnchorPoint = Vector2.new(0.5, 0.5)
	win.Position = UDim2.fromScale(0.5, 0.46)
	win.Size = UDim2.fromScale(0.36, 0.46)
	win.BackgroundColor3 = PAPER
	win.Rotation = 1
	win.Visible = false
	win.ZIndex = 10
	win.Parent = gui
	corner(win, UDim.new(0, UI.Radius or 10))
	stroke(win, 3)
	local wsc = Instance.new("UIScale")
	wsc.Parent = win
	local arc = Instance.new("UIAspectRatioConstraint")
	arc.AspectRatio = 1.25
	arc.Parent = win
	local sizeC = Instance.new("UISizeConstraint")
	sizeC.MinSize = Vector2.new(260, 208)
	sizeC.MaxSize = Vector2.new(520, 416)
	sizeC.Parent = win
	local title = label(win, F_TITLE, Content.Results.Win, 72)
	title.Position = UDim2.fromScale(0.05, 0.06)
	title.Size = UDim2.fromScale(0.9, 0.34)
	title.TextColor3 = NAVY
	title.ZIndex = 11
	local pulls = label(win, F_LABEL, "", 30)
	pulls.Position = UDim2.fromScale(0.1, 0.42)
	pulls.Size = UDim2.fromScale(0.8, 0.16)
	pulls.ZIndex = 11
	local again = Instance.new("TextButton")
	again.Name = "Again"
	again.Text = ""
	again.BackgroundColor3 = BRASS
	again.AnchorPoint = Vector2.new(0.5, 0)
	again.Position = UDim2.fromScale(0.5, 0.66)
	again.Size = UDim2.fromScale(0.62, 0.22)
	again.ZIndex = 11
	again.Parent = win
	corner(again, UDim.new(0, UI.Radius or 10))
	stroke(again)
	pop(again)
	local sizeB = Instance.new("UISizeConstraint")
	sizeB.MinSize = Vector2.new(140, 48)
	sizeB.Parent = again
	local at = label(again, F_TITLE, Content.Buttons.Again, 34)
	at.Size = UDim2.new(1, -12, 1, -8)
	at.Position = UDim2.fromOffset(6, 4)
	at.ZIndex = 12
	again.Activated:Connect(function()
		handlers.onAgain()
	end)
	local self = setmetatable({
		gui = gui,
		logText = lt,
		tally = tally,
		hint = hint,
		hintText = ht,
		hintToken = 0,
		soundBars = bars,
		soundX = cross,
		win = win,
		winScale = wsc,
		winPulls = pulls,
		winOpen = false,
		winButton = at,
		levelText = lvt,
		levelButton = lvb,
	}, Hud)
	snd.Activated:Connect(function()
		local muted = not cross[1].Visible
		self:SetMuted(muted)
		handlers.onSound(muted)
	end)
	self:SetLog(1)
	self:SetLevel(1)
	return self
end

function Hud.SetMuted(self: Hud, on: boolean)
	for _, b in self.soundBars do
		b.Visible = not on
	end
	for _, c in self.soundX do
		c.Visible = on
	end
end

-- "Log 3" and up to ten tally marks (gates of five)
function Hud.SetLog(self: Hud, tries: number)
	self.logText.Text = string.format(Content.Hud.Log, tries)
	self.tally:ClearAllChildren()
	local n = math.min(tries, 10)
	for i = 1, n do
		local group = (i - 1) // 5
		local k = (i - 1) % 5
		local f = Instance.new("Frame")
		f.BackgroundColor3 = INK
		f.BorderSizePixel = 0
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		if k < 4 then
			f.Position = UDim2.new(group * 0.5 + 0.06 + k * 0.09, 0, 0.5, 0)
			f.Size = UDim2.new(0, 2, 0.9, 0)
			f.Rotation = (i * 37 % 7) - 3
		else
			f.Position = UDim2.new(group * 0.5 + 0.195, 0, 0.5, 0)
			f.Size = UDim2.new(0, 2, 1.15, 0)
			f.Rotation = 62
		end
		f.Parent = self.tally
	end
	-- a tiny pop on each new mark
	local sc = self.tally:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
	sc.Parent = self.tally
	sc.Scale = 1.3
	TweenService:Create(sc, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end

function Hud.Hint(self: Hud, text: string?, seconds: number?)
	self.hintToken += 1
	local token = self.hintToken
	if not text then
		self.hint.Visible = false
		return
	end
	self.hintText.Text = text
	self.hint.Visible = true
	if seconds then
		task.delay(seconds, function()
			if self.hintToken == token then
				self.hint.Visible = false
			end
		end)
	end
end

function Hud.SetLevel(self: Hud, n: number)
	local level = Content.Levels[n] or Content.Levels[1]
	self.levelText.Text = string.format(Content.Hud.LevelTag, n, level.Name)
end

function Hud.ShowWin(self: Hud, pulls: number, button: string?)
	self.winButton.Text = button or Content.Buttons.Again
	self.winPulls.Text = string.format(Content.Hud.Pulls, pulls)
	self.win.Visible = true
	self.winOpen = true
	self.winScale.Scale = 0.4
	TweenService:Create(self.winScale, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	-- paper confetti in cake colours
	local rng = Random.new()
	for i = 1, 22 do
		local c = Instance.new("Frame")
		c.BorderSizePixel = 0
		c.BackgroundColor3 = if i % 3 == 0 then CHERRY elseif i % 3 == 1 then CAKE else BRASS
		c.Size = UDim2.fromOffset(rng:NextInteger(6, 11), rng:NextInteger(9, 15))
		c.AnchorPoint = Vector2.new(0.5, 0.5)
		c.Position = UDim2.fromScale(0.5 + rng:NextNumber(-0.08, 0.08), 0.42)
		c.Rotation = rng:NextNumber(0, 360)
		c.ZIndex = 9
		c.Parent = self.gui
		local tw = TweenService:Create(c, TweenInfo.new(rng:NextNumber(1.2, 2), Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Position = UDim2.fromScale(0.5 + rng:NextNumber(-0.4, 0.4), 1.1),
			Rotation = c.Rotation + rng:NextNumber(-540, 540),
		})
		tw:Play()
		tw.Completed:Once(function()
			c:Destroy()
		end)
	end
end

function Hud.HideWin(self: Hud)
	self.win.Visible = false
	self.winOpen = false
end

return Hud
