--!strict
--[[
	Lib.Build: helpers for building things out of Parts.

	Build.part(props): Part
		props: any Part properties plus `Shape` ("Block" | "Ball" | "Cylinder"), `Parent`.
		Defaults: Anchored = true, smooth surfaces, CanCollide = true, Material = SmoothPlastic.
		Example: Build.part({ Size = Vector3.new(4, 1, 4), Position = Vector3.zero, Color = Theme.Colors.Ground })
	Build.wedge(props): WedgePart          -- same defaults
	Build.cornerWedge(props): CornerWedgePart
	Build.model(name, parts, primary?): Model
		Parents the parts to a new Model, sets PrimaryPart (the first part if not given).
	Build.weldAll(model, anchored?): Model
		Welds every BasePart to the PrimaryPart and sets Anchored on all parts (default false, so it can move).
	Build.light(part, color, range?, brightness?): PointLight
	Build.label(part, text, opts?): SurfaceGui
		Puts text on a part face. opts: { Face: Enum.NormalId?, Color: Color3?, Font: Enum.Font?, Background: Color3? }
	Build.ring(center, radius, count, fn(i, cframe)): ()
		Calls fn for `count` evenly spaced points on a horizontal circle, facing outward.
	Build.countParts(root): number
]]

local Build = {}

type Props = { [string]: any }

local function apply(inst: Instance, props: Props)
	local parent = props.Parent
	for key, value in props do
		if key ~= "Parent" then
			(inst :: any)[key] = value
		end
	end
	if parent then
		inst.Parent = parent
	end
end

local function defaults(p: BasePart)
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
end

function Build.part(props: Props): Part
	local p = Instance.new("Part")
	defaults(p)
	local shape = props.Shape
	if type(shape) == "string" then
		p.Shape = (Enum.PartType :: any)[shape]
		props = table.clone(props)
		props.Shape = nil
	end
	apply(p, props)
	return p
end

function Build.wedge(props: Props): WedgePart
	local p = Instance.new("WedgePart")
	defaults(p)
	apply(p, props)
	return p
end

function Build.cornerWedge(props: Props): CornerWedgePart
	local p = Instance.new("CornerWedgePart")
	defaults(p)
	apply(p, props)
	return p
end

function Build.model(name: string, parts: { BasePart }, primary: BasePart?): Model
	local m = Instance.new("Model")
	m.Name = name
	for _, p in parts do
		p.Parent = m
	end
	m.PrimaryPart = primary or parts[1]
	return m
end

function Build.weldAll(model: Model, anchored: boolean?): Model
	local root = model.PrimaryPart
	assert(root, "Build.weldAll: model has no PrimaryPart")
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = anchored == true
			if d ~= root then
				local w = Instance.new("WeldConstraint")
				w.Part0 = root
				w.Part1 = d
				w.Parent = d
			end
		end
	end
	return model
end

function Build.light(part: BasePart, color: Color3, range: number?, brightness: number?): PointLight
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = range or 12
	l.Brightness = brightness or 1.5
	l.Shadows = false
	l.Parent = part
	return l
end

function Build.label(part: BasePart, text: string, opts: { [string]: any }?): SurfaceGui
	local o = opts or {}
	local gui = Instance.new("SurfaceGui")
	gui.Face = o.Face or Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = if o.Background then 0 else 1
	t.BackgroundColor3 = o.Background or Color3.new(0, 0, 0)
	t.TextColor3 = o.Color or Color3.new(1, 1, 1)
	t.Font = o.Font or Enum.Font.GothamBold
	t.TextScaled = true
	t.TextWrapped = true
	t.Text = text
	t.Parent = gui
	gui.Parent = part
	return gui
end

function Build.ring(center: Vector3, radius: number, count: number, fn: (number, CFrame) -> ())
	for i = 1, count do
		local a = (i - 1) / count * math.pi * 2
		local pos = center + Vector3.new(math.cos(a) * radius, 0, math.sin(a) * radius)
		fn(i, CFrame.lookAt(pos, pos + (pos - center)))
	end
end

function Build.countParts(root: Instance): number
	local n = 0
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			n += 1
		end
	end
	return n
end

return Build
