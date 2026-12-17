--!strict
--[[
	Models/Mk: tiny shared helpers for the model builders (internal; use Models/init). Copied from game 002.
	Every part is made ANCHORED here; Mk.finish welds the model to its PrimaryPart (Lib.Build.weldAll) and applies
	the caller's `anchored` option (default false), so every builder follows the studio model rules. Anchored
	(static world) models skip the welds: nothing moves them, and the vein / gate code edits parts one by one.

	Mk.Util, Mk.NeonSign, Mk.Theme, Mk.C (colours), Mk.M (materials), Mk.KitTheme (theme for Kit World builders)
	Mk.block(parent, name, size, cf, color, material?, solid?): Part
	Mk.wedge(parent, name, size, cf, color, material?, solid?): WedgePart
	Mk.ball(parent, name, d, cf, color, material?, solid?): Part
	Mk.cyl(parent, name, length, d, cf, color, material?, solid?): Part   axis = the CFrame's X axis
	Mk.neon(parent, name, size, cf, color, transparency?): Part
	Mk.beam(parent, name, a, b, w, h, color, material?, solid?, up?): Part   a block from a to b (any slope), w wide
	Mk.finish(model, primary, opts?): Model
	Mk.ramp(parent, name, low, high, width, color, material?, solid?): WedgePart
		a wedge ramp: `low` = centre of its bottom (front) edge, `high` = centre of its top (back) edge
	Mk.cwedge(parent, name, size, cf, color, material?, solid?): CornerWedgePart
	Mk.quiet(part)                       no collide / query / touch, no shadow
	Mk.board(part, name, offset, size, maxDistance?): BillboardGui
	Mk.text(parent, name, text, color, pos, size, font?): TextLabel   (stroked, scaled; pos/size in scale)
	Mk.surface(part, face, lines, colors?): SurfaceGui "Gui" with TextLabels Line1..n
	Mk.money(n): string                  "$1.2K" (K, M, B, T, Qa)
	Mk.pivotAt(model, primary, cf)       sets primary.PivotOffset so the model's pivot is the world CFrame cf
]]

local RS = game:GetService("ReplicatedStorage")
local Shared = script.Parent.Parent

local Lib = RS:WaitForChild("Lib")
local Kit = Lib:WaitForChild("Kit")
local World = Kit:WaitForChild("World")
local Util: any = require(World:WaitForChild("Util") :: ModuleScript)
local NeonSign: any = require(World:WaitForChild("NeonSign") :: ModuleScript)
local Build: any = require(Lib:WaitForChild("Build") :: ModuleScript)
local Theme: any = require(Shared:WaitForChild("Theme") :: ModuleScript)

local Mk = {}

Mk.Util = Util
Mk.NeonSign = NeonSign
Mk.Build = Build
Mk.Theme = Theme
Mk.C = Theme.Colors
Mk.M = Theme.Materials
Mk.KitTheme = Util.theme(Theme)

local function props(name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): { [string]: any }
	return { Name = name, Size = size, CFrame = cf, Color = color, Material = material or Theme.Materials.Default }
end

function Mk.block(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?,
	solid: boolean?
): Part
	local p = props(name, size, cf, color, material)
	if solid == false then
		return Util.deco(parent, p)
	end
	return Util.part(parent, p)
end

function Mk.wedge(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?,
	solid: boolean?
): WedgePart
	return Util.wedge(parent, props(name, size, cf, color, material), solid ~= false)
end

function Mk.ball(parent: Instance, name: string, d: number, cf: CFrame, color: Color3, material: Enum.Material?, solid: boolean?): Part
	return Util.ball(parent, props(name, Vector3.new(d, d, d), cf, color, material), solid ~= false)
end

-- A cylinder whose axis is the CFrame's X axis (Roblox's native cylinder axis).
function Mk.cyl(
	parent: Instance,
	name: string,
	length: number,
	d: number,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?,
	solid: boolean?
): Part
	local p = Build.part({
		Name = name,
		Shape = "Cylinder",
		Size = Vector3.new(length, d, d),
		CFrame = cf,
		Color = color,
		Material = material or Theme.Materials.Default,
	})
	if solid == false then
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
	end
	p.Parent = parent
	return p
end

function Mk.neon(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, transparency: number?): Part
	local p = Util.neon(parent, { Name = name, Size = size, CFrame = cf, Color = color })
	p.Transparency = transparency or 0
	return p
end

