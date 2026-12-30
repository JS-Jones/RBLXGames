--!strict
--[[
	TunePanel: Studio-only live tuning of the fork simulation (ui-engineer). Developer tool: never built outside
	Studio, so its labels are the Tuning keys themselves.
	- A slider for every number in Fork/Tuning (read at runtime, so the gameplay engineer's retunes and new keys show
	  up by themselves), grouped by what a person notices: Grip, Strength, Speed, Weight, Cakes, Shape, Engine;
	  anything new lands in Other. Material frictions are sliders too; booleans are toggles.
	- Reset (back to the Tuning defaults), Start (the course start) and a jump to every obstacle in the course.
	- A box with the changed values, ready to copy into Tuning.luau.
	Changing anything makes the run local: the HUD says "not verified" and nothing breaks (Loop).

	TunePanel.groupOf(key): string        PURE: the group a Tuning key belongs to (tests)
	TunePanel.entries(tuning): { Entry }  PURE: every tunable value { key, path, group, value, lo, hi, step, bool }
	TunePanel.diff(tuning, current): string   PURE: the copy-out text
	TunePanel.Start(opts): Frame?        opts { parent: ScreenGui, onPatch: (patch) -> (), onJump: (id?) -> (),
	                                      obstacles: { string }, studio: boolean }  (nil outside Studio)
	TunePanel.toggle() / TunePanel.isOpen(): boolean
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UiKit = require(script.Parent.UiKit)

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Tuning: any = require(Shared:WaitForChild("Fork"):WaitForChild("Tuning"))
local Theme: any = require(Shared:WaitForChild("Theme"))

local TunePanel = {}

TunePanel.Order = { "Grip", "Strength", "Speed", "Weight", "Cakes", "Shape", "Engine", "Other" }

local GROUPS: { [string]: string } = {
	DigRange = "Grip", DigMaxApproach = "Grip", DigNormalLimit = "Grip", DigShearLimit = "Grip",
	DigLoadAvgSteps = "Grip", DigDriveCap = "Grip", CatchGrace = "Grip", DigCreakAt = "Grip", CatchJerk = "Grip",
	RedigNeedsPress = "Grip", RotGrip = "Grip", RotCrumble = "Grip", RotReset = "Grip", Materials = "Grip",
	SliderForce = "Strength", HingeTorque = "Strength", DriveOmega = "Strength", DriveDamping = "Strength",
	ReachMin = "Strength", ReachMax = "Strength", HardMin = "Strength", HardMax = "Strength",
	DriveAngSpeed = "Speed", DriveLinSpeed = "Speed", DriveMaxLead = "Speed", DriveMaxLeadLen = "Speed",
	TipSpeedCap = "Speed", ChairSpeedCap = "Speed", ChairSpinCap = "Speed",
	Gravity = "Weight", ChairMass = "Weight", ChairInertia = "Weight", ChairFriction = "Weight",
	RightingPeriod = "Weight", AngularDamping = "Weight", TipMass = "Weight", ShaftFriction = "Weight",
	LandMinAir = "Weight", LandMinSpeed = "Weight",
	TipRadius = "Shape", NeckRadius = "Shape", NeckBack = "Shape", ShaftRadius = "Shape", RestHeight = "Shape",
	MouthX = "Shape", MouthY = "Shape", MouthRadius = "Shape", ChairCircles = "Shape",
	Step = "Engine", InputEvery = "Engine", MaxStepsPerFrame = "Engine", AimQuant = "Engine", Slop = "Engine",
	SleepSpeed = "Engine", SleepSteps = "Engine",
}

local INTEGER: { [string]: boolean } = {
	InputEvery = true, MaxStepsPerFrame = true, AimQuant = true, DigLoadAvgSteps = true, SleepSteps = true,
	LandMinAir = true, CakeRespawnSteps = true,
}

function TunePanel.groupOf(key: string): string
	local g = GROUPS[key]
	if g then
		return g
	end
	if string.sub(key, 1, 4) == "Cake" then
		return "Cakes"
	end
	return "Other"
end

export type Entry = { key: string, path: { any }, group: string, value: any, lo: number, hi: number, step: number, bool: boolean }

local function range(key: string, v: number): (number, number, number)
	if INTEGER[key] then
		return math.max(1, math.floor(v / 4)), math.max(v * 4, 8), 1
	end
	if v == 0 then
		return 0, 1, 0.01
	end
	local hi = math.abs(v) * 3
	local step = 10 ^ math.floor(math.log10(hi) - 2)
	return if v < 0 then -hi else 0, if v < 0 then 0 else hi, step
end

function TunePanel.entries(t: any): { Entry }
	local keys = {}
	for k in t do
		if k ~= "Id" then
			table.insert(keys, k)
		end
	end
	table.sort(keys)
	local out: { Entry } = {}
	for _, k in keys do
		local v = t[k]
		local g = TunePanel.groupOf(k)
		if type(v) == "number" then
			local lo, hi, step = range(k, v)
			table.insert(out, { key = k, path = { k }, group = g, value = v, lo = lo, hi = hi, step = step, bool = false })
		elseif type(v) == "boolean" then
			table.insert(out, { key = k, path = { k }, group = g, value = v, lo = 0, hi = 1, step = 1, bool = true })
		elseif k == "Materials" and type(v) == "table" then
			local mats = {}
			for m in v do
				table.insert(mats, m)
			end
			table.sort(mats)
			for _, m in mats do
				for _, f in { "friction", "restitution" } do
					local mv = v[m][f]
					if type(mv) == "number" then
						local lo, hi, step = range(f, mv)
						table.insert(out, { key = m .. "." .. f, path = { k, m, f }, group = g, value = mv, lo = lo, hi = math.max(hi, 1), step = step, bool = false })
					end
				end
			end
		elseif k == "ChairCircles" and type(v) == "table" then
			for i, c in v do
				for _, f in { "x", "y", "r" } do
					if type(c[f]) == "number" then
						local mv = c[f]
						local lim = math.max(math.abs(mv) * 2, 1)
						table.insert(out, { key = "ChairCircles[" .. i .. "]." .. f, path = { k, i, f }, group = g, value = mv, lo = if f == "r" then 0.1 else -lim, hi = lim, step = 0.01, bool = false })
					end
				end
			end
		end
	end
	return out
end

local function getPath(t: any, path: { any }): any
	local v = t
	for _, p in path do
		if type(v) ~= "table" then
			return nil
		end
		v = v[p]
	end
	return v
end

function TunePanel.diff(defaults: any, current: any): string
	local lines = { string.format("-- Fork/Tuning changes (Tuning.Id %s)", tostring(defaults.Id)) }
	for _, e in TunePanel.entries(defaults) do
		local cur = getPath(current, e.path)
		if cur ~= nil and cur ~= e.value then
			table.insert(lines, string.format("%s = %s, -- was %s", e.key, tostring(cur), tostring(e.value)))
		end
	end
	if #lines == 1 then
		table.insert(lines, "-- no changes")
	end
	return table.concat(lines, "\n")
end

local panel: Frame? = nil

function TunePanel.isOpen(): boolean
	return panel ~= nil and (panel :: Frame).Visible
end

function TunePanel.toggle()
	if panel then
		panel.Visible = not panel.Visible
	end
end

function TunePanel.Start(opts: { parent: ScreenGui, onPatch: ({ [string]: any }) -> (), onJump: (string?) -> (), obstacles: { string }, studio: boolean }): Frame?
	if not opts.studio then
		return nil
	end
	local current: any = {}
	-- deep copy of the defaults: what the panel edits
	local function deep(v: any): any
		if type(v) ~= "table" then
			return v
		end
		local c = {}
		for k, x in v do
			c[k] = deep(x)
		end
		return c
	end
	for k, v in Tuning do
		current[k] = deep(v)
	end
	local p = UiKit.panel(opts.parent, { Name = "TunePanel", Visible = false, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 64), Size = UDim2.new(0, 440, 1, -80), ZIndex = 4 })
	panel = p
	local scroll = Instance.new("ScrollingFrame")
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.Size = UDim2.new(1, -16, 1, -16)
	scroll.Position = UDim2.fromOffset(8, 8)
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.new()
	scroll.ScrollBarThickness = 8
	scroll.ScrollBarImageColor3 = Theme.Colors.Ink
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
	local copyBox: TextBox? = nil
	local sliders: { [string]: any } = {}
	local function refreshCopy()
		if copyBox then
			copyBox.Text = TunePanel.diff(Tuning, current)
		end
	end
	local function send(e: Entry, v: any)
		local top = e.path[1]
		if #e.path == 1 then
			current[top] = v
		else
			local t = current
			for i = 1, #e.path - 1 do
				t = t[e.path[i]]
			end
			t[e.path[#e.path]] = v
		end
		opts.onPatch({ [top] = deep(current[top]) })
		refreshCopy()
	end
	-- buttons: reset, start, obstacles
	local bar = Instance.new("Frame")
	bar.BackgroundTransparency = 1
	bar.AutomaticSize = Enum.AutomaticSize.Y
	bar.Size = UDim2.new(1, 0, 0, 0)
	bar.LayoutOrder = nextOrder()
	bar.Parent = scroll
	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.new(0.31, 0, 0, Theme.UI.MinTouch)
	grid.CellPadding = UDim2.fromOffset(6, 6)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = bar
	UiKit.button(bar, "Reset values", function()
		local patch = {}
		for k, v in Tuning do
			if k ~= "Id" then
				current[k] = deep(v)
				patch[k] = deep(v)
			end
		end
		opts.onPatch(patch)
		for _, e in TunePanel.entries(Tuning) do
			local s = sliders[e.key]
			if s then
				s.set(e.value)
			end
		end
		refreshCopy()
	end, { LayoutOrder = 1 })
	UiKit.button(bar, "Start", function()
		opts.onJump(nil)
	end, { LayoutOrder = 2 })
	for i, id in opts.obstacles do
		UiKit.button(bar, id, function()
			opts.onJump(id)
		end, { LayoutOrder = 2 + i })
	end
	-- the copy-out box
	local box = Instance.new("TextBox")
	box.Name = "Copy"
	box.ClearTextOnFocus = false
	box.MultiLine = true
	box.TextEditable = false
	box.TextWrapped = false
	box.TextXAlignment = Enum.TextXAlignment.Left
	box.TextYAlignment = Enum.TextYAlignment.Top
	box.Font = Enum.Font.Code
	box.TextSize = 14
	box.TextColor3 = Theme.Colors.Ink
	box.BackgroundColor3 = Theme.Colors.White
	box.AutomaticSize = Enum.AutomaticSize.Y
	box.Size = UDim2.new(1, -8, 0, 60)
	box.LayoutOrder = nextOrder()
	box.Parent = scroll
	copyBox = box
	-- the sliders, by group
	local entries = TunePanel.entries(Tuning)
	for _, g in TunePanel.Order do
		local any = false
		for _, e in entries do
			if e.group == g then
				if not any then
					any = true
					UiKit.label(scroll, g, 22, { Size = UDim2.new(1, 0, 0, 34), LayoutOrder = nextOrder(), TextXAlignment = Enum.TextXAlignment.Left })
				end
				if e.bool then
					local row = Instance.new("Frame")
					row.BackgroundTransparency = 1
					row.Size = UDim2.new(1, 0, 0, Theme.UI.MinTouch)
					row.LayoutOrder = nextOrder()
					row.Parent = scroll
					UiKit.label(row, e.key, 15, { Font = Theme.UI.FontBody, Size = UDim2.new(0.6, 0, 1, 0), TextXAlignment = Enum.TextXAlignment.Left })
					local tb: TextButton? = nil
					tb = UiKit.button(row, tostring(e.value), function()
						local v = not getPath(current, e.path)
						send(e, v);
						(tb :: TextButton).Text = tostring(v)
					end, { Size = UDim2.fromOffset(90, Theme.UI.MinTouch - 4), Position = UDim2.new(1, -96, 0, 2) })
					sliders[e.key] = {
						set = function(v: any)
							(tb :: TextButton).Text = tostring(v)
						end,
					}
				else
					local s = UiKit.slider(scroll, e.key, e.lo, e.hi, e.value, e.step, function(v)
						send(e, v)
					end)
					s.row.LayoutOrder = nextOrder()
					sliders[e.key] = s
				end
			end
		end
	end
	refreshCopy()
	return p
end

return TunePanel
