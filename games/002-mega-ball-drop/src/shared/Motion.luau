--!strict
--!native
--[[
	Motion: pure time -> position functions shared by the server, every client and QA (owner: gameplay-engineer).
	Nothing here reads a clock; pass server time (workspace:GetServerTimeNow() on clients, Kit Clock on the server).

	Motion.pingPong(x0, dir, speed, dt, xmin, xmax): (x, dir)
	Motion.railX(x0, dir, dt): number                 the Drop Rail (14 studs/s over x -50..50)
	Motion.railDir(x0, dir, dt): number
	Motion.cupX(t0, x0, dir, speed, t): number        plain ping-pong over x -48..48
	Motion.cupAt(attrs, t): number                    from the workspace attributes CupT0, CupX0, CupDir, CupSpeed,
	                                                  honouring a scheduled CupNextAt / CupNextSpeed change
	Motion.ringAt(attrs, t): (laneX: number?, width)  laneX nil inside the move window (MoveAt .. MoveAt + SlideTime)
	Motion.ringDrawX(attrs, t): number                where to DRAW the ring (slides between lanes in the window)
	Motion.linedUp(t, attrs?, deck?): boolean         |cupX - ringX| <= Config.Cup.LinedUp (attrs default: workspace);
	                                                  pass the player's deck for the PREDICTIVE cue (cup at t + Arrive[deck])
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

function Motion.cupAt(a: { [string]: any }, t: number): number
	local C = Config.Cup
	local t0 = a.CupT0 or 0
	local x0 = a.CupX0 or 0
	local dir = a.CupDir or 1
	local speed = a.CupSpeed or C.Speed
	local nextAt = a.CupNextAt
	if type(nextAt) == "number" and nextAt > t0 and t >= nextAt then
		local xs, ds = Motion.pingPong(x0, dir, speed, nextAt - t0, C.XMin, C.XMax)
		local x = Motion.pingPong(xs, ds, a.CupNextSpeed or speed, t - nextAt, C.XMin, C.XMax)
		return x
	end
	return Motion.cupX(t0, x0, dir, speed, t)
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

function Motion.linedUp(t: number, attrs: { [string]: any }?, deck: number?): boolean
	local a = attrs or Motion.attrs()
	local lx = Motion.ringAt(a, t)
	if lx == nil then
		return false
	end
	-- with a deck: PREDICTIVE (the cup where it will be when a ball poured now reaches it)
	local lead = if deck then Config.Tutorial.Arrive[deck] or 0 else 0
	return math.abs(Motion.cupAt(a, t + lead) - lx) <= Config.Cup.LinedUp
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
