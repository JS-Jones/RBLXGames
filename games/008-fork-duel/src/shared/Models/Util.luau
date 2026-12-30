--!strict
--[[
	Models/Util: the node system every 008 model uses (adapted from 007) (owner: world-builder).

	A model = an invisible PrimaryPart "Root" at the authoring origin + parts welded to it (Weld, so C0 can move them).
	Every visible part carries attributes:
		Node  (string)   the node name it belongs to (one node may be several fallback parts)
		Rest  (CFrame)   its rest frame in the model's authoring frame (Weld.C0 at rest)
		BaseSize (Vector3), Alpha (number: its visible Transparency)
	so a cloned model still works (the node table is rebuilt from attributes).

	Util.newModel(name, opts?): (Model, Part)      opts.anchored (default false)
	Util.mesh(model, pack, node, color?): MeshPart?  clone of a Mesh template at its authored frame (nil if not loaded)
	Util.part(model, node, shape, size, rest, color, material?): BasePart
	        shape: "Block" | "Ball" | "Cylinder" | "Ellipsoid" (a Part with a Sphere SpecialMesh, no asset)
	Util.nodes(model): { [string]: { BasePart } }
	Util.has(model, node): boolean
	Util.visible(model, node, on)
	Util.place(model, node, xf, pivot?)            every part of the node: C0 = about(pivot, xf) * Rest
	Util.placePart(part, c0)                        one part: C0 = c0
	Util.scale(model, node, s)                      Size = BaseSize * s (Vector3)
	Util.finish(model, root, anchored, pivotOffset)  anchors the root only (welded parts follow), sets the pivot
	Util.rotBetween(a, b): CFrame                   rotation taking unit vector a to unit vector b
	Util.frameAlong(pos, dir): CFrame               a frame at pos whose +X points along dir
]]

local Mesh = require(script.Parent.Mesh)

local Util = {}

local cache: { [Model]: { [string]: { BasePart } } } = setmetatable({} :: any, { __mode = "k" })

local function weldOf(p: BasePart): Weld?
	local w = p:FindFirstChild("RootWeld")
	return if w and w:IsA("Weld") then w else nil
end

function Util.newModel(name: string, opts: { anchored: boolean? }?): (Model, Part)
	local m = Instance.new("Model")
	m.Name = name
	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = Vector3.new(0.2, 0.2, 0.2)
	root.Transparency = 1
	root.CanCollide = false
	root.CanQuery = false
	root.CanTouch = false
	root.CastShadow = false
	root.Anchored = opts ~= nil and opts.anchored == true
	root.CFrame = CFrame.identity
	root.Parent = m
	m.PrimaryPart = root
	return m, root
end

local function attach(model: Model, node: string, p: BasePart, rest: CFrame)
	local root = model.PrimaryPart :: BasePart
	p.Anchored = false
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CFrame = root.CFrame * rest
	p:SetAttribute("Node", node)
	p:SetAttribute("Rest", rest)
	p:SetAttribute("BaseSize", p.Size)
	p:SetAttribute("Alpha", p.Transparency)
	local w = Instance.new("Weld")
	w.Name = "RootWeld"
	w.Part0 = root
	w.Part1 = p
	w.C0 = rest
	w.C1 = CFrame.identity
	w.Parent = p
	p.Parent = model
	local c = cache[model]
	if c then
		c[node] = c[node] or {}
		table.insert(c[node], p)
	end
end

function Util.mesh(model: Model, pack: string, node: string, color: Color3?): MeshPart?
	local t = Mesh.template(pack, node)
	if not t then
		return nil
	end
	local p = t:Clone()
	p.Name = node
	if color then
		p.Color = color
	end
	attach(model, node, p, t.CFrame)
	return p
end

function Util.part(model: Model, node: string, shape: string, size: Vector3, rest: CFrame, color: Color3, material: Enum.Material?): BasePart
	local p = Instance.new("Part")
	p.Name = node
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = material or Enum.Material.SmoothPlastic
	p.Color = color
	if shape == "Ball" then
		p.Shape = Enum.PartType.Ball
	elseif shape == "Cylinder" then
		p.Shape = Enum.PartType.Cylinder
	end
	p.Size = size
	if shape == "Ellipsoid" then
		local sm = Instance.new("SpecialMesh")
		sm.MeshType = Enum.MeshType.Sphere
		sm.Parent = p
	end
	p.CastShadow = size.Magnitude > 1.2
	attach(model, node, p, rest)
	return p
end

function Util.nodes(model: Model): { [string]: { BasePart } }
	local c = cache[model]
	if c then
		return c
	end
	local t: { [string]: { BasePart } } = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			local n = d:GetAttribute("Node")
			if type(n) == "string" then
				t[n] = t[n] or {}
				table.insert(t[n], d)
			end
		end
	end
	cache[model] = t
	return t
end

function Util.has(model: Model, node: string): boolean
	return Util.nodes(model)[node] ~= nil
end

function Util.visible(model: Model, node: string, on: boolean)
	local list = Util.nodes(model)[node]
	if not list then
		return
	end
	for _, p in list do
		local a = p:GetAttribute("Alpha")
		p.Transparency = if on then (if type(a) == "number" then a else 0) else 1
	end
end

local function about(pivot: Vector3?, xf: CFrame): CFrame
	if not pivot then
		return xf
	end
	return CFrame.new(pivot) * xf * CFrame.new(-pivot)
end

function Util.placePart(p: BasePart, c0: CFrame)
	local w = weldOf(p)
	if w then
		w.C0 = c0
	end
end

function Util.place(model: Model, node: string, xf: CFrame, pivot: Vector3?)
	local list = Util.nodes(model)[node]
	if not list then
		return
	end
	local a = about(pivot, xf)
	for _, p in list do
		local rest = p:GetAttribute("Rest")
		if typeof(rest) == "CFrame" then
			Util.placePart(p, a * rest)
		end
	end
end

function Util.scale(model: Model, node: string, s: Vector3)
	local list = Util.nodes(model)[node]
	if not list then
		return
	end
	for _, p in list do
		local b = p:GetAttribute("BaseSize")
		if typeof(b) == "Vector3" then
			p.Size = b * s
		end
	end
end

function Util.finish(model: Model, root: BasePart, anchored: boolean?, pivotOffset: CFrame?)
	root.Anchored = anchored == true
	root.PivotOffset = pivotOffset or CFrame.identity -- with a PrimaryPart, GetPivot/PivotTo use this
	model.WorldPivot = root.CFrame * root.PivotOffset
end

function Util.rotBetween(a: Vector3, b: Vector3): CFrame
	local axis = a:Cross(b)
	local d = math.clamp(a:Dot(b), -1, 1)
	if axis.Magnitude < 1e-6 then
		return if d > 0 then CFrame.identity else CFrame.Angles(0, math.pi, 0)
	end
	return CFrame.fromAxisAngle(axis.Unit, math.acos(d))
end

function Util.frameAlong(pos: Vector3, dir: Vector3): CFrame
	local x = dir.Unit
	local up = if math.abs(x.Y) > 0.95 then Vector3.zAxis else Vector3.yAxis
	local y = (up - x * up:Dot(x)).Unit
	return CFrame.fromMatrix(pos, x, y)
end

return Util
