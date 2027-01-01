--!strict
--[[
	TunePanel: Studio-only live tuning of the feel (gameplay engineer; adapted from game 007's TunePanel). Developer
	tool: never built outside Studio, so its labels are the Config keys themselves.
	- A slider (drag, or type in the box) for every number in Config, grouped: Hand, Grab, Body, Smash, Rules,
	  Camera, Input, World. Changes apply live (Config is read every frame).
	- "Copy" box with every changed value, ready to paste into Config.luau.
	- Buttons: Reset values, Reset room, Run proofs (scripted hands try each way to win, results in the box).

	TunePanel.groupOf(key): string            PURE
	TunePanel.entries(cfg): { Entry }         PURE: { key, group, value, lo, hi, step }
	TunePanel.diff(defaults, cfg): string     PURE: the copy-out text
	TunePanel.Start(opts): Frame?             opts { parent: ScreenGui, studio: boolean, onResetRoom: () -> (),
	                                          onProofs: ((string) -> ()) -> () }   nil outside Studio
	TunePanel.toggle()
]]

local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config: any = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local TunePanel = {}

TunePanel.Order = { "Hand", "Grab", "Body", "Smash", "Rules", "Camera", "Input", "World", "Sizes", "Other" }

local PREFIX: { { string } } = {
	{ "Hand", "Hand" }, { "Grab", "Grab" }, { "Long", "Grab" }, { "Throw", "Grab" }, { "Drag", "Grab" },
	{ "Spear", "Grab" }, { "Grip", "Grab" }, { "Smash", "Smash" }, { "Shards", "Smash" }, { "MaxShards", "Smash" },
	{ "Hip", "Body" }, { "Torso", "Body" }, { "Upper", "Body" }, { "Fore", "Body" }, { "Shoulder", "Body" },
	{ "MaxLean", "Body" }, { "Lean", "Body" }, { "Belly", "Body" }, { "Bell", "World" }, { "Reach", "Body" }, { "Mouth", "Rules" }, { "Floor", "Rules" },
	{ "Lose", "Rules" }, { "Reset", "Rules" }, { "Win", "Rules" }, { "Cam", "Camera" }, { "Mouse", "Input" },
	{ "Touch", "Input" }, { "Pad", "Input" }, { "Gravity", "World" }, { "Table", "Sizes" }, { "Castor", "Sizes" }, { "Train", "World" }, { "Gust", "World" }, { "ChairStop", "Chair" }, { "Chair", "Sizes" },
	{ "Lip", "Sizes" }, { "Leg", "Sizes" }, { "Rail", "Sizes" }, { "Fork", "Sizes" }, { "CatchCount", "Rules" }, { "Catch", "Grab" }, { "Pull", "Grab" }, { "Stand", "Sizes" },
	{ "Plane", "World" }, { "Arm", "Body" }, { "Carry", "World" }, { "Cat", "World" }, { "Ring", "World" }, { "Whistle", "World" }, { "Poke", "Rules" }, { "Parcel", "World" }, { "Sash", "Rules" }, { "Toss", "Rules" }, { "Tub", "Sizes" }, { "Book", "World" }, { "Cord", "World" }, { "Shimmy", "Chair" }, { "Phone", "World" }, { "Ear", "Rules" }, { "Rug", "Sizes" }, { "Cake", "Sizes" },
}

function TunePanel.groupOf(key: string): string
	for _, p in PREFIX do
		if string.sub(key, 1, #p[1]) == p[1] then
			return p[2]
		end
	end
	return "Other"
end

export type Entry = { key: string, group: string, value: number, lo: number, hi: number, step: number }

local function range(v: number): (number, number, number)
	if v == 0 then
		return 0, 1, 0.01
	end
	local hi = math.abs(v) * 3
	local step = 10 ^ math.floor(math.log10(hi) - 2)
	return if v < 0 then -hi else 0, if v < 0 then 0 else hi, step
end

function TunePanel.entries(cfg: any): { Entry }
	local keys = {}
	for k, v in cfg do
		if type(v) == "number" then
			table.insert(keys, k)
		end
	end
	table.sort(keys)
	local out: { Entry } = {}
	for _, k in keys do
		local lo, hi, step = range(cfg[k])
		table.insert(out, { key = k, group = TunePanel.groupOf(k), value = cfg[k], lo = lo, hi = hi, step = step })
	end
	return out
end

local function fmt(v: number): string
	local s = string.format("%.3f", v)
	s = string.gsub(s, "0+$", "")
	s = string.gsub(s, "%.$", "")
	return s
end

function TunePanel.diff(defaults: any, cfg: any): string
	local lines = { string.format("-- Config changes (Config.Id %s)", tostring(defaults.Id)) }
	for _, e in TunePanel.entries(defaults) do
		local cur = cfg[e.key]
		if type(cur) == "number" and math.abs(cur - e.value) > 1e-9 then
			table.insert(lines, string.format("%s = %s, -- was %s", e.key, fmt(cur), fmt(e.value)))
		end
	end
	if #lines == 1 then
		table.insert(lines, "-- no changes")
	end
	return table.concat(lines, "\n")
end

local panel: Frame? = nil

function TunePanel.toggle()
	if panel then
		panel.Visible = not panel.Visible
	end
end

local INK = Color3.fromRGB(40, 34, 30)
local PAPER = Color3.fromRGB(246, 238, 222)

local function label(parent: Instance, text: string, size: number, order: number): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Text = text
	l.TextSize = size
	l.Font = Enum.Font.GothamBold
	l.TextColor3 = INK
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.Size = UDim2.new(1, 0, 0, size + 10)
	l.LayoutOrder = order
	l.Parent = parent
	return l
end

local function button(parent: Instance, text: string, onClick: () -> ()): TextButton
	local b = Instance.new("TextButton")
	b.Text = text
	b.TextSize = 15
	b.Font = Enum.Font.GothamBold
	b.TextColor3 = PAPER
	b.BackgroundColor3 = INK
	b.AutoButtonColor = true
	b.Parent = parent
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 8)
	c.Parent = b
	b.Activated:Connect(onClick)
	return b
end

local function slider(parent: Instance, e: Entry, order: number, onChange: (number) -> ()): { set: (number) -> () }
	local row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, 0, 0, 30)
	row.LayoutOrder = order
	row.Parent = parent
	local name = label(row, e.key, 13, 0)
	name.Size = UDim2.new(0.42, 0, 1, 0)
	local track = Instance.new("TextButton")
	track.Text = ""
	track.AutoButtonColor = false
	track.BackgroundColor3 = Color3.fromRGB(210, 198, 176)
	track.Position = UDim2.new(0.43, 0, 0.5, -5)
	track.Size = UDim2.new(0.36, 0, 0, 10)
	track.Parent = row
	local knob = Instance.new("Frame")
	knob.BackgroundColor3 = INK
	knob.Size = UDim2.fromOffset(10, 18)
	knob.AnchorPoint = Vector2.new(0.5, 0.5)
	knob.Parent = track
	local box = Instance.new("TextBox")
	box.ClearTextOnFocus = false
	box.TextSize = 13
	box.Font = Enum.Font.Code
	box.TextColor3 = INK
	box.BackgroundColor3 = Color3.new(1, 1, 1)
	box.Position = UDim2.new(0.81, 0, 0, 3)
	box.Size = UDim2.new(0.19, 0, 1, -6)
	box.Parent = row
	local value = e.value
	local function show()
		local a = math.clamp((value - e.lo) / (e.hi - e.lo), 0, 1)
		knob.Position = UDim2.new(a, 0, 0.5, 0)
		box.Text = fmt(value)
	end
	local function set(v: number)
		value = v
		show()
	end
	local function fromX(x: number)
		local a = math.clamp((x - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
		local v = e.lo + a * (e.hi - e.lo)
		v = math.floor(v / e.step + 0.5) * e.step
		set(v)
		onChange(v)
	end
	local dragging = false
	track.InputBegan:Connect(function(io: InputObject)
		if io.UserInputType == Enum.UserInputType.MouseButton1 or io.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			fromX(io.Position.X)
		end
	end)
	UserInputService.InputChanged:Connect(function(io: InputObject)
		if dragging and (io.UserInputType == Enum.UserInputType.MouseMovement or io.UserInputType == Enum.UserInputType.Touch) then
			fromX(io.Position.X)
		end
	end)
	UserInputService.InputEnded:Connect(function(io: InputObject)
		if io.UserInputType == Enum.UserInputType.MouseButton1 or io.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end)
	box.FocusLost:Connect(function()
		local v = tonumber(box.Text)
		if v then
			set(v)
			onChange(v)
		else
			show()
		end
	end)
	show()
	return { set = set }
end

function TunePanel.Start(opts: { parent: ScreenGui, studio: boolean, onResetRoom: () -> (), onProofs: ((string) -> ()) -> () }): Frame?
	if not opts.studio then
		return nil
	end
	local defaults: { [string]: any } = table.clone(Config)
	local p = Instance.new("Frame")
	p.Name = "TunePanel"
	p.Visible = false
	p.BackgroundColor3 = PAPER
	p.AnchorPoint = Vector2.new(1, 0)
	p.Position = UDim2.new(1, -10, 0, 50)
	p.Size = UDim2.new(0, 420, 1, -60)
	p.ZIndex = 5
	p.Parent = opts.parent
	panel = p
	local scroll = Instance.new("ScrollingFrame")
	scroll.BackgroundTransparency = 1
	scroll.Size = UDim2.new(1, -12, 1, -12)
	scroll.Position = UDim2.fromOffset(6, 6)
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.new()
	scroll.ScrollBarThickness = 8
	scroll.Parent = p
	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, 2)
	list.Parent = scroll
	local order = 0
	local function nextOrder(): number
		order += 1
		return order
	end
	local bar = Instance.new("Frame")
	bar.BackgroundTransparency = 1
	bar.Size = UDim2.new(1, 0, 0, 40)
	bar.LayoutOrder = nextOrder()
	bar.Parent = scroll
	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.new(0.32, 0, 0, 36)
	grid.CellPadding = UDim2.fromOffset(4, 4)
	grid.Parent = bar
	local box = Instance.new("TextBox")
	box.Name = "Copy"
	box.ClearTextOnFocus = false
	box.MultiLine = true
	box.TextEditable = false
	box.TextXAlignment = Enum.TextXAlignment.Left
	box.TextYAlignment = Enum.TextYAlignment.Top
	box.Font = Enum.Font.Code
	box.TextSize = 13
	box.TextColor3 = INK
	box.BackgroundColor3 = Color3.new(1, 1, 1)
	box.AutomaticSize = Enum.AutomaticSize.Y
	box.Size = UDim2.new(1, -8, 0, 50)
	box.LayoutOrder = nextOrder()
	box.Parent = scroll
	local proofText = ""
	local function refresh()
		box.Text = TunePanel.diff(defaults, Config) .. (if proofText ~= "" then "\n" .. proofText else "")
	end
	local sliders: { [string]: { set: (number) -> () } } = {}
	button(bar, "Reset values", function()
		for k, v in defaults do
			Config[k] = v
			if sliders[k] then
				sliders[k].set(v)
			end
		end
		refresh()
	end)
	button(bar, "Reset room", opts.onResetRoom)
	button(bar, "Run proofs", function()
		proofText = "-- proofs running..."
		refresh()
		task.spawn(function()
			opts.onProofs(function(line: string)
				proofText = proofText .. "\n" .. line
				refresh()
			end)
		end)
	end)
	local entries = TunePanel.entries(defaults)
	for _, g in TunePanel.Order do
		local first = true
		for _, e in entries do
			if e.group == g then
				if first then
					first = false
					label(scroll, g, 18, nextOrder())
				end
				sliders[e.key] = slider(scroll, e, nextOrder(), function(v: number)
					Config[e.key] = v
					refresh()
				end)
			end
		end
	end
	refresh()
	return p
end

return TunePanel
