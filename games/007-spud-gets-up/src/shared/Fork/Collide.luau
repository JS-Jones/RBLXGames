--!strict
--!native
--!optimize 2
--[[
	Fork/Collide: static 2D terrain for the fork sim (adapted from game 001's Sim/Collide). Owner: gameplay-engineer.
	Pure: no services, no trig, no clocks. Terrain = convex polygons (counter-clockwise), each with a
	material (the surface: friction) and a class (grip | slip | rot | spring | root: what HOLD does).

	Collide.compile(polys: { Poly }, materials): World     -- normals, bounds and a uniform grid (CellSize studs)
	Collide.query(world, minX, minY, maxX, maxY): { number } -- polygon indices whose bounds touch the box (a reused list)
	Collide.pointPoly(world, i, x, y): (dist, nx, ny)       -- signed distance from (x, y) to polygon i (negative inside)
	                                                          and the unit normal pointing out of the polygon
	Collide.inside(world, x, y, margin?): number?            -- the first polygon containing (x, y) deeper than margin
	Collide.shaftPoly(world, i, ax, ay, bx, by, pax, pay, pbx, pby, r): (pen, nx, ny, u)
	    -- the swept-wedge shaft test (design/advice.md 4): the deepest vertex of polygon i that is within r of the
	       segment A-B, or that crossed from one side of the previous segment PA-PB to the other. pen > 0 means a
	       contact; (nx, ny) is the direction the shaft must move, u in [0, 1] is where along A-B.
]]

local Collide = {}

Collide.CellSize = 8

export type Poly = { verts: { number }, mat: string, class: string?, id: string? }

export type World = {
	n: number,
	vx: { { number } },
	vy: { { number } },
	nx: { { number } },
	ny: { { number } },
	minX: { number },
	minY: { number },
	maxX: { number },
	maxY: { number },
	mat: { string },
	friction: { number },
	kind: { string },
	id: { string },
	grid: { [number]: { number } },
	stamp: { number },
	stampN: number,
	out: { number },
}

local function cellKey(cx: number, cy: number): number
	return (cy + 32768) * 65536 + (cx + 32768)
end

function Collide.compile(polys: { Poly }, materials: { [string]: { friction: number, kind: string } }): World
	local w: World = {
		n = #polys,
		vx = {},
		vy = {},
		nx = {},
		ny = {},
		minX = {},
		minY = {},
		maxX = {},
		maxY = {},
		mat = {},
		friction = {},
		kind = {},
		id = {},
		grid = {},
		stamp = {},
		stampN = 0,
		out = {},
	}
	local cs = Collide.CellSize
	for i, p in polys do
		local vs = p.verts
		local m = #vs // 2
		local xs, ys, nxs, nys = table.create(m), table.create(m), table.create(m), table.create(m)
		local x0, y0, x1, y1 = math.huge, math.huge, -math.huge, -math.huge
		for k = 1, m do
			local x, y = vs[2 * k - 1], vs[2 * k]
			xs[k], ys[k] = x, y
			x0, y0, x1, y1 = math.min(x0, x), math.min(y0, y), math.max(x1, x), math.max(y1, y)
		end
		for k = 1, m do
			local k2 = k % m + 1
			local ex, ey = xs[k2] - xs[k], ys[k2] - ys[k]
			local len = math.sqrt(ex * ex + ey * ey)
			-- counter-clockwise: the outward normal is (ey, -ex)
			nxs[k], nys[k] = ey / len, -ex / len
		end
		w.vx[i], w.vy[i], w.nx[i], w.ny[i] = xs, ys, nxs, nys
		w.minX[i], w.minY[i], w.maxX[i], w.maxY[i] = x0, y0, x1, y1
		local mat = materials[p.mat]
		assert(mat, "unknown material " .. tostring(p.mat))
		w.mat[i], w.friction[i], w.kind[i], w.id[i] = p.mat, mat.friction, p.class or mat.kind, p.id or ("poly" .. i)
		w.stamp[i] = 0
		for cx = math.floor(x0 / cs), math.floor(x1 / cs) do
			for cy = math.floor(y0 / cs), math.floor(y1 / cs) do
				local key = cellKey(cx, cy)
				local list = w.grid[key]
				if not list then
					list = {}
					w.grid[key] = list
				end
				table.insert(list, i)
			end
		end
	end
	return w
end

function Collide.query(w: World, minX: number, minY: number, maxX: number, maxY: number): { number }
	local cs = Collide.CellSize
	local out = w.out
	table.clear(out)
	w.stampN += 1
	local s = w.stampN
	for cx = math.floor(minX / cs), math.floor(maxX / cs) do
		for cy = math.floor(minY / cs), math.floor(maxY / cs) do
			local list = w.grid[cellKey(cx, cy)]
			if list then
				for _, i in list do
					if w.stamp[i] ~= s then
						w.stamp[i] = s
						if w.maxX[i] >= minX and w.minX[i] <= maxX and w.maxY[i] >= minY and w.minY[i] <= maxY then
							table.insert(out, i)
						end
					end
				end
			end
		end
	end
	return out
end

function Collide.pointPoly(w: World, i: number, x: number, y: number): (number, number, number)
	local xs, ys, nxs, nys = w.vx[i], w.vy[i], w.nx[i], w.ny[i]
	local m = #xs
	local best, bk = -math.huge, 1
	for k = 1, m do
		local s = nxs[k] * (x - xs[k]) + nys[k] * (y - ys[k])
		if s > best then
			best, bk = s, k
		end
	end
	if best <= 0 then
		return best, nxs[bk], nys[bk]
	end
	-- outside: the exact distance to the nearest edge or vertex among the edges that face the point
	local bd2, bnx, bny = math.huge, nxs[bk], nys[bk]
	for k = 1, m do
		local s = nxs[k] * (x - xs[k]) + nys[k] * (y - ys[k])
		if s > 0 then
			local k2 = k % m + 1
			local ax, ay = xs[k], ys[k]
			local ex, ey = xs[k2] - ax, ys[k2] - ay
			local t = ((x - ax) * ex + (y - ay) * ey) / (ex * ex + ey * ey)
			if t < 0 then
				t = 0
			elseif t > 1 then
				t = 1
			end
			local dx, dy = x - (ax + ex * t), y - (ay + ey * t)
			local d2 = dx * dx + dy * dy
			if d2 < bd2 then
				bd2 = d2
				if t > 0 and t < 1 then
					bnx, bny = nxs[k], nys[k]
				else
					local d = math.sqrt(d2)
					if d > 1e-9 then
						bnx, bny = dx / d, dy / d
					else
						bnx, bny = nxs[k], nys[k]
					end
				end
			end
		end
	end
	return math.sqrt(bd2), bnx, bny
end

function Collide.inside(w: World, x: number, y: number, margin: number?): number?
	local mg = margin or 0
	local list = Collide.query(w, x, y, x, y)
	for _, i in list do
		local d = Collide.pointPoly(w, i, x, y)
		if d < -mg then
			return i
		end
	end
	return nil
end

function Collide.shaftPoly(
	w: World,
	i: number,
	ax: number,
	ay: number,
	bx: number,
	by: number,
	pax: number,
	pay: number,
	pbx: number,
	pby: number,
	r: number
): (number, number, number, number)
	local dx, dy = bx - ax, by - ay
	local len2 = dx * dx + dy * dy
	if len2 < 1e-9 then
		return 0, 0, 0, 0
	end
	local len = math.sqrt(len2)
	local px, py = -dy / len, dx / len -- the left-hand normal of the shaft now
	local qdx, qdy = pbx - pax, pby - pay
	local qlen2 = qdx * qdx + qdy * qdy
	local qlen = math.sqrt(qlen2)
	local qpx, qpy = 0, 0
	if qlen > 1e-9 then
		qpx, qpy = -qdy / qlen, qdx / qlen
	end
	local xs, ys = w.vx[i], w.vy[i]
	local bestPen, bnx, bny, bu = 0, 0, 0, 0
	for k = 1, #xs do
		local vx, vy = xs[k], ys[k]
		local u = ((vx - ax) * dx + (vy - ay) * dy) / len2
		if u > 0 and u < 1 then
			local dNow = (vx - ax) * px + (vy - ay) * py
			local pen, nx, ny = 0, 0, 0
			local crossed = false
			if qlen > 1e-9 then
				local uPrev = ((vx - pax) * qdx + (vy - pay) * qdy) / qlen2
				if uPrev > -0.05 and uPrev < 1.05 then
					local dPrev = (vx - pax) * qpx + (vy - pay) * qpy
					if dPrev * dNow < 0 and math.abs(dPrev) > 1e-6 then
						crossed = true
						-- move the shaft so the vertex is back on its previous side, r clear
						pen = math.abs(dNow) + r
						if dPrev > 0 then
							nx, ny = -px, -py -- the vertex was on the left: the shaft goes right of it
						else
							nx, ny = px, py
						end
					end
				end
			end
			if not crossed then
				local ad = math.abs(dNow)
				if ad < r then
					pen = r - ad
					if dNow > 0 then
						nx, ny = -px, -py
					else
						nx, ny = px, py
					end
				end
			end
			if pen > bestPen then
				bestPen, bnx, bny, bu = pen, nx, ny, u
			end
		end
	end
	return bestPen, bnx, bny, bu
end

return Collide