-- A block whose length runs from a to b (any slope), `w` wide and `h` tall; its TOP face passes through a and b.
function Mk.beam(
	parent: Instance,
	name: string,
	a: Vector3,
	b: Vector3,
	w: number,
	h: number,
	color: Color3,
	material: Enum.Material?,
	solid: boolean?,
	extra: number?
): Part
	local dir = b - a
	local len = dir.Magnitude
	local mid = (a + b) / 2
	local cf = if len > 1e-3 then CFrame.lookAt(mid, b) else CFrame.new(mid)
	cf = cf * CFrame.new(0, -h / 2, 0)
	return Mk.block(parent, name, Vector3.new(w, h, len + (extra or 0)), cf, color, material, solid)
end

function Mk.finish(model: Model, primary: BasePart, opts: { anchored: boolean? }?): Model
	model.PrimaryPart = primary
	if opts and opts.anchored == true then
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true
			end
		end
		return model
	end
	Build.weldAll(model, false)
	return model
end

function Mk.ramp(
	parent: Instance,
	name: string,
	low: Vector3,
	high: Vector3,
	width: number,
	color: Color3,
	material: Enum.Material?,
	solid: boolean?
): WedgePart
	local flat = Vector3.new(high.X - low.X, 0, high.Z - low.Z)
	local len = math.max(flat.Magnitude, 0.2)
	local h = math.max(high.Y - low.Y, 0.2)
	local mid = Vector3.new((low.X + high.X) / 2, low.Y + h / 2, (low.Z + high.Z) / 2)
	-- a WedgePart's tall side is its back (+Z): point -Z at the low end
	local cf = CFrame.lookAt(mid, mid - flat.Unit)
	return Mk.wedge(parent, name, Vector3.new(width, h, len), cf, color, material, solid)
end

function Mk.cwedge(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?,
	solid: boolean?
): CornerWedgePart
	local p = Build.cornerWedge({ Name = name, Size = size, CFrame = cf, Color = color, Material = material or Theme.Materials.Default })
	if solid == false then
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
	end
	p.Parent = parent
	return p
end

function Mk.quiet(p: BasePart)
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
end

function Mk.board(part: Instance, name: string, offset: Vector3, size: Vector2, maxDistance: number?): BillboardGui
	local bb = Instance.new("BillboardGui")
	bb.Name = name
	bb.Size = UDim2.new(size.X, 0, size.Y, 0)
	bb.StudsOffset = offset
	bb.LightInfluence = 0
	bb.MaxDistance = maxDistance or 80
	bb.AlwaysOnTop = false
	bb.Parent = part
	return bb
end

function Mk.text(parent: Instance, name: string, text: string, color: Color3, pos: UDim2, size: UDim2, font: Enum.Font?): TextLabel
	local t = Instance.new("TextLabel")
	t.Name = name
	t.BackgroundTransparency = 1
	t.Position = pos
	t.Size = size
	t.Font = font or Theme.UI.Font
	t.TextScaled = true
	t.Text = text
	t.TextColor3 = color
	local st = Instance.new("UIStroke")
	st.Color = Theme.UI.TextStroke
	st.Thickness = 2
	st.Parent = t
	t.Parent = parent
	return t
end

function Mk.surface(part: BasePart, face: Enum.NormalId, lines: { string }, colors: { Color3 }?): SurfaceGui
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Gui"
	gui.Face = face
	gui.LightInfluence = 0
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 30
	local n = #lines
	for i, line in lines do
		local c = (colors and colors[i]) or Theme.Colors.Text
		local h = if n == 1 then 0.9 elseif i == 1 then 0.55 else 0.4 / (n - 1)
		local y = if n == 1 then 0.05 elseif i == 1 then 0.04 else 0.6 + (i - 2) * h
		Mk.text(gui, "Line" .. i, line, c, UDim2.fromScale(0.04, y), UDim2.fromScale(0.92, h))
	end
	gui.Parent = part
	return gui
end

local SUFFIX = { "", "K", "M", "B", "T", "Qa", "Qi" }
function Mk.money(n: number): string
	local v = math.max(0, n)
	local i = 1
	while v >= 1000 and i < #SUFFIX do
		v /= 1000
		i += 1
	end
	local s
	if i == 1 then
		s = tostring(math.floor(v + 0.5))
	elseif v >= 100 then
		s = tostring(math.floor(v))
	elseif v >= 10 then
		s = string.format("%.1f", math.floor(v * 10) / 10)
	else
		s = string.format("%.2f", math.floor(v * 100) / 100)
	end
	if string.find(s, ".", 1, true) then
		s = string.gsub(s, "0+$", "") :: string
		s = string.gsub(s, "%.$", "") :: string
	end
	return "$" .. s .. SUFFIX[i]
end

function Mk.pivotAt(_model: Model, primary: BasePart, cf: CFrame)
	primary.PivotOffset = primary.CFrame:ToObjectSpace(cf)
end

return Mk
