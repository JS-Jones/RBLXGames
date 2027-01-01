-- a tiny offline Roblox for the standalone luau CLI (world-builder): Vector3, CFrame, Color3, Enum, Instance, Random;
-- enough to build DayProps and run tests/19_dayprops.luau off a server. Not the real engine: check on a server too.
local V3 = {}
V3.__index = function(v, k)
	if k == "Magnitude" then return math.sqrt(v.X*v.X + v.Y*v.Y + v.Z*v.Z) end
	if k == "Unit" then local m = math.sqrt(v.X*v.X + v.Y*v.Y + v.Z*v.Z); return Vector3.new(v.X/m, v.Y/m, v.Z/m) end
	return V3[k]
end
Vector3 = {}
function Vector3.new(x, y, z) return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0, __v = true }, V3) end
V3.__add = function(a, b) return Vector3.new(a.X+b.X, a.Y+b.Y, a.Z+b.Z) end
V3.__sub = function(a, b) return Vector3.new(a.X-b.X, a.Y-b.Y, a.Z-b.Z) end
V3.__unm = function(a) return Vector3.new(-a.X, -a.Y, -a.Z) end
V3.__mul = function(a, b)
	if type(a) == "number" then return Vector3.new(a*b.X, a*b.Y, a*b.Z) end
	if type(b) == "number" then return Vector3.new(a.X*b, a.Y*b, a.Z*b) end
	return Vector3.new(a.X*b.X, a.Y*b.Y, a.Z*b.Z)
end
V3.__div = function(a, b)
	if type(b) == "number" then return Vector3.new(a.X/b, a.Y/b, a.Z/b) end
	return Vector3.new(a.X/b.X, a.Y/b.Y, a.Z/b.Z)
end
V3.__eq = function(a, b) return a.X == b.X and a.Y == b.Y and a.Z == b.Z end
V3.__tostring = function(a) return string.format("%g, %g, %g", a.X, a.Y, a.Z) end
function V3.Dot(a, b) return a.X*b.X + a.Y*b.Y + a.Z*b.Z end
function V3.Cross(a, b) return Vector3.new(a.Y*b.Z - a.Z*b.Y, a.Z*b.X - a.X*b.Z, a.X*b.Y - a.Y*b.X) end
function V3.Lerp(a, b, t) return a + (b - a) * t end
function V3.Abs(a) return Vector3.new(math.abs(a.X), math.abs(a.Y), math.abs(a.Z)) end
function V3.Max(a, b) return Vector3.new(math.max(a.X,b.X), math.max(a.Y,b.Y), math.max(a.Z,b.Z)) end
function V3.Min(a, b) return Vector3.new(math.min(a.X,b.X), math.min(a.Y,b.Y), math.min(a.Z,b.Z)) end
function V3.FuzzyEq(a, b, e) return (a - b).Magnitude <= (e or 1e-5) end
Vector3.zero = Vector3.new(0, 0, 0)
Vector3.one = Vector3.new(1, 1, 1)
Vector3.xAxis = Vector3.new(1, 0, 0)
Vector3.yAxis = Vector3.new(0, 1, 0)
Vector3.zAxis = Vector3.new(0, 0, 1)

local CF = {}
CF.__index = function(c, k)
	if k == "Position" or k == "p" then return Vector3.new(c.x, c.y, c.z) end
	if k == "X" then return c.x end
	if k == "Y" then return c.y end
	if k == "Z" then return c.z end
	if k == "LookVector" then return Vector3.new(-c.m[3], -c.m[6], -c.m[9]) end
	if k == "RightVector" or k == "XVector" then return Vector3.new(c.m[1], c.m[4], c.m[7]) end
	if k == "UpVector" or k == "YVector" then return Vector3.new(c.m[2], c.m[5], c.m[8]) end
	if k == "ZVector" then return Vector3.new(c.m[3], c.m[6], c.m[9]) end
	if k == "Rotation" then return CFrame.new(0, 0, 0, table.unpack(c.m)) end
	return CF[k]
end
CFrame = {}
local function mk(x, y, z, m) return setmetatable({ x = x, y = y, z = z, m = m }, CF) end
function CFrame.new(a, b, c, ...)
	if a == nil then return mk(0, 0, 0, { 1, 0, 0, 0, 1, 0, 0, 0, 1 }) end
	if type(a) == "table" then
		if b then return CFrame.lookAt(a, b) end
		return mk(a.X, a.Y, a.Z, { 1, 0, 0, 0, 1, 0, 0, 0, 1 })
	end
	local r = { ... }
	if #r == 9 then return mk(a, b, c, r) end
	return mk(a, b, c, { 1, 0, 0, 0, 1, 0, 0, 0, 1 })
