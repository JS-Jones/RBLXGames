--!strict
--!native
--[[
	Motion: pure time -> position functions shared by the server, every client and QA (owner: gameplay-engineer).
	Nothing here reads a clock; pass server time (workspace:GetServerTimeNow() on clients, Kit Clock on the server).

	Motion.pingPong(x0, dir, speed, dt, xmin, xmax): (x, dir)
	Motion.railX(x0, dir, dt): number                 the Drop Rail (14 studs/s over x -50..50)
	Motion.railDir(x0, dir, dt): number
	Motion.cupX(t0, x0, dir, speed, t): number        plain ping-pong over x -48..48
	Motion.cupState(attrs, t): (x, dir, parked, parkEnd?)   the rev 3 cup: drifts at CupSpeed, PARKS CupPark s at the
	                                                  ring lane (attrs CupT0, CupX0, CupDir, CupSpeed, CupPark, CupParkUntil)
	Motion.cupAt(attrs, t): number                    its x
	Motion.ringAt(attrs, t): (laneX: number?, width)  laneX nil inside the move window (MoveAt .. MoveAt + SlideTime)
	Motion.ringDrawX(attrs, t): number                where to DRAW the ring (slides between lanes in the window)
	Motion.linedUp(t, attrs?): boolean                the cup is PARKED under the ring (attrs default: workspace)
	Motion.goldWindow(t, attrs?): boolean             LINED UP or within GoldGrace s after (CupLastParkEnd)
	Motion.attrs(): { [string]: any }                 workspace:GetAttributes()
	Motion.slidePos(deck, dt): (Vector3, boolean)     the rider's HRP along Layout.Slides[deck] (done = true at the end)
	Motion.sample(msg, t): (x, y, landed)             a Wire BallMsg at server time t (see the rules below)

	sample(): events are { t (offset from msg.t0), x, y, vx, vy, ax, kind, id }. Between event i and i + 1:
	  - event i is a contact Key (kind 11, id 0): Hermite from (x, y, vx, vy) at i to (x, y, vx, vy) at i + 1;
	  - otherwise the exact parabola from event i: x + vx dt + ax dt^2 / 2, y + vy dt - g dt^2 / 2.
	Before the first event: the spawn point. At or after landT: the last event's point, landed = true.
]]

local Config = require(script.Parent.Config)
local Layout = require(script.Parent.Layout)

local Motion = {}

local G = Config.Sim.Gravity
local KIND_KEY = 11

function Motion.pingPong(x0: number, dir: number, speed: number, dt: number, xmin: number, xmax: number): (number, number)
	local len = xmax - xmin
	if len <= 0 then
		return xmin, 1
	end
	local u = math.clamp(x0, xmin, xmax) - xmin
	if dir < 0 then
		u = 2 * len - u
	end
	local p = (u + speed * math.max(0, dt)) % (2 * len)
	if p <= len then
		return xmin + p, 1
	end
	return xmin + 2 * len - p, -1
end

function Motion.railX(x0: number, dir: number, dt: number): number
	local R = Config.Rail
	local x = Motion.pingPong(x0, dir, R.Speed, dt, R.XMin, R.XMax)
	return x
end

function Motion.railDir(x0: number, dir: number, dt: number): number
	local R = Config.Rail
	local _, d = Motion.pingPong(x0, dir, R.Speed, dt, R.XMin, R.XMax)
	return d
end

function Motion.cupX(t0: number, x0: number, dir: number, speed: number, t: number): number
	local C = Config.Cup
	local x = Motion.pingPong(x0, dir, speed, t - t0, C.XMin, C.XMax)
	return x
end

-- seconds until a ping-pong mover at (x, dir) next reaches its PARK point for lane lx: ParkOffset studs short of
-- the lane on the approach side (lx - ParkOffset moving east, lx + ParkOffset moving west), i.e. over a bin centre
-- where balls that thread the ring actually land. A zero-distance hit counts only if allowZero.
local function hitTime(x: number, dir: number, speed: number, lx: number, allowZero: boolean): (number, number)
	local C = Config.Cup
	local len = C.XMax - C.XMin
	local u0 = math.clamp(x, C.XMin, C.XMax) - C.XMin
	if dir < 0 then
		u0 = 2 * len - u0
	end
	local east = math.clamp(lx - C.ParkOffset, C.XMin, C.XMax)
	local west = math.clamp(lx + C.ParkOffset, C.XMin, C.XMax)
	local best, bestX = math.huge, east
	for i, target in { east - C.XMin, 2 * len - (west - C.XMin) } do
		local d = (target - u0) % (2 * len)
		if d < 1e-6 and not allowZero then
			d += 2 * len
		end
		if d < best then
			best, bestX = d, if i == 1 then east else west
		end
	end
	return best / math.max(speed, 1e-6), bestX
