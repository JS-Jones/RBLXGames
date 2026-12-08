--!strict
--!native
--!optimize 2
--[[
	Sim/Collide: collision primitives and the broadphase for the 2D table sim (internal to Sim, also used by
	Sim/Checks). Owner: gameplay-engineer (WP-Table). Pure: no services.

	Collide.compile(layout): Broadphase                  -- flat collider records + a uniform grid
	Collide.candidates(bp, x, y): { Rec }                -- every static collider within MaxReach of (x, y)
	Collide.recDistance(rec, x, y): (dist, nx, ny)       -- signed distance from (x, y) to the collider SURFACE and
	                                                       the unit normal pointing to the free side
	Collide.flipperFrame(def, deg): (px, py, dx, dy, ux, uy)   -- pivot, axis unit vector, upper-face perpendicular
	Collide.flipper(def, deg, x, y): (dist, nx, ny, u)   -- exact tapered-capsule distance (IQ uneven capsule);
	                                                       u = projection of (x, y) on the axis from the pivot
	Collide.flipperDeg(def, leftDeg): number             -- the table angle of a flipper for the shared left angle
	Collide.MaxReach                                     -- the grid query radius (GIANT radius + margin)
]]

local Collide = {}

export type Rec = {
	t: number, -- 1 = capsule segment, 2 = circle, 3 = arc
	id: string,
	kind: string,
	e: number,
	ax: number,
	ay: number,
	bx: number,
	by: number,
	dx: number,
	dy: number,
	len2: number,
	r: number,
	cx: number,
	cy: number,
	rf: number, -- arc: radius of the solid face
	a0: number, -- arc: start angle (deg)
	span: number, -- arc: angular span (deg)
	knx: number, -- sling kick normal (0, 0 if none)
	kny: number,
	isGate: boolean,
	gnx: number, -- gate: the solid side's normal (up)
	gny: number,
	bid: string, -- bumper id "L" | "R" | "C" | "Nest", or sling side "L" | "R"
	minx: number,
	maxx: number,
	miny: number,
	maxy: number,
}

export type Broadphase = {
	recs: { Rec },
	cell: number,
	x0: number,
	y0: number,
	nx: number,
	ny: number,
	grid: { { Rec } },
}

Collide.MaxReach = 14
local EMPTY: { Rec } = {}

local function blank(id: string, kind: string, e: number): Rec
	return {
		t = 0,
		id = id,
		kind = kind,
		e = e,
		ax = 0,
		ay = 0,
		bx = 0,
		by = 0,
		dx = 0,
		dy = 0,
		len2 = 0,
		r = 0,
		cx = 0,
		cy = 0,
		rf = 0,
		a0 = 0,
		span = 0,
		knx = 0,
		kny = 0,
		isGate = false,
		gnx = 0,
		gny = 0,
		bid = "",
		minx = 0,
		maxx = 0,
		miny = 0,
		maxy = 0,
	}
end

