--!strict
--[[
	UI/Guide: the first minute and the just-in-time hints (gdd §15, contract §5.10).
	  Intro   GameEvent "intro" { lines, letter }: the COO & CARRY title pops, then Postmaster Gus's 3 lines, one every
	          4 s (<= 15 s), on a Paper card in the Status spot (never over the flight buttons). "Tap to skip" sends
	          IntroDone. The intro letter's envelope pops into the tube ("To: Granny Pip, clock tower window").
	          "introRing" { i, of }: a cyan ring burst + speed lines at that ring (Layout.Intro.rings).
	          "introEnd": the card goes.
	  Hints   GameEvent "hint" { id } (server-decided, each once): Content.Hints[id] (keyboard players get the
	          *Keyboard variant for Flap and Dash), on a Gus card in the same spot; it STAYS until tapped (or 9 s), then
	          HintSeen(id) so it never comes back. While perched (that spot holds the Perch panel) it's a long toast.
	Guide.Start(gui, bind)   Guide.hint(id)   Guide.intro(d)
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Ctx = require(script.Parent.Ctx)
local Style = require(script.Parent.Style)
local MailMath = require(script.Parent.MailMath)

local Guide = {}

local Theme = Ctx.Theme
local Content = Ctx.Content
local UI = Theme.UI
local C = Theme.Colors

local function remote(name: string): RemoteEvent?
	local r = ReplicatedStorage:FindFirstChild("Remotes")
	local e = r and r:FindFirstChild(name)
	return if e and e:IsA("RemoteEvent") then e else nil
end

local function feedback(): any
	local ok, F = pcall(function()
		return require(Ctx.Lib.Kit.UI.Feedback) :: any
	end)
	return if ok and F and F.screen then F else nil
end

local card: Frame? = nil
local cardText: TextLabel? = nil
local skipBtn: TextButton? = nil
local token = 0
local onTap: (() -> ())? = nil

local function show(text: string, skip: boolean, seconds: number?, tapped: (() -> ())?)
	local c, l, s = card, cardText, skipBtn
	if not (c and l and s) then
		return
	end
	token += 1
	local my = token
	l.Text = text
	s.Visible = skip
	onTap = tapped
	c.Visible = true
	Style.pop(c, 1.12)
	if seconds then
		task.delay(seconds, function()
			if token == my and c.Visible then
				c.Visible = false
				local fn = onTap
				onTap = nil
				if fn then
					fn()
				end
			end
		end)
	end
end

local function hide()
	token += 1
	if card then
		(card :: Frame).Visible = false
	end
end

local introRunning = false

function Guide.intro(d: any)
	introRunning = true
	local lines = if type(d) == "table" and type(d.lines) == "table" then d.lines else Content.Intro.Lines
	local F = feedback()
	if F then
		pcall(F.banner, Content.Intro.Title, C.PostBlue, 2.2)
	end
	task.spawn(function()
		task.wait(1.2)
		for _, line in lines do
			if not introRunning then
				return
			end
			show(tostring(line), true, nil, nil)
			task.wait(4)
		end
		if introRunning then
			local F2 = feedback()
			if F2 then
				pcall(F2.toast, Content.Intro.FirstLetter, "info", 4)
			end
			hide()
		end
	end)
end

local function ack(id: string)
	local r = remote("HintSeen")
	if r then
		r:FireServer(id)
	end
end

function Guide.hint(id: string)
	if type(id) ~= "string" or Content.Hints[id] == nil then
		return
	end
	local keyboard = UserInputService.KeyboardEnabled and not UserInputService.TouchEnabled
	local key = MailMath.hint(id, keyboard)
	local text = Content.Hints[key] or Content.Hints[id]
	local perched = Ctx.str("PerchAt") ~= ""
	if perched or introRunning then
		local F = feedback()
		if F then
			pcall(F.toast, text, "gold", 5)
		end
		ack(id)
		return
	end
	show(text, false, 9, function()
		ack(id)
	end)
end

function Guide.Start(gui: ScreenGui, bind: (GuiObject, string) -> ())
	local c = Style.panel(gui, "Guide", { color = UI.LetterCard.Paper })
	c.Visible = false
	c.ZIndex = 15
	bind(c, "Status")
	-- Gus's PostBlue cap stripe on the left: who is talking
	local cap = Instance.new("Frame")
	cap.Name = "Gus"
	cap.BackgroundColor3 = C.PostBlue
	cap.Size = UDim2.new(0, 10, 1, 0)
	cap.ZIndex = 16
	Style.round(cap, 0.5)
	cap.Parent = c
	local l = Style.text(c, "Text", "", { z = 16, max = 24, size = UDim2.new(1, -24, 1, -8), pos = UDim2.fromOffset(18, 4) })
	l.TextWrapped = true
	cardText = l
	local tap = Instance.new("TextButton")
	tap.Name = "Tap"
	tap.BackgroundTransparency = 1
	tap.Text = ""
	tap.Size = UDim2.fromScale(1, 1)
	tap.ZIndex = 17
	tap.Parent = c
	tap.Activated:Connect(function()
		if introRunning then
			return -- the intro lines move on by themselves; SKIP ends them
		end
		hide()
		local fn = onTap
		onTap = nil
		if fn then
			fn()
		end
	end)
	local skip = Instance.new("TextButton")
	skip.Name = "Skip"
	skip.AnchorPoint = Vector2.new(1, 1)
	skip.Position = UDim2.new(1, -4, 1, -4)
	skip.Size = UDim2.new(0.34, 0, 0, UI.MinTouch)
	skip.BackgroundColor3 = C.White
	skip.Font = UI.FontBody
	skip.Text = Content.Intro.Skip
	skip.TextScaled = true
	skip.TextColor3 = C.Ink
	skip.ZIndex = 18
	skip.Visible = false
	Style.round(skip, 0.3)
	Style.stroke(skip, C.Ink, 2)
	skip.Parent = c
	skip.Activated:Connect(function()
		introRunning = false
		hide()
		local r = remote("IntroDone")
		if r then
			r:FireServer()
		end
	end)
	card, skipBtn = c, skip
	-- the Perch panel owns this spot while perched: a hint still showing becomes acknowledged and goes
	task.spawn(function()
		while true do
			task.wait(0.3)
			if c.Visible and not introRunning and Ctx.str("PerchAt") ~= "" then
				hide()
				local fn = onTap
				onTap = nil
				if fn then
					fn()
				end
			end
		end
	end)

	Ctx.on("intro", Guide.intro)
	Ctx.on("introEnd", function()
		introRunning = false
		hide()
	end)
	Ctx.on("hint", function(d: any)
		Guide.hint(d.id)
	end)
	Ctx.on("introRing", function(d: any)
		local L = Ctx.layout()
		local rings = L and L.Intro and L.Intro.rings
		local cf = rings and rings[tonumber(d.i) or 0]
		local okFx, Fx = pcall(function()
			return require(script.Parent.Parent.View.Fx) :: any
		end)
		if okFx and Fx then
			if typeof(cf) == "CFrame" then
				pcall(Fx.ring, cf.Position, Theme.World.IntroRing.Color, (Theme.World.IntroRing.Diameter or 24) * 0.6, cf.LookVector)
			end
			pcall(Fx.speedLines, Theme.World.IntroRing.Color, 12)
		end
	end)
	Ctx.on("delivered", function()
		if introRunning then
			introRunning = false
			hide()
		end
	end)
end

return Guide
