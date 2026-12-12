--!strict
--[[
	Models/Fx: floor telegraphs, the slam shockwave ring and the KO coin (contract v2 §6.3; style.md "Effects").
	Owner: world-builder. Pure builders (safe headless); every part anchored, CanCollide/CanQuery/CanTouch false,
	CastShadow false.

	Models.Telegraph(area): Model    built FROM the Rules.Area (THE decal = THE hit area): { kind = "wedge" | "disc" |
		"trapezoid", cf (flat; forward = -Z of cf), r?, deg?, len?, w0?, w1? }. Fill parts (Neon, named "Fill*",
		Transparency Theme.Fx.Telegraph.<style>.Start) are what the client tweens; the cream border parts are named
		"Outline*" and, for a disc (the Slam), the outer cream ring parts are named "Ring*". Colour: Suction-style blue
		for a trapezoid, red for everything else. The fill lies 0.06 above the area's y, the outline at 0.1.
	Models.Shockwave(r?): Model       a cream Neon ring (32 segments "Ring*") of radius r (default 12) around the
		model pivot (origin). Scale it with Model:ScaleTo(newR / r) as it rolls out.
	Models.Coin(): Model              a gold Metal Cylinder 0.9 x 0.16 (Theme.Fx.Coin), PrimaryPart "Coin".
]]

local Theme = require(script.Parent.Parent.Theme)
local Util = require(script.Parent.Util)

local TF = Theme.Fx.Telegraph
local v = Vector3.new
local rad = math.rad

local Fx = {}

local function style(p: BasePart)
	p.CastShadow = false
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
end

-- a flat triangle a, b, c (in a horizontal plane) from two WedgeParts
local function triangle(parent: Instance, name: string, a: Vector3, b: Vector3, c: Vector3, thick: number, color: Color3, transp: number)
	local ab, ac, bc = b - a, c - a, c - b
	local abd, acd, bcd = ab:Dot(ab), ac:Dot(ac), bc:Dot(bc)
	if abd > acd and abd > bcd then
		c, a = a, c
	elseif acd > bcd and acd > abd then
		a, b = b, a
	end
	ab, ac, bc = b - a, c - a, c - b
	if ab.Magnitude < 1e-4 or ac.Magnitude < 1e-4 or bc.Magnitude < 1e-4 then
		return
	end
	local right = ac:Cross(ab).Unit
	local up = bc:Cross(right).Unit
	local back = bc.Unit
	local height = math.abs(ab:Dot(up))
	for i, spec in { { (a + b) / 2, right, math.abs(ab:Dot(back)), back }, { (a + c) / 2, -right, math.abs(ac:Dot(back)), -back } } do
		local w = Util.add(parent, name .. i, "Wedge", v(thick, height, spec[3] :: number), CFrame.fromMatrix(spec[1] :: Vector3, spec[2] :: Vector3, up, spec[4] :: Vector3), color, TF.Material, "Fill")
		w.Transparency = transp
		style(w)
	end
end

-- a straight flat bar from a to b (width w)
local function bar(parent: Instance, name: string, a: Vector3, b: Vector3, w: number, color: Color3)
	local d = b - a
	if d.Magnitude < 1e-3 then
		return
	end
	local p = Util.add(parent, name, "Block", v(w, TF.Height, d.Magnitude + w * 0.5), CFrame.lookAt((a + b) / 2, b), color, TF.Material, "Outline")
	style(p)
end

local function ring(parent: Instance, prefix: string, centre: CFrame, r: number, w: number, color: Color3, segs: number)
	local prev: Vector3? = nil
	for i = 0, segs do
		local ang = math.pi * 2 * i / segs
		local p = (centre * CFrame.new(math.sin(ang) * r, 0, math.cos(ang) * r)).Position
		if prev then
			bar(parent, prefix .. i, prev, p, w, color)
		end
		prev = p
	end
end

