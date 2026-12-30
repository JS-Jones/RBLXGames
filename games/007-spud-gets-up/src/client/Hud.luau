--!strict
--[[
	Hud: the M0 screen (ui-engineer). Small text only: what to try and the controls for the device in use, the
	"not verified" tag, the menu button (Settings), the touch HOLD button, a screen flash, toasts, a banner, and
	(Studio) the Tune button.
	Every always-on element is a HudLayout slot (HudSlots). All words come from Content.

	Hud.Start(opts): ScreenGui   opts { parent, input: Input module, studio: boolean, onTune: () -> ()?, onMenu: () -> ()? }
	Hud.setTry(text) / Hud.setControls(text) / Hud.setStatus(text?)   (nil or "" hides the status tag)
	Hud.setHoldVisible(on) / Hud.setHoldPressed(on)
	Hud.flash(color, transparency, time)
	Hud.toast(text, time?) / Hud.banner(text, time?, color?)   transient (not slots)
	Hud.bind(gui, name) / Hud.chip(name, size): (Frame, TextLabel)   more HudLayout slots for the other modules
	Hud.gui: ScreenGui?
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local UiKit = require(script.Parent.UiKit)
local HudSlots = require(script.Parent.HudSlots)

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
local inputRef: any = nil
local toastHolder: Frame? = nil
local bannerLabel: TextLabel? = nil
local toastN = 0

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

function Hud.Start(opts: { parent: Instance, input: any, studio: boolean?, onTune: (() -> ())?, onMenu: (() -> ())? }): ScreenGui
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
	-- the menu button (top-right): three lines glyph; it opens Settings
	local sb = UiKit.button(gui, "", function()
		if opts.onMenu then
			opts.onMenu()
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
	-- the toast column and the banner
	local toasts = Instance.new("Frame")
	toasts.Name = "Toasts"
	toasts.BackgroundTransparency = 1
	toasts.AnchorPoint = Vector2.new(0.5, 0)
	toasts.Position = UDim2.new(0.5, 0, 0.2, 0)
	toasts.Size = UDim2.new(0.6, 0, 0.3, 0)
	toasts.Parent = gui
	local tl = Instance.new("UIListLayout")
	tl.HorizontalAlignment = Enum.HorizontalAlignment.Center
	tl.Padding = UDim.new(0, 6)
	tl.SortOrder = Enum.SortOrder.LayoutOrder
	tl.Parent = toasts
	toastHolder = toasts
	local banner = UiKit.label(gui, "", U.TextSizes.Big, { Name = "Banner", Visible = false, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.34), Size = UDim2.new(0.9, 0, 0, 70), TextColor3 = Theme.Colors.White, TextStrokeColor3 = U.TextStroke, TextStrokeTransparency = 0, TextScaled = true })
	local bl = Instance.new("UITextSizeConstraint")
	bl.MaxTextSize = U.TextSizes.Big
	bl.Parent = banner
	local bs = Instance.new("UIScale")
	bs.Parent = banner
	bannerLabel = banner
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

-- a short paper toast in the upper middle (Content strings); fades after `time` (default 3 s)
function Hud.toast(text: string, time: number?)
	local holder = toastHolder
	if not holder or text == "" then
		return
	end
	toastN += 1
	local f, l = textChip(holder, "Toast", U.TextSizes.Body)
	f.Size = UDim2.fromOffset(math.clamp(#text * 12 + 40, 160, 520), 40)
	f.LayoutOrder = toastN
	l.Text = text
	local sc = Instance.new("UIScale")
	sc.Scale = 0.6
	sc.Parent = f
	TweenService:Create(sc, TweenInfo.new(0.2, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	task.delay(time or 3, function()
		if f.Parent then
			TweenService:Create(sc, TweenInfo.new(0.25), { Scale = 0 }):Play()
			task.delay(0.26, function()
				f:Destroy()
			end)
		end
	end)
	local n = 0
	for _, c in holder:GetChildren() do
		if c:IsA("Frame") then
			n += 1
		end
	end
	if n > 3 then
		for _, c in holder:GetChildren() do
			if c:IsA("Frame") and c ~= f then
				c:Destroy()
				break
			end
		end
	end
end

-- a big world-text banner (zone names, ROOTS OUT!, the turn's title stamp)
function Hud.banner(text: string, time: number?, color: Color3?)
	local b = bannerLabel
	if not b then
		return
	end
	b.Text = text
	b.TextColor3 = color or Theme.Colors.White
	b.Visible = true
	b.TextTransparency = 0
	b.TextStrokeTransparency = 0
	local sc = b:FindFirstChildOfClass("UIScale")
	if sc then
		sc.Scale = 1.6
		TweenService:Create(sc, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	end
	local token = (b:GetAttribute("Token") or 0) + 1
	b:SetAttribute("Token", token)
	task.delay(time or 2.5, function()
		if b:GetAttribute("Token") == token then
			TweenService:Create(b, TweenInfo.new(0.4), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
			task.delay(0.42, function()
				if b:GetAttribute("Token") == token then
					b.Visible = false
				end
			end)
		end
	end)
end

function Hud.bind(gui: GuiObject, name: string)
	bind(gui, name)
end

function Hud.chip(name: string, size: number): (Frame, TextLabel)
	local g = Hud.gui :: ScreenGui
	local f, l = textChip(g, name, size)
	bind(f, name)
	return f, l
end

return Hud
