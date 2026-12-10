--!strict
--!native
--[[
	Motion rev 4: pure time -> position functions shared by the server, every client and QA (owner: gameplay-engineer;
	contract §1.2-§1.7). Nothing here reads a clock; pass server time (workspace:GetServerTimeNow() on clients, Kit Clock
	on the server). `a` is a workspace-style attribute table (Motion.attrs() on clients; Machine.attrs on the server).

	Motion.pingPong(x0, dir, speed, dt, xmin, xmax): (x, dir)
	Motion.railX(x0, dir, dt) / Motion.railDir(x0, dir, dt)       the Drop Rail (14 studs/s over x -50..50)
	Motion.tau(a, t): number          MACHINE time: (t - MachineT0) - WarpLost - RushLost - (1 - fs) S(t) - (1 - fr) R(t)
	                                  + (1 - fs)(1 - fr) SR(t); S/R/SR = time of [.., t] inside the Ring Slow window, the
	                                  Ring Rush window (EventKind "RingRush" only) and both (rates multiply: 0.4 x 0.5)
	Motion.overlap(a0, a1, b0, b1): number   length of [a0, a1] n [b0, b1] (>= 0)
	Motion.ringX(k, tau): number      ring k's centre x (ping-pong at Config.Rings.List[k].Speed in machine time)
	Motion.event(a, t): string?       EventKind when EventFrom <= t < EventUntil ("GoldenHour" | "BallRain" | "RingRush")
	Motion.golden(a, t) / Motion.rain(a, t) / Motion.rush(a, t): boolean
	Motion.ringRadius(a, t, reach?): number   pass radius at time t (Golden Hour x1.5, Ring Rush x1.25) + reach
	Motion.carpetPos(from, dest, dt): (Vector3, boolean)   the Flying Carpet (Tools.CarpetTime s, an arc of CarpetArc)
	Motion.ringHit(a, k, t, x, reach?): boolean   a ball at x crossing ring k's y at time t threads it
	Motion.cupBase(a, t): number      the cup's drift (machine time)
	Motion.cupX(a, t): number         the cup including a dash (wall time; attrs CupDashT0/T1/X/Hold/Back)
	Motion.cupBusy(a, t): boolean     a dash is planned or running at t
	Motion.planDash(a, now, x, rimT, landT): { [string]: number }?   dash attributes that put the cup at x by
	                                  rimT - lead (lead = clamp(DashLeadFrac x (rimT - T0), DashLeadMin, DashLead); nil if it can't), hold until landT + DashHold, then blend back
	Motion.jumpPos(side, from, to, dt): (Vector3, boolean)   the Super Jump arc between pads (done = dt >= Jump.Time)
	Motion.lineRings(floor, x, t, a, reach?): { number }     rings (k, top first) the drop line at x is over now
	Motion.slideTime(deck): number?   s to ride deck's slide at Config.Slide.Speed (nil = no slide built)
	Motion.slidePos(deck, dt): (Vector3?, boolean)   the rider's HRP point dt s after SlideT0 (done = at the exit)
	Motion.attrs(): { [string]: any } workspace:GetAttributes()
	Motion.sample(msg, t): (x, y, landed)   a Wire BallMsg at server time t:
	  events are { t (offset from msg.t0), x, y, vx, vy, ax, kind, id }. RingPass (kind 5) is a MARKER: segments are
	  taken from the last non-marker event. From a contact Key (kind 11, id 0): Hermite to the next non-marker event.
	  From a Cruise (kind 12): linear, no gravity (x + vx dt + ax dt^2 / 2, y + vy dt). From a VortexIn (kind 19): held
	  at (x, y) until the next event. Portal (17) / Split (16) events start a new segment at their own state (a child
	  ball is hidden until its first event: rel < first.t). Otherwise the exact parabola.
]]

local Config = require(script.Parent.Config)
local Layout = require(script.Parent.Layout)

local Motion = {}

local G = Config.Sim.Gravity
local KIND_KEY = 11
local KIND_CRUISE = 12
local KIND_RING = 5
local KIND_HOLD = 19 -- VortexIn: the ball stays put until the next event (VortexOut)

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

-- Machine time ------------------------------------------------------------------------------------------------------
function Motion.overlap(a0: number, a1: number, b0: number, b1: number): number
	return math.max(0, math.min(a1, b1) - math.max(a0, b0))
end

function Motion.tau(a: { [string]: any }, t: number): number
	local tau = t - (a.MachineT0 or 0) - (a.WarpLost or 0) - (a.RushLost or 0)
	local from, untilT = a.SlowFrom, a.SlowUntil
	local slow = type(from) == "number" and type(untilT) == "number" and untilT > from
	local ls = if slow then 1 - (a.SlowFactor or Config.Warp.Factor) else 0
	if slow then
		tau -= ls * math.clamp(t - from, 0, untilT - from)
	end
	local rf, ru = a.EventFrom, a.EventUntil
	if a.EventKind == "RingRush" and type(rf) == "number" and type(ru) == "number" and ru > rf then
		local lr = 1 - Config.Events.RushSpeed
		tau -= lr * math.clamp(t - rf, 0, ru - rf)
		if slow then
			tau += ls * lr * Motion.overlap(from, math.min(t, untilT), rf, math.min(t, ru))
		end
	end
	return tau
end

function Motion.ringX(k: number, tau: number): number
	local R = Config.Rings
	local r = R.List[k]
	local x = Motion.pingPong(r.X0, r.Dir, r.Speed, tau, R.XMin, R.XMax)
	return x
end

function Motion.event(a: { [string]: any }, t: number): string?
	local from, untilT = a.EventFrom, a.EventUntil
	if type(from) == "number" and type(untilT) == "number" and t >= from and t < untilT then
		local k = a.EventKind
		return if type(k) == "string" then k else nil
	end
	return nil
end

function Motion.golden(a: { [string]: any }, t: number): boolean
	return Motion.event(a, t) == "GoldenHour"
end

function Motion.rain(a: { [string]: any }, t: number): boolean
	return Motion.event(a, t) == "BallRain"
end

function Motion.rush(a: { [string]: any }, t: number): boolean
	return Motion.event(a, t) == "RingRush"
end

function Motion.ringRadius(a: { [string]: any }, t: number, reach: number?): number
	local R = Config.Rings
	local r = R.Radius
	local ev = Motion.event(a, t)
	if ev == "GoldenHour" then
		r *= R.GoldenScale
	elseif ev == "RingRush" then
		r *= Config.Events.RushScale
	end
	return r + (reach or 0)
end

function Motion.carpetPos(from: Vector3, dest: Vector3, dt: number): (Vector3, boolean)
	local T = Config.Tools
	if dt >= T.CarpetTime then
		return dest, true
	end
	local f = math.clamp(dt / T.CarpetTime, 0, 1)
	local e = f * f * (3 - 2 * f)
	local p = from:Lerp(dest, e)
	return p + Vector3.new(0, 4 * f * (1 - f) * T.CarpetArc, 0), false
end

function Motion.ringHit(a: { [string]: any }, k: number, t: number, x: number, reach: number?): boolean
	return math.abs(x - Motion.ringX(k, Motion.tau(a, t))) <= Motion.ringRadius(a, t, reach)
end

-- The cup --------------------------------------------------------------------------------------------------------
function Motion.cupBase(a: { [string]: any }, t: number): number
	local C = Config.Cup
	local x = Motion.pingPong(a.CupX0 or 0, if (a.CupDir or 1) < 0 then -1 else 1, a.CupSpeed or C.Speed, Motion.tau(a, t), C.XMin, C.XMax)
	return x
end

local function smooth(f: number): number
	f = math.clamp(f, 0, 1)
	return f * f * (3 - 2 * f)
end

function Motion.cupX(a: { [string]: any }, t: number): number
	local t0, t1, x, hold, back = a.CupDashT0, a.CupDashT1, a.CupDashX, a.CupDashHold, a.CupDashBack
	if type(t0) ~= "number" or type(t1) ~= "number" or type(x) ~= "number" or type(hold) ~= "number" or type(back) ~= "number" then
		return Motion.cupBase(a, t)
	end
	if t < t0 or t >= back then
		return Motion.cupBase(a, t)
	end
	if t < t1 then
		local from = Motion.cupBase(a, t0)
		return from + (x - from) * smooth((t - t0) / math.max(1e-3, t1 - t0))
	end
	if t < hold then
		return x
	end
	local base = Motion.cupBase(a, t)
	return x + (base - x) * smooth((t - hold) / math.max(1e-3, back - hold))
end

function Motion.cupBusy(a: { [string]: any }, t: number): boolean
	local back = a.CupDashBack
	return type(back) == "number" and t < back
end

function Motion.planDash(a: { [string]: any }, now: number, x: number, rimT: number, landT: number): { [string]: number }?
	local C = Config.Cup
	if Motion.cupBusy(a, now) then
		return nil
	end
	x = math.clamp(x, C.XMin, C.XMax)
	local t0 = now + C.DashDelay
	local dist = math.abs(x - Motion.cupBase(a, t0))
	local t1 = t0 + math.max(0.25, dist / C.DashSpeed)
	local lead = math.clamp((rimT - t0) * C.DashLeadFrac, C.DashLeadMin, C.DashLead)
	if t1 > rimT - lead then
		return nil
	end
	local hold = landT + C.DashHold
	return { CupDashT0 = t0, CupDashT1 = t1, CupDashX = x, CupDashHold = hold, CupDashBack = hold + C.DashBack }
end

-- Super Jump -----------------------------------------------------------------------------------------------------
function Motion.jumpPos(side: number, from: number, to: number, dt: number): (Vector3, boolean)
	local J = Config.Jump
	local a = Layout.padPos(side, from) + Vector3.new(0, Layout.RiderHeight, 0)
	local b = Layout.padPos(side, to) + Vector3.new(0, Layout.RiderHeight, 0)
	if dt >= J.Time then
		return b, true
	end
	local f = math.clamp(dt / J.Time, 0, 1)
	local p = a:Lerp(b, f)
	-- a parabola peaking Arc studs above the higher end
	local top = math.max(a.Y, b.Y) + J.Arc
	local lin = a.Y + (b.Y - a.Y) * f
	local bump = 4 * f * (1 - f) * (top - (a.Y + b.Y) / 2)
	return Vector3.new(p.X, lin + bump, p.Z), false
end

-- The drop line --------------------------------------------------------------------------------------------------
local function arrive(floor: number, k: number): number
	local row = Config.Fall.Arrive[floor]
	local v = row and row[floor - k + 1]
	if v then
		return v
	end
	local dy = Config.Floors[floor].SpawnY - Layout.Rings[k].y
	return math.sqrt(2 * math.max(0, dy) / G)
end
Motion.arrive = arrive

function Motion.lineRings(floor: number, x: number, t: number, a: { [string]: any }, reach: number?): { number }
	local out = {}
	for k = floor, 1, -1 do
		local tk = t + arrive(floor, k)
		if Motion.ringHit(a, k, tk, x, reach) then
			table.insert(out, k)
		end
	end
	return out
end

-- The slide ------------------------------------------------------------------------------------------------------
local slideLen: { [number]: { number } } = {}
local function cumLen(deck: number): ({ Vector3 }?, { number }?)
	local pts = Layout.slide(deck)
	if not pts then
		return nil, nil
	end
	local c = slideLen[deck]
	if not c then
		c = { 0 }
		for i = 2, #pts do
			c[i] = c[i - 1] + (pts[i] - pts[i - 1]).Magnitude
		end
		slideLen[deck] = c
	end
	return pts, c
end

function Motion.slideTime(deck: number): number?
	local _, c = cumLen(deck)
	if not c then
		return nil
	end
	return math.max(Config.Slide.MinTime, c[#c] / Config.Slide.Speed)
end

function Motion.slidePos(deck: number, dt: number): (Vector3?, boolean)
	local pts, c = cumLen(deck)
	if not pts or not c then
		return nil, true
	end
	local total = c[#c]
	local T = Motion.slideTime(deck) :: number
	local d = math.clamp(dt / T, 0, 1) * total
	if d >= total then
		return pts[#pts], true
	end
	local lo, hi = 1, #c
	while hi - lo > 1 do
		local mid = (lo + hi) // 2
		if c[mid] <= d then
			lo = mid
		else
			hi = mid
		end
	end
	local seg = c[hi] - c[lo]
	local f = if seg > 1e-6 then (d - c[lo]) / seg else 0
	return pts[lo]:Lerp(pts[hi], f), false
end

function Motion.attrs(): { [string]: any }
	return workspace:GetAttributes()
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

-- state (x, y, vx, vy) of a segment started by event e, dt after it (non-Key segments only)
function Motion.extrapolate(e: PathEvent, dt: number): (number, number, number, number)
	if e.kind == KIND_CRUISE then
		return e.x + e.vx * dt + 0.5 * e.ax * dt * dt, e.y + e.vy * dt, e.vx + e.ax * dt, e.vy
	end
	return e.x + e.vx * dt + 0.5 * e.ax * dt * dt, e.y + e.vy * dt - 0.5 * G * dt * dt, e.vx + e.ax * dt, e.vy - G * dt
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
	local lo, hi = 1, n
	while lo < hi do
		local mid = (lo + hi + 1) // 2
		if evs[mid].t <= rel then
			lo = mid
		else
			hi = mid - 1
		end
	end
	while lo > 1 and evs[lo].kind == KIND_RING do
		lo -= 1
	end
	local e = evs[lo]
	if e.kind == KIND_HOLD then
		return e.x, e.y, false
	end
	if e.kind == KIND_KEY and e.id == 0 then
		local j = lo + 1
		while j <= n and evs[j].kind == KIND_RING do
			j += 1
		end
		local nx = evs[j]
		if nx then
			local x, y = hermite(e, nx, rel)
			return x, y, false
		end
	end
	local x, y = Motion.extrapolate(e, rel - e.t)
	return x, y, false
end

return Motion
