--!strict
--[[
	Hud: the M0 screen (ui-engineer). Small text only: what to try and the controls for the device in use, the
	"not verified" tag, a sensitivity button, the touch HOLD button, a screen flash, and (Studio) the Tune button.
	Every always-on element is a HudLayout slot (HudSlots). All words come from Content.

	Hud.Start(opts): ScreenGui   opts { parent: Instance, input: Input module, studio: boolean, onTune: () -> ()? }
	Hud.setTry(text) / Hud.setControls(text) / Hud.setStatus(text?)   (nil or "" hides the status tag)
	Hud.setHoldVisible(on) / Hud.setHoldPressed(on)
	Hud.flash(color, transparency, time)
	Hud.settingsOpen(): boolean
	Hud.gui: ScreenGui?
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local UiKit = require(script.Parent.UiKit)
local HudSlots = require(script.Parent.HudSlots)
local InputMap = require(script.Parent.InputMap)

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Lib = ReplicatedStorage:WaitForChild("Lib")
local Theme: any = require(Shared:WaitForChild("Theme"))
local Content: any = require(Shared:WaitForChild("Content"))
local HudLayout: any = require(Lib:WaitForChild("Kit"):WaitForChild("UI"):WaitForChild("HudLayout"))

local U = Theme.UI
local Hud = {}

Hud.gui = nil :: ScreenGui?
local tryLabel: TextLabel? = nil
local controlsLabel: TextLabel? = nil
local statusFrame: Frame? = nil
local statusLabel: TextLabel? = nil
local holdBtn: Frame? = nil
local holdScale: UIScale? = nil
local flashFrame: Frame? = nil
local settingsPanel: Frame? = nil
local inputRef: any = nil

local function bind(gui: GuiObject, name: string)
	local ok, err = pcall(HudLayout.bind, gui, name, HudSlots)
	if not ok then
		warn("[Hud] HudLayout.bind " .. name .. ": " .. tostring(err))
	end
end

local function textChip(parent: Instance, name: string, size: number): (Frame, TextLabel)
	local f = UiKit.panel(parent, { Name = name, BackgroundTransparency = 0.15 })
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 10)
	pad.PaddingRight = UDim.new(0, 10)
	pad.Parent = f
	local l = UiKit.label(f, "", size, { Name = "Text", TextScaled = true })
	local lim = Instance.new("UITextSizeConstraint")
	lim.MaxTextSize = size
	lim.MinTextSize = 12
	lim.Parent = l
	return f, l
end

local function buildHold(gui: ScreenGui)
	local H = U.HoldButton
	local small = workspace.CurrentCamera and math.min(workspace.CurrentCamera.ViewportSize.X, workspace.CurrentCamera.ViewportSize.Y) <= 500
	local size = if small then math.floor(H.Size * 0.85) else H.Size
	local b = Instance.new("Frame")
	b.Name = "Hold"
	b.Active = false -- touches on it stay "unprocessed": Input hit-tests it itself
	b.AnchorPoint = Vector2.new(0, 1)
	b.Position = UDim2.new(0, 28, 1, -28)
	b.Size = UDim2.fromOffset(size, size)
	b.BackgroundColor3 = H.Color
	b.Visible = false
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.5, 0)
	c.Parent = b
	local s = Instance.new("UIStroke")
	s.Color = H.Stroke
	s.Thickness = H.StrokeThickness
	s.Parent = b
	local sc = Instance.new("UIScale")
	sc.Parent = b
	-- the fork-tines glyph: four Frames over a little bar
	local glyph = Instance.new("Frame")
	glyph.Name = "Glyph"
	glyph.BackgroundTransparency = 1
	glyph.AnchorPoint = Vector2.new(0.5, 0.5)
	glyph.Position = UDim2.fromScale(0.5, 0.42)
	glyph.Size = UDim2.fromScale(0.36, 0.34)
	glyph.Parent = b
	for i = 0, 3 do
		local t = Instance.new("Frame")
		t.BackgroundColor3 = H.Glyph
		t.BorderSizePixel = 0
		t.Size = UDim2.fromScale(0.13, 0.7)
		t.Position = UDim2.fromScale(0.04 + i * 0.29, 0)
		local tc = Instance.new("UICorner")
		tc.CornerRadius = UDim.new(0.5, 0)
		tc.Parent = t
		t.Parent = glyph
	end
	local bar = Instance.new("Frame")
	bar.BackgroundColor3 = H.Glyph
	bar.BorderSizePixel = 0
	bar.Size = UDim2.fromScale(1, 0.2)
	bar.Position = UDim2.fromScale(0, 0.7)
	bar.Parent = glyph
	UiKit.label(b, Content.Controls.Hold, U.TextSizes.Small, { Name = "Label", Size = UDim2.fromScale(1, 0.24), Position = UDim2.fromScale(0, 0.64) })
	b.Parent = gui
	holdBtn = b
	holdScale = sc
