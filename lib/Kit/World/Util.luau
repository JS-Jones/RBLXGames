--!strict
--[[
	Lib.Kit.World.Util: generic builder helpers for World pieces (lobbies, signs, props), on top of Lib.Build.
	Genre-neutral. Every part made here is ANCHORED. Colours and materials come from a kit Theme (see below).

	Theme (every World builder takes an optional `theme`; missing tokens fall back to Util.DefaultTheme):
		{ Colors = { [token]: Color3 }, Materials = { [token]: Enum.Material }, Font = Enum.Font }
		Colour tokens: Floor, FloorAlt, Trim, Wall, WallDark, Panel, Accent, Glow, Shop, Collection, Play,
		               Gold, Silver, Bronze, Text, TextStroke, Plant, Pot, Spawn
		Material tokens: Floor, Trim, Wall, Panel, Glow, Metal, Plant, Pot
	Util.DefaultTheme                                 the default kit Theme (bright, toy-like; no grey)
	Util.theme(override?): Theme                      merges a partial Theme over the defaults (Colors/Materials per key)
	Util.merge(defaults, override?): table            shallow merge for settings / content tables (copies `defaults`)

	Parts (props are any Part properties; CFrame/Size/Color/Material/Name are the usual ones):
	Util.part(parent, props): Part                    solid: Anchored, CanCollide, smooth surfaces (Lib.Build.part)
	Util.deco(parent, props): Part                    visual only: Anchored, no collide/query/touch
	Util.wedge(parent, props, solid?): WedgePart      visual unless solid = true
	Util.cylinder(parent, props, solid?): Part        a VERTICAL cylinder: pass props.Height + props.Diameter and
	                                                  props.CFrame (its centre); Size/axis are set for you
	Util.ball(parent, props, solid?): Part
	Util.neon(parent, props): Part                    visual Neon part (Material Neon, CastShadow false)
	Util.seg(parent, name, a, b, thick, height, color, material, solid?): Part
	                                                  a block from world point a to b (horizontal), bottom at a.Y
	Util.light(part, color, range?, brightness?): PointLight

	Text and interaction:
	Util.label(part, lines, style?): SurfaceGui       1-3 stroked lines on one face (LightInfluence 0). The first line
	                                                  is the biggest. lines: string | { string }.
		style: { Face: Enum.NormalId?, Color: Color3?, SubColor: Color3?, Stroke: Color3?, Background: Color3?,
		         Font: Enum.Font?, PixelsPerStud: number?, Glow: boolean?, Name: string? }, theme? as 4th arg
	Util.text(part, name, text, color, face?, theme?): TextLabel
	                                                  one glowing TextLabel named `name` (SurfaceGui `name.."Gui"`)
	Util.prompt(part, action, object, kitAction, distance?): ProximityPrompt
	                                                  a ProximityPrompt "KitPrompt" (HoldDuration 0, no line of sight)
	                                                  with attribute KitAction = kitAction

	Placement:
	Util.flatLook(pos, target): CFrame                at pos, upright, facing target horizontally (Front face -> target)
	Util.placeLocal(model, cf)                        moves a model built around its local origin so that origin = cf
	Util.faceToward(part, point): Enum.NormalId       the face whose normal points most toward `point`
	Util.largestPart(root): BasePart?
	Util.orientFront(model, part, dir)                turns the model 180 deg if `part`'s Front points away from dir
	Util.finish(model, primary): Model                sets PrimaryPart (the pivot is the primary part)
	Util.countParts(root): number
	Util.Build                                        Lib.Build itself
]]

local Lib = script.Parent.Parent.Parent
local Build = require(Lib:WaitForChild("Build") :: ModuleScript) :: any

export type Theme = {
	Colors: { [string]: Color3 },
	Materials: { [string]: Enum.Material },
	Font: Enum.Font,
}

export type LabelStyle = {
	Face: Enum.NormalId?,
	Color: Color3?,
	SubColor: Color3?,
	Stroke: Color3?,
	Background: Color3?,
	Font: Enum.Font?,
	PixelsPerStud: number?,
	Glow: boolean?,
	Name: string?,
}

local Util = {}

