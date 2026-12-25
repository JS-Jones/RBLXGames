--!strict
--[[
	UI/Guide: the first minute and the just-in-time hints (gdd §15, contract §5.10).
	  Intro   GameEvent "intro" { lines, letter }: the COO & CARRY title pops, then Postmaster Gus's 3 lines, one every
	          4 s (<= 15 s), on a Paper card in the Status spot (never over the flight buttons). "Tap to skip" sends
	          IntroDone (the button has its own third of the card, so it never covers the line). "introRing" { i, of }:
	          a cyan ring burst + speed lines at that ring (Layout.Intro.rings). "introEnd" / the first delivery: the card goes.
	  Tips    the CONTROL hints sit where you press, not in a toast: on touch a white pill with a pointer right above
	          the FLAP / DASH button, on keyboard / gamepad a key tip low in the middle of the screen.
	            Flap  (the server's "Flap" hint, at the basket) until you have held FLAP for a moment, then "LET GO TO GLIDE"
	            Dive  (client-decided, decision 38) after 3 s in the high sky without diving: "HOLD DASH / SHIFT / X TO
	                  DIVE" until your first dive (then HintSeen("Dive")); the first long tuck adds "LET GO TO SWOOP!"
	  Hints   GameEvent "hint" { id } (server-decided, each once) or a local one (UI/Hud: "Full"): Content.Hints[id] on
	          a Gus card in the Status spot. ONE at a time from a queue, 6 s each (or a tap), never during a hawk dive or
	          a snatch glint, never over Gus's intro lines (a hint that repeats an intro line is just acknowledged).
	          Then HintSeen(id) so it never comes back. While perched (that spot holds the Perch panel) it's a toast.
	Guide.Start(gui, bind)   Guide.hint(id)   Guide.intro(d)   Guide.tip(kind?)   Guide.queued(): number   Guide.seen(id): boolean (tests)
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Ctx = require(script.Parent.Ctx)
local Style = require(script.Parent.Style)
local MailMath = require(script.Parent.MailMath)

local Players = Ctx.Players

local Guide = {}

local Theme = Ctx.Theme
local Content = Ctx.Content
local UI = Theme.UI
local C = Theme.Colors

local HINT_SECS = 6
-- hints the intro already says (Gus: "Fly through the rings to Crumbsby."): acknowledged, not shown twice
local INTRO_SAYS = { Rings = true }
-- hints the server still sends but nothing on screen explains any more (decision 49: the ON THE WAY + chip is
-- gone): acknowledged silently, never shown
local SILENT = { OnTheWay = true }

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

local function threat(): boolean
	local ok, v = pcall(function()
		local TV = require(script.Parent.Parent.View.TelegraphView) :: any
		return TV.threat()
	end)
	return ok and v == true
end

-- "Touch" | "Keyboard" | "Gamepad" (Input's last device; a phone that hasn't been touched yet is still Touch)
local function device(): string
	local d = Ctx.ctl("Input", "lastDevice")
	if d == "Keyboard" and UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
		return "Touch"
	end
	if type(d) == "string" then
		return d
	end
	return if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then "Touch" else "Keyboard"
end

local seen: { [string]: boolean } = {}
local function ack(id: string)
	seen[id] = true
	local r = remote("HintSeen")
	if r then
		r:FireServer(id)
	end
end

---------------------------------------------------------------- the Gus card (intro lines + hints)
local card: Frame? = nil
local cardText: TextLabel? = nil
local skipBtn: TextButton? = nil
local token = 0
local onDone: (() -> ())? = nil
local introRunning = false
local introTaps = 0 -- a tap on the card moves the intro on to its next line (QA Q9)
local queue: { string } = {}

local function finish()
	local fn = onDone
	onDone = nil
	if fn then
		fn()
	end
end

local function show(text: string, skip: boolean, seconds: number?, done: (() -> ())?)
	local c, l, s = card, cardText, skipBtn
	if not (c and l and s) then
		return
	end
	finish() -- a card replaced early still counts as seen
	token += 1
	local my = token
	l.Text = text
	-- the skip button owns the right third: the line never runs under it
	l.Size = if skip then UDim2.new(0.62, -18, 1, -8) else UDim2.new(1, -24, 1, -8)
	s.Visible = skip
	onDone = done
	c.Visible = true
	Style.pop(c, 1.12)
	if seconds then
		task.delay(seconds, function()
			if token == my and c.Visible then
				c.Visible = false
				finish()
			end
		end)
	end
end

local function hide()
	token += 1
	if card then
		(card :: Frame).Visible = false
	end
	finish()
end

function Guide.queued(): number
	return #queue
end

-- a hint id that was shown (or acknowledged) this session, or is waiting in the queue
function Guide.seen(id: string): boolean
	return seen[id] == true or table.find(queue, id) ~= nil
end

local function textFor(id: string): string
	local key = MailMath.hint(id, device() == "Keyboard")
	return Content.Hints[key] or Content.Hints[id] or ""
end

-- the next queued hint, when the card is free and nothing dangerous is happening
local function pump()
	local c = card
	if #queue == 0 or not c or c.Visible or introRunning or threat() then
		return
	end
	local id = table.remove(queue, 1) :: string
	seen[id] = true
	if Ctx.str("PerchAt") ~= "" then
		local F = feedback()
		if F then
			pcall(F.toast, textFor(id), "gold", 5)
		end
		ack(id)
		return
	end
	show(textFor(id), false, HINT_SECS, function()
		ack(id)
	end)
end

---------------------------------------------------------------- control tips (where you press)
local tipFrame: Frame? = nil
local tipText: TextLabel? = nil
local tipKind = ""
local tipUntil = 0
local hudGui: ScreenGui? = nil

local function buildTip(): (Frame, TextLabel)
	local f = Instance.new("Frame")
	f.Name = "CooTip"
	f.BackgroundColor3 = C.White
	f.Size = UDim2.fromOffset(230, 40)
	f.ZIndex = 20
	f.Visible = false
	Style.round(f, 0.5)
	Style.stroke(f, C.Ink, 3)
	local ptr = Instance.new("Frame")
	ptr.Name = "Pointer"
	ptr.BackgroundColor3 = C.White
	ptr.AnchorPoint = Vector2.new(0.5, 0.5)
	ptr.Size = UDim2.fromOffset(14, 14)
	ptr.Rotation = 45
	ptr.ZIndex = 19
	Style.stroke(ptr, C.Ink, 3)
	ptr.Parent = f
	local l = Style.text(f, "Text", "", { z = 21, max = 20, size = UDim2.new(1, -20, 1, -8), pos = UDim2.fromOffset(10, 4) })
	l.TextColor3 = C.Ink
	f.Parent = hudGui
	return f, l
end

local TIP_TEXT: { [string]: { [string]: string } } = {
	Flap = { Touch = "Flap", Keyboard = "FlapKeyboard", Gamepad = "Flap" },
	Glide = { Touch = "Glide", Keyboard = "Glide", Gamepad = "Glide" },
	Dive = { Touch = "Dive", Keyboard = "DiveKeyboard", Gamepad = "DivePad" },
	DiveRelease = { Touch = "DiveRelease", Keyboard = "DiveRelease", Gamepad = "DiveRelease" },
}
local TIP_BUTTON = { Flap = "FlapBtn", Glide = "FlapBtn", Dive = "DashBtn", DiveRelease = "DashBtn" }

-- Guide.tip("Flap" | "Glide" | "Dive" | "DiveRelease", seconds?) shows a control tip; Guide.tip() hides it
function Guide.tip(kind: string?, seconds: number?)
	local f, l = tipFrame, tipText
	if not (f and l) then
		if not hudGui then
			return
		end
		f, l = buildTip()
		tipFrame, tipText = f, l
	end
	local fr, lb = f :: Frame, l :: TextLabel
	if not kind or not TIP_TEXT[kind] then
		tipKind = ""
		fr.Visible = false
		return
	end
	local dev = device()
	lb.Text = Content.Hints[TIP_TEXT[kind][dev] or kind] or ""
	local ptr = fr:FindFirstChild("Pointer") :: Frame?
	-- touch: above its button (Control/Buttons' ControlButtons gui), the pointer at the button; else low centre
	local pg = Players.LocalPlayer and Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local cb = pg and pg:FindFirstChild("ControlButtons")
	local btn = cb and cb:FindFirstChild(TIP_BUTTON[kind])
	if dev == "Touch" and btn and btn:IsA("GuiObject") and btn.Visible then
		fr.AnchorPoint = Vector2.new(1, 1)
		fr.Position = UDim2.new(1, 0, 0, -30) -- clears the stamina bar over the button row
		fr.Parent = btn
		if ptr then
			ptr.Position = UDim2.new(1, -btn.AbsoluteSize.X / 2, 1, 0)
			ptr.Visible = true
		end
	else
		fr.AnchorPoint = Vector2.new(0.5, 0.5)
		fr.Position = UDim2.fromScale(0.5, 0.74)
		fr.Parent = hudGui
		if ptr then
			ptr.Visible = false
		end
	end
	if tipKind ~= kind then
		Style.pop(fr, 1.15)
	end
	tipKind = kind
	tipUntil = os.clock() + (seconds or 10)
	fr.Visible = true
end

---------------------------------------------------------------- intro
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
			local t0, mark = os.clock(), introTaps
			while introRunning and introTaps == mark and os.clock() - t0 < 4 do
				task.wait(0.1)
			end
		end
		if introRunning then
			local F2 = feedback()
			if F2 then
				pcall(F2.toast, Content.Intro.FirstLetter, "info", 4)
			end
			introRunning = false
			hide()
		end
	end)
end

function Guide.hint(id: string)
	if type(id) ~= "string" or Content.Hints[id] == nil then
		return
	end
	if SILENT[id] then
		ack(id)
		return
	end
	if id == "Flap" then
		-- the very first control: shown at the FLAP button / as a key tip (not a toast over Gus's card)
		Guide.tip("Flap", 12)
		ack(id)
		return
	end
	if introRunning and INTRO_SAYS[id] then
		ack(id)
		return
	end
	if table.find(queue, id) == nil then
		table.insert(queue, id)
	end
	pump()
end

function Guide.Start(gui: ScreenGui, bind: (GuiObject, string) -> ())
	hudGui = gui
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
			introTaps += 1 -- the next line (the lines also move on by themselves; SKIP ends the intro)
			return
		end
		hide()
	end)
	local skip = Instance.new("TextButton")
	skip.Name = "Skip"
	skip.AnchorPoint = Vector2.new(1, 0.5)
	skip.Position = UDim2.new(1, -6, 0.5, 0)
	skip.Size = UDim2.new(0.34, -6, 0, UI.MinTouch)
	skip.BackgroundColor3 = C.White
	skip.Font = UI.FontBody
	skip.Text = if device() == "Keyboard" then Content.Intro.SkipKeyboard or Content.Intro.Skip else Content.Intro.Skip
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

	-- 4 Hz: the queue, the perch rule, the control tips
	local flapHeldFor = 0
	local highFor = 0
	local diveShown = 0
	local dived = false
	local tuckFor = 0
	local swoopShown = false
	local SkyMod: any = false
	task.spawn(function()
		while true do
			task.wait(0.25)
			local ok, err = pcall(function()
				-- the Perch panel owns the Status spot while perched: a hint showing there is done
				if c.Visible and not introRunning and Ctx.str("PerchAt") ~= "" then
					hide()
				end
				-- a hawk dive / glint on you: the hint card makes way (it comes back from the queue)
				if c.Visible and not introRunning and threat() then
					hide()
				end
				pump()
				-- tips
				local danger = threat()
				if tipKind ~= "" and (os.clock() > tipUntil or danger) then
					Guide.tip(nil)
				end
				local flapping = Ctx.ctl("Input", "flapHeld") == true
				if tipKind == "Flap" and flapping then
					flapHeldFor += 0.25
					if flapHeldFor >= 0.75 then
						Guide.tip("Glide", 3)
					end
				end
				-- the Dive: first high-sky time without diving
				if SkyMod == false then
					local okS, m = pcall(function()
						return require(Ctx.Shared:WaitForChild("Sky", 5) :: any)
					end)
					SkyMod = if okS and type(m) == "table" then m else nil
				end
				local ch = Players.LocalPlayer and Players.LocalPlayer.Character
				local root = ch and ch:FindFirstChild("HumanoidRootPart")
				local high = false
				if SkyMod and root and root:IsA("BasePart") then
					local okZ, z = pcall(SkyMod.zone, root.Position)
					high = okZ and z == "high"
				end
				local diving = Ctx.attr("Diving") == true or Ctx.ctl("Pilot", "diving") == true
				if diving then
					if not dived then
						dived = true
						ack("Dive")
					end
					tuckFor += 0.25
					if tuckFor >= 1.2 and not swoopShown then
						swoopShown = true
						Guide.tip("DiveRelease", 2.5)
					end
				else
					tuckFor = 0
					if tipKind == "DiveRelease" then
						Guide.tip(nil)
					end
					if tipKind == "Dive" and dived then
						Guide.tip(nil)
					end
				end
				highFor = if high and not diving then highFor + 0.25 else 0
				if not dived and highFor >= 3 and diveShown < 3 and tipKind == "" and not danger and not introRunning then
					diveShown += 1
					Guide.tip("Dive", 8)
				end
			end)
			if not ok then
				Ctx.warnOnce("Guide", err)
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