function Fx.Telegraph(area: { [string]: any }): Model
	local m = Instance.new("Model")
	m.Name = "Telegraph"
	local cf: CFrame = area.cf
	local flat = CFrame.new(cf.Position) * CFrame.fromOrientation(0, select(2, cf:ToOrientation()), 0)
	local fillCf = flat * CFrame.new(0, 0.06, 0)
	local lineCf = flat * CFrame.new(0, 0.1, 0)
	local kind = area.kind
	local st = if kind == "trapezoid" then TF.Suction elseif kind == "disc" then TF.Slam else TF.Punch
	local col, t0, outline = st.Color, st.Start, st.Outline
	local thick = TF.Height
	local function P(base: CFrame, x: number, fwd: number): Vector3
		return (base * CFrame.new(x, 0, -fwd)).Position
	end

	if kind == "disc" then
		local r = area.r :: number
		local disc = Util.add(m, "Fill", "Cylinder", v(thick, r * 2, r * 2), fillCf * CFrame.Angles(0, 0, rad(90)), col, TF.Material, "Fill")
		disc.Transparency = t0
		style(disc)
		ring(m, "Outline", lineCf, r, 0.4, outline, 40)
		ring(m, "Ring", lineCf, r + 0.9, (st :: any).RingWidth or 0.6, (st :: any).OuterRing or outline, 40)
	elseif kind == "wedge" then
		local r, deg = area.r :: number, area.deg :: number
		local n = math.max(4, math.ceil(deg / 10))
		local apex = P(fillCf, 0, 0)
		local pts = {}
		for i = 0, n do
			local a = rad(-deg / 2 + deg * i / n)
			table.insert(pts, P(fillCf, math.sin(a) * r, math.cos(a) * r))
		end
		for i = 1, n do
			triangle(m, "Fill" .. i .. "_", apex, pts[i], pts[i + 1], thick, col, t0)
		end
		local lapex = P(lineCf, 0, 0)
		local lpts = {}
		for i = 0, n do
			local a = rad(-deg / 2 + deg * i / n)
			table.insert(lpts, P(lineCf, math.sin(a) * r, math.cos(a) * r))
		end
		bar(m, "OutlineL", lapex, lpts[1], 0.4, outline)
		bar(m, "OutlineR", lapex, lpts[#lpts], 0.4, outline)
		for i = 1, n do
			bar(m, "OutlineArc" .. i, lpts[i], lpts[i + 1], 0.4, outline)
		end
	elseif kind == "trapezoid" then
		local len, w0, w1 = area.len :: number, area.w0 :: number, area.w1 :: number
		local a, b = P(fillCf, -w0 / 2, 0), P(fillCf, w0 / 2, 0)
		local c, d = P(fillCf, w1 / 2, len), P(fillCf, -w1 / 2, len)
		triangle(m, "FillA", a, b, c, thick, col, t0)
		triangle(m, "FillB", a, c, d, thick, col, t0)
		local la, lb = P(lineCf, -w0 / 2, 0), P(lineCf, w0 / 2, 0)
		local lc, ld = P(lineCf, w1 / 2, len), P(lineCf, -w1 / 2, len)
		bar(m, "OutlineNear", la, lb, 0.4, outline)
		bar(m, "OutlineR", lb, lc, 0.4, outline)
		bar(m, "OutlineFar", lc, ld, 0.4, outline)
		bar(m, "OutlineL", ld, la, 0.4, outline)
	end
	local first = m:FindFirstChildWhichIsA("BasePart")
	if first then
		m.PrimaryPart = first
	end
	m.WorldPivot = flat
	return m
end

function Fx.Shockwave(r: number?): Model
	local m = Instance.new("Model")
	m.Name = "Shockwave"
	local s = TF.Slam
	ring(m, "Ring", CFrame.new(0, 0.1, 0), r or 12, 1.0, s.Shockwave, 32)
	local first = m:FindFirstChildWhichIsA("BasePart")
	if first then
		m.PrimaryPart = first
	end
	m.WorldPivot = CFrame.new()
	return m
end

function Fx.Coin(): Model
	local m = Instance.new("Model")
	m.Name = "Coin"
	local c = Theme.Fx.Coin
	local p = Util.add(m, "Coin", "Cylinder", v(c.Size.Y, c.Size.X, c.Size.Z), CFrame.Angles(0, 0, rad(90)), c.Color, c.Material, "Coin")
	style(p)
	return Util.finish(m, p, { anchored = true })
end

return Fx
