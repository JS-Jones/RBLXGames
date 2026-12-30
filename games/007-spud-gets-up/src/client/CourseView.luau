--!strict
--[[
	CourseView: draws the course from the SAME convex polygons the fork simulation collides with (ui-engineer).
	Parts for M0 (style.md "The play plane"): each polygon extruded z -3..+3, with the class look of style.md:
	  grip  matte fallback material, a GripHoney top lip with 0.3 teeth every 0.8 studs (the cracker edge)
	  slip  glossy fallback material + reflectance, a smooth SlipIce lip, two diagonal shine streaks every 4 studs
	  rot   RotGrey fabric, a drooping lip; spring SpringMint fabric with a bulge lip; root RootBrown
	  every polygon: a 0.25 Ink edge line around its front face
	plus one backdrop wall (zone 1 BlushPink pushed toward the zone shadow) far behind the play plane.
	Rectangles are one Part; other convex polygons are triangle fans of WedgePart pairs (CourseView.triangle).

	CourseView.build(course, parent, opts?): Folder   idempotent per parent (replaces its old "Course" folder)
	    opts { backdropZ, wall, shadow }: the backdrop's depth and zone colours (the streamer builds one per zone)
	CourseView.triangle(a, b, c, depth, props): (WedgePart, WedgePart)   a triangle in the world XY plane
	CourseView.partCount(folder): number
]]

local Plane = require(script.Parent.Plane)

local CourseView = {}

local Theme: any = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Theme"))

local DEPTH = Theme.PlayPlane.SurfaceBack - Theme.PlayPlane.SurfaceFront
local FRONT = Theme.PlayPlane.SurfaceFront
local LIP = Theme.PlayPlane.LipThickness
local EDGE = Theme.PlayPlane.EdgeLine.Width
local INK = Theme.Colors.Ink
local MAX_TEETH = 220

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, cls: string?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	if cls then
		p:SetAttribute("Class", cls)
	end
	p.Parent = parent
	return p
end

local function wedge(parent: Instance, props: { [string]: any }): WedgePart
	local w = Instance.new("WedgePart")
	w.Anchored = true
	w.CanCollide = false
	w.CanQuery = false
	w.CanTouch = false
	w.CastShadow = false
	w.TopSurface = Enum.SurfaceType.Smooth
	w.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props do
		(w :: any)[k] = v
	end
	w.Parent = parent
	return w
end

-- A triangle (world points in one XY plane) as two right-angled wedges, `depth` thick, centred on the plane.
function CourseView.triangle(a: Vector3, b: Vector3, c: Vector3, depth: number, props: { [string]: any }, parent: Instance?): (WedgePart, WedgePart)
	-- make a..c the longest edge, b the apex
	local ab, ac, bc = (b - a).Magnitude, (c - a).Magnitude, (c - b).Magnitude
	if ab >= ac and ab >= bc then
		a, b, c = a, c, b
	elseif bc >= ab and bc >= ac then
		a, b, c = b, a, c
	end
	local acv = c - a
	local along = acv.Unit
	local foot = a + along * (b - a):Dot(along)
	local up = (b - foot)
	local hgt = up.Magnitude
	up = if hgt > 1e-6 then up / hgt else Vector3.yAxis
	local normal = up:Cross(along) -- right-handed: normal x up = along
	local p = parent or Instance.new("Folder")
	local l1 = (foot - a).Magnitude
	local l2 = (c - foot).Magnitude
	-- wedge geometry: in its local frame the slope rises from (y-, z-) to (y+, z+): the right angle sits at (y-, z+)
	-- wedge 1: right angle at `foot`, sloped edge from a to b
	local w1 = wedge(p, props)
	w1.Size = Vector3.new(depth, hgt, math.max(l1, 0.001))
	w1.CFrame = CFrame.fromMatrix((a + foot) / 2 + up * hgt / 2, normal, up, along)
	-- wedge 2: right angle at `foot`, sloped edge from c to b
	local w2 = wedge(p, props)
	w2.Size = Vector3.new(depth, hgt, math.max(l2, 0.001))
	w2.CFrame = CFrame.fromMatrix((c + foot) / 2 + up * hgt / 2, -normal, up, -along)
	return w1, w2
end

local function looks(cls: string, surface: string): (Color3, Enum.Material, number)
	local S = Theme.Surfaces[cls] or Theme.Surfaces.grip
	local body = S.Body
	local col = if typeof(body) == "Color3" then body else (body and body[surface]) or Theme.Colors.GripHoney
	local fb = S.Fallback
	local mat = if typeof(fb) == "EnumItem" then fb else (fb and fb[surface]) or Enum.Material.SmoothPlastic
	local refl = (S.Reflectance and S.Reflectance[surface]) or 0
	return col, mat, refl
