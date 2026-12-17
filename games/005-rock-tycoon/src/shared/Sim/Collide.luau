--!strict
--!native
--!optimize 2
--[[
	Sim/Collide: collision primitives and the broadphase for the 2D drop sim (game 002 copy, unchanged; adapted from 001's Sim/Collide:
	capsules and circles only, no flippers or arcs). Owner: gameplay-engineer. Pure: no services.

	Collide.compile(layout): Broadphase        flat collider records from Layout.Pegs (slots: pegs and rev 8 elements,
	                                           circles or capsules; `gone` slots skipped) / Kickers / Walls + a uniform grid
	Rec.el: element code (Collide.El), Rec.pts, Rec.dir, Rec.trig (Portal / Vortex: no collision), Rec.ex / Rec.ey (exit)
	Collide.candidates(bp, x, y): { Rec }      every static collider within MaxReach of (x, y)
	Collide.recDistance(rec, x, y): (dist, nx, ny)   signed distance to the collider SURFACE + the unit normal
	Collide.capsule(ax, ay, bx, by, r, x, y): (dist, nx, ny)   the same for an ad-hoc capsule (the moving cup walls)
	Collide.MaxReach                           grid query radius (ball radius + biggest collider + margin)
	Rec.kind: 1 Peg, 2 Kicker, 3 Wall, 4 Divider, 5 Floor
]]

local Collide = {}

export type Rec = {
	t: number, -- 1 capsule, 2 circle
	id: number,
	kind: number,
	e: number,
	ax: number,
	ay: number,
	dx: number,
	dy: number,
	len2: number,
	r: number,
	minx: number,
	maxx: number,
	miny: number,
	maxy: number,
	el: number,
	pts: number,
	dir: number,
	trig: boolean,
	ex: number,
	ey: number,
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

Collide.MaxReach = 4
Collide.Kind = { Peg = 1, Kicker = 2, Wall = 3, Divider = 4, Floor = 5 }
Collide.El = { Peg = 0, Bumper = 1, Spinner = 2, BouncePad = 3, GoldPeg = 4, Splitter = 5, Portal = 6, CometPeg = 7, Vortex = 8 }
local EMPTY: { Rec } = {}

local function capsuleRec(id: number, kind: number, e: number, ax: number, ay: number, bx: number, by: number, r: number): Rec
	local dx, dy = bx - ax, by - ay
	return {
		t = 1,
		id = id,
		kind = kind,
		e = e,
		ax = ax,
		ay = ay,
		dx = dx,
		dy = dy,
		len2 = dx * dx + dy * dy,
		r = r,
		minx = math.min(ax, bx) - r,
		maxx = math.max(ax, bx) + r,
		miny = math.min(ay, by) - r,
		maxy = math.max(ay, by) + r,
		el = 0,
		pts = 1,
		dir = 1,
		trig = false,
		ex = 0,
		ey = 0,
	}
end

function Collide.compile(layout: any, restitution: { [string]: number }): Broadphase
	local recs: { Rec } = {}
	for _, p in layout.Pegs do
		if p.gone then
			continue
		end
		local r: Rec
		if p.shape == "capsule" then
			r = capsuleRec(p.id, 1, restitution.Peg, p.ax, p.ay, p.bx, p.by, p.r)
		else
			r = {
				t = 2,
				id = p.id,
				kind = 1,
				e = restitution.Peg,
				ax = p.x,
				ay = p.y,
				dx = 0,
				dy = 0,
				len2 = 0,
				r = p.r,
				minx = p.x - p.r,
				maxx = p.x + p.r,
				miny = p.y - p.r,
				maxy = p.y + p.r,
				el = 0,
				pts = 1,
				dir = 1,
				trig = false,
				ex = 0,
				ey = 0,
			}
		end
		r.el = Collide.El[p.el or "Peg"] or 0
		r.pts = p.pts or 1
		r.dir = p.dir or 1
		r.trig = p.trig == true
		if p.exit then
			r.ex, r.ey = p.exit.x, p.exit.y
		end
		table.insert(recs, r)
	end
	for _, k in layout.Kickers do
		table.insert(recs, capsuleRec(k.id, 2, restitution.Kicker, k.ax, k.ay, k.bx, k.by, k.r))
	end
	for _, w in layout.Walls do
		local kind = if w.kind == "Divider" then 4 elseif w.kind == "Floor" then 5 else 3
		local e = if kind == 4 then restitution.Divider elseif kind == 5 then restitution.Floor else restitution.Wall
		table.insert(recs, capsuleRec(w.id, kind, e, w.ax, w.ay, w.bx, w.by, w.r))
	end

	local b = layout.Board
	local cell = 8
	local x0, y0 = b.XMin - 16, b.YMin - 16
	local nx = math.ceil((b.XMax - b.XMin + 32) / cell)
	local ny = math.ceil((b.YMax - b.YMin + 32) / cell)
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
	if gx ~= gx or gy ~= gy or gx < 0 or gy < 0 or gx >= bp.nx or gy >= bp.ny then
		return EMPTY
	end
	return bp.grid[gy * bp.nx + gx + 1]
end

function Collide.capsule(ax: number, ay: number, bx: number, by: number, r: number, x: number, y: number): (number, number, number)
	local dx, dy = bx - ax, by - ay
	local len2 = dx * dx + dy * dy
	local t = 0
	if len2 > 0 then
		t = math.clamp(((x - ax) * dx + (y - ay) * dy) / len2, 0, 1)
	end
	local qx, qy = x - (ax + dx * t), y - (ay + dy * t)
	local d = math.sqrt(qx * qx + qy * qy)
	if d < 1e-9 then
		local len = math.sqrt(len2)
		if len < 1e-9 then
			return -r, 0, 1
		end
		return -r, -dy / len, dx / len
	end
	return d - r, qx / d, qy / d
end

function Collide.recDistance(r: Rec, x: number, y: number): (number, number, number)
	if r.t == 2 then
		local qx, qy = x - r.ax, y - r.ay
		local d = math.sqrt(qx * qx + qy * qy)
		if d < 1e-9 then
			return -r.r, 0, 1
		end
		return d - r.r, qx / d, qy / d
	end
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
end

return Collide
