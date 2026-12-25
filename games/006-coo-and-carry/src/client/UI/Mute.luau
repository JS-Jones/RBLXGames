--!strict
--[[
	UI/Mute: two small sound toggles in the HudSlots "Mute" slot (bottom centre, above the Big Order pill): MUSIC
	(a note glyph) and EFFECTS (a speaker glyph), drawn with Frames (no text, no images). A muted toggle dims and
	gets an Ink slash. The choice is kept for the session (View/AudioView holds it; the HUD survives respawns).
	Mute.Start(gui, bind)
]]
local Ctx = require(script.Parent.Ctx)
local Style = require(script.Parent.Style)

local Mute = {}

local Theme = Ctx.Theme
local C = Theme.Colors

local function audio(): any
	local ok, A = pcall(function()
		return require(script.Parent.Parent.View.AudioView) :: any
	end)
	return if ok then A else nil
end

local function frame(parent: Instance, pos: UDim2, size: UDim2, color: Color3, round: number?, rot: number?): Frame
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = pos
	f.Size = size
	f.BackgroundColor3 = color
	f.BorderSizePixel = 0
	f.Rotation = rot or 0
	f.ZIndex = 3
	if round then
		Style.round(f, round)
	end
	f.Parent = parent
	return f
end

local function noteGlyph(b: GuiObject)
	frame(b, UDim2.fromScale(0.42, 0.66), UDim2.fromScale(0.3, 0.22), C.Ink, 0.5)
	frame(b, UDim2.fromScale(0.55, 0.42), UDim2.fromScale(0.07, 0.5), C.Ink)
	frame(b, UDim2.fromScale(0.66, 0.24), UDim2.fromScale(0.22, 0.08), C.Ink, nil, 25)
end

local function speakerGlyph(b: GuiObject)
	frame(b, UDim2.fromScale(0.34, 0.5), UDim2.fromScale(0.16, 0.24), C.Ink)
	frame(b, UDim2.fromScale(0.48, 0.5), UDim2.fromScale(0.2, 0.2), C.Ink, nil, 45)
	frame(b, UDim2.fromScale(0.66, 0.5), UDim2.fromScale(0.06, 0.34), C.Ink, 0.5)
end

local function toggle(parent: Instance, name: string, x: number, which: string, glyph: (GuiObject) -> ())
	local b = Instance.new("TextButton")
	b.Name = name
	b.Text = ""
	b.AutoButtonColor = true
	b.AnchorPoint = Vector2.new(0, 0.5)
	b.Position = UDim2.fromScale(x, 0.5)
	b.Size = UDim2.fromScale(0.46, 1)
	b.BackgroundColor3 = Theme.UI.PanelColor
	b.BackgroundTransparency = 0.1
	Style.round(b, 0.3)
	Style.stroke(b, C.Ink, 2)
	local ar = Instance.new("UIAspectRatioConstraint")
	ar.AspectRatio = 1
	ar.Parent = b
	glyph(b)
	local slash = frame(b, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.1, 0.95), C.Ink, 0.5, 45)
	slash.Name = "Slash"
	slash.ZIndex = 4
	b.Parent = parent
	local function show()
		local A = audio()
		local on = A and A.muted(which) == true
		slash.Visible = on
		b.BackgroundTransparency = if on then 0.45 else 0.1
	end
	b.Activated:Connect(function()
		local A = audio()
		if A then
			A.setMute(which, not A.muted(which))
		end
		show()
		Style.pop(b, 1.15)
	end)
	show()
end

function Mute.Start(gui: ScreenGui, bind: (GuiObject, string) -> ())
	local f = Instance.new("Frame")
	f.Name = "Mute"
	f.BackgroundTransparency = 1
	f.Parent = gui
	bind(f, "Mute")
	toggle(f, "Music", 0, "music", noteGlyph)
	toggle(f, "Effects", 0.54, "sfx", speakerGlyph)
end

return Mute