end

local function isRect(v: { number }): boolean
	if #v ~= 8 then
		return false
	end
	for k = 0, 3 do
		local i = k * 2
		local j = ((k + 1) % 4) * 2
		local m = ((k + 2) % 4) * 2
		local e1x, e1y = v[j + 1] - v[i + 1], v[j + 2] - v[i + 2]
		local e2x, e2y = v[m + 1] - v[j + 1], v[m + 2] - v[j + 2]
		local l = math.sqrt(e1x * e1x + e1y * e1y) * math.sqrt(e2x * e2x + e2y * e2y)
		if l < 1e-9 or math.abs(e1x * e2x + e1y * e2y) / l > 1e-4 then
			return false
		end
	end
	return true
end

local function inside(v: { number }, x: number, y: number, margin: number): boolean
	local n = #v // 2
	for k = 0, n - 1 do
		local ax, ay = v[k * 2 + 1], v[k * 2 + 2]
		local bx, by = v[((k + 1) % n) * 2 + 1], v[((k + 1) % n) * 2 + 2]
		local ex, ey = bx - ax, by - ay
		local l = math.sqrt(ex * ex + ey * ey)
		-- counter-clockwise polygon: inside is to the left of every edge
		if (ex * (y - ay) - ey * (x - ax)) / l < margin then
			return false
		end
	end
	return true
end

-- a strip along the sim edge (x1,y1)->(x2,y2), on the polygon's inner side (n = outward normal), `w` thick
local function strip(parent: Instance, name: string, x1: number, y1: number, x2: number, y2: number, nx: number, ny: number, w: number, z: number, d: number, color: Color3, material: Enum.Material?): Part
	local mx, my = (x1 + x2) / 2 - nx * w / 2, (y1 + y2) / 2 - ny * w / 2
	local len = math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2)
	local ang = Plane.dirAngle(x2 - x1, y2 - y1)
	return part(parent, name, Vector3.new(len, w, d), CFrame.new(Plane.point(mx, my, z)) * CFrame.Angles(0, 0, ang), color, material)
end

