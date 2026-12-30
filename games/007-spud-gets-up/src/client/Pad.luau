--!strict
--[[
	Pad: every on-screen action on a gamepad button and a key (ui-engineer), with a small prompt badge on each button
	that follows the device in use (PadMap.prompt: "Y" on a gamepad, "P" on a keyboard, nothing on touch).
	The mapping is PadMap (pure, tests/32). Settings opened from a gamepad selects its first control, so the D-pad
	moves through the panel, A presses buttons and D-pad left / right steps a slider (UiKit.slider).

	Pad.Start(app)                 after Hud, Settings, Notes, Flow, Turn and Summit have built their screens
	Pad.context(app): ctx          what is on screen now (PadMap.action's ctx)
	Pad.press(app, name, device?): string?   test seam: one press of a KeyCode name; returns the action it ran
	Pad.refresh(device)            re-labels the badges (Input.onDevice calls it)
]]

local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PadMap = require(script.Parent.PadMap)
local Input = require(script.Parent.Input)
local Settings = require(script.Parent.Settings)
local Notes = require(script.Parent.Notes)
local Flow = require(script.Parent.Flow)
local Turn = require(script.Parent.Turn)
local Summit = require(script.Parent.Summit)

local Theme: any = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Theme"))

local Pad = {}

local badges: { { label: TextLabel, action: string } } = {}
local started = false
local appRef: any = nil

local function badge(target: Instance?, action: string)
	if not (target and target:IsA("GuiObject")) then
		return
	end
	local l = Instance.new("TextLabel")
	l.Name = "Prompt"
	l.AnchorPoint = Vector2.new(0.3, 0.7)
	l.Position = UDim2.fromScale(0, 1)
	l.Size = UDim2.fromOffset(26, 22)
	l.AutomaticSize = Enum.AutomaticSize.X
	l.BackgroundColor3 = Theme.Colors.Ink
	l.TextColor3 = Theme.Colors.White
	l.Font = Theme.UI.Font
	l.TextSize = 14
	l.ZIndex = (target :: GuiObject).ZIndex + 2
	l.Visible = false
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 6)
	c.Parent = l
	local p = Instance.new("UIPadding")
	p.PaddingLeft = UDim.new(0, 5)
	p.PaddingRight = UDim.new(0, 5)
	p.Parent = l
	l.Parent = target
	table.insert(badges, { label = l, action = action })
end

function Pad.refresh(device: string)
	for _, b in badges do
		local t = PadMap.prompt(b.action, device)
		b.label.Text = t or ""
		b.label.Visible = t ~= nil
	end
end

function Pad.context(_app: any): { [string]: any }
	return {
		settings = Settings.isOpen(),
		confirm = Summit.confirmOpen(),
		intro = Flow.introActive(),
		note = Notes.isOpen(),
		plant = Summit.buttonsVisible(),
		stay = Summit.stayVisible(),
		skip = Turn.skipVisible(),
		wiggle = Flow.wiggleVisible(),
	}
end

local function selectGui(obj: GuiObject?)
	pcall(function()
		GuiService.SelectedObject = obj
	end)
end

-- the panel's top-most selectable control (a button or a slider track)
local function firstControl(gui: Instance?): GuiObject?
	local panel = gui and gui:FindFirstChild("SettingsPanel", true)
	local best: GuiObject? = nil
	for _, d in (panel and panel:GetDescendants()) or {} do
		if d:IsA("GuiObject") and d.Selectable and (d:IsA("GuiButton") or d.Name == "Track") and d.Visible then
			if not best or d.AbsolutePosition.Y < (best :: GuiObject).AbsolutePosition.Y then
				best = d
			end
		end
	end
	return best
end

local function run(app: any, action: string, device: string)
	if action == "menu" then
		Settings.toggle(app)
		selectGui(if Settings.isOpen() and device == "Gamepad" then firstControl(app.gui) else nil)
	elseif action == "close" then
		Notes.hide()
	elseif action == "plant" then
		local yes = Summit.openConfirm()
		if device == "Gamepad" then
			selectGui(yes)
		end
	elseif action == "yes" or action == "no" then
		selectGui(nil)
		Summit.answer(app, action == "yes")
	elseif action == "stay" or action == "skip" then
		app.pulse()
	elseif action == "wiggle" then
		Flow.wiggle(app)
	end
end

function Pad.press(app: any, name: string, device: string?): string?
	local action = PadMap.action(name, Pad.context(app))
	if action then
		run(app, action, device or Input.device)
	end
	return action
end

function Pad.Start(app: any)
	local gui = app.gui
	if not gui then
		return
	end
	appRef = app
	table.clear(badges)
	local function find(name: string): Instance?
		return gui:FindFirstChild(name, true)
	end
	badge(find("Settings"), "menu")
	badge(find("SettingsPanel"), "close")
	badge(find("NoteCard"), "close")
	local row = find("SummitButtons")
	badge(row and row:FindFirstChild("Plant"), "plant")
	badge(row and row:FindFirstChild("Stay"), "stay")
	local conf = find("PlantConfirm")
	badge(conf and conf:FindFirstChild("Yes"), "yes")
	badge(conf and conf:FindFirstChild("No"), "no")
	badge(find("TurnSkip"), "skip")
	badge(find("Wiggle"), "wiggle")
	Pad.refresh(Input.device)
	if started then
		return
	end
	started = true
	Input.onDevice(Pad.refresh)
	pcall(function()
		GuiService.AutoSelectGuiEnabled = false -- ButtonSelect opens our menu, not Roblox's auto-selection
	end)
	UserInputService.InputBegan:Connect(function(io, processed)
		local ut = io.UserInputType
		local keyboard = ut == Enum.UserInputType.Keyboard
		local pad = string.sub(ut.Name, 1, 7) == "Gamepad"
		if not (keyboard or pad) then
			return
		end
		if processed and (keyboard or io.KeyCode == Enum.KeyCode.ButtonA) then
			return -- typing in a box, or A already pressed the selected button
		end
		Pad.press(appRef, io.KeyCode.Name, if pad then "Gamepad" else "Keyboard")
	end)
end

return Pad
