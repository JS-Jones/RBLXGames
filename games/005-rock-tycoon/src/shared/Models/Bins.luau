--!strict
--[[
	Models/Bins: the bin row at the foot of the cliff (owner: world-builder; style.md "Bins", contract §2.3).
	Bins are ALWAYS y 0..8 across x -60..60 in n equal slots (120 / n wide). World-scale, built in place.

	Bins.build(n, values, boost, opts?): Model "Bins"
	        Bin_<i> (i = 1..n, left to right): the Theme.BinColor(i, n) back plate (y 0..8) on the panel face,
	        attribute Bin = i, Value = values[i] x boost, and a SurfaceGui "Gui" (TextLabel "Value", "x2");
	        Divider_<j> (j = 1..n-1): Neon dividers 6 tall across the ball slot. Parts: 2n - 1.
	Bins.labels(n, values, boost, opts?): Model "BinLabels"
	        Value_<i>: a tilted value strip on the Marble plinth in front of bin i, SurfaceGui "Gui" (TextLabel
	        "Value"), facing the fall camera. Parts: n.
	Bins.text(value): string     "x2", "x3.75" (Content.Signs.Bin)
	Bins.x(i, n): (number, number)   centre x and width of bin i of n
	opts: { anchored: boolean? }
]]

local Mk = require(script.Parent.Mk)
local Shared = script.Parent.Parent
local Anchors = require(Shared:WaitForChild("Anchors") :: ModuleScript)
local Content: any = require(Shared:WaitForChild("Content") :: ModuleScript)

type Opts = { anchored: boolean? }

local C, M = Mk.C, Mk.M
local Theme = Mk.Theme
local BL = Theme.BinLook
local B = Anchors.Board

local Bins = {}

function Bins.text(value: number): string
	local s
	if math.abs(value - math.floor(value + 0.5)) < 1e-6 then
		s = tostring(math.floor(value + 0.5))
	else
		s = string.format("%.2f", value)
		s = string.gsub(s, "0+$", "") :: string
		s = string.gsub(s, "%.$", "") :: string
	end
	return string.format(Content.Signs.Bin, s)
end

function Bins.x(i: number, n: number): (number, number)
	local w = (B.Right - B.Left) / n
	return B.Left + w * (i - 0.5), w
end

local function valueGui(part: BasePart, face: Enum.NormalId, text: string, color: Color3)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Gui"
	gui.Face = face
	gui.LightInfluence = 0
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 25
	Mk.text(gui, "Value", text, color, UDim2.fromScale(0.05, 0.08), UDim2.fromScale(0.9, 0.84))
	gui.Parent = part
end

function Bins.build(n: number, values: { number }, boost: number?, opts: Opts?): Model
	local m = Instance.new("Model")
	m.Name = "Bins"
	local k = boost or 1
	local first: BasePart? = nil
	for i = 1, n do
		local cx, w = Bins.x(i, n)
		local v = (values[i] or 1) * k
		local slab = Mk.block(m, "Bin_" .. i, Vector3.new(w - 0.1, B.BinTop, 0.7), CFrame.new(cx, B.BinTop / 2, B.Panel - 0.2), Theme.BinColor(i, n), M.Default)
		slab:SetAttribute("Bin", i)
		slab:SetAttribute("Value", v)
		valueGui(slab, Enum.NormalId.Front, Bins.text(v), BL.LabelText)
		first = first or slab
	end
	local w = (B.Right - B.Left) / n
	for j = 1, n - 1 do
		local x = B.Left + w * j
		local d = Mk.neon(m, "Divider_" .. j, Vector3.new(0.6, BL.DividerHeight, B.Pane - B.Panel), CFrame.new(x, BL.DividerHeight / 2, (B.Panel + B.Pane) / 2), C.Marble)
		Mk.quiet(d)
	end
	local primary = first :: BasePart
	Mk.pivotAt(m, primary, CFrame.new())
	return Mk.finish(m, primary, opts)
end

function Bins.labels(n: number, values: { number }, boost: number?, opts: Opts?): Model
	local m = Instance.new("Model")
	m.Name = "BinLabels"
	local k = boost or 1
	local first: BasePart? = nil
	for i = 1, n do
		local cx, w = Bins.x(i, n)
		local v = (values[i] or 1) * k
		-- tilted 35 degrees back so the top face looks up and out at the fall camera
		local cf = CFrame.new(cx, 0.9, B.Pane + 5) * CFrame.Angles(math.rad(35), 0, 0)
		local strip = Mk.block(m, "Value_" .. i, Vector3.new(w - 0.6, 0.6, 4), cf, Theme.BinColor(i, n), M.Default)
		strip:SetAttribute("Bin", i)
		valueGui(strip, Enum.NormalId.Top, Bins.text(v), BL.LabelText)
		first = first or strip
	end
	local primary = first :: BasePart
	Mk.pivotAt(m, primary, CFrame.new())
	return Mk.finish(m, primary, opts)
end

return Bins
