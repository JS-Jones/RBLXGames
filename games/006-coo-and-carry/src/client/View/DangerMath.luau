--!strict
--[[
	View/DangerMath: PURE helpers for the danger views (ActorView, TelegraphView, LooseView, SnatchView). No services,
	no Instances, so QA tests every rule headlessly (test 110).

	Interpolation (contract §5.9: the Actors stream at 10 Hz, drawn 100 ms behind):
	DangerMath.track(): Track                              an empty snapshot buffer
	DangerMath.push(tr, t, pos, yaw, state)                add a snapshot received at local time t (keeps the last 8)
	DangerMath.sample(tr, t, delay?): (pos?, yaw, state, vel)   the position at t - delay (default 0.1), lerped between
	                                                       snapshots; extrapolates <= 0.25 s past the newest, then holds.
	                                                       yaw in degrees (shortest-way lerp), vel from the snapshots
	DangerMath.key(kind, id): string                       "h<id>" (hawk, kind 1) or "n<id>" (Postbird, kind 2)
	DangerMath.yawLook(yawDeg): Vector3                    CFrame.Angles(0, rad(yaw), 0).LookVector (yaw 0 = -Z)

	Hawk dive (contract §5.6: the client flies the hawk on a curve ending at the target's LIVE position):
	DangerMath.dive(p0, target, t0, t1, t): (pos, dir)     quadratic curve p0 -> target, high control point, eased in
	DangerMath.ring(now, impactAt, telegraph?, spec?): (diameter, on, k)   spec = Theme.Hawk.Telegraph: RingFrom -> RingTo
	                                                       studs, blinking faster (FlashHzFrom -> FlashHzTo); k = 0..1
	DangerMath.cue(now, impactAt): boolean                 inside the "DASH NOW" cue (impact - 0.6 s .. impact + 0.1 s)

	Edge arrow:
	DangerMath.edge(x, y, onFront, w, h, inset): (onScreen, ex, ey, angleDeg)
	                                                       a viewport point -> on screen, or the clamped edge spot and
	                                                       the arrow rotation (0 = pointing right, clockwise)

	The Snatch (advice 3: from the client's RENDERED positions):
	DangerMath.pick(myPos, myLook, cands: { { id, pos } }, range?, cone?): string?   the best eligible target inside
	                                                       Snatch.LockRange and LockCone (degrees) ahead; nearest-in-angle wins
	DangerMath.within(a, b, r): boolean

	Loose items (contract §5.5):
	DangerMath.loose(item, now): { frac, head, gone }      frac = catch-window left 1 -> 0; head = in the victim head start
	DangerMath.isMine(victim, userId): boolean             victim as a UserId number, "p<UserId>" or the same string
]]

local DangerMath = {}

export type Snap = { t: number, pos: Vector3, yaw: number, state: number }
export type Track = { snaps: { Snap } }

local MAX = 8
local EXTRA = 0.25

function DangerMath.track(): Track
	return { snaps = {} }
end

function DangerMath.push(tr: Track, t: number, pos: Vector3, yaw: number, state: number)
	local s = tr.snaps
	local last = s[#s]
	if last and t <= last.t then
		t = last.t + 1e-3
	end
	table.insert(s, { t = t, pos = pos, yaw = yaw, state = state })
	while #s > MAX do
		table.remove(s, 1)
	end
end

local function lerpYaw(a: number, b: number, k: number): number
	local d = ((b - a + 180) % 360) - 180
	return a + d * k
end

function DangerMath.sample(tr: Track, t: number, delay: number?): (Vector3?, number, number, Vector3)
	local s = tr.snaps
	local n = #s
	if n == 0 then
		return nil, 0, 0, Vector3.zero
	end
	local at = t - (delay or 0.1)
	if n == 1 or at <= s[1].t then
		local a = s[1]
		return a.pos, a.yaw, a.state, Vector3.zero
	end
	for i = 2, n do
		local a, b = s[i - 1], s[i]
		if at <= b.t then
			local k = (at - a.t) / math.max(1e-3, b.t - a.t)
			local vel = (b.pos - a.pos) / math.max(1e-3, b.t - a.t)
			return a.pos:Lerp(b.pos, k), lerpYaw(a.yaw, b.yaw, k), if k < 0.5 then a.state else b.state, vel
		end
	end
	-- past the newest: extrapolate a little, then hold
	local a, b = s[n - 1], s[n]
	local vel = (b.pos - a.pos) / math.max(1e-3, b.t - a.t)
	local over = math.min(at - b.t, EXTRA)
	return b.pos + vel * over, b.yaw, b.state, vel
end

function DangerMath.key(kind: number, id: number): string
	return (if kind == 1 then "h" else "n") .. tostring(id)
end

function DangerMath.yawLook(yaw: number): Vector3
	local r = math.rad(yaw)
	return Vector3.new(-math.sin(r), 0, -math.cos(r))
end

---------------------------------------------------------------- the hawk dive
function DangerMath.dive(p0: Vector3, target: Vector3, t0: number, t1: number, t: number): (Vector3, Vector3)
	local span = math.max(0.05, t1 - t0)
	local u = math.clamp((t - t0) / span, 0, 1)
	-- eased in: a slow start, a fast stoop at the end (the hawk accelerates into the strike)
	local e = u * u * (1.6 - 0.6 * u)
	local mid = p0:Lerp(target, 0.5)
	local ctrl = Vector3.new(mid.X, math.max(p0.Y, target.Y) + 8, mid.Z)
	local a = p0:Lerp(ctrl, e)
	local b = ctrl:Lerp(target, e)
	local pos = a:Lerp(b, e)
	local dir = b - a
	if dir.Magnitude < 1e-3 then
		dir = target - p0
	end
	return pos, if dir.Magnitude > 1e-3 then dir.Unit else Vector3.new(0, -1, 0)
end

function DangerMath.ring(now: number, impactAt: number, telegraph: number?, spec: { [string]: any }?): (number, boolean, number)
	local T = telegraph or 1.5
	local sp = spec or {}
	local from, to = sp.RingFrom or 14, sp.RingTo or 5
	local f0, f1 = sp.FlashHzFrom or 3, sp.FlashHzTo or 10
	local k = math.clamp(1 - (impactAt - now) / T, 0, 1)
	local d = from + (to - from) * k
	-- integrated blink phase (frequency rises linearly f0 -> f1 over the telegraph)
	local tau = k * T
	local phase = f0 * tau + (f1 - f0) * tau * tau / (2 * T)
	local on = (phase % 1) < 0.62
	return d, on, k
end

function DangerMath.cue(now: number, impactAt: number): boolean
	return now >= impactAt - 0.6 and now <= impactAt + 0.1
end

---------------------------------------------------------------- the edge arrow
function DangerMath.edge(x: number, y: number, onFront: boolean, w: number, h: number, inset: number): (boolean, number, number, number)
	if onFront and x >= inset and x <= w - inset and y >= inset and y <= h - inset then
		return true, x, y, 0
	end
	local cx, cy = w / 2, h / 2
	local dx, dy = x - cx, y - cy
	if not onFront then
		-- behind the camera the projection mirrors: flip it, and push it out of the centre
		dx, dy = -dx, -dy
		if math.abs(dx) < 1 and math.abs(dy) < 1 then
			dy = 1
		end
	end
	local hw, hh = math.max(1, cx - inset), math.max(1, cy - inset)
	local s = math.max(math.abs(dx) / hw, math.abs(dy) / hh, 1e-6)
	local ex, ey = cx + dx / s, cy + dy / s
	return false, ex, ey, math.deg(math.atan2(dy, dx))
end

---------------------------------------------------------------- the Snatch
function DangerMath.within(a: Vector3, b: Vector3, r: number): boolean
	return (a - b).Magnitude <= r
end

function DangerMath.pick(myPos: Vector3, myLook: Vector3, cands: { { id: string, pos: Vector3 } }, range: number?, cone: number?): string?
	local R = range or 30
	local cosCone = math.cos(math.rad(cone or 35))
	local flatLook = Vector3.new(myLook.X, 0, myLook.Z)
	if flatLook.Magnitude < 1e-3 then
		return nil
	end
	flatLook = flatLook.Unit
	local best: string? = nil
	local bestScore = math.huge
	for _, c in cands do
		local d = c.pos - myPos
		local dist = d.Magnitude
		if dist <= R and dist > 1e-3 then
			-- the cone is measured flat (heights differ in a tower fight), the range in 3D
			local flat = Vector3.new(d.X, 0, d.Z)
			local cosA = if flat.Magnitude > 1e-3 then flat.Unit:Dot(flatLook) else 1
			if cosA >= cosCone then
				local score = (1 - cosA) * 60 + dist
				if score < bestScore then
					bestScore = score
					best = c.id
				end
			end
		end
	end
	return best
end

---------------------------------------------------------------- loose items
function DangerMath.loose(item: any, now: number): { frac: number, head: boolean, gone: boolean }
	local t0 = tonumber(item.t0) or now
	local expire = tonumber(item.expireAt) or (t0 + 4)
	local frac = math.clamp((expire - now) / math.max(0.1, expire - t0), 0, 1)
	local head = now < (tonumber(item.headUntil) or 0)
	return { frac = frac, head = head, gone = now >= expire }
end

function DangerMath.isMine(victim: any, userId: number): boolean
	if type(victim) == "number" then
		return victim == userId
	end
	if type(victim) == "string" then
		return victim == tostring(userId) or victim == "p" .. tostring(userId)
	end
	return false
end

return DangerMath