function Collide.compile(layout: any): Broadphase
	local recs: { Rec } = {}
	for _, s in layout.segments do
		local r = blank(s.id, s.kind, s.restitution)
		r.t = 1
		r.ax, r.ay, r.bx, r.by = s.ax, s.ay, s.bx, s.by
		r.dx, r.dy = s.bx - s.ax, s.by - s.ay
		r.len2 = r.dx * r.dx + r.dy * r.dy
		r.r = s.r
		if s.kickNX then
			r.knx, r.kny = s.kickNX, s.kickNY or 0
			r.bid = if s.ax < 0 then "L" else "R"
		end
		if s.kind == "Gate" then
			r.isGate = true
			local len = math.sqrt(r.len2)
			local nx, ny = -r.dy / len, r.dx / len
			if ny < 0 then
				nx, ny = -nx, -ny
			end
			r.gnx, r.gny = nx, ny
		end
		r.minx, r.maxx = math.min(s.ax, s.bx) - s.r, math.max(s.ax, s.bx) + s.r
		r.miny, r.maxy = math.min(s.ay, s.by) - s.r, math.max(s.ay, s.by) + s.r
		table.insert(recs, r)
	end
	for _, c in layout.circles do
		local r = blank(c.id, c.kind, c.restitution)
		r.t = 2
		r.cx, r.cy, r.r = c.x, c.y, c.r
		if c.kind == "Bumper" then
			-- "BumperL" -> "L", "BumperC" -> "C" (BumperC sits on x = 0, so the side of x can't name it)
			local suffix = if string.sub(c.id, 1, 6) == "Bumper" then string.sub(c.id, 7) else ""
			r.bid = if suffix ~= "" then suffix elseif c.x < 0 then "L" else "R"
		elseif c.kind == "NestSkull" then
			r.bid = "Nest"
		end
		r.minx, r.maxx, r.miny, r.maxy = c.x - c.r, c.x + c.r, c.y - c.r, c.y + c.r
		table.insert(recs, r)
	end
	for _, a in layout.arcs do
		local r = blank(a.id, a.kind, a.restitution)
		r.t = 3
		r.cx, r.cy, r.r = a.cx, a.cy, a.r
		r.rf = a.r - 1
		r.a0 = a.fromDeg
		r.span = (a.toDeg - a.fromDeg) % 360
		r.minx, r.maxx, r.miny, r.maxy = a.cx - a.r - 1, a.cx + a.r + 1, a.cy - a.r - 1, a.cy + a.r + 1
		table.insert(recs, r)
	end

	local b = layout.bounds
	local cell = 16
	local x0, y0 = b.x0 - 32, b.y0 - 32
	local nx = math.ceil((b.x1 - b.x0 + 64) / cell)
	local ny = math.ceil((b.y1 - b.y0 + 64) / cell)
	local grid: { { Rec } } = table.create(nx * ny)
	for i = 1, nx * ny do
		grid[i] = {}
	end
	local reach = Collide.MaxReach
	for _, r in recs do
		local cx0 = math.max(0, math.floor((r.minx - reach - x0) / cell))
		local cx1 = math.min(nx - 1, math.floor((r.maxx + reach - x0) / cell))
		local cy0 = math.max(0, math.floor((r.miny - reach - y0) / cell))
		local cy1 = math.min(ny - 1, math.floor((r.maxy + reach - y0) / cell))
		for gy = cy0, cy1 do
			for gx = cx0, cx1 do
				table.insert(grid[gy * nx + gx + 1], r)
			end
		end
	end
	return { recs = recs, cell = cell, x0 = x0, y0 = y0, nx = nx, ny = ny, grid = grid }
end

function Collide.candidates(bp: Broadphase, x: number, y: number): { Rec }
	local gx = (x - bp.x0) // bp.cell
	local gy = (y - bp.y0) // bp.cell
	if gx < 0 or gy < 0 or gx >= bp.nx or gy >= bp.ny or gx ~= gx or gy ~= gy then
		return EMPTY
	end
	return bp.grid[gy * bp.nx + gx + 1]
end

function Collide.recDistance(r: Rec, x: number, y: number): (number, number, number)
	local kind = r.t
	if kind == 1 then
		local t = 0
		if r.len2 > 0 then
			t = ((x - r.ax) * r.dx + (y - r.ay) * r.dy) / r.len2
			if t < 0 then
				t = 0
			elseif t > 1 then
				t = 1
			end
		end
		local qx, qy = x - (r.ax + r.dx * t), y - (r.ay + r.dy * t)
		local d = math.sqrt(qx * qx + qy * qy)
		if d < 1e-9 then
			local len = math.sqrt(r.len2)
			if len < 1e-9 then
				return -r.r, 0, 1
			end
			return -r.r, -r.dy / len, r.dx / len
		end
		return d - r.r, qx / d, qy / d
	elseif kind == 2 then
		local qx, qy = x - r.cx, y - r.cy
		local d = math.sqrt(qx * qx + qy * qy)
		if d < 1e-9 then
			return -r.r, 0, 1
		end
		return d - r.r, qx / d, qy / d
	else
		local qx, qy = x - r.cx, y - r.cy
		local deg = math.deg(math.atan2(qy, qx))
		if (deg - r.a0) % 360 > r.span then
			return math.huge, 0, 1
		end
		local d = math.sqrt(qx * qx + qy * qy)
		if d < 1e-9 then
			return r.rf, 0, 1
		end
		return r.rf - d, -qx / d, -qy / d
	end
end

function Collide.flipperDeg(def: any, leftDeg: number): number
	if def.side == "L" then
		return leftDeg
	end
	return 180 - leftDeg
end

function Collide.flipperFrame(def: any, deg: number): (number, number, number, number, number, number)
	local a = math.rad(deg)
	local dx, dy = math.cos(a), math.sin(a)
	-- CCW perpendicular; for the right flipper (pointing left) the upper face is the CW one
	local ux, uy = -dy, dx
	if uy < 0 then
		ux, uy = -ux, -uy
	end
	return def.px, def.py, dx, dy, ux, uy
end

-- Exact distance to a tapered capsule (circle r1 at the pivot, r2 at the tip, tangent sides).
function Collide.flipper(def: any, deg: number, x: number, y: number): (number, number, number, number)
	local px, py, dx, dy, ux, uy = Collide.flipperFrame(def, deg)
	local h = def.length
	local r1, r2 = def.pivotR, def.tipR
	local rx, ry = x - px, y - py
	local u = rx * dx + ry * dy
	local v = rx * ux + ry * uy
	local av = math.abs(v)
	local sv = if v >= 0 then 1 else -1
	local b = (r1 - r2) / h
	local a = math.sqrt(1 - b * b)
	local k = -b * av + a * u
	if k < 0 then
		local d = math.sqrt(rx * rx + ry * ry)
		if d < 1e-9 then
			return -r1, ux, uy, u
		end
		return d - r1, rx / d, ry / d, u
	elseif k > a * h then
		local tx, ty = rx - dx * h, ry - dy * h
		local d = math.sqrt(tx * tx + ty * ty)
		if d < 1e-9 then
			return -r2, ux, uy, u
		end
		return d - r2, tx / d, ty / d, u
	end
	local dist = a * av + b * u - r1
	local nx = dx * b + ux * a * sv
	local ny = dy * b + uy * a * sv
	return dist, nx, ny, u
end

return Collide
