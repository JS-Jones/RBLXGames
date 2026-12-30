--!strict
--[[
	DuelMath: the duel's pure maths (ui-engineer). No services, no Instances (CFrame / Vector3 only), so
	tests/22_camera.luau checks framing, mirroring and aiming headless. Everything is in TABLE space
	(contract: x across, z along, top = y 0; side 1 sits at z = -SeatZ facing +z, side 2 at +SeatZ facing -z).

	DuelMath.Defaults                      Config.Table's contract values (used when Shared.Config is missing)
	DuelMath.table(cfg?): TableCfg         cfg merged over the defaults
	DuelMath.sgn(side): number             -1 for side 1 (its seat is at -z), +1 for side 2
	DuelMath.pivot(T, side): Vector3       the fork pivot, table space
	DuelMath.clampAim(T, side, x, z): (x, z)   the tip kept inside the reach ring and a little past the table edge
	Camera:
	DuelMath.frame(T, side, w, h, headY?): (eye: Vector3, look: Vector3, fov: number)
	    behind and above your own head, looking down the table; the vertical FOV fits the key points (your plate,
	    the table edges at the cake, their plate, their face) on any aspect, portrait included
	DuelMath.keyPoints(T, side, headY?): { Vector3 }
	DuelMath.camCFrame(eye, look): CFrame  (table space; world = Origin.CFrame * this)
	DuelMath.project(cf, fov, w, h, p): (px, py, depth)   pixel position of table-space point p (depth <= 0 = behind)
	DuelMath.ray(cf, fov, w, h, px, py): (origin, dir)    the inverse (same as Camera:ViewportPointToRay)
	DuelMath.onTable(origin, dir, y?): (x, z)?            where a ray meets the plane y (default the tip height)
	DuelMath.dragDelta(cf, dxPx, dyPx, viewH, sens): (dx, dz)
	    a screen drag in pixels -> a table move: screen right = right on screen, screen down = towards the camera
	    (towards YOU on either side), scaled by the viewport height so phones and monitors feel the same
	DuelMath.StudsPerScreen                table studs for one full viewport height of drag at sensitivity 1
]]

local DuelMath = {}

DuelMath.Defaults = { HalfWidth = 5, HalfLength = 10, SeatZ = 12, PlateZ = 7.5, Reach = 16, ReachMin = 3, PivotZ = 11, PivotY = 2 }
DuelMath.StudsPerScreen = 22
DuelMath.TipY = 0.2
DuelMath.EdgeMargin = 1.5

export type TableCfg = { HalfWidth: number, HalfLength: number, SeatZ: number, PlateZ: number, Reach: number, ReachMin: number, PivotZ: number, PivotY: number }

function DuelMath.table(cfg: { [string]: any }?): TableCfg
	local t: { [string]: any } = table.clone(DuelMath.Defaults)
	if cfg then
		for k, v in cfg do
			if type(v) == "number" then
				t[k] = v
			end
		end
	end
	return t :: any
end

function DuelMath.sgn(side: number): number
	return if side == 2 then 1 else -1
end

function DuelMath.pivot(T: TableCfg, side: number): Vector3
	return Vector3.new(0, T.PivotY, DuelMath.sgn(side) * T.PivotZ)
end

function DuelMath.clampAim(T: TableCfg, side: number, x: number, z: number): (number, number)
	if x ~= x or z ~= z then
		return 0, 0
	end
	local lim = T.HalfWidth + DuelMath.EdgeMargin
	x = math.clamp(x, -lim, lim)
	z = math.clamp(z, -T.HalfLength - DuelMath.EdgeMargin, T.HalfLength + DuelMath.EdgeMargin)
	local pz = DuelMath.sgn(side) * T.PivotZ
	local dx, dz = x, z - pz
	local l = math.sqrt(dx * dx + dz * dz)
	if l > T.Reach then
		return dx * T.Reach / l, pz + dz * T.Reach / l
	elseif l < T.ReachMin then
		if l < 1e-6 then
			return 0, pz - DuelMath.sgn(side) * T.ReachMin
		end
		return dx * T.ReachMin / l, pz + dz * T.ReachMin / l
	end
	return x, z
end

-- camera rig, for side 1 (mirrored for side 2): eye height and distance behind the seat
DuelMath.Eye = { Y = 11, Back = 6.5 }
DuelMath.FovMin, DuelMath.FovMax = 46, 84
DuelMath.Fill = 0.9 -- key points stay inside 90% of the screen