Util.Build = Build

local DefaultTheme: Theme = {
	Colors = {
		Floor = Color3.fromRGB(62, 74, 120),
		FloorAlt = Color3.fromRGB(76, 90, 142),
		Trim = Color3.fromRGB(250, 240, 220),
		Wall = Color3.fromRGB(96, 70, 150),
		WallDark = Color3.fromRGB(46, 36, 82),
		Panel = Color3.fromRGB(28, 26, 52),
		Accent = Color3.fromRGB(255, 196, 64),
		Glow = Color3.fromRGB(80, 225, 255),
		Shop = Color3.fromRGB(255, 104, 170),
		Collection = Color3.fromRGB(176, 120, 255),
		Play = Color3.fromRGB(70, 240, 140),
		Gold = Color3.fromRGB(255, 205, 60),
		Silver = Color3.fromRGB(205, 218, 235),
		Bronze = Color3.fromRGB(222, 140, 80),
		Text = Color3.fromRGB(255, 250, 240),
		TextStroke = Color3.fromRGB(24, 20, 44),
		Plant = Color3.fromRGB(88, 204, 110),
		Pot = Color3.fromRGB(214, 112, 72),
		Spawn = Color3.fromRGB(255, 220, 120),
	},
	Materials = {
		Floor = Enum.Material.SmoothPlastic,
		Trim = Enum.Material.SmoothPlastic,
		Wall = Enum.Material.SmoothPlastic,
		Panel = Enum.Material.SmoothPlastic,
		Glow = Enum.Material.Neon,
		Metal = Enum.Material.Metal,
		Plant = Enum.Material.Grass,
		Pot = Enum.Material.SmoothPlastic,
	},
	Font = Enum.Font.FredokaOne,
}

Util.DefaultTheme = DefaultTheme

function Util.theme(override: { [string]: any }?): Theme
	local o = override or {}
	local colors = table.clone(DefaultTheme.Colors)
	local materials = table.clone(DefaultTheme.Materials)
	if type(o.Colors) == "table" then
		for k, v in o.Colors do
			if typeof(v) == "Color3" then
				colors[k] = v
			end
		end
	end
	if type(o.Materials) == "table" then
		for k, v in o.Materials do
			if typeof(v) == "EnumItem" then
				materials[k] = v
			end
		end
	end
	local font = if typeof(o.Font) == "EnumItem" then o.Font else DefaultTheme.Font
	return { Colors = colors, Materials = materials, Font = font }
end

function Util.merge(defaults: { [string]: any }, override: { [string]: any }?): { [string]: any }
	local out = table.clone(defaults)
	if override then
		for k, v in override do
			out[k] = v
		end
	end
	return out
end

-- Parts ------------------------------------------------------------------------------------------------------------

local function visual(p: BasePart)
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
end

local function finishPart(p: BasePart, parent: Instance, solid: boolean)
	p.Anchored = true
	if not solid then
		visual(p)
	end
	if p.Material == Enum.Material.Neon or p.Material == Enum.Material.Glass then
		p.CastShadow = false
	end
	p.Parent = parent
end

function Util.part(parent: Instance, props: { [string]: any }): Part
	local p = Build.part(props) :: Part
	finishPart(p, parent, true)
	return p
end

function Util.deco(parent: Instance, props: { [string]: any }): Part
	local p = Build.part(props) :: Part
	finishPart(p, parent, false)
	return p
end

function Util.wedge(parent: Instance, props: { [string]: any }, solid: boolean?): WedgePart
	local p = Build.wedge(props) :: WedgePart
	finishPart(p, parent, solid == true)
	return p
end

function Util.cylinder(parent: Instance, props: { [string]: any }, solid: boolean?): Part
	local q = table.clone(props)
	local h = q.Height or 1
	local d = q.Diameter or 1
	local cf = q.CFrame or CFrame.new()
	q.Height = nil
	q.Diameter = nil
	q.Shape = "Cylinder"
	q.Size = Vector3.new(h, d, d)
	q.CFrame = cf * CFrame.Angles(0, 0, math.rad(90))
	local p = Build.part(q) :: Part
	finishPart(p, parent, solid == true)
	return p
