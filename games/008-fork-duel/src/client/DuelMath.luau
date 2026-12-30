--!strict
--[[
	DuelMath: the duel's pure maths (ui-engineer). No services, no Instances (CFrame / Vector3 only), so
	tests/22_camera.luau checks framing, mirroring and aiming headless. Everything is in TABLE space
	(contract: x across, z along, top = y 0; side 1 sits at z = -SeatZ facing +z, side 2 at +SeatZ facing -z).

	DuelMath.Defaults                      Config.Table's contract values (used when Shared.Config is missing)
	DuelMath.table(cfg?): TableCfg         cfg merged over the defaults
	DuelMath.sgn(side): number             -1 for side 1 (its seat is at -z), +1 for side 2
	DuelMath.pivot(T, side): Vector3       the fork pivot, table space (the rules')
	DuelMath.holdPivot(T, side, tipX?, tipZ?): Vector3   where the avatar holds the DRAWN fork (visual only)
	DuelMath.drawnTip(pivot, tip): Vector3 the drawn tip (the drawn fork is never shorter than MinDrawn)
	DuelMath.clampAim(T, side, x, z): (x, z)   the tip kept inside the reach ring and a little past the table edge
	Camera:
	DuelMath.frame(T, side, w, h, headY?): (eye: Vector3, look: Vector3, fov: number)
	    behind and above your own head, looking down the table; the vertical FOV fits the key points (your plate,
	    the table edges at the cake, their plate, their face) on any aspect, portrait included, below the score bar
	DuelMath.bandTop(w, h): number         the screen height (0..1) the score bar covers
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

-- where the seated avatar holds the drawn fork (its collar; visual only, the rules use DuelMath.pivot): beside and
-- above the right shoulder, a harpoon grip, so the handle (about 3 studs behind the hands) clears the body, the head
-- and the chair back over the whole aim range (tests/26_hold measures it on R15, R6 and the bots' rig)
-- Near*: when the tip comes close to you (inside NearRange of the rules' pivot) the hands lift the fork and move
-- out to the right so its handle swings clear of the head
DuelMath.Hold = { Right = 2.0, Up = 3.0, Z = 11.5, NearRange = 8, NearRight = 0.6, NearUp = 1.6 }
DuelMath.MinDrawn = 4.5 -- the drawn fork never telescopes shorter than this (the neck would slide into the collar)

function DuelMath.holdPivot(T: TableCfg, side: number, tipX: number?, tipZ: number?): Vector3
	local s = DuelMath.sgn(side)
	local H = DuelMath.Hold
	local near = 0
	if tipX and tipZ then
		local d = math.sqrt(tipX * tipX + (tipZ - s * T.PivotZ) ^ 2)
		near = math.clamp((H.NearRange - d) / math.max(H.NearRange - T.ReachMin, 1e-3), 0, 1)
	end
	-- side 1 faces +z, so its right hand is at -x (s = -1); side 2 mirrored
	return Vector3.new(s * (H.Right + H.NearRight * near), H.Up + H.NearUp * near, s * H.Z)
end

-- the drawn tip: the real tip, pushed out along the same line if the fork would be shorter than MinDrawn
function DuelMath.drawnTip(pivot: Vector3, tip: Vector3): Vector3
	local d = tip - pivot
	local L = d.Magnitude
	if L < DuelMath.MinDrawn and L > 1e-4 then
		return pivot + d / L * DuelMath.MinDrawn
	end
	return tip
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
-- Side: the eye sits this far towards your fork hand, so your own head doesn't cover your plate
DuelMath.Eye = { Y = 12, Back = 6.5, Side = 1.2 }
DuelMath.FovMin, DuelMath.FovMax = 40, 84
DuelMath.Fill = 0.9 -- key points stay inside 90% of the screen's width
-- and between these screen heights: below the top bar + the score bar (HudSlots "Score"), above the bottom edge
DuelMath.BandBottom = 0.97
DuelMath.TopBar = 58

function DuelMath.bandTop(w: number, h: number): number
	local small = math.min(w, h) <= 500
	local score = if small then 4 + 58 else 12 + 76
	return math.clamp((DuelMath.TopBar + score + 8) / math.max(h, 1), 0.08, 0.4)
end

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
		Vector3.new(s * DuelMath.Hold.Right, DuelMath.Hold.Up + 0.4, s * DuelMath.Hold.Z), -- your fork hand
		Vector3.new(0, 2.2 + 0.9, s * (T.SeatZ + 0.2)), -- the top of your own head
		Vector3.new(s * 1.2, 1.0, s * T.SeatZ), -- your shoulders
		Vector3.new(-s * 1.2, 1.0, s * T.SeatZ),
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

-- tan(vertical half-FOV) that fits every key point: x inside Fill of the width, y inside the band
local function need(cf: CFrame, pts: { Vector3 }, aspect: number, bandTop: number): number
	local n = 0
	local top = 1 - 2 * bandTop
	local bottom = 2 * DuelMath.BandBottom - 1
	for _, p in pts do
		local q = cf:PointToObjectSpace(p)
		local depth = math.max(-q.Z, 1e-3)
		local ny = q.Y / depth
		n = math.max(n, math.abs(q.X / depth) / (aspect * DuelMath.Fill))
		n = math.max(n, if ny > 0 then ny / top else -ny / bottom)
	end
	return n
end

function DuelMath.frame(T: TableCfg, side: number, w: number, h: number, headY: number?): (Vector3, Vector3, number)
	local s = DuelMath.sgn(side)
	local aspect = math.max(w, 1) / math.max(h, 1)
	local pts = DuelMath.keyPoints(T, side, headY)
	local back = DuelMath.Eye.Back
	local eyeY = DuelMath.Eye.Y
	local bandTop = DuelMath.bandTop(w, h)
	local mid = 1 - (bandTop + DuelMath.BandBottom) -- the band's centre, in normalised screen y
	local eye, look, fov = Vector3.zero, Vector3.zero, 70
	for _ = 1, 12 do
		eye = Vector3.new(s * DuelMath.Eye.Side, eyeY, s * (T.SeatZ + back))
		-- the pitch that centres the highest and lowest key points, then tilted so they centre in the band
		local hi, lo = -math.huge, math.huge
		for _, p in pts do
			local d = p - eye
			local a = math.atan2(d.Y, d.Z * -s)
			hi = math.max(hi, a)
			lo = math.min(lo, a)
		end
		local pitch0 = (hi + lo) / 2
		local tv = 0.5
		for _ = 1, 6 do
			local pitch = pitch0 + math.atan(-mid * tv)
			look = eye + Vector3.new(-s * DuelMath.Eye.Side * 0.5, math.sin(pitch) * 20, -s * math.cos(pitch) * 20)
			tv = need(DuelMath.camCFrame(eye, look), pts, aspect, bandTop)
		end
		fov = math.deg(2 * math.atan(tv))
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
