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
	Bins.jackpot(value?, opts?): Model "Jackpot"   the 002 cup look for the x100 centre bin (Gold cheeks + lip, white
	        Neon rim with a light, a "JACKPOT x100" billboard; non-colliding). Pivot = the bin's base centre on the
	        bin row's x axis (z 0). World draws it as the drifting Board.Cup at 15 bins; Bins.build adds it to a centre
	        bin worth >= 100. Parts: 4.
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
	-- a centre bin worth >= 100 wears the Jackpot cup look (the drifting x100 cup at 15 bins is World Board.Cup)
	local c = math.floor((n + 1) / 2)
	if n % 2 == 1 and (values[c] or 1) >= 100 then
		local cup = Bins.jackpot((values[c] or 1) * k, { anchored = true, width = w })
		local cx = Bins.x(c, n)
		cup:PivotTo(CFrame.new(cx, 0, 0))
		cup.Parent = m
	end
	for j = 1, n - 1 do
		local x = B.Left + w * j
		local d = Mk.neon(m, "Divider_" .. j, Vector3.new(0.6, BL.DividerHeight, B.Pane - B.Panel), CFrame.new(x, BL.DividerHeight / 2, (B.Panel + B.Pane) / 2), C.Marble)
		Mk.quiet(d)
	end
	local primary = first :: BasePart
	Mk.pivotAt(m, primary, CFrame.new())
	return Mk.finish(m, primary, opts)
end

function Bins.jackpot(value: number?, opts: { anchored: boolean?, width: number? }?): Model
	local o = opts or {}
	local J = Theme.Jackpot
	local w = o.width or 8
	local m = Instance.new("Model")
	m.Name = "Jackpot"
	-- a Gold cup across the ball slot: two side cheeks, a front lip (all non-colliding: the sim owns the balls)
	local first: BasePart? = nil
	for _, s in { -1, 1 } do
		local p = Mk.block(m, "Cheek", Vector3.new(0.8, B.BinTop + 1, B.Pane - B.Panel + 1), CFrame.new(s * (w / 2 - 0.4), (B.BinTop + 1) / 2, (B.Panel + B.Pane) / 2), J.Body, M.Default)
		Mk.quiet(p)
		first = first or p
	end
	Mk.quiet(Mk.block(m, "Lip", Vector3.new(w, 3, 0.8), CFrame.new(0, 1.5, B.Pane + 0.4), J.Body, M.Default))
	local rim = Mk.neon(m, "Rim", Vector3.new(w + 0.4, 0.4, 0.9), CFrame.new(0, 3.2, B.Pane + 0.4), J.Rim)
	Mk.quiet(rim)
	local l = Mk.Util.light(rim, J.Light, J.LightRange, 1.6)
	l.Name = "Glow"
	local bb = Mk.board(rim, "Label", Vector3.new(0, B.BinTop + 3, 0), Vector2.new(9, 3.6), 260)
	local lines = string.split(string.format(Content.Signs.Jackpot, string.sub(Bins.text(value or 100), 2)), "\n")
	Mk.text(bb, "Title", lines[1] or "JACKPOT", J.Body, UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.5))
	Mk.text(bb, "Value", lines[2] or "", J.Rim, UDim2.fromScale(0, 0.5), UDim2.fromScale(1, 0.5))
	m:SetAttribute("Value", value or 100)
	local primary = first :: BasePart
	Mk.pivotAt(m, primary, CFrame.new())
	return Mk.finish(m, primary, o)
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
