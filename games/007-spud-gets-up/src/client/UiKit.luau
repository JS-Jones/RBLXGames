--!strict
--[[
	UiKit: tiny themed builders for the M0 screens (ui-engineer), in Theme.UI's look (NoteCream paper, Ink stroke,
	FredokaOne). Client only.

	UiKit.screen(parent, name, order): ScreenGui           ResetOnSpawn false, IgnoreGuiInset false
	UiKit.panel(parent, props?): Frame                      paper panel, rounded, Ink stroke
	UiKit.label(parent, text, size, props?): TextLabel
	UiKit.button(parent, text, onClick, props?): TextButton at least Theme.UI.MinTouch tall
	UiKit.slider(parent, label, lo, hi, value, step, onChange): Slider
	    Slider = { row: Frame, set: (v) -> (), get: () -> number }   drag the track, type into the value box, or (gamepad)
	    select the track and step it with the D-pad
	UiKit.fmt(v, step): string
]]

local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Theme: any = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Theme"))
local U = Theme.UI

local UiKit = {}

local function apply(inst: Instance, props: { [string]: any }?)
	if props then
		for k, v in props do
			(inst :: any)[k] = v
		end
	end
end

local function corner(p: Instance, r: number?)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r or U.Radius)
	c.Parent = p
end

local function stroke(p: Instance, t: number?)
	local s = Instance.new("UIStroke")
	s.Color = U.StrokeColor
	s.Thickness = t or U.StrokeThickness
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = p
end

function UiKit.screen(parent: Instance, name: string, order: number): ScreenGui
	local old = parent:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	local g = Instance.new("ScreenGui")
	g.Name = name
	g.ResetOnSpawn = false
	g.IgnoreGuiInset = false
	g.DisplayOrder = order
	g.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	g.Parent = parent
	return g
end

function UiKit.panel(parent: Instance, props: { [string]: any }?): Frame
	local f = Instance.new("Frame")
	f.BackgroundColor3 = U.PanelColor
	f.BackgroundTransparency = U.PanelTransparency
	f.BorderSizePixel = 0
	corner(f)
	stroke(f)
	apply(f, props)
	f.Parent = parent
	return f
end

