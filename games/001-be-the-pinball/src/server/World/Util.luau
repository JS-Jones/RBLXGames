--!strict
--[[
	World/Util: shared helpers for the World builders (owner: environment-artist).

	Util.Theme, Util.Layout, Util.Content, Util.Config, Util.Build   the shared modules
	Util.Models: any?                                               ReplicatedStorage.Shared.Models (nil until it exists)
	Util.model(name, ...): Model?                                   calls Models[name](...) safely; nil if missing or broken
	Util.placeLocal(model, cf)                                      moves a model built around its local origin to cf
	Util.placeFit(model, tx, ty, yaw?)                              centres a fresh model's footprint on table (tx, ty)
	Util.part(parent, props): Part                                  Build.part + visual-only defaults (no collide/query/touch)
	Util.wedge(parent, props): WedgePart
	Util.tpart(parent, x0, x1, y0, y1, h0, h1, color, material, name?)  a block in TABLE space (tilted with the table)
	Util.tseg(parent, ax, ay, bx, by, width, h0, h1, color, material, name?)  a block along a table segment
	Util.wbox(parent, x0, x1, y0, y1, z0, z1, color, material, name?, yawDeg?)  a world-upright block
	Util.labelFace(part, face, lines, style)                        sign text on a SurfaceGui (LightInfluence 0)
	Util.faceToward(part, point): Enum.NormalId                     the part face whose normal points most at `point`
	Util.largestPart(model): BasePart?
	Util.orientFront(model, part, dir)                              turns a model 180 deg if `part`'s Front faces away from dir
	Util.tableTopWorldY(x, y, h): number                            world Y of a table point
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared", 10) :: Instance
local Lib = ReplicatedStorage:WaitForChild("Lib", 10) :: Instance

local Util = {}

Util.Theme = require(Shared:WaitForChild("Theme", 10) :: ModuleScript) :: any
Util.Layout = require(Shared:WaitForChild("Layout", 10) :: ModuleScript) :: any
Util.Content = require(Shared:WaitForChild("Content", 10) :: ModuleScript) :: any
Util.Config = require(Shared:WaitForChild("Config", 10) :: ModuleScript) :: any
Util.Build = require(Lib:WaitForChild("Build", 10) :: ModuleScript) :: any

local function loadModels(): any?
	local mod = Shared:FindFirstChild("Models")
	if not mod or not mod:IsA("ModuleScript") then
		return nil
	end
	local ok, result = pcall(require, mod)
	if ok and type(result) == "table" then
		return result
	end
	warn("World: Models failed to load: " .. tostring(result))
	return nil
end

Util.Models = loadModels()

local warned: { [string]: boolean } = {}

function Util.model(name: string, ...: any): Model?
	local M = Util.Models
	if not M then
		return nil
	end
	local f = M[name]
	if type(f) ~= "function" then
		return nil
	end
	local ok, result = pcall(f, ...)
	if ok and typeof(result) == "Instance" and result:IsA("Model") then
		return result
	end
	if not warned[name] then
		warned[name] = true
		warn("World: Models." .. name .. " failed: " .. tostring(result))
	end
	return nil
end

-- A model built around its local origin (table pieces in table-local space, scenery at its base centre) is moved
-- rigidly so that its local origin lands on `cf`.
function Util.placeLocal(model: Model, cf: CFrame)
	model:PivotTo(cf * model:GetPivot())
end

-- For a freshly built table piece whose origin convention is uncertain: moves it so the centre of its local bounding
-- box (in the table plane) lands on table (tx, ty), keeping its local heights, then turns it by yawDeg.
function Util.placeFit(model: Model, tx: number, ty: number, yawDeg: number?)
	local box = model:GetBoundingBox()
	local offset = Vector3.new(box.Position.X, 0, box.Position.Z)
	Util.placeLocal(model, Util.Layout.toWorldCFrame(tx, ty, 0, yawDeg or 0) * CFrame.new(-offset))
end

local function visual(p: BasePart)
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
end

function Util.part(parent: Instance, props: { [string]: any }): Part
	local p = Util.Build.part(props)
	visual(p)
	if props.CanCollide ~= nil then
		p.CanCollide = props.CanCollide
	end
	if props.CastShadow ~= nil then
		p.CastShadow = props.CastShadow
	end
	p.Parent = parent
	return p
end

function Util.wedge(parent: Instance, props: { [string]: any }): WedgePart
	local p = Util.Build.wedge(props)
	visual(p)
	p.Parent = parent
	return p
end

function Util.tpart(
	parent: Instance,
	x0: number,
	x1: number,
	y0: number,
	y1: number,
	h0: number,
	h1: number,
	color: Color3,
	material: Enum.Material,
	name: string?
): Part
	local cx, cy, ch = (x0 + x1) / 2, (y0 + y1) / 2, (h0 + h1) / 2
	return Util.part(parent, {
		Name = name or "Block",
		Size = Vector3.new(math.abs(x1 - x0), math.abs(h1 - h0), math.abs(y1 - y0)),
		CFrame = Util.Layout.tableCFrame() * CFrame.new(cx, ch, -cy),
		Color = color,
		Material = material,
	})
end

function Util.tseg(
	parent: Instance,
	ax: number,
	ay: number,
	bx: number,
	by: number,
	width: number,
	h0: number,
	h1: number,
	color: Color3,
	material: Enum.Material,
	name: string?
): Part
	local dx, dy = bx - ax, by - ay
	local len = math.sqrt(dx * dx + dy * dy)
	local yaw = math.atan2(dy, dx)
	return Util.part(parent, {
		Name = name or "Rail",
		Size = Vector3.new(len, h1 - h0, width),
		CFrame = Util.Layout.tableCFrame()
			* CFrame.new((ax + bx) / 2, (h0 + h1) / 2, -(ay + by) / 2)
			* CFrame.Angles(0, yaw, 0),
		Color = color,
		Material = material,
	})
end

function Util.wbox(
	parent: Instance,
	x0: number,
	x1: number,
	y0: number,
	y1: number,
	z0: number,
	z1: number,
	color: Color3,
	material: Enum.Material,
	name: string?,
	yawDeg: number?
): Part
	return Util.part(parent, {
		Name = name or "Rock",
		Size = Vector3.new(math.abs(x1 - x0), math.abs(y1 - y0), math.abs(z1 - z0)),
		CFrame = CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2) * CFrame.Angles(0, math.rad(yawDeg or 0), 0),
		Color = color,
		Material = material,
	})
end

function Util.tableTopWorldY(x: number, y: number, h: number): number
	return Util.Layout.toWorld(x, y, h).Y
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
		local n = part.CFrame:VectorToWorldSpace(f[2])
		local d = n:Dot(dir)
		if d > bestDot then
			best, bestDot = f[1], d
		end
	end
	return best
end

function Util.largestPart(model: Instance): BasePart?
	local best: BasePart? = nil
	local bestArea = -1
	for _, d in model:GetDescendants() do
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

-- Turns `model` 180 degrees about world Y (around its bounding-box centre) if `part`'s Front face points away
-- from the horizontal direction `dir`.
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

export type LabelStyle = {
	Color: Color3?, -- main text colour (default Bone)
	SubColor: Color3?, -- colour of the "- Ranger Pip" line (default BoneShade)
	Stroke: Color3?, -- text stroke (default Bark)
	Background: Color3?, -- nil = transparent
	PixelsPerStud: number?,
	Glow: boolean?, -- full bright (Brightness 2)
}

-- Puts 1-3 lines of sign text on one face of a part. The first line is the biggest; a line starting with "-" is the
-- signature and uses SubColor.
function Util.labelFace(part: BasePart, face: Enum.NormalId, lines: { string }, style: LabelStyle?): SurfaceGui
	local st: LabelStyle = style or {}
	local Theme = Util.Theme
	local existing = part:FindFirstChild("SignText")
	if existing then
		existing:Destroy()
	end
	local gui = Instance.new("SurfaceGui")
	gui.Name = "SignText"
	gui.Face = face
	gui.LightInfluence = 0
	gui.Brightness = if st.Glow then 2 else 1
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = st.PixelsPerStud or 24
	gui.ClipsDescendants = true
	gui.ResetOnSpawn = false

	local root = Instance.new("Frame")
	root.Name = "Root"
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundTransparency = if st.Background then 0 else 1
	root.BackgroundColor3 = st.Background or Theme.Colors.Bark
	root.BorderSizePixel = 0
	root.Parent = gui

	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0.05, 0)
	pad.PaddingRight = UDim.new(0.05, 0)
	pad.PaddingTop = UDim.new(0.06, 0)
	pad.PaddingBottom = UDim.new(0.06, 0)
	pad.Parent = root

	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Vertical
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = root

	-- weights: first line 1.6, others 1, signature 0.8
	local weights: { number } = {}
	local total = 0
	for i, line in lines do
		local w = if i == 1 then 1.6 elseif string.sub(line, 1, 1) == "-" then 0.8 else 1
		weights[i] = w
		total += w
	end
	for i, line in lines do
		local isSig = string.sub(line, 1, 1) == "-"
		local label = Instance.new("TextLabel")
		label.Name = "Line" .. i
		label.LayoutOrder = i
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1, weights[i] / total)
		label.Font = if i == 1 or not isSig then Enum.Font.FredokaOne else Enum.Font.GothamBold
		label.Text = line
		label.TextScaled = true
		label.TextColor3 = if isSig then (st.SubColor or Theme.Colors.BoneShade) else (st.Color or Theme.Colors.Bone)
		label.Parent = root
		local stroke = Instance.new("UIStroke")
		stroke.Color = st.Stroke or Theme.Colors.Bark
		stroke.Thickness = 2
		stroke.Parent = label
	end
	gui.Parent = part
	return gui
end

return Util