end

function Util.ball(parent: Instance, props: { [string]: any }, solid: boolean?): Part
	local q = table.clone(props)
	q.Shape = "Ball"
	local p = Build.part(q) :: Part
	finishPart(p, parent, solid == true)
	return p
end

function Util.neon(parent: Instance, props: { [string]: any }): Part
	local q = table.clone(props)
	q.Material = Enum.Material.Neon
	local p = Build.part(q) :: Part
	finishPart(p, parent, false)
	p.CastShadow = false
	return p
end

function Util.seg(
	parent: Instance,
	name: string,
	a: Vector3,
	b: Vector3,
	thick: number,
	height: number,
	color: Color3,
	material: Enum.Material,
	solid: boolean?
): Part
	local a2 = Vector3.new(a.X, 0, a.Z)
	local b2 = Vector3.new(b.X, 0, b.Z)
	local len = (b2 - a2).Magnitude
	local mid = (a2 + b2) / 2 + Vector3.new(0, a.Y + height / 2, 0)
	local cf = if len > 1e-3 then CFrame.lookAt(mid, mid + (b2 - a2)) else CFrame.new(mid)
	local props = {
		Name = name,
		Size = Vector3.new(thick, height, math.max(len, 0.05)),
		CFrame = cf,
		Color = color,
		Material = material,
	}
	if solid then
		return Util.part(parent, props)
	end
	return Util.deco(parent, props)
end

function Util.light(part: BasePart, color: Color3, range: number?, brightness: number?): PointLight
	return Build.light(part, color, range, brightness)
end

-- Text and interaction ---------------------------------------------------------------------------------------------

function Util.label(part: BasePart, lines: string | { string }, style: LabelStyle?, theme: Theme?): SurfaceGui
	local st: LabelStyle = style or {}
	local th = theme or DefaultTheme
	local list: { string } = if type(lines) == "string" then { lines } else lines
	local name = st.Name or "KitLabel"
	local existing = part:FindFirstChild(name)
	if existing then
		existing:Destroy()
	end
	local gui = Instance.new("SurfaceGui")
	gui.Name = name
	gui.Face = st.Face or Enum.NormalId.Front
	gui.LightInfluence = 0
	gui.Brightness = if st.Glow then 2 else 1
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	local s = part.Size
	gui.PixelsPerStud = st.PixelsPerStud or math.clamp(1400 / math.max(s.X, s.Y, s.Z), 8, 50)
	gui.ClipsDescendants = true
	gui.ResetOnSpawn = false

	local root = Instance.new("Frame")
	root.Name = "Root"
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundTransparency = if st.Background then 0 else 1
	root.BackgroundColor3 = st.Background or th.Colors.Panel
	root.BorderSizePixel = 0
	root.Parent = gui

	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0.05, 0)
	pad.PaddingRight = UDim.new(0.05, 0)
	pad.PaddingTop = UDim.new(0.07, 0)
	pad.PaddingBottom = UDim.new(0.07, 0)
	pad.Parent = root

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Vertical
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = root

	local weights: { number } = {}
	local total = 0
	for i = 1, #list do
		local w = if i == 1 then 1.7 else 1
		weights[i] = w
		total += w
	end
	for i, line in list do
		local t = Instance.new("TextLabel")
		t.Name = "Line" .. i
		t.LayoutOrder = i
		t.BackgroundTransparency = 1
		t.Size = UDim2.fromScale(1, weights[i] / math.max(total, 1))
		t.Font = st.Font or th.Font
		t.Text = line
		t.TextScaled = true
		t.TextWrapped = true
		t.TextColor3 = if i == 1 then (st.Color or th.Colors.Text) else (st.SubColor or st.Color or th.Colors.Text)
		local stroke = Instance.new("UIStroke")
		stroke.Color = st.Stroke or th.Colors.TextStroke
		stroke.Thickness = 3
		stroke.Parent = t
		t.Parent = root
	end
	gui.Parent = part
	return gui
end

