--!strict
--!native
--[[
	Motion: pure time -> position functions shared by the server, the client and QA (owner: gameplay-engineer;
	contract §2.4, §5). Forked from game 002's Motion: `sample` (path replay) and `pingPong` are unchanged; rings, cup,
	rail, slide and carpet are cut. Nothing here reads a clock: pass server time.

	Motion.sample(msg, t): (x, y, landed)   a Wire BallMsg at server time t (events are offsets from msg.t0):
	  from a contact Key (11, id 0): Hermite to the next event; from a Cruise (12): linear, no gravity; from a VortexIn
	  (19): held until the next event; otherwise the exact parabola.
	Motion.extrapolate(e, dt): (x, y, vx, vy)
	Motion.pingPong(x0, dir, speed, dt, xmin, xmax): (x, dir)
	Motion.beltTau(a, t): number     belt time: a.BeltTauAt + (a.BeltRunning and t - a.BeltSince or 0)
	                                 (a = workspace attributes, or any table with those keys)
	Motion.beltS(tauEnter, tau): number   a ball's distance along the belt: min(Length, Belt.Speed x (tau - tauEnter))
	Motion.beltPos(s): Vector3       the ball centre at s (Anchors.beltAt)
	Motion.chuteX(t0, t): number     the Cliff Belt chute x (ping-pong over the drop range, M2; t0 = workspace ChuteT0)
	Motion.cupX(t): number           the x100 cup centre (15 bins) at server time t (= Layout.cupX)
	Motion.attrs(): { [string]: any }   workspace:GetAttributes()
]]

local Config = require(script.Parent.Config)
local Anchors = require(script.Parent.Anchors)
local Layout = require(script.Parent.Layout)

export type PathEvent = { t: number, x: number, y: number, vx: number, vy: number, ax: number, kind: number, id: number }

local Motion = {}

local G = Config.Sim.Gravity
local KIND_KEY = 11
local KIND_CRUISE = 12
local KIND_RING = 5
local KIND_HOLD = 19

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

function Motion.beltTau(a: { [string]: any }, t: number): number
	local at = tonumber(a.BeltTauAt) or 0
	if a.BeltRunning == true then
		return at + math.max(0, t - (tonumber(a.BeltSince) or t))
	end
	return at
end

function Motion.beltS(tauEnter: number, tau: number): number
	return math.clamp(Config.Belt.Speed * (tau - tauEnter), 0, Anchors.BeltLength)
end

function Motion.beltPos(s: number): Vector3
	local p = Anchors.beltAt(s)
	return p
end

function Motion.chuteX(t0: number, t: number): number
	local D = Config.Drop
	local x = Motion.pingPong(D.XMin, 1, Config.AutoDrop.ChuteSpeed, t - t0, D.XMin, D.XMax)
	return x
end

-- the drifting x100 cup's centre x at server time t (15 bins; the same function the sim uses)
function Motion.cupX(t: number): number
	return Layout.cupX(t)
end

function Motion.attrs(): { [string]: any }
	return workspace:GetAttributes()
end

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