function DuelMath.keyPoints(T: TableCfg, side: number, headY: number?): { Vector3 }
	local s = DuelMath.sgn(side)
	local hy = headY or 2.2
	local pts = {
		Vector3.new(0, 0, s * (T.PlateZ + 1)), -- your plate, near edge
		Vector3.new(-T.HalfWidth, 0, 0), -- the table edges at the cake
		Vector3.new(T.HalfWidth, 0, 0),
		Vector3.new(-T.HalfWidth, 0, s * T.PlateZ * 0.5),
		Vector3.new(T.HalfWidth, 0, s * T.PlateZ * 0.5),
		Vector3.new(-2.5, 0, -s * T.PlateZ), -- their plate
		Vector3.new(2.5, 0, -s * T.PlateZ),
		Vector3.new(0, hy + 1.1, -s * T.SeatZ), -- the top of their head
	}
	return pts
end

function DuelMath.camCFrame(eye: Vector3, look: Vector3): CFrame
	return CFrame.lookAt(eye, look)
end

function DuelMath.project(cf: CFrame, fov: number, w: number, h: number, p: Vector3): (number, number, number)
	local q = cf:PointToObjectSpace(p)
	local depth = -q.Z
	if depth <= 1e-6 then
		return 0, 0, depth
	end
	local tanV = math.tan(math.rad(fov) / 2)
	local tanH = tanV * w / h
	local nx = (q.X / depth) / tanH
	local ny = (q.Y / depth) / tanV
	return (nx + 1) / 2 * w, (1 - ny) / 2 * h, depth
end

function DuelMath.ray(cf: CFrame, fov: number, w: number, h: number, px: number, py: number): (Vector3, Vector3)
	local tanV = math.tan(math.rad(fov) / 2)
	local tanH = tanV * w / h
	local nx = px / w * 2 - 1
	local ny = 1 - py / h * 2
	local d = cf:VectorToWorldSpace(Vector3.new(nx * tanH, ny * tanV, -1))
	return cf.Position, d.Unit
end

function DuelMath.onTable(origin: Vector3, dir: Vector3, y: number?): (number?, number?)
	local py = y or DuelMath.TipY
	if math.abs(dir.Y) < 1e-6 then
		return nil, nil
	end
	local t = (py - origin.Y) / dir.Y
	if t <= 0 then
		return nil, nil
	end
	local p = origin + dir * t
	return p.X, p.Z
end

-- the FOV that fits every key point for a camera at eye looking at look, on a w x h screen
local function fitFov(cf: CFrame, pts: { Vector3 }, aspect: number): number
	local need = 0
	for _, p in pts do
		local q = cf:PointToObjectSpace(p)
		local depth = math.max(-q.Z, 1e-3)
		local tx = math.abs(q.X / depth) / (aspect * DuelMath.Fill)
		local ty = math.abs(q.Y / depth) / DuelMath.Fill
		need = math.max(need, tx, ty)
	end
	return math.deg(2 * math.atan(need))
end

function DuelMath.frame(T: TableCfg, side: number, w: number, h: number, headY: number?): (Vector3, Vector3, number)
	local s = DuelMath.sgn(side)
	local aspect = math.max(w, 1) / math.max(h, 1)
	local pts = DuelMath.keyPoints(T, side, headY)
	local back = DuelMath.Eye.Back
	local eyeY = DuelMath.Eye.Y
	local eye, look, fov = Vector3.zero, Vector3.zero, 70
	for _ = 1, 12 do
		eye = Vector3.new(0, eyeY, s * (T.SeatZ + back))
		-- aim so the highest and lowest key points sit symmetrically about the centre line
		local hi, lo = -math.huge, math.huge
		for _, p in pts do
			local d = p - eye
			local horiz = d.Z * -s -- distance along the table, away from us
			local a = math.atan2(d.Y, horiz)
			hi = math.max(hi, a)
			lo = math.min(lo, a)
		end
		local pitch = (hi + lo) / 2
		local dist = 20
		look = eye + Vector3.new(0, math.sin(pitch) * dist, -s * math.cos(pitch) * dist)
		fov = fitFov(DuelMath.camCFrame(eye, look), pts, aspect)
		if fov <= DuelMath.FovMax then
			break
		end
		-- too wide (a tall portrait phone): step further back and up
		back += 1.5
		eyeY += 0.8
	end
	return eye, look, math.clamp(fov, DuelMath.FovMin, DuelMath.FovMax)
end

function DuelMath.dragDelta(cf: CFrame, dxPx: number, dyPx: number, viewH: number, sens: number): (number, number)
	if viewH <= 0 or dxPx ~= dxPx or dyPx ~= dyPx then
		return 0, 0
	end
	local r = cf.RightVector
	local f = cf.LookVector
	local right = Vector3.new(r.X, 0, r.Z)
	local fwd = Vector3.new(f.X, 0, f.Z)
	if right.Magnitude < 1e-6 or fwd.Magnitude < 1e-6 then
		return 0, 0
	end
	right, fwd = right.Unit, fwd.Unit
	local k = DuelMath.StudsPerScreen * sens / viewH
	local m = right * (dxPx * k) - fwd * (dyPx * k)
	return m.X, m.Z
end

return DuelMath