end
local function mm(a, b)
	local r = {}
	for i = 0, 2 do
		for j = 0, 2 do
			r[i*3+j+1] = a[i*3+1]*b[j+1] + a[i*3+2]*b[3+j+1] + a[i*3+3]*b[6+j+1]
		end
	end
	return r
end
function CFrame.fromMatrix(p, rx, ry, rz)
	if not rz then rz = rx:Cross(ry).Unit end
	return mk(p.X, p.Y, p.Z, { rx.X, ry.X, rz.X, rx.Y, ry.Y, rz.Y, rx.Z, ry.Z, rz.Z })
end
function CFrame.Angles(rx, ry, rz)
	local cx, sx, cy, sy, cz, sz = math.cos(rx), math.sin(rx), math.cos(ry), math.sin(ry), math.cos(rz), math.sin(rz)
	local X = { 1, 0, 0, 0, cx, -sx, 0, sx, cx }
	local Y = { cy, 0, sy, 0, 1, 0, -sy, 0, cy }
	local Z = { cz, -sz, 0, sz, cz, 0, 0, 0, 1 }
	return mk(0, 0, 0, mm(mm(X, Y), Z))
end
CFrame.fromEulerAnglesXYZ = CFrame.Angles
function CFrame.fromAxisAngle(ax, a)
	local u = ax.Unit
	local c, s, t = math.cos(a), math.sin(a), 1 - math.cos(a)
	local x, y, z = u.X, u.Y, u.Z
	return mk(0, 0, 0, { t*x*x + c, t*x*y - s*z, t*x*z + s*y, t*x*y + s*z, t*y*y + c, t*y*z - s*x, t*x*z - s*y, t*y*z + s*x, t*z*z + c })
end
function CFrame.lookAt(at, target, up)
	up = up or Vector3.yAxis
	local f = (target - at).Unit
	local r = f:Cross(up).Unit
	local u = r:Cross(f)
	return CFrame.fromMatrix(at, r, u, -f)
end
CFrame.identity = CFrame.new()
local function apply(c, v)
	local m = c.m
	return Vector3.new(m[1]*v.X + m[2]*v.Y + m[3]*v.Z + c.x, m[4]*v.X + m[5]*v.Y + m[6]*v.Z + c.y, m[7]*v.X + m[8]*v.Y + m[9]*v.Z + c.z)
end
CF.__mul = function(a, b)
	if getmetatable(b) == CF then
		local p = apply(a, Vector3.new(b.x, b.y, b.z))
		return mk(p.X, p.Y, p.Z, mm(a.m, b.m))
	end
	return apply(a, b)
end
CF.__add = function(a, v) return mk(a.x + v.X, a.y + v.Y, a.z + v.Z, a.m) end
CF.__sub = function(a, v) return mk(a.x - v.X, a.y - v.Y, a.z - v.Z, a.m) end
function CF.Inverse(c)
	local m = c.m
	local t = { m[1], m[4], m[7], m[2], m[5], m[8], m[3], m[6], m[9] }
	local r = mk(0, 0, 0, t)
	local p = apply(r, Vector3.new(-c.x, -c.y, -c.z))
	return mk(p.X, p.Y, p.Z, t)
end
function CF.GetComponents(c) local m = c.m; return c.x, c.y, c.z, m[1], m[2], m[3], m[4], m[5], m[6], m[7], m[8], m[9] end
CF.components = CF.GetComponents
function CF.ToObjectSpace(a, b) return a:Inverse() * b end
function CF.ToWorldSpace(a, b) return a * b end
function CF.PointToWorldSpace(a, v) return a * v end
function CF.PointToObjectSpace(a, v) return a:Inverse() * v end
function CF.VectorToWorldSpace(a, v) return a.Rotation * v end
function CF.VectorToObjectSpace(a, v) return a.Rotation:Inverse() * v end
function CF.FuzzyEq(a, b, e)
	e = e or 1e-5
	local x = { a:GetComponents() }
	local y = { b:GetComponents() }
	for i = 1, 12 do if math.abs(x[i] - y[i]) > e then return false end end
	return true
