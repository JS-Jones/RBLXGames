--!strict
--[[
	Flow: the prologue's onboarding and the climb's helpers (ui-engineer; gdd 5 and 12 "First 60 seconds").
	- The intro card: the title and three lines, one at a time (FlowMath.introLine, 12 s, under the 15 s cap); a click
	  or tap skips it. Input is held while it shows (the chair is pinned anyway).
	- Just-in-time hints in the Try chip (FlowMath.hint): aim, drag, HOLD, hook, fling. Each is sent as HintSeen the
	  first time it shows and never comes back in a later session; event hints (a first skid: "Shiny slips. Matte
	  grips.", a first creak) come through Flow.eventHint.
	- The roots-out moment (the sim's own RootsOut event): ROOTS OUT!, the sugar-rush wiggle, a soil burst, Spud's
	  grin.
	- WIGGLE: shown in the climb when FlowMath.stuck says so; the server decides (Wiggle remote, then Restart). With
	  no server it places the chair on the rest below (never higher) itself.

	Flow.Start(app) / Flow.intro(app) / Flow.introActive(): boolean / Flow.update(app, dt)
	Flow.eventHint(app, key)      a once-only hint from a sim event
	Flow.rootsOut(app)
	Flow.wiggle(app)              the button's action (tests call it)
	Flow.wiggleVisible(): boolean WIGGLE is on screen (Pad)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local UiKit = require(script.Parent.UiKit)
local Hud = require(script.Parent.Hud)
local Fx = require(script.Parent.Fx)
local Cam = require(script.Parent.Cam)
local Net = require(script.Parent.Net)
local Sound = require(script.Parent.Sound)
local FlowMath = require(script.Parent.FlowMath)
local Input = require(script.Parent.Input)

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Theme: any = require(Shared:WaitForChild("Theme"))
local Content: any = require(Shared:WaitForChild("Content"))
local Fork = Shared:WaitForChild("Fork")
local Sim: any = require(Fork:WaitForChild("Sim"))
local Course: any = require(Fork:WaitForChild("Course"))

local Flow = {}

local card: Frame? = nil
local lineLabel: TextLabel? = nil
local introT = -1
local wiggleBtn: TextButton? = nil
local stuck = FlowMath.stuckNew()
local lastAim = { 0, 0 }
local sentHints: { [string]: boolean } = {}
local eventKey: string? = nil
local eventUntil = 0
local wiggleTipShown = false

local function hintText(key: string): string
	local h = Content.Hints[key]
	if type(h) == "table" then
		return h[Input.device] or h.Keyboard or ""
	end
	return if type(h) == "string" then h else ""
end

local function markSeen(key: string)
	if not sentHints[key] then
		sentHints[key] = true
		Net.fire("HintSeen", key)
	end
end

function Flow.Start(app: any)
	local c = Instance.new("Frame")
	c.Name = "Intro"
	c.Visible = false
	c.BackgroundColor3 = Theme.Colors.Ink
	c.BackgroundTransparency = 0.35
	c.Size = UDim2.fromScale(1, 1)
	c.ZIndex = 9
	c.Parent = app.gui
	UiKit.label(c, Content.Intro.Title, Theme.UI.TextSizes.Big, { Name = "Title", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.32), Size = UDim2.new(0.9, 0, 0, 60), TextColor3 = Theme.Colors.NoteCream, ZIndex = 9 })
	lineLabel = UiKit.label(c, "", Theme.UI.TextSizes.Title, { Name = "Line", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(0.85, 0, 0, 90), TextColor3 = Theme.Colors.White, Font = Theme.Note.Hands.Mum, ZIndex = 9 })
	UiKit.label(c, "", Theme.UI.TextSizes.Small, { Name = "Skip", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -30), Size = UDim2.new(0.6, 0, 0, 24), TextColor3 = Theme.Colors.NoteCream, ZIndex = 9 })
	card = c
	UserInputService.InputBegan:Connect(function(io)
		if introT >= 0 and (io.UserInputType == Enum.UserInputType.MouseButton1 or io.UserInputType == Enum.UserInputType.Touch or io.KeyCode == Enum.KeyCode.ButtonA or io.KeyCode == Enum.KeyCode.ButtonR2) then
			Flow.endIntro(app)
		end
	end)
	wiggleBtn = UiKit.button(app.gui, Content.Controls.Wiggle, function()
		Flow.wiggle(app)
	end, { Name = "Wiggle", Visible = false, TextSize = Theme.UI.TextSizes.Body })
	Hud.bind(wiggleBtn :: TextButton, "Wiggle")
end

function Flow.intro(app: any)
	introT = 0
	app.inputLock = true
	if card then
		card.Visible = true
		local skip = card:FindFirstChild("Skip") :: TextLabel?
		if skip then
			skip.Text = if Input.device == "Touch" then Content.Intro.Skip else Content.Intro.SkipKeyboard
		end
	end
	app.faceFor("Bored", 3)
	Sound.music("Prologue", { fade = 2 })
end

function Flow.wiggleVisible(): boolean
	return wiggleBtn ~= nil and (wiggleBtn :: TextButton).Visible
end

function Flow.introActive(): boolean
	return introT >= 0
end

function Flow.endIntro(app: any)
	if introT < 0 then
		return
	end
	introT = -1
	app.inputLock = false
	app.introDone = true
	local c = card
	if c then
		TweenService:Create(c, TweenInfo.new(0.3), { BackgroundTransparency = 1 }):Play()
		task.delay(0.3, function()
			c.Visible = false
			c.BackgroundTransparency = 0.35
		end)
	end
	app.faceFor("Cake", 1.5)
end

function Flow.eventHint(app: any, key: string)
	if app.hintsSeen[key] or sentHints[key] then
		return
	end
	eventKey, eventUntil = key, app.t + 4
	markSeen(key)
end

function Flow.rootsOut(app: any)
	Sound.play("RootsOut")
	Hud.banner(Content.Prologue.RootsOut, 2.4)
	Hud.toast(Content.Prologue.SugarRush, 2.5)
	local rs = app.rs
	Fx.burst(app.fx, rs.chairX, rs.chairY - 2.4, Theme.Colors.RootBrown, 14, 10, 0.35, { up = 8, life = 0.9 })
	Fx.burst(app.fx, rs.chairX, rs.chairY - 2.4, Theme.Surfaces.grip.Body.soil, 10, 7, 0.28, { up = 6, life = 0.8 })
	Fx.ring(app.fx, rs.chairX, rs.chairY - 2.9, Theme.Colors.RootBrown, 4, 0.6)
	app.creakT, app.creakAmp = 0.7, 0.12 -- the sugar-rush wiggle
	Cam.shake(app.cam, 0.2, 0.25)
	app.faceFor("Cake", 1.6)
end

function Flow.wiggle(app: any)
	FlowMath.stuckReset(stuck)
	if wiggleBtn then
		wiggleBtn.Visible = false
	end
	Input.setCursorFree(false)
	Sound.play("Wiggle")
	if not Net.stub and Net.has("Wiggle") then
		Net.fire("Wiggle") -- the server checks its own record, then sends Restart
		return
	end
	-- local: the rest below, never higher
	local sim = app.loop.sim
	local ok, r = pcall(Course.restBelow, app.course, sim.cx, sim.cy)
	if ok and r then
		local x = math.clamp(sim.cx, r.x0 + 2.5, r.x1 - 2.5)
		local y = math.min(sim.cy, r.y + sim.t.RestHeight)
		Sim.place(sim, x, y, 1, 0)
		Hud.toast(Content.System.Wiggled, 2)
	end
end

function Flow.update(app: any, dt: number)
	-- the intro card
	if introT >= 0 then
		introT += dt
		local i = FlowMath.introLine(introT, Content.Intro.Lines)
		if i == nil then
			Flow.endIntro(app)
		elseif lineLabel and lineLabel.Text ~= Content.Intro.Lines[i] then
			lineLabel.Text = Content.Intro.Lines[i]
		end
	end
	-- hints
	local aimed = math.abs(app.aimX - lastAim[1]) + math.abs(app.aimY - lastAim[2]) > 0.02
	lastAim[1], lastAim[2] = app.aimX, app.aimY
	if aimed and app.introDone then
		app.aimedOnce = true
	end
	local key: string? = nil
	if eventKey and app.t < eventUntil then
		key = eventKey
	elseif app.introDone or not Flow.introActive() then
		key = FlowMath.hint({ phase = app.phase, eaten = app.eaten, sinceEat = app.t - (app.lastEatT or 0), aimed = app.aimedOnce, seen = app.hintsSeen, gen = app.gen })
		if key then
			markSeen(key)
		end
	end
	local tryF = Hud.gui and Hud.gui:FindFirstChild("Try")
	if tryF then
		(tryF :: GuiObject).Visible = key ~= nil
	end
	if key then
		Hud.setTry(hintText(key))
	end
	local ctl = Hud.gui and Hud.gui:FindFirstChild("Controls")
	if ctl then
		(ctl :: GuiObject).Visible = app.phase == "Prologue" or app.phase == "Loading"
	end
	-- WIGGLE
	local sim = app.loop.sim
	FlowMath.stuckSample(stuck, app.t, sim.cx, sim.cy, aimed)
	local show = app.phase == "Climb" and FlowMath.stuck(stuck)
	if wiggleBtn and wiggleBtn.Visible ~= show then
		wiggleBtn.Visible = show
		if show and Input.device == "Keyboard" then
			Input.setCursorFree(true) -- a locked mouse can't click WIGGLE; clicking the world locks it again
		end
		if show and not wiggleTipShown then
			wiggleTipShown = true
			Hud.toast(Content.Controls.WiggleTip, 4)
		end
	end
end

return Flow
