--!strict
--[[
	Onboarding: the intro card and the just-in-time hints (GDD §15; all words in Content.Intro / Content.Hints).
	- Intro (first join, own `welcome { first = true }`; or after 5 s if the server sent nothing): title + 3 lines
	  0.6 s apart, skippable (tap anywhere / Skip), closes itself after 9 s (<= 15 s). A returning player gets
	  "Welcome back, Agent Ann!". The first time you sit in the turret: the turret intro.
	- `youTurret`: "YOU'RE THE TURRET! STOP THEM!" banner.
	- Hints, each once per session: server `hint { id }` and local triggers (Ctx.emit("Hint", id)): gate drop ->
	  FLAP, 2 s later -> DASH; first Reveal; first ability card; first turret Crossing -> how to aim (touch / mouse /
	  pad). Keyboard players get the keyboard wording.
	Onboarding.Start()   Onboarding.hint(id)
]]

local UserInputService = game:GetService("UserInputService")

local Ctx = require(script.Parent.Ctx)
local Style = require(script.Parent.Style)

local Onboarding = {}

type Map = { [string]: any }

local Content = Ctx.Content
local Theme = Ctx.Theme
local UI = Theme.UI
local C = Theme.Colors

local screen: ScreenGui
local shown: { [string]: boolean } = {}
local introShown = false
local turretIntroShown = false
local hintLabel: TextLabel? = nil
local hintToken = 0

local function hintText(id: string): string?
	local H = Content.Hints
	local kb = Ctx.keyboard() and not Ctx.touch()
	if id == "Flap" and kb then
		return H.FlapKeyboard
	elseif id == "Dash" and kb then
		return H.DashKeyboard
	elseif id == "TurretAim" then
		if Ctx.touch() then
			return H.TurretAimTouch
		elseif UserInputService.GamepadEnabled and not UserInputService.MouseEnabled then
			return H.TurretAimPad
		end
		return H.TurretAimMouse
	end
	local t = H[id]
	return if type(t) == "string" then t else nil
end

function Onboarding.hint(id: string)
	if type(id) ~= "string" or shown[id] then
		return
	end
	local text = hintText(id)
	local l = hintLabel
	if not text or not l then
		return
	end
	shown[id] = true
	hintToken += 1
	local tok = hintToken
	l.Text = text
	l.Visible = true
	l.TextTransparency = 0
	l.TextStrokeTransparency = 0
	Style.pop(l, 1.12)
	Ctx.sound("Hint", { volume = 0.4 })
	task.delay(3.2, function()
		if tok == hintToken then
			Style.tween(l, 0.3, { TextTransparency = 1, TextStrokeTransparency = 1 })
			task.delay(0.32, function()
				if tok == hintToken then
					l.Visible = false
				end
			end)
		end
	end)
end

