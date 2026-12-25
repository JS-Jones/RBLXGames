--!strict
--[[
	UI/Compass: the top-centre heading strip (style.md "Markers and the two targets"; decisions 2 and 13).
	It shows what is ahead of the CAMERA (±Half degrees across the strip):
	  town ticks        every town (Layout.Towns centres, Config fallback) as a pill in its roof colour with its name
	  letter target     SealRed DIAMOND, white envelope glyph, blinks at Markers.Letter.BlinkHz, "Pip 640"
	  buyer target      CoinGold CIRCLE, Ink crate glyph, steady with a slowly spinning rim, "Millwhistle +62 980"
	Off the strip a target pins to the nearest edge and keeps its shape (never hue alone). When both targets are
	within Markers.OnTheWay.AngleDeg of each other, the Hud lights ON THE WAY +.
	Positions come from data (Layout / the callers), never from world instances (streaming-safe).

	Compass.Start(gui, bind, hud)
	Compass.set(kind: "letter" | "buyer", target: { pos: Vector3, label: string? }?)   nil clears it (U2 / U3 feed it)
	Also listens to the local Ctx event "target" { kind, pos?, label? } (same thing, for modules that can't require UI)
]]
local Players = (require(script.Parent.Ctx) :: any).Players
local RunService = (require(script.Parent.Ctx) :: any).RunService

local Ctx = require(script.Parent.Ctx)
local Style = require(script.Parent.Style)
local HudMath = require(script.Parent.HudMath)

local Compass = {}

local Theme = Ctx.Theme
local Content = Ctx.Content
local C = Theme.Colors
local M = Theme.Markers
local CH = Theme.UI.Hud.Compass
local HALF = 75

type Target = { pos: Vector3, label: string? }
local targets: { [string]: Target? } = {}

function Compass.set(kind: string, target: Target?)
	if kind ~= "letter" and kind ~= "buyer" then
		return
	end
	if target ~= nil and typeof(target.pos) ~= "Vector3" then
		return
	end
	targets[kind] = target
end

local function townCentres(): { { id: string, pos: Vector3 } }
	local out = {}
	local L = Ctx.layout()
	local cfgTowns = Ctx.Config.World and Ctx.Config.World.Towns or {}
	for _, id in Theme.TownOrder do
		local pos: Vector3? = nil
		local t = L and L.Towns and L.Towns[id]
		if t and typeof(t.center) == "Vector3" then
			pos = t.center
		elseif cfgTowns[id] then
			pos = cfgTowns[id].center
		end
		if pos then
			table.insert(out, { id = id, pos = pos })
		end
	end
	return out
end

local function marker(parent: Instance, kind: string): (Frame, TextLabel, Frame)
	local spec = if kind == "letter" then M.Letter else M.Buyer
	local holder = Instance.new("Frame")
	holder.Name = kind
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Size = UDim2.fromScale(0.52, 0.52)
	holder.SizeConstraint = Enum.SizeConstraint.RelativeYY
	holder.Position = UDim2.fromScale(0.5, 0.64)
	holder.ZIndex = 6
	holder.Visible = false
	holder.Parent = parent
	local shape = Instance.new("Frame")
	shape.Name = "Shape"
	shape.BackgroundColor3 = spec.Color
	shape.AnchorPoint = Vector2.new(0.5, 0.5)
	shape.Position = UDim2.fromScale(0.5, 0.5)
	shape.ZIndex = 6
	if kind == "letter" then
		shape.Size = UDim2.fromScale(0.72, 0.72)
		shape.Rotation = 45 -- the diamond
		Style.round(shape, 0.12)
	else
		shape.Size = UDim2.fromScale(0.95, 0.95)
		Style.round(shape, 0.5) -- the coin
	end
	Style.stroke(shape, M.Stroke, 2)
	shape.Parent = holder
	-- glyph: an envelope (letter) or a crate (buyer)
	local g = Instance.new("Frame")
	g.Name = "Glyph"
	g.BackgroundColor3 = spec.GlyphColor
	g.AnchorPoint = Vector2.new(0.5, 0.5)
	g.Position = UDim2.fromScale(0.5, 0.5)
	g.Size = if kind == "letter" then UDim2.fromScale(0.46, 0.32) else UDim2.fromScale(0.4, 0.36)
	g.ZIndex = 8
	Style.round(g, 0.15)
	g.Parent = holder
	if kind == "letter" then
		for _, s in { -1, 1 } do
			local f = Instance.new("Frame")
			f.BackgroundColor3 = spec.Color
			f.BorderSizePixel = 0
			f.AnchorPoint = Vector2.new(0.5, 0.5)
			f.Size = UDim2.new(0.6, 0, 0, 2)
			f.Position = UDim2.fromScale(0.5 + s * 0.22, 0.34)
			f.Rotation = s * 30
			f.ZIndex = 9
			f.Parent = g
		end
	else
		local band = Instance.new("Frame")
		band.BackgroundColor3 = spec.Color
		band.BorderSizePixel = 0
		band.Size = UDim2.new(1, 0, 0, 2)
		band.Position = UDim2.fromScale(0, 0.45)
		band.ZIndex = 9
		band.Parent = g
	end
	-- the buyer's spinning rim: a notch on a ring; the letter's blink uses the shape itself
	local rim = Instance.new("Frame")
	rim.Name = "Rim"
	rim.BackgroundTransparency = 1
	rim.AnchorPoint = Vector2.new(0.5, 0.5)
	rim.Position = UDim2.fromScale(0.5, 0.5)
	rim.Size = UDim2.fromScale(1.2, 1.2)
	rim.ZIndex = 7
	rim.Visible = kind == "buyer"
	rim.Parent = holder
	local notch = Instance.new("Frame")
	notch.BackgroundColor3 = C.Ink
	notch.AnchorPoint = Vector2.new(0.5, 0)
	notch.Position = UDim2.fromScale(0.5, 0)
	notch.Size = UDim2.fromScale(0.14, 0.14)
	notch.ZIndex = 7
	Style.round(notch, 0.5)
	notch.Parent = rim
	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.BackgroundTransparency = 1
	label.AnchorPoint = Vector2.new(0, 0.5)
	label.Position = UDim2.new(1.15, 0, 0.5, 0)
	label.Size = UDim2.new(0, 110, 0.8, 0)
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Font = Theme.UI.Font
	label.TextScaled = true
	label.TextColor3 = C.Ink
	label.ZIndex = 9
	label.Parent = holder
	local cap = Instance.new("UITextSizeConstraint")
	cap.MaxTextSize = 16
	cap.Parent = label
	return holder, label, rim
end

function Compass.Start(gui: ScreenGui, bind: (GuiObject, string) -> (), hud: any)
	local strip = Style.panel(gui, "Compass", { color = CH.Back, transparency = CH.BackTransparency })
	strip.ClipsDescendants = false
	bind(strip, "Compass")
	-- centre notch (your heading)
	local mid = Instance.new("Frame")
	mid.Name = "Centre"
	mid.BackgroundColor3 = C.Ink
	mid.BorderSizePixel = 0
	mid.AnchorPoint = Vector2.new(0.5, 0)
	mid.Position = UDim2.fromScale(0.5, 0)
	mid.Size = UDim2.new(0, 3, 1, 0)
	mid.BackgroundTransparency = 0.7
	mid.ZIndex = 5
	mid.Parent = strip
	-- town ticks
	local ticks: { { id: string, pos: Vector3, f: Frame } } = {}
	for _, t in townCentres() do
		local T = Theme.Towns[t.id]
		local f = Instance.new("Frame")
		f.Name = "Town" .. t.id
		f.BackgroundColor3 = if T then T.Roof else C.Cream
		f.AnchorPoint = Vector2.new(0.5, 0)
		f.Size = UDim2.new(0, 64, 0.3, 0)
		f.ZIndex = 3
		Style.round(f, 0.5)
		Style.stroke(f, C.Ink, 1.5)
		local name = (Content.Towns[t.id] and Content.Towns[t.id].Name) or t.id
		local l = Style.text(f, "Name", name, { max = 14, z = 4 })
		l.TextColor3 = C.Ink
		f.Parent = strip
		table.insert(ticks, { id = t.id, pos = t.pos, f = f })
	end
	local letter, letterLabel = marker(strip, "letter")
	local buyer, buyerLabel, buyerRim = marker(strip, "buyer")

	Ctx.on("target", function(d: any)
		if type(d) == "table" and type(d.kind) == "string" then
			Compass.set(d.kind, if typeof(d.pos) == "Vector3" then { pos = d.pos, label = d.label } else nil)
		end
	end)

	local function place(holder: Frame, label: TextLabel, t: Target?, heading: Vector3, from: Vector3): number?
		if not t then
			holder.Visible = false
			return nil
		end
		local rel = HudMath.bearing(heading, from, t.pos)
		local x, on = HudMath.strip(rel, HALF)
		holder.Visible = true
		holder.Position = UDim2.fromScale(x, 0.64)
		local d = HudMath.dist((Vector3.new(t.pos.X, 0, t.pos.Z) - Vector3.new(from.X, 0, from.Z)).Magnitude)
		local base = t.label or ""
		label.Text = if base ~= "" then base .. " " .. d else d
		-- off the strip: the same shape pinned to the edge, a little smaller, its label pointing the way
		holder.Size = if on then UDim2.fromScale(0.52, 0.52) else UDim2.fromScale(0.42, 0.42)
		-- the label sits on the inner side so it stays on the strip (right of the marker, left of it on the right half)
		if x > 0.6 then
			label.AnchorPoint = Vector2.new(1, 0.5)
			label.Position = UDim2.new(-0.15, 0, 0.5, 0)
			label.TextXAlignment = Enum.TextXAlignment.Right
		else
			label.AnchorPoint = Vector2.new(0, 0.5)
			label.Position = UDim2.new(1.15, 0, 0.5, 0)
			label.TextXAlignment = Enum.TextXAlignment.Left
		end
		return rel
	end

	RunService.RenderStepped:Connect(function()
		local ok, err = pcall(function()
			local cam = workspace.CurrentCamera
			if not cam then
				return
			end
			local lv = cam.CFrame.LookVector
			local heading = Vector3.new(lv.X, 0, lv.Z)
			if heading.Magnitude < 1e-3 then
				heading = Vector3.new(0, 0, -1)
			end
			local ch = Players.LocalPlayer.Character
			local root = ch and ch:FindFirstChild("HumanoidRootPart")
			local from = if root and root:IsA("BasePart") then root.Position else cam.CFrame.Position
			for _, t in ticks do
				local rel = HudMath.bearing(heading, from, t.pos)
				local x, on = HudMath.strip(rel, HALF)
				t.f.Visible = on
				t.f.Position = UDim2.fromScale(x, 0.06)
			end
			local a = place(letter, letterLabel, targets.letter, heading, from)
			local b = place(buyer, buyerLabel, targets.buyer, heading, from)
			local tclock = os.clock()
			-- the letter blinks; the buyer's rim spins
			local shape = letter:FindFirstChild("Shape") :: Frame?
			if shape then
				shape.BackgroundTransparency = if (tclock * M.Letter.BlinkHz) % 1 < 0.5 then 0 else 0.45
			end
			buyerRim.Rotation = (tclock * M.Buyer.SpinDegPerSec) % 360
			if hud and type(hud.setOnTheWay) == "function" then
				hud.setOnTheWay(HudMath.onTheWay(a, b, M.OnTheWay.AngleDeg or 25))
			end
		end)
		if not ok then
			Ctx.warnOnce("Compass", err)
		end
	end)
end

return Compass