function Util.text(
	part: BasePart,
	name: string,
	text: string,
	color: Color3,
	face: Enum.NormalId?,
	theme: Theme?
): TextLabel
	local th = theme or DefaultTheme
	local old = part:FindFirstChild(name .. "Gui")
	if old then
		old:Destroy()
	end
	local gui = Instance.new("SurfaceGui")
	gui.Name = name .. "Gui"
	gui.Face = face or Enum.NormalId.Front
	gui.LightInfluence = 0
	gui.Brightness = 2
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	local s = part.Size
	gui.PixelsPerStud = math.clamp(1400 / math.max(s.X, s.Y, s.Z), 8, 50)
	gui.ResetOnSpawn = false
	local t = Instance.new("TextLabel")
	t.Name = name
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(0.92, 0.84)
	t.Position = UDim2.fromScale(0.04, 0.08)
	t.Font = th.Font
	t.TextScaled = true
	t.Text = text
	t.TextColor3 = color
	local stroke = Instance.new("UIStroke")
	stroke.Color = th.Colors.TextStroke
	stroke.Thickness = 3
	stroke.Parent = t
	t.Parent = gui
	gui.Parent = part
	return t
end

function Util.prompt(
	part: BasePart,
	action: string,
	object: string,
	kitAction: string,
	distance: number?
): ProximityPrompt
	local p = Instance.new("ProximityPrompt")
	p.Name = "KitPrompt"
	p.ActionText = action
	p.ObjectText = object
	p.HoldDuration = 0
	p.MaxActivationDistance = distance or 10
	p.RequiresLineOfSight = false
	p:SetAttribute("KitAction", kitAction)
	p.Parent = part
	return p
end

-- Placement --------------------------------------------------------------------------------------------------------

function Util.flatLook(pos: Vector3, target: Vector3): CFrame
	local flat = Vector3.new(target.X, pos.Y, target.Z)
	if (flat - pos).Magnitude < 1e-3 then
		return CFrame.new(pos)
	end
	return CFrame.lookAt(pos, flat)
end

function Util.placeLocal(model: Model, cf: CFrame)
	model:PivotTo(cf * model:GetPivot())
end

local FACES = {
	{ Enum.NormalId.Front, Vector3.new(0, 0, -1) },
	{ Enum.NormalId.Back, Vector3.new(0, 0, 1) },
	{ Enum.NormalId.Right, Vector3.new(1, 0, 0) },
	{ Enum.NormalId.Left, Vector3.new(-1, 0, 0) },
	{ Enum.NormalId.Top, Vector3.new(0, 1, 0) },
	{ Enum.NormalId.Bottom, Vector3.new(0, -1, 0) },
}

function Util.faceToward(part: BasePart, point: Vector3): Enum.NormalId
	local dir = point - part.Position
	if dir.Magnitude < 1e-3 then
		return Enum.NormalId.Front
	end
	dir = dir.Unit
	local best, bestDot = Enum.NormalId.Front, -math.huge
	for _, f in FACES do
		local d = part.CFrame:VectorToWorldSpace(f[2]):Dot(dir)
		if d > bestDot then
			best, bestDot = f[1], d
		end
	end
	return best
end

function Util.largestPart(root: Instance): BasePart?
	local best: BasePart? = nil
	local bestArea = -1
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			local s = d.Size
			local area = math.max(s.X * s.Y, s.X * s.Z, s.Y * s.Z)
			if area > bestArea then
				best, bestArea = d, area
			end
		end
	end
	return best
end

function Util.orientFront(model: Model, part: BasePart, dir: Vector3)
	local look = part.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	local want = Vector3.new(dir.X, 0, dir.Z)
	if flat.Magnitude < 1e-3 or want.Magnitude < 1e-3 then
		return
	end
	if flat.Unit:Dot(want.Unit) < 0 then
		local box = model:GetBoundingBox()
		local centre = CFrame.new(box.Position)
		local rel = centre:ToObjectSpace(model:GetPivot())
		model:PivotTo(centre * CFrame.Angles(0, math.pi, 0) * rel)
	end
end

function Util.finish(model: Model, primary: BasePart): Model
	model.PrimaryPart = primary
	return model
end

function Util.countParts(root: Instance): number
	return Build.countParts(root)
end

return Util