local function intro(turret: boolean)
	local I = Content.Intro
	local title = if turret then I.TurretTitle else I.Title
	local lines = if turret then I.TurretLines else I.Lines
	local root = Instance.new("TextButton")
	root.Name = "Intro"
	root.AutoButtonColor = false
	root.Text = ""
	root.BackgroundColor3 = C.Ink
	root.BackgroundTransparency = 0.4
	root.BorderSizePixel = 0
	root.Size = UDim2.fromScale(1, 1)
	root.ZIndex = 30
	root.Parent = screen
	local card = Style.panel(root, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.46),
		Size = UDim2.fromScale(0.62, 0.56),
		ZIndex = 31,
	})
	local cons = Instance.new("UISizeConstraint")
	cons.MinSize = Vector2.new(300, 200)
	cons.MaxSize = Vector2.new(760, 420)
	cons.Parent = card
	Style.pop(card, 1.06)
	local t = Style.text(card, title, {
		Position = UDim2.fromScale(0.05, 0.05),
		Size = UDim2.fromScale(0.9, 0.22),
		TextColor3 = if turret then UI.TurretSide else UI.Primary,
		ZIndex = 32,
	}, UI.Font, 52)
	t.ZIndex = 32
	local labels: { TextLabel } = {}
	for i, line in lines do
		local l = Style.text(card, line, {
			Position = UDim2.fromScale(0.06, 0.3 + (i - 1) * 0.18),
			Size = UDim2.fromScale(0.88, 0.15),
			TextTransparency = 1,
			TextStrokeTransparency = 1,
			ZIndex = 32,
		}, UI.FontBody, 30)
		l.ZIndex = 32
		table.insert(labels, l)
	end
	local skip = Style.text(card, Content.Intro.Skip, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 0.97),
		Size = UDim2.fromScale(0.5, 0.09),
		TextColor3 = UI.TextDim,
		ZIndex = 32,
	}, UI.FontBody, 20)
	skip.ZIndex = 32
	local closed = false
	local function close()
		if closed then
			return
		end
		closed = true
		Style.tween(root, 0.25, { BackgroundTransparency = 1 })
		Style.tween(card, 0.25, { Position = UDim2.fromScale(0.5, -0.4) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		task.delay(0.3, function()
			root:Destroy()
		end)
	end
	root.Activated:Connect(close)
	for i, l in labels do
		task.delay(0.4 + (i - 1) * 0.6, function()
			if closed then
				return
			end
			Style.tween(l, 0.25, { TextTransparency = 0, TextStrokeTransparency = 0 })
			Style.pop(l, 1.1)
			Ctx.sound("Hint", { volume = 0.35, pitch = 1 + i * 0.06 })
		end)
	end
	task.delay(9, close)
end

function Onboarding.Start()
	screen = Style.screen("DSPOnboarding", 14, true)
	hintLabel = Style.text(screen, "", {
		Name = "Hint",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.64),
		Size = UDim2.fromScale(0.6, 0.06),
		TextColor3 = C.White,
		Visible = false,
		ZIndex = 5,
	}, UI.Font, 40)

	Ctx.on("Hint", function(id: string)
		Onboarding.hint(id)
	end)
	Ctx.on("GE:hint", function(d: Map)
		if type(d.id) == "string" then
			Onboarding.hint(d.id)
		end
	end)
	Ctx.on("GE:welcome", function(d: Map)
		if introShown then
			return
		end
		introShown = true
		if d.first == true then
			intro(Ctx.isTurret())
		else
			local fx = Ctx.kit.fx
			if fx then
				pcall(fx.toast, string.format(Content.Intro.WelcomeBack, Ctx.Format.name(Ctx.player.DisplayName, 12)), "gold", 3)
			end
		end
	end)
	task.delay(5, function()
		if not introShown then
			introShown = true
			intro(Ctx.isTurret())
		end
	end)
	Ctx.on("GE:youTurret", function()
		local fx = Ctx.kit.fx
		if fx then
			pcall(fx.banner, Content.Announce.YoureTurret, UI.TurretSide, 2.2)
		end
		Ctx.sound("YouTurret", { volume = 0.7 })
	end)

	-- local triggers
	Ctx.on("GateDrop", function()
		Onboarding.hint("Flap")
		task.delay(2.2, function()
			if Ctx.state() == "fly" then
				Onboarding.hint("Dash")
			end
		end)
	end)
	workspace:GetAttributeChangedSignal("MatchPhase"):Connect(function()
		local phase = Ctx.phase()
		if Ctx.isTurret() then
			if not turretIntroShown and phase == "Draft" then
				turretIntroShown = true
				intro(true)
			elseif phase == "Crossing" then
				Onboarding.hint("TurretAim")
			end
		elseif phase == "Reveal" and Ctx.state() ~= "spectate" then
			task.delay(1.2, function()
				Onboarding.hint("Reveal")
			end)
		end
	end)
	local function abilityCheck()
		if (tonumber(Ctx.attr("PoopMax")) or 0) > 0 or (tonumber(Ctx.attr("InvisSecs")) or 0) > 0 then
			Onboarding.hint("Ability")
		end
	end
	Ctx.player:GetAttributeChangedSignal("PoopMax"):Connect(abilityCheck)
	Ctx.player:GetAttributeChangedSignal("InvisSecs"):Connect(abilityCheck)
end

return Onboarding