function UiKit.label(parent: Instance, text: string, size: number, props: { [string]: any }?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = U.Font
	l.Text = text
	l.TextSize = size
	l.TextColor3 = U.Text
	l.TextWrapped = true
	l.Size = UDim2.fromScale(1, 1)
	apply(l, props)
	l.Parent = parent
	return l
end

function UiKit.button(parent: Instance, text: string, onClick: () -> (), props: { [string]: any }?): TextButton
	local b = Instance.new("TextButton")
	b.AutoButtonColor = true
	b.BackgroundColor3 = U.PanelColor
	b.BorderSizePixel = 0
	b.Font = U.Font
	b.Text = text
	b.TextColor3 = U.Text
	b.TextSize = U.TextSizes.Small
	b.TextWrapped = true
	b.Size = UDim2.fromOffset(120, U.MinTouch)
	corner(b, 10)
	stroke(b, 2)
	apply(b, props)
	b.Activated:Connect(function()
		local ok, err = pcall(onClick)
		if not ok then
			warn("[UiKit] button " .. text .. ": " .. tostring(err))
		end
	end)
	b.Parent = parent
	return b
end

function UiKit.fmt(v: number, step: number): string
	if step >= 1 then
		return string.format("%d", math.floor(v + 0.5))
	elseif step >= 0.1 then
		return string.format("%.1f", v)
	elseif step >= 0.01 then
		return string.format("%.2f", v)
	end
	return string.format("%.3f", v)
end

export type Slider = { row: Frame, set: (number) -> (), get: () -> number }

function UiKit.slider(parent: Instance, label: string, lo: number, hi: number, value: number, step: number, onChange: (number) -> ()): Slider
	local row = Instance.new("Frame")
	row.Name = label
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, 0, 0, U.MinTouch)
	row.Parent = parent
	UiKit.label(row, label, 15, { Font = U.FontBody, Size = UDim2.new(0.42, 0, 1, 0), TextXAlignment = Enum.TextXAlignment.Left, TextScaled = false })
	local box = Instance.new("TextBox")
	box.Name = "Value"
	box.ClearTextOnFocus = false
	box.BackgroundColor3 = Theme.Colors.White
	box.BorderSizePixel = 0
	box.Font = U.Font
	box.TextSize = 15
	box.TextColor3 = U.Text
	box.Size = UDim2.new(0.16, 0, 0, 30)
	box.Position = UDim2.new(0.42, 0, 0.5, -15)
	corner(box, 6)
	box.Parent = row
	local track = Instance.new("Frame")
	track.Name = "Track"
	track.Active = true
	track.BackgroundColor3 = Theme.Colors.Parchment
	track.BorderSizePixel = 0
	track.Size = UDim2.new(0.38, 0, 0, 12)
	track.Position = UDim2.new(0.6, 0, 0.5, -6)
	corner(track, 6)
	stroke(track, 1)
	track.Parent = row
	local knob = Instance.new("Frame")
	knob.Name = "Knob"
	knob.BackgroundColor3 = Theme.Colors.GripHoney
	knob.BorderSizePixel = 0
	knob.Size = UDim2.fromOffset(20, 26)
	knob.AnchorPoint = Vector2.new(0.5, 0.5)
	corner(knob, 6)
	stroke(knob, 2)
	knob.Parent = track
	local cur = value
	local function show()
		local k = if hi > lo then math.clamp((cur - lo) / (hi - lo), 0, 1) else 0
		knob.Position = UDim2.new(k, 0, 0.5, 0)
		box.Text = UiKit.fmt(cur, step)
	end
	local function set(v: number, fire: boolean)
		if v ~= v then
			return
		end
		if step > 0 then
			v = math.floor(v / step + 0.5) * step
		end
		v = math.clamp(v, lo, hi)
		local changed = v ~= cur
		cur = v
		show()
		if fire and changed then
			local ok, err = pcall(onChange, v)
			if not ok then
				warn("[UiKit] slider " .. label .. ": " .. tostring(err))
			end
		end
	end
	local dragging: InputObject? = nil
	local function fromX(x: number)
		local p, s = track.AbsolutePosition.X, math.max(track.AbsoluteSize.X, 1)
		set(lo + (hi - lo) * math.clamp((x - p) / s, 0, 1), true)
	end
	track.InputBegan:Connect(function(io)
		if io.UserInputType == Enum.UserInputType.MouseButton1 or io.UserInputType == Enum.UserInputType.Touch then
			dragging = io
			fromX(io.Position.X)
		end
	end)
	-- gamepad: the track is selectable; while selected, D-pad left / right step the value (selection stays put)
	track.Selectable = true
	track.NextSelectionLeft = track
	track.NextSelectionRight = track
	local padStep = math.max(step, (hi - lo) / 20)
	local conns = {
		UserInputService.InputChanged:Connect(function(io)
			if dragging and (io.UserInputType == Enum.UserInputType.MouseMovement or io == dragging) then
				fromX(io.Position.X)
			end
		end),
		UserInputService.InputEnded:Connect(function(io)
			if dragging and (io == dragging or io.UserInputType == Enum.UserInputType.MouseButton1) then
				dragging = nil
			end
		end),
		UserInputService.InputBegan:Connect(function(io)
			if GuiService.SelectedObject ~= track then
				return
			end
			if io.KeyCode == Enum.KeyCode.DPadLeft then
				set(cur - padStep, true)
			elseif io.KeyCode == Enum.KeyCode.DPadRight then
				set(cur + padStep, true)
			end
		end),
	}
	row.Destroying:Connect(function()
		for _, c in conns do
			c:Disconnect()
		end
	end)
	box.FocusLost:Connect(function()
		local v = tonumber(box.Text)
		if v then
			-- typed values may go past the slider's range (the range only limits the drag)
			local old = cur
			cur = v
			show()
			if v ~= old then
				pcall(onChange, v)
			end
		else
			show()
		end
	end)
	show()
	return {
		row = row,
		set = function(v: number)
			cur = v
			show()
		end,
		get = function(): number
			return cur
		end,
	}
end

return UiKit