local function drawPoly(folder: Instance, poly: any)
	local v: { number } = poly.verts
	local n = #v // 2
	local cls: string = poly.class or "grip"
	local surface: string = poly.mat or "wood"
	local col, mat, refl = looks(cls, surface)
	local m = Instance.new("Model")
	m.Name = tostring(poly.id or "poly")
	m:SetAttribute("Class", cls)
	m:SetAttribute("Surface", surface)
	m.Parent = folder
	-- the body
	if isRect(v) then
		local ax, ay = v[1], v[2]
		local bx, by = v[3], v[4]
		local cx, cy = v[5], v[6]
		local w = math.sqrt((bx - ax) ^ 2 + (by - ay) ^ 2)
		local h = math.sqrt((cx - bx) ^ 2 + (cy - by) ^ 2)
		local mx, my = (ax + cx) / 2, (ay + cy) / 2
		local body = part(m, "Body", Vector3.new(w, h, DEPTH), CFrame.new(Plane.point(mx, my, 0)) * CFrame.Angles(0, 0, Plane.dirAngle(bx - ax, by - ay)), col, mat, cls)
		body.Reflectance = refl
	else
		local props = { Color = col, Material = mat, Reflectance = refl, Name = "Body" }
		local p0 = Plane.point(v[1], v[2], 0)
		for k = 1, n - 2 do
			CourseView.triangle(p0, Plane.point(v[k * 2 + 1], v[k * 2 + 2], 0), Plane.point(v[k * 2 + 3], v[k * 2 + 4], 0), DEPTH, props, m)
		end
	end
	-- edges: the Ink line everywhere, the class lip on the top-facing ones
	local S = Theme.Surfaces[cls] or Theme.Surfaces.grip
	for k = 0, n - 1 do
		local x1, y1 = v[k * 2 + 1], v[k * 2 + 2]
		local x2, y2 = v[((k + 1) % n) * 2 + 1], v[((k + 1) % n) * 2 + 2]
		local ex, ey = x2 - x1, y2 - y1
		local len = math.sqrt(ex * ex + ey * ey)
		if len > 1e-6 then
			local nx, ny = ey / len, -ex / len -- outward for a counter-clockwise polygon
			strip(m, "Edge", x1, y1, x2, y2, nx, ny, EDGE, FRONT - 0.06, 0.1, INK)
			if ny > 0.35 then
				local lipCol = S.Lip or Theme.Colors.GripHoney
				local lip = strip(m, "Lip", x1, y1, x2, y2, nx, ny, LIP, 0, DEPTH + 0.1, lipCol, if cls == "slip" then Enum.Material.SmoothPlastic else mat)
				if cls == "slip" then
					lip.Reflectance = 0.2
				elseif cls == "grip" or cls == "spring" or cls == "root" then
					-- the cracker-edge teeth (grip), the bulge (spring)
					if cls == "spring" then
						local b = strip(m, "Bulge", x1, y1, x2, y2, -nx, -ny, Theme.Surfaces.spring.Bulge or 0.6, 0, DEPTH * 0.9, lipCol, Enum.Material.Fabric)
						b.Shape = Enum.PartType.Block
					else
						local T = Theme.Surfaces.grip.Teeth
						local count = math.min(math.floor(len / T.Spacing), MAX_TEETH)
						for i = 1, count do
							local s = (i - 0.5) / count
							local px, py = x1 + ex * s + nx * T.Height / 2, y1 + ey * s + ny * T.Height / 2
							local tooth = part(m, "Tooth", Vector3.new(T.Spacing * 0.5, T.Height, 0.9), CFrame.new(Plane.point(px, py, FRONT + 0.4)) * CFrame.Angles(0, 0, Plane.dirAngle(ex, ey)), lipCol, Enum.Material.SmoothPlastic)
							tooth.Shape = Enum.PartType.Block
						end
					end
				elseif cls == "rot" then
					-- drooping ends
					for _, e in { 0, 1 } do
						local px, py = x1 + ex * e, y1 + ey * e
						part(m, "Droop", Vector3.new(0.6, Theme.Surfaces.rot.Droop + LIP, DEPTH), CFrame.new(Plane.point(px, py - LIP, 0)), lipCol, Enum.Material.Fabric)
					end
				end
			end
		end
	end
	-- slip: diagonal shine streaks on the front face, every Spacing studs, only where they fit inside
	if cls == "slip" then
		local St = Theme.Surfaces.slip.Streaks
		local minX, minY, maxX, maxY = math.huge, math.huge, -math.huge, -math.huge
		for k = 0, n - 1 do
			minX, maxX = math.min(minX, v[k * 2 + 1]), math.max(maxX, v[k * 2 + 1])
			minY, maxY = math.min(minY, v[k * 2 + 2]), math.max(maxY, v[k * 2 + 2])
		end
		local a = math.rad(St.Angle)
		local x = minX + St.Spacing / 2
		while x < maxX do
			local y = (minY + maxY) / 2
			for _, off in { -0.35, 0.35 } do
				local sx = x + off
				if inside(v, sx, y, 0.9) then
					part(m, "Streak", Vector3.new(St.Width, 1.4, 0.05), CFrame.new(Plane.point(sx, y, FRONT - 0.04)) * CFrame.Angles(0, 0, a), St.Color, Enum.Material.SmoothPlastic)
				end
			end
			x += St.Spacing
		end
	end
end

function CourseView.build(course: any, parent: Instance, opts: { backdropZ: number?, wall: Color3?, shadow: Color3? }?): Folder
	local old = parent:FindFirstChild("Course")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "Course"
	local minX, minY, maxX, maxY = math.huge, math.huge, -math.huge, -math.huge
	for _, poly in course.polys do
		local ok, err = pcall(drawPoly, folder, poly)
		if not ok then
			warn("[CourseView] " .. tostring(poly.id) .. ": " .. tostring(err))
		end
		local v = poly.verts
		for k = 1, #v, 2 do
			minX, maxX = math.min(minX, v[k]), math.max(maxX, v[k])
			minY, maxY = math.min(minY, v[k + 1]), math.max(maxY, v[k + 1])
		end
	end
	-- the backdrop: the kitchen wall far behind the play plane, plus a darker skirting band near the floor
	if minX < maxX then
		local o = opts or {}
		local z = Theme.Zones[1]
		local shadow = o.shadow or z.Shadow
		local wall = (o.wall or z.Wall):Lerp(shadow, 0.18)
		local bz = o.backdropZ or (Theme.PlayPlane.Backdrop[1] + 8)
		local w, h = maxX - minX + 140, maxY - minY + 40
		part(folder, "Backdrop", Vector3.new(w, h, 1), CFrame.new(Plane.point((minX + maxX) / 2, (minY + maxY) / 2, bz)), wall, Enum.Material.SmoothPlastic)
		if minY <= 1 then
			part(folder, "Skirting", Vector3.new(w, 3, 1), CFrame.new(Plane.point((minX + maxX) / 2, 1.5, bz - 0.6)), shadow:Lerp(wall, 0.4), Enum.Material.SmoothPlastic)
		end
	end
	folder.Parent = parent
	return folder
end

function CourseView.partCount(folder: Instance): number
	local n = 0
	for _, d in folder:GetDescendants() do
		if d:IsA("BasePart") then
			n += 1
		end
	end
	return n
end

return CourseView