end

local function deviceSensKey(device: string): (string, string)
	if device == "Touch" then
		return "touch", Content.Settings.TouchSens
	elseif device == "Gamepad" then
		return "stick", Content.Settings.StickSens
	end
	return "mouse", Content.Settings.MouseSens
end

local function buildSettings(gui: ScreenGui)
	local p = UiKit.panel(gui, { Name = "SettingsPanel", Visible = false, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(380, 210), ZIndex = 5 })
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 6)
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = p
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 10)
	pad.PaddingLeft = UDim.new(0, 14)
	pad.PaddingRight = UDim.new(0, 14)
	pad.Parent = p
	UiKit.label(p, Content.Settings.Title, U.TextSizes.Body, { Size = UDim2.new(1, 0, 0, 28), LayoutOrder = 1 })
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.new(1, 0, 0, 96)
	holder.LayoutOrder = 2
	holder.Parent = p
	local hl = Instance.new("UIListLayout")
	hl.SortOrder = Enum.SortOrder.LayoutOrder
	hl.Parent = holder
	local function fill()
		for _, ch in holder:GetChildren() do
			if ch:IsA("Frame") then
				ch:Destroy()
			end
		end
		local key, label = deviceSensKey(inputRef and inputRef.device or "Keyboard")
		local s = inputRef and inputRef.settings or InputMap.Defaults
		UiKit.slider(holder, label, InputMap.Range[1], InputMap.Range[2], s[key] or 1, 0.05, function(v)
			if inputRef then
				inputRef.settings[key] = v
			end
		end).row.LayoutOrder = 1
		local inv = Instance.new("Frame")
		inv.BackgroundTransparency = 1
		inv.Size = UDim2.new(1, 0, 0, U.MinTouch)
		inv.LayoutOrder = 2
		inv.Parent = holder
		UiKit.label(inv, Content.Settings.InvertY, 15, { Font = U.FontBody, Size = UDim2.new(0.6, 0, 1, 0), TextXAlignment = Enum.TextXAlignment.Left })
		local tb: TextButton? = nil
		tb = UiKit.button(inv, if s.invert then Content.Settings.On else Content.Settings.Off, function()
			if inputRef then
				inputRef.settings.invert = not inputRef.settings.invert
				local b = tb :: TextButton
				b.Text = if inputRef.settings.invert then Content.Settings.On else Content.Settings.Off
			end
		end, { Size = UDim2.fromOffset(90, U.MinTouch - 4), Position = UDim2.new(1, -90, 0, 2) })
	end
	p:GetPropertyChangedSignal("Visible"):Connect(function()
		if p.Visible then
			fill()
		end
		if inputRef then
			inputRef.uiOpen = p.Visible or (inputRef.tuneOpen == true)
		end
	end)
	UiKit.button(p, Content.Settings.Close, function()
		p.Visible = false
	end, { LayoutOrder = 3, Size = UDim2.fromOffset(140, U.MinTouch) })
	settingsPanel = p
