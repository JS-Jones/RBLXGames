--!strict
--[[
	Settings: the menu panel (ui-engineer; gdd 12 "Settings"). Every change applies live and is sent to the server
	(SetSetting id, scalar; booleans as 0/1) so it saves. Values come from the GameSync answer.
	  mouseSens, touchSens, stickSens 0.2-3.0 step 0.1 (1.0); invertY (off); music 0-100 (60); sfx 0-100 (80);
	  notePopups (1 show / 0 Notebook only); cameraWide (0 normal / 1 wider, +15 %); skipTurn (shown once the turn
	  was seen); Reset climb (Climb and Summit, two confirms); PLANT ME (at the summit).

	Settings.Defaults, Settings.Range
	Settings.Start(app)     builds the panel (hidden)
	Settings.apply(app)     pushes app.settings into Input, Sound and the camera
	Settings.toggle(app) / Settings.isOpen(): boolean
	Settings.set(app, id, value)   (tests and the panel)
	Settings.toServer(id, v) / Settings.fromServer(app, t)   the server's types (bool, "show"/"notebook")
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UiKit = require(script.Parent.UiKit)
local Net = require(script.Parent.Net)
local Sound = require(script.Parent.Sound)
local Input = require(script.Parent.Input)

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Theme: any = require(Shared:WaitForChild("Theme"))
local Content: any = require(Shared:WaitForChild("Content"))

local Settings = {}

Settings.Defaults = { mouseSens = 1, touchSens = 1, stickSens = 1, invertY = 0, music = 60, sfx = 80, notePopups = 1, cameraWide = 0, skipTurn = 0 }
Settings.Range = {
	mouseSens = { 0.2, 3, 0.1 },
	touchSens = { 0.2, 3, 0.1 },
	stickSens = { 0.2, 3, 0.1 },
	music = { 0, 100, 1 },
	sfx = { 0, 100, 1 },
	invertY = { 0, 1, 1 },
	notePopups = { 0, 1, 1 },
	cameraWide = { 0, 1, 1 },
	skipTurn = { 0, 1, 1 },
}
Settings.Wide = 1.15

local panel: Frame? = nil
local body: Frame? = nil
local appRef: any = nil

function Settings.apply(app: any)
	local s = app.settings
	Input.settings.mouse = s.mouseSens
	Input.settings.touch = s.touchSens * 1.3 -- the touch scale (InputMap.Defaults.touch) at a setting of 1.0
	Input.settings.stick = s.stickSens
	Input.settings.invert = s.invertY == 1
	Sound.setVolumes(s.music, s.sfx)
	local cam = app.cam
	if cam and cam.cfg then
		local base = cam.cfg.baseHeights or table.clone(cam.cfg.heights)
		cam.cfg.baseHeights = base
		local k = if s.cameraWide == 1 then Settings.Wide else 1
		for mode, h in base do
			cam.cfg.heights[mode] = h * k
		end
	end
end

function Settings.set(app: any, id: string, value: number)
	local r = Settings.Range[id]
	if not r then
		return
	end
	local v = math.clamp(math.floor(value / r[3] + 0.5) * r[3], r[1], r[2])
	app.settings[id] = v
	Settings.apply(app)
	local sv = Settings.toServer(id, v)
	if sv ~= nil then
		Net.fire("SetSetting", id, sv)
	end
end

-- the server's types (Config.Settings): numbers, booleans and the notePopups enum; skipTurn is client-only
local BOOL = { invertY = true, cameraWide = true }
function Settings.toServer(id: string, v: number): any
	if BOOL[id] then
		return v == 1
	elseif id == "notePopups" then
		return if v == 1 then "show" else "notebook"
	elseif id == "skipTurn" then
		return nil
	end
	return v
end

function Settings.fromServer(app: any, t: any)
	if type(t) ~= "table" then
		return
	end
	for k, v in t do
		if Settings.Defaults[k] ~= nil then
			if type(v) == "number" then
				app.settings[k] = v
			elseif type(v) == "boolean" then
				app.settings[k] = if v then 1 else 0
			elseif k == "notePopups" and type(v) == "string" then
				app.settings[k] = if v == "show" then 1 else 0
			end
		end
	end
end

local function toggleRow(parent: Instance, order: number, label: string, onText: string, offText: string, get: () -> boolean, set: (boolean) -> ())
	local row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, 0, 0, Theme.UI.MinTouch)
	row.LayoutOrder = order
	row.Parent = parent
	UiKit.label(row, label, 16, { Font = Theme.UI.FontBody, Size = UDim2.new(0.55, 0, 1, 0), TextXAlignment = Enum.TextXAlignment.Left })
	local b: TextButton? = nil
	b = UiKit.button(row, if get() then onText else offText, function()
		local v = not get()
		set(v);
		(b :: TextButton).Text = if v then onText else offText
	end, { Size = UDim2.new(0.42, 0, 0, Theme.UI.MinTouch - 4), Position = UDim2.new(0.58, 0, 0, 2) })
end

local function fill(app: any)
	local b = body
	if not b then
		return
	end
	for _, c in b:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	local S = Content.Settings
	local s = app.settings
	local order = 0
	local function nextO(): number
		order += 1
		return order
	end
	local device = Input.device
	local sensKey = if device == "Touch" then "touchSens" elseif device == "Gamepad" then "stickSens" else "mouseSens"
	local sensLabel = if device == "Touch" then S.TouchSens elseif device == "Gamepad" then S.StickSens else S.MouseSens
	for _, row in { { sensKey, sensLabel }, { "music", S.Music }, { "sfx", S.Sounds } } do
		local id, label = row[1], row[2]
		local r = Settings.Range[id]
		UiKit.slider(b, label, r[1], r[2], s[id], r[3], function(v)
			Settings.set(app, id, v)
		end).row.LayoutOrder = nextO()
	end
	toggleRow(b, nextO(), S.InvertY, S.On, S.Off, function()
		return s.invertY == 1
	end, function(v)
		Settings.set(app, "invertY", if v then 1 else 0)
	end)
	toggleRow(b, nextO(), S.NotePopups, S.NotePopupsShow, S.NotePopupsBook, function()
		return s.notePopups == 1
	end, function(v)
		Settings.set(app, "notePopups", if v then 1 else 0)
	end)
	toggleRow(b, nextO(), S.Camera, S.CameraWide, S.CameraNormal, function()
		return s.cameraWide == 1
	end, function(v)
		Settings.set(app, "cameraWide", if v then 1 else 0)
	end)
	if app.turnSeen then
		toggleRow(b, nextO(), S.SkipTurn, S.On, S.Off, function()
			return s.skipTurn == 1
		end, function(v)
			Settings.set(app, "skipTurn", if v then 1 else 0)
		end)
	end
	if app.phase == "Summit" and app.plant then
		UiKit.button(b, Content.Menu.Plant, function()
			Settings.toggle(app)
			app.plant()
		end, { LayoutOrder = nextO(), Size = UDim2.new(1, 0, 0, Theme.UI.ButtonHeight), BackgroundColor3 = Theme.UI.Primary, TextColor3 = Theme.Colors.White, TextSize = Theme.UI.TextSizes.Body })
	end
	if app.phase == "Climb" or app.phase == "Summit" then
		local step = 0
		local rb: TextButton? = nil
		rb = UiKit.button(b, S.Reset, function()
			step += 1
			local btn = rb :: TextButton
			if step == 1 then
				btn.Text = S.ResetConfirm1 .. "  " .. S.ResetYes
			elseif step == 2 then
				btn.Text = S.ResetConfirm2 .. "  " .. S.ResetYes
			else
				Settings.toggle(app)
				if app.resetClimb then
					app.resetClimb()
				end
			end
		end, { LayoutOrder = nextO(), Size = UDim2.new(1, 0, 0, Theme.UI.ButtonHeight), TextSize = Theme.UI.TextSizes.Small })
	end
	UiKit.button(b, S.Close, function()
		Settings.toggle(app)
	end, { LayoutOrder = nextO(), Size = UDim2.new(0.5, 0, 0, Theme.UI.MinTouch) })
end

function Settings.Start(app: any)
	appRef = app
	local p = UiKit.panel(app.gui, { Name = "SettingsPanel", Visible = false, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(0, 420, 0.86, 0), ZIndex = 5 })
	local lim = Instance.new("UISizeConstraint")
	lim.MaxSize = Vector2.new(420, 560)
	lim.Parent = p
	UiKit.label(p, Content.Settings.Title, Theme.UI.TextSizes.Title, { Size = UDim2.new(1, 0, 0, 40), Position = UDim2.fromOffset(0, 6) })
	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "Body"
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.Position = UDim2.fromOffset(14, 50)
	scroll.Size = UDim2.new(1, -28, 1, -60)
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.new()
	scroll.ScrollBarThickness = 6
	scroll.Parent = p
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 6)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.Parent = scroll
	panel, body = p, scroll :: any
	Settings.apply(app)
end

function Settings.toggle(app: any?)
	local p = panel
	if not p then
		return
	end
	p.Visible = not p.Visible
	if p.Visible then
		fill(app or appRef)
		Sound.play("Click")
	end
end

function Settings.isOpen(): boolean
	return panel ~= nil and (panel :: Frame).Visible
end

return Settings
