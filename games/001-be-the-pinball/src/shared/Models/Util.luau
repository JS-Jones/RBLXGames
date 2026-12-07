--!strict
--[[
	Models/Util: shared helpers for the model builders (internal; other modules use Models/init).

	Util.add(model, name, shape, size, cframe, color, material?): BasePart
		shape: "Block" | "Ball" | "Cylinder" | "Wedge" | "Corner". Anchored, CanCollide/CanQuery/CanTouch false.
		Neon, Glass and ForceField parts get CastShadow = false.
	Util.vcyl(pos): CFrame            a vertical cylinder (axis = +Y); size it Vector3.new(height, d, d)
	Util.zcyl(pos): CFrame            a cylinder whose axis runs along Z
	Util.seg(model, name, a, b, thick, height, color, material?, hBase?): Part
		a Block from a to b (Vector3, local space), `thick` wide and `height` tall, bottom at hBase (default 0)
	Util.arrow(model, name, length, thickness, frame, color, material?): WedgePart
		a flat isosceles (right-angled) triangle lying in frame's XZ plane, its tip pointing along frame -Z,
		centred on the frame origin. Thickness runs along frame Y.
	Util.finish(model, primary): Model   PrimaryPart = primary; the pivot = the build-space origin (CFrame.identity)
	Util.fade(part)                       adds the CollectionService CameraFade tag
	Util.role(part, role)                 sets the "Role" attribute that ApplyGhostLook reads
	Util.text(part, face, lines, opts?)   a SurfaceGui (LightInfluence 0, FredokaOne, stroked) with one TextLabel per line
		lines: { { text: string, color: Color3, weight: number? } }
	Util.flatFront(pos): CFrame          a part whose Front face points up (+Y) and reads upright looking up-table (-Z)
	Util.faceZ(pos): CFrame              a part whose Front face points at +Z (toward the viewer), upright
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Build = require(ReplicatedStorage.Lib.Build)
local Theme = require(script.Parent.Parent.Theme)

local Util = {}

local NO_SHADOW = {
	[Enum.Material.Neon] = true,
	[Enum.Material.Glass] = true,
	[Enum.Material.ForceField] = true,
}

function Util.add(
	model: Instance,
	name: string,
	shape: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?
): BasePart
	local p: BasePart
	if shape == "Wedge" then
		p = Build.wedge({})
	elseif shape == "Corner" then
		p = Build.cornerWedge({})
	else
		p = Build.part({ Shape = shape })
	end
	local mat = material or Theme.Materials.Bone
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	if NO_SHADOW[mat] then
		p.CastShadow = false
	end
	p.Parent = model
	return p
end

function Util.vcyl(pos: Vector3): CFrame
	return CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90))
end

function Util.zcyl(pos: Vector3): CFrame
	return CFrame.new(pos) * CFrame.Angles(0, math.rad(90), 0)
end

function Util.seg(
	model: Instance,
	name: string,
	a: Vector3,
	b: Vector3,
	thick: number,
	height: number,
	color: Color3,
	material: Enum.Material?,
	hBase: number?
): BasePart
	local base = hBase or 0
	local a2 = Vector3.new(a.X, 0, a.Z)
	local b2 = Vector3.new(b.X, 0, b.Z)
	local len = (b2 - a2).Magnitude
	local mid = (a2 + b2) / 2 + Vector3.new(0, base + height / 2, 0)
	local cf = if len > 1e-3 then CFrame.lookAt(mid, mid + (b2 - a2)) else CFrame.new(mid)
	return Util.add(model, name, "Block", Vector3.new(thick, height, math.max(len, 0.05)), cf, color, material)
end

-- wedge axes expressed in the arrow frame (see header): X = frame Y, Y = (1,0,1)/sqrt2, Z = (1,0,-1)/sqrt2
local ARROW_ROT = CFrame.fromMatrix(Vector3.zero, Vector3.new(0, 1, 0), Vector3.new(1, 0, 1).Unit, Vector3.new(1, 0, -1).Unit)

function Util.arrow(
	model: Instance,
	name: string,
	length: number,
	thickness: number,
	frame: CFrame,
	color: Color3,
	material: Enum.Material?
): BasePart
	-- legs of length L: tip distance from the hypotenuse = L / sqrt2, base width = L * sqrt2
	local legs = length * math.sqrt(2)
	local cf = frame * CFrame.new(0, 0, length / 2) * ARROW_ROT
	return Util.add(model, name, "Wedge", Vector3.new(thickness, legs, legs), cf, color, material)
end

function Util.finish(model: Model, primary: BasePart): Model
	model.PrimaryPart = primary
	primary.PivotOffset = primary.CFrame:Inverse()
	return model
end

function Util.fade(part: Instance)
	CollectionService:AddTag(part, Theme.Fx.CameraFadeTag)
end

function Util.role(part: Instance, role: string)
	part:SetAttribute("Role", role)
end

function Util.flatFront(pos: Vector3): CFrame
	return CFrame.fromMatrix(pos, Vector3.new(-1, 0, 0), Vector3.new(0, 0, -1), Vector3.new(0, -1, 0))
end

function Util.faceZ(pos: Vector3): CFrame
	return CFrame.new(pos) * CFrame.Angles(0, math.pi, 0)
end

export type Line = { text: string, color: Color3, weight: number? }

function Util.text(
	part: BasePart,
	face: Enum.NormalId,
	lines: { Line },
	opts: { stroke: Color3?, background: Color3?, padding: number? }?
): SurfaceGui
	local o = opts or {}
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Text"
	gui.Face = face
	gui.LightInfluence = 0
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	local s = part.Size
	local maxDim = math.max(s.X, s.Y, s.Z)
	gui.PixelsPerStud = math.clamp(1400 / maxDim, 8, 50)
	gui.Parent = part

	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundTransparency = if o.background then 0 else 1
	frame.BackgroundColor3 = o.background or Theme.Palette.Bark
	frame.BorderSizePixel = 0
	frame.Parent = gui
	local pad = Instance.new("UIPadding")
	local p = UDim.new(o.padding or 0.06, 0)
	pad.PaddingTop = p
	pad.PaddingBottom = p
	pad.PaddingLeft = p
	pad.PaddingRight = p
	pad.Parent = frame
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Vertical
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = frame

	local total = 0
	for _, line in lines do
		total += line.weight or 1
	end
	for i, line in lines do
		local t = Instance.new("TextLabel")
		t.Name = "Line" .. i
		t.LayoutOrder = i
		t.BackgroundTransparency = 1
		t.Size = UDim2.fromScale(1, (line.weight or 1) / math.max(total, 1))
		t.Font = Theme.UI.Font
		t.Text = line.text
		t.TextColor3 = line.color
		t.TextScaled = true
		t.TextWrapped = true
		local stroke = Instance.new("UIStroke")
		stroke.Color = o.stroke or Theme.Palette.Bark
		stroke.Thickness = 3
		stroke.Parent = t
		t.Parent = frame
	end
	return gui
end

return Util