end

-- the next park after drifting from (x, dir) at time s: (time, laneX) or nil
local function nextPark(a: { [string]: any }, s: number, x: number, dir: number, speed: number, allowZero: boolean): (number?, number)
	local C = Config.Cup
	local R = Config.Ring
	local l1 = Layout.laneX(a.RingLane or 6)
	local moveAt = a.RingMoveAt
	if type(moveAt) ~= "number" then
		local dt, px = hitTime(x, dir, speed, l1, allowZero)
		return s + dt, px
	end
	if s < moveAt then
		local dt, px = hitTime(x, dir, speed, l1, allowZero)
		if s + dt < moveAt then
			return s + dt, px
		end
	end
	local l2 = Layout.laneX(a.RingNextLane or a.RingLane or 6)
	local s2 = math.max(s, moveAt + R.SlideTime)
	local x2, d2 = Motion.pingPong(x, dir, speed, s2 - s, C.XMin, C.XMax)
	local dt, px = hitTime(x2, d2, speed, l2, allowZero or s2 > s)
	return s2 + dt, px
end

-- The cup (gdd rev 3): drifts ping-pong at CupSpeed; each time it reaches the ring's lane it PARKS there for CupPark s
-- (ended early by a ring move), ParkOffset studs short of the lane on its approach side. Attributes: CupT0, CupX0, CupDir, CupSpeed, CupPark, CupParkUntil (> CupT0 = parked
-- at CupX0 until then). Returns (x, dir, parked, parkEnd?).
function Motion.cupState(a: { [string]: any }, t: number): (number, number, boolean, number?)
	local C = Config.Cup
	local speed = a.CupSpeed or C.Speed
	local park = a.CupPark or C.Park
	local s = a.CupT0 or 0
	local x = a.CupX0 or 0
	local dir = if (a.CupDir or 1) < 0 then -1 else 1
	local pu = a.CupParkUntil or 0
	if pu > s then
		if t < pu then
			return x, dir, true, pu
		end
		s = pu
	end
	local moveAt = a.RingMoveAt
	for _ = 1, 12 do
		local ta, lx = nextPark(a, s, x, dir, speed, false)
		if ta == nil or t < ta then
			local xx, dd = Motion.pingPong(x, dir, speed, t - s, C.XMin, C.XMax)
			return xx, dd, false, nil
		end
		local _, dA = Motion.pingPong(x, dir, speed, ta - s, C.XMin, C.XMax)
		local pe = ta + park
		if type(moveAt) == "number" and ta < moveAt and pe > moveAt then
			pe = moveAt
		end
		if t < pe then
			return lx, dA, true, pe
		end
		s, x, dir = pe, lx, dA
	end
	return x, dir, false, nil
end

function Motion.cupAt(a: { [string]: any }, t: number): number
	local x = Motion.cupState(a, t)
	return x
end

function Motion.ringAt(a: { [string]: any }, t: number): (number?, number)
	local R = Config.Ring
	local width = a.RingWidth or R.Width
	local moveAt = a.RingMoveAt
	local lane = a.RingLane or 6
	if type(moveAt) == "number" then
		if t >= moveAt and t < moveAt + R.SlideTime then
			return nil, width
		elseif t >= moveAt + R.SlideTime then
			lane = a.RingNextLane or lane
		end
	end
	return Layout.laneX(lane), width
end

function Motion.ringDrawX(a: { [string]: any }, t: number): number
	local R = Config.Ring
	local lane = a.RingLane or 6
	local moveAt = a.RingMoveAt
	if type(moveAt) == "number" and t >= moveAt then
		local f = math.clamp((t - moveAt) / R.SlideTime, 0, 1)
		f = f * f * (3 - 2 * f)
		local x0, x1 = Layout.laneX(lane), Layout.laneX(a.RingNextLane or lane)
		return x0 + (x1 - x0) * f
	end
	return Layout.laneX(lane)
end