end
function CF.Lerp(a, b, t) return mk(a.x + (b.x - a.x)*t, a.y + (b.y - a.y)*t, a.z + (b.z - a.z)*t, t < 0.5 and a.m or b.m) end

local C3 = {}
C3.__index = C3
Color3 = {}
function Color3.new(r, g, b) return setmetatable({ R = r or 0, G = g or 0, B = b or 0 }, C3) end
function Color3.fromRGB(r, g, b) return Color3.new(r/255, g/255, b/255) end
function Color3.fromHSV(h, s, v)
	local i = math.floor(h*6); local f = h*6 - i; local p, q, t = v*(1-s), v*(1-f*s), v*(1-(1-f)*s)
	i = i % 6
	if i == 0 then return Color3.new(v, t, p) elseif i == 1 then return Color3.new(q, v, p) elseif i == 2 then return Color3.new(p, v, t)
	elseif i == 3 then return Color3.new(p, q, v) elseif i == 4 then return Color3.new(t, p, v) end
	return Color3.new(v, p, q)
end
function C3.Lerp(a, b, t) return Color3.new(a.R + (b.R - a.R)*t, a.G + (b.G - a.G)*t, a.B + (b.B - a.B)*t) end
UDim2 = { new = function(...) return { ... } end, fromScale = function(x, y) return { x, 0, y, 0 } end, fromOffset = function(x, y) return { 0, x, 0, y } end }
UDim = { new = function(...) return { ... } end }
Vector2 = { new = function(x, y) return { X = x, Y = y } end }
NumberRange = { new = function(...) return { ... } end }
NumberSequence = { new = function(...) return { ... } end }
ColorSequence = { new = function(...) return { ... } end }
ColorSequenceKeypoint = { new = function(...) return { ... } end }
Enum = setmetatable({}, { __index = function(E, cat)
	local c = setmetatable({}, { __index = function(t, item) local v = { Name = item, EnumType = cat }; rawset(t, item, v); return v end })
	rawset(E, cat, c)
	return c
end })

local IS = {
	BasePart = { Part = true, WedgePart = true, CornerWedgePart = true, MeshPart = true },
	PVInstance = { Part = true, WedgePart = true, CornerWedgePart = true, MeshPart = true, Model = true },
	GuiObject = { TextLabel = true, Frame = true, ImageLabel = true },
	Light = { PointLight = true, SpotLight = true, SurfaceLight = true },
	LayerCollector = { SurfaceGui = true, BillboardGui = true },
}
local Inst = {}
local function isBase(o) return IS.BasePart[o.ClassName] == true end
Inst.__index = function(o, k)
	local p = rawget(o, "_p")
	local v = p[k]
	if v ~= nil then return v end
	if k == "Position" and isBase(o) then return p.CFrame.Position end
	if k == "Parent" or k == "PrimaryPart" or k == "PivotOffset" then return nil end
	local m = Inst[k]
	if m then return m end
	for _, c in rawget(o, "_c") do if c.Name == k then return c end end
	error(("%s is not a valid member of %s"):format(tostring(k), o.ClassName), 2)
end
Inst.__newindex = function(o, k, v)
	local p = rawget(o, "_p")
	if k == "Parent" then
		local old = p.Parent
		if old then
			local cs = rawget(old, "_c")
			for i, c in cs do if c == o then table.remove(cs, i) break end end
		end
		p.Parent = v
		if v then table.insert(rawget(v, "_c"), o) end
		return
	end
	if k == "Size" and isBase(o) then
		if p.Shape and p.Shape.Name == "Ball" then
			assert(math.abs(v.X - v.Y) < 1e-4 and math.abs(v.X - v.Z) < 1e-4, "Ball size must be uniform: " .. tostring(v) .. " " .. p.Name)
		elseif p.Shape and p.Shape.Name == "Cylinder" then
			assert(math.abs(v.Y - v.Z) < 1e-4, "Cylinder Y and Z must match: " .. tostring(v) .. " " .. p.Name)
		end
		assert(v.X >= 0.0099 and v.Y >= 0.0099 and v.Z >= 0.0099, "part smaller than 0.01: " .. tostring(v) .. " " .. p.Name)
	end
	if k == "Shape" and p.Size then
		local s = p.Size
		if v.Name == "Ball" then assert(math.abs(s.X - s.Y) < 1e-4 and math.abs(s.X - s.Z) < 1e-4, "Ball set on non-uniform size " .. p.Name) end
		if v.Name == "Cylinder" then assert(math.abs(s.Y - s.Z) < 1e-4, "Cylinder set on bad size " .. p.Name .. " " .. tostring(s)) end
	end
	if k == "Position" and isBase(o) then p.CFrame = p.CFrame - p.CFrame.Position + v return end
	if k == "CFrame" then assert(getmetatable(v) == CF, "CFrame expected") end
	p[k] = v
