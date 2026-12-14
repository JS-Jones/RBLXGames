--!strict
--[[
	Models/Util: shared helpers for the model builders (internal; other modules use Models/init). Owner: world-builder.
	Copied from 003's Models/Util; adds Util.motor and Util.solidAll.

	Util.add(parent, name, shape, size, cframe, color, material?, role?): BasePart
		shape: "Block" | "Ball" | "Cylinder" | "Wedge" | "Corner". Anchored, CanCollide false, CanQuery/CanTouch false.
		Neon parts get CastShadow = false. role -> attribute "Role".
	Util.solid(part): BasePart           CanCollide + CanQuery on (furniture players stand on or bump into)
	Util.vcyl(x, y, z): CFrame           a vertical cylinder (axis = +Y); size it Vector3.new(height, d, d)
	Util.zcyl(x, y, z): CFrame           a cylinder whose axis runs along Z; size it Vector3.new(length, d, d)
	Util.at(x, y, z, rx?, ry?, rz?): CFrame   degrees
	Util.finish(model, primary, opts?): Model
		PrimaryPart = primary, the pivot = the build-space origin (base centre at y = 0, facing -Z). Then, from opts:
		scale (Model:ScaleTo), anchored (default false: every part welded to the PrimaryPart and unanchored; true:
		every part anchored, no welds), cframe (PivotTo), color (tints parts whose Role is "Tint").
	Util.storeRest(model)                 records each part's pivot-relative CFrame (build scale) as attribute "Rest"
	Util.placeRest(model, part, extra?)   part.CFrame = pivot * (Rest scaled by model:GetScale()) * (extra, scaled)
	Util.motor(part0, part1, pivot: CFrame, name): Motor6D   a joint at `pivot` (model space = world space at build
	                                      time); pose it by setting .Transform (client-local, like an animation)
	Util.ellipsoid(parent, name, size, cf, color, material?, role?): BasePart   a Block with a Sphere SpecialMesh
	                                      (Ball parts are always round; domes, hills, dishes, wings need squashing)
	Util.solidAll(model)                  every part CanCollide + CanQuery (world cover; the World parents it to Solid)
	Util.scaled(cf, s): CFrame            cf with its position multiplied by s
	Util.text(part, face, text, color, opts?): TextLabel   a SurfaceGui text (LightInfluence 0, Theme font)
	Util.frame(parent, pos, size, color, opts?): Frame      a UI Frame in scale units (for drawn art on SurfaceGuis)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Build = require(ReplicatedStorage:WaitForChild("Lib"):WaitForChild("Build") :: ModuleScript)
local Theme = require(script.Parent.Parent.Theme)

local Util = {}

export type Opts = { scale: number?, color: Color3?, anchored: boolean?, cframe: CFrame?, [string]: any }

local rad = math.rad

function Util.at(x: number, y: number, z: number, rx: number?, ry: number?, rz: number?): CFrame
	return CFrame.new(x, y, z) * CFrame.Angles(rad(rx or 0), rad(ry or 0), rad(rz or 0))
end

function Util.vcyl(x: number, y: number, z: number): CFrame
	return CFrame.new(x, y, z) * CFrame.Angles(0, 0, rad(90))
end

function Util.zcyl(x: number, y: number, z: number): CFrame
	return CFrame.new(x, y, z) * CFrame.Angles(0, rad(90), 0)
end

function Util.add(
	parent: Instance,
	name: string,
	shape: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?,
	role: string?
): BasePart
	local p: BasePart
	if shape == "Wedge" then
		p = Build.wedge({})
	elseif shape == "Corner" then
		p = Build.cornerWedge({})
	else
		p = Build.part({ Shape = shape })
	end
	local mat = material or Theme.Materials.Default
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	if mat == Enum.Material.Neon then
		p.CastShadow = false
	end
	if role then
		p:SetAttribute("Role", role)
	end
	p.Parent = parent
	return p
end

function Util.solid(p: BasePart): BasePart
	p.CanCollide = true
	p.CanQuery = true
	return p
end

function Util.motor(part0: BasePart, part1: BasePart, pivot: CFrame, name: string): Motor6D
	local m = Instance.new("Motor6D")
	m.Name = name
	m.Part0 = part0
	m.Part1 = part1
	m.C0 = part0.CFrame:ToObjectSpace(pivot)
	m.C1 = part1.CFrame:ToObjectSpace(pivot)
	m.Parent = part0
	return m
end

function Util.ellipsoid(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?,
	role: string?
): BasePart
	local p = Util.add(parent, name, "Block", size, cf, color, material, role)
	local sm = Instance.new("SpecialMesh")
	sm.MeshType = Enum.MeshType.Sphere
	sm.Parent = p
	return p
end

function Util.solidAll(model: Instance)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 1 and d.Material ~= Enum.Material.ForceField then
			d.CanCollide = true
			d.CanQuery = true
		end
	end
end

function Util.scaled(cf: CFrame, s: number): CFrame
	return cf.Rotation + cf.Position * s
end

function Util.storeRest(model: Model)
	local pivot = model:GetPivot()
	local s = model:GetScale()
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d:SetAttribute("Rest", Util.scaled(pivot:ToObjectSpace(d.CFrame), 1 / s))
		end
	end
end

function Util.placeRest(model: Model, part: BasePart, extra: CFrame?)
	local rest = part:GetAttribute("Rest")
	if typeof(rest) ~= "CFrame" then
		return
	end
	local s = model:GetScale()
	local cf = rest
	if extra then
		cf = extra * rest
	end
	part.CFrame = model:GetPivot() * Util.scaled(cf, s)
end

function Util.finish(model: Model, primary: BasePart, opts: Opts?): Model
	local o: Opts = opts or {}
	model.PrimaryPart = primary
	primary.PivotOffset = primary.CFrame:Inverse()
	if o.color then
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") and d:GetAttribute("Role") == "Tint" then
				d.Color = o.color
			end
		end
	end
	if o.scale and o.scale ~= 1 then
		model:ScaleTo(o.scale)
	end
	if o.anchored then
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true
			end
		end
	else
		Build.weldAll(model, false)
	end
	if o.cframe then
		model:PivotTo(o.cframe)
	end
	return model
end

function Util.text(part: BasePart, face: Enum.NormalId, text: string, color: Color3, opts: { [string]: any }?): TextLabel
	local o = opts or {}
	local gui = Instance.new("SurfaceGui")
	gui.Name = o.name or "Label"
	gui.Face = face
	gui.LightInfluence = 0
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = o.ppu or 40
	gui.Parent = part
	local t = Instance.new("TextLabel")
	t.Name = "Text"
	t.BackgroundTransparency = 1
	t.Size = o.size or UDim2.fromScale(0.92, 0.86)
	t.Position = o.pos or UDim2.fromScale(0.04, 0.07)
	t.Font = o.font or Theme.UI.Font
	t.TextScaled = true
	t.TextWrapped = true
	t.TextColor3 = color
	t.TextStrokeColor3 = o.stroke or Theme.Colors.Ink
	t.TextStrokeTransparency = if o.stroke == false then 1 else 0.4
	t.Rotation = o.rotation or 0
	t.Text = text
	t.Parent = gui
	return t
end

-- a Frame in scale units: pos/size are {x, y} fractions; opts.round (0..1 corner radius scale), opts.rot (deg)
function Util.frame(parent: Instance, pos: { number }, size: { number }, color: Color3, opts: { [string]: any }?): Frame
	local o = opts or {}
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.BackgroundColor3 = color
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(pos[1], pos[2])
	f.Size = UDim2.fromScale(size[1], size[2])
	f.Rotation = o.rot or 0
	f.ZIndex = o.z or 1
	if o.round then
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(o.round, 0)
		c.Parent = f
	end
	f.Parent = parent
	return f
end

return Util