end

function Hud.Start(opts: { parent: Instance, input: any, studio: boolean?, onTune: (() -> ())? }): ScreenGui
	inputRef = opts.input
	local gui = UiKit.screen(opts.parent, "SpudHud", 10)
	Hud.gui = gui
	local tryF, tryL = textChip(gui, "Try", 22)
	tryLabel = tryL
	bind(tryF, "Try")
	local ctlF, ctlL = textChip(gui, "Controls", 16)
	ctlL.Font = U.FontBody
	ctlF.BackgroundTransparency = 0.35
	controlsLabel = ctlL
	bind(ctlF, "Controls")
	local stF, stL = textChip(gui, "Status", 16)
	stL.Font = U.FontBody
	stF.Visible = false
	statusFrame, statusLabel = stF, stL
	bind(stF, "Status")
	-- the settings button: three lines glyph
	local sb = UiKit.button(gui, "", function()
		local p = settingsPanel
		if p then
			p.Visible = not p.Visible
		end
	end, { Name = "Settings" })
	for i = 0, 2 do
		local line = Instance.new("Frame")
		line.BackgroundColor3 = U.Text
		line.BorderSizePixel = 0
		line.AnchorPoint = Vector2.new(0.5, 0.5)
		line.Size = UDim2.fromScale(0.5, 0.08)
		line.Position = UDim2.fromScale(0.5, 0.3 + i * 0.2)
		line.Parent = sb
	end
	bind(sb, "Settings")
	if opts.studio and opts.onTune then
		local tb = UiKit.button(gui, "Tune", opts.onTune, { Name = "Tune" })
		bind(tb, "Tune")
	end
	buildHold(gui)
	if inputRef then
		inputRef.setHoldButton(holdBtn)
	end
	buildSettings(gui)
	local fl = Instance.new("Frame")
	fl.Name = "Flash"
	fl.BackgroundColor3 = Theme.Colors.White
	fl.BackgroundTransparency = 1
	fl.BorderSizePixel = 0
	fl.Size = UDim2.fromScale(1, 1)
	fl.ZIndex = 0
	fl.Active = false
	fl.Parent = gui
	flashFrame = fl
	return gui
end

function Hud.setTry(text: string)
	if tryLabel and tryLabel.Text ~= text then
		tryLabel.Text = text
		local parent = tryLabel.Parent
		local sc = parent and parent:FindFirstChildOfClass("UIScale")
		if parent and not sc then
			sc = Instance.new("UIScale")
			sc.Parent = parent
		end
		if sc then
			sc.Scale = 1.12
			TweenService:Create(sc, TweenInfo.new(0.2, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		end
	end
end

function Hud.setControls(text: string)
	if controlsLabel then
		controlsLabel.Text = text
	end
end

function Hud.setStatus(text: string?)
	if statusFrame and statusLabel then
		local on = type(text) == "string" and text ~= ""
		statusFrame.Visible = on
		statusLabel.Text = if on then text :: string else ""
	end
end

function Hud.setHoldVisible(on: boolean)
	if holdBtn then
		holdBtn.Visible = on
	end
end

function Hud.setHoldPressed(on: boolean)
	local b, sc = holdBtn, holdScale
	if b and sc then
		local H = U.HoldButton
		local want = if on then H.Pressed else H.Color
		if b.BackgroundColor3 ~= want then
			b.BackgroundColor3 = want
			sc.Scale = if on then H.PressedScale else 1
		end
	end
end

function Hud.flash(color: Color3, transparency: number, time: number)
	local f = flashFrame
	if not f then
		return
	end
	f.BackgroundColor3 = color
	f.BackgroundTransparency = transparency
	TweenService:Create(f, TweenInfo.new(time), { BackgroundTransparency = 1 }):Play()
end

function Hud.settingsOpen(): boolean
	return settingsPanel ~= nil and (settingsPanel :: Frame).Visible
end

return Hud