end
Instance = {}
function Instance.new(class)
	local p = { ClassName = class, Name = class, _attr = {} }
	if IS.BasePart[class] then
		p.Size = Vector3.new(4, 1, 2); p.CFrame = CFrame.new(); p.Transparency = 0; p.Anchored = false; p.CanCollide = true
		p.CanQuery = true; p.CanTouch = true; p.Massless = false; p.Color = Color3.new(0.6, 0.6, 0.6)
		p.Material = Enum.Material.Plastic; p.CastShadow = true; p.Reflectance = 0
		if class == "Part" then p.Shape = Enum.PartType.Block end
	elseif class == "SpecialMesh" then
		p.Scale = Vector3.one; p.Offset = Vector3.zero; p.MeshType = Enum.MeshType.Brick
	elseif class == "Model" then
		p.WorldPivot = CFrame.new()
	end
	return setmetatable({ _p = p, _c = {} }, Inst)
end
function Inst.IsA(o, c) return o.ClassName == c or (IS[c] ~= nil and IS[c][o.ClassName] == true) or c == "Instance" end
function Inst.GetChildren(o) local r = {}; for i, c in rawget(o, "_c") do r[i] = c end; return r end
function Inst.GetDescendants(o)
	local r = {}
	local function walk(x) for _, c in rawget(x, "_c") do table.insert(r, c); walk(c) end end
	walk(o)
	return r
end
function Inst.FindFirstChild(o, n, rec)
	for _, c in rawget(o, "_c") do if c.Name == n then return c end end
	if rec then for _, c in rawget(o, "_c") do local f = c:FindFirstChild(n, true); if f then return f end end end
	return nil
end
function Inst.FindFirstChildWhichIsA(o, cl, rec)
	for _, c in (rec and o:GetDescendants() or o:GetChildren()) do if c:IsA(cl) then return c end end
	return nil
end
function Inst.FindFirstChildOfClass(o, cl) for _, c in rawget(o, "_c") do if c.ClassName == cl then return c end end return nil end
function Inst.WaitForChild(o, n) return o:FindFirstChild(n) end
function Inst.Destroy(o) o.Parent = nil; rawset(o, "_c", {}) end
function Inst.ClearAllChildren(o) for _, c in o:GetChildren() do c.Parent = nil end end
function Inst.Clone(o) error("Clone not mocked") end
function Inst.SetAttribute(o, k, v) rawget(o, "_p")._attr[k] = v end
function Inst.GetAttribute(o, k) return rawget(o, "_p")._attr[k] end
function Inst.GetFullName(o) local p = o.Parent; return (p and p:GetFullName() .. "." or "") .. o.Name end
function Inst.GetPivot(o)
	if o.ClassName == "Model" then
		local pp = rawget(o, "_p").PrimaryPart
		if pp then return pp.CFrame * (rawget(o, "_p").PivotOffset or CFrame.new()) end
		return o.WorldPivot
	end
	return o.CFrame
end
function Inst.PivotTo(o, cf)
	local old = o:GetPivot()
	local d = cf * old:Inverse()
	if o.ClassName == "Model" then
		for _, x in o:GetDescendants() do if isBase(x) then x.CFrame = d * x.CFrame end end
		if not rawget(o, "_p").PrimaryPart then o.WorldPivot = cf end
	else
		o.CFrame = cf
	end
end
function Inst.GetBoundingBox(o) error("GetBoundingBox not mocked") end
workspace = Instance.new("Workspace")
Random = {}
function Random.new(seed)
	local s = (seed or 1) * 7919 + 13
	local r = {}
	function r.NextNumber(_, a, b)
		s = (s * 1103515245 + 12345) % 2147483648
		local u = s / 2147483648
		if a then return a + (b - a) * u end
		return u
	end
	function r.NextInteger(self, a, b) return a + math.floor(self:NextNumber() * (b - a + 1)) end
	return r
end