function Motion.attrs(): { [string]: any }
	return workspace:GetAttributes()
end

-- LINED UP (rev 3) = the cup is parked under the ring. `deck` is accepted for older callers and ignored.
function Motion.linedUp(t: number, attrs: { [string]: any }?, _deck: number?): boolean
	local a = attrs or Motion.attrs()
	local _, _, parked = Motion.cupState(a, t)
	return parked
end

-- Gold eligibility (rev 3): released while LINED UP, or within Config.Cup.GoldGrace s after a window ended.
function Motion.goldWindow(t: number, attrs: { [string]: any }?): boolean
	local a = attrs or Motion.attrs()
	if Motion.linedUp(t, a) then
		return true
	end
	local last = a.CupLastParkEnd
	if type(last) == "number" and t >= last and t - last <= Config.Cup.GoldGrace then
		return true
	end
	return Motion.linedUp(t - Config.Cup.GoldGrace, a)
end

-- Slide paths: cumulative lengths cached per deck.
local slideLens: { [number]: { total: number, cum: { number } } } = {}
local function slideInfo(deck: number): { total: number, cum: { number } }
	local s = slideLens[deck]
	if s then
		return s
	end
	local pts = Layout.Slides[deck]
	local cum = { 0 }
	for i = 2, #pts do
		cum[i] = cum[i - 1] + (pts[i] - pts[i - 1]).Magnitude
	end
	s = { total = cum[#pts], cum = cum }
	slideLens[deck] = s
	return s
end

function Motion.slidePos(deck: number, dt: number): (Vector3, boolean)
	local pts = Layout.Slides[deck]
	if not pts then
		return Layout.SlideExit + Vector3.new(0, Layout.RiderHeight, 0), true
	end
	local dur = Config.Slide.Time[deck] or 5
	if dt >= dur then
		return pts[#pts], true
	end
	local f = math.max(0, dt) / dur
	-- ease out at the very end of the run-out
	f = if f < 0.85 then f else 0.85 + (1 - (1 - (f - 0.85) / 0.15) ^ 2) * 0.15
	local info = slideInfo(deck)
	local target = info.total * f
	local cum = info.cum
	for i = 2, #pts do
		if cum[i] >= target then
			local seg = cum[i] - cum[i - 1]
			local u = if seg > 0 then (target - cum[i - 1]) / seg else 0
			return pts[i - 1]:Lerp(pts[i], u), false
		end
	end
	return pts[#pts], false
end

-- Ball path sampling ----------------------------------------------------------------------------------------------
export type PathEvent = { t: number, x: number, y: number, vx: number, vy: number, ax: number, kind: number, id: number }

local function hermite(a: PathEvent, b: PathEvent, t: number): (number, number)
	local h = b.t - a.t
	if h <= 1e-6 then
		return b.x, b.y
	end
	local s = math.clamp((t - a.t) / h, 0, 1)
	local s2, s3 = s * s, s * s * s
	local h00 = 2 * s3 - 3 * s2 + 1
	local h10 = s3 - 2 * s2 + s
	local h01 = -2 * s3 + 3 * s2
	local h11 = s3 - s2
	return h00 * a.x + h10 * h * a.vx + h01 * b.x + h11 * h * b.vx, h00 * a.y + h10 * h * a.vy + h01 * b.y + h11 * h * b.vy
end

function Motion.sample(msg: any, t: number): (number, number, boolean)
	local evs: { PathEvent } = msg.events
	local n = #evs
	if n == 0 then
		return 0, 0, true
	end
	local rel = t - msg.t0
	local first = evs[1]
	if rel <= first.t then
		return first.x, first.y, false
	end
	if rel >= msg.landT then
		local last = evs[n]
		return last.x, last.y, true
	end
	-- binary search: the last event with ev.t <= rel
	local lo, hi = 1, n
	while lo < hi do
		local mid = (lo + hi + 1) // 2
		if evs[mid].t <= rel then
			lo = mid
		else
			hi = mid - 1
		end
	end
	local e = evs[lo]
	local nx = evs[lo + 1]
	if e.kind == KIND_KEY and e.id == 0 and nx then
		local x, y = hermite(e, nx, rel)
		return x, y, false
	end
	local dt = rel - e.t
	return e.x + e.vx * dt + 0.5 * e.ax * dt * dt, e.y + e.vy * dt - 0.5 * G * dt * dt, false
end

return Motion
