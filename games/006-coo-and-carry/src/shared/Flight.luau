--!strict
--[[
	Shared/Flight: PURE pigeon flight + DASH + stamina (contract §1.2, §4.2; copied from game 004 and retuned for an
	open world). The client Pilot, server bots/NPCs, tests and the Guard use the same numbers (Config.Flight / Dash /
	Stamina / Sky). No services, no Instances.

	Body  = { pos, vel, heading (flat unit), grounded, dashT (s left), dashDir (flat unit), ease (s of fast dash ease) }
	Input = { move (camera-relative world XZ, |move| <= 1), flap (held), flapPressed (this frame) }
	Mods  = { maxH0 (no fill), maxH, climb, sink, accelH, flap, dashMult, dashTime, ribbon, pull, hover, noFlap, noDash }

	Flight.mods(d): Mods      d = { speedMult?, fill?, dizzy?, puffed?, air: Sky.Air?, hover? }
	                          maxH = MaxH x speedMult x (1 - FillSlow x fill) (x DizzySpeed while dizzy); in a ribbon lane
	                          the target speed is x RibbonMult and the glide sinks 0; puffed / dizzy = no climb
	Flight.live(get, now, pos, heading, extra?): Mods   from the replicated attrs (SpeedMult, Fill, DizzyUntil) + Sky.at;
	                          extra = { puffed?, hover? } (client-only state)
	Flight.velocity(b, i, m, dt, bounds?): (vel, heading, dashT, ease)   Pilot feeds vel to its LinearVelocity
	Flight.step(b, i, m, dt, bounds?, groundY): Body    velocity + integrate (bots, tests)
	Flight.dash(b, i, m): Body       starts a dash (dashT = dashTime, dashDir = move or heading)
	Flight.guardSpeed(m): number     the Guard's 3D cap: sqrt((maxH0 x RibbonMult)^2 + climb^2)
	Flight.body(pos, heading?): Body
	Flight.stamina(s, climbing, fill, max, dt): Stamina   s = { value, puffed }; drains while climbing (x fill), refills
	                          otherwise; 0 = puffed until PuffedResume
]]

local Config = require(script.Parent.Config)
local Sky = require(script.Parent.Sky)

local F = Config.Flight
local D = Config.Dash
local ST = Config.Stamina

export type Body = {
	pos: Vector3,
	vel: Vector3,
	heading: Vector3,
	grounded: boolean,
	dashT: number,
	dashDir: Vector3,
	ease: number?,
}
export type Input = { move: Vector3, flap: boolean, flapPressed: boolean }
export type Mods = {
	maxH0: number,
	maxH: number,
	climb: number,
	sink: number,
	accelH: number,
	flap: number,
	dashMult: number,
	dashTime: number,
	ribbon: number,
	pull: Vector3,
	hover: boolean,
	noFlap: boolean,
	noDash: boolean,
}
export type Bounds = { min: Vector3, max: Vector3 }
export type Stamina = { value: number, puffed: boolean }

local Flight = {}

local FORWARD = Vector3.new(0, 0, -1)

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function unitOr(v: Vector3, fallback: Vector3): Vector3
	local m = v.Magnitude
	if m < 1e-4 or m ~= m then
		return fallback
	end
	return v / m
end

local function approach(cur: number, target: number, rate: number, dt: number): number
	if cur < target then
		return math.min(target, cur + rate * dt)
	end
	return math.max(target, cur - rate * dt)
end

local function turnToward(h: Vector3, want: Vector3, maxRad: number): Vector3
	local a = math.atan2(-h.X, -h.Z)
	local b = math.atan2(-want.X, -want.Z)
	local d = (b - a + math.pi) % (2 * math.pi) - math.pi
	if math.abs(d) <= maxRad then
		return want
	end
	local na = a + math.sign(d) * maxRad
	return Vector3.new(-math.sin(na), 0, -math.cos(na))
end

local function num(v: any, default: number): number
	return if type(v) == "number" and v == v then v else default
end

function Flight.mods(d: { speedMult: number?, fill: number?, dizzy: boolean?, puffed: boolean?, air: any?, hover: boolean? }?): Mods
	local x = d or {}
	local speed = math.clamp(num(x.speedMult, 1), 0.1, 3)
	local fill = math.clamp(num(x.fill, 0), 0, 1)
	local maxH0 = F.MaxH * speed
	local maxH = maxH0 * (1 - F.FillSlow * fill)
	if x.dizzy then
		maxH *= Config.Snatch.DizzySpeed
	end
	local air = x.air
	local ribbon = if air and type(air.ribbon) == "number" then air.ribbon else 1
	return {
		maxH0 = maxH0,
		maxH = maxH,
		climb = F.Climb,
		sink = if ribbon > 1 then 0 else F.Sink,
		accelH = F.AccelH * (1 - F.FillAccel * fill),
		flap = F.FlapImpulse * (1 - F.FillFlap * fill),
		dashMult = D.Mult,
		dashTime = D.Time,
		ribbon = ribbon,
		pull = if air and typeof(air.pull) == "Vector3" then air.pull else Vector3.zero,
		hover = x.hover == true,
		noFlap = x.puffed == true or x.dizzy == true,
		noDash = x.dizzy == true,
	}
end

function Flight.live(get: (string) -> any, now: number, pos: Vector3?, heading: Vector3?, extra: { puffed: boolean?, hover: boolean? }?): Mods
	local e = extra or {}
	return Flight.mods({
		speedMult = num(get("SpeedMult"), 1),
		fill = num(get("Fill"), 0),
		dizzy = now < num(get("DizzyUntil"), 0),
		puffed = e.puffed,
		hover = e.hover,
		air = if pos then Sky.at(pos, heading or FORWARD) else nil,
	})
end

function Flight.body(pos: Vector3, heading: Vector3?): Body
	local h = unitOr(flat(heading or FORWARD), FORWARD)
	return { pos = pos, vel = Vector3.zero, heading = h, grounded = false, dashT = 0, dashDir = h, ease = 0 }
end

function Flight.guardSpeed(m: Mods): number
	local h = m.maxH0 * Config.Sky.RibbonMult
	return math.sqrt(h * h + m.climb * m.climb)
end

function Flight.dash(b: Body, i: Input, m: Mods): Body
	local mv = flat(i.move)
	local dir = if mv.Magnitude > 0.05 then mv.Unit else unitOr(flat(b.heading), FORWARD)
	return {
		pos = b.pos,
		vel = dir * m.maxH * m.ribbon * m.dashMult,
		heading = dir,
		grounded = false,
		dashT = m.dashTime,
		dashDir = dir,
		ease = 0,
	}
end

function Flight.velocity(b: Body, i: Input, m: Mods, dt: number, bounds: Bounds?): (Vector3, Vector3, number, number)
	local vel = b.vel
	if vel ~= vel then
		vel = Vector3.zero
	end
	local vh = flat(vel)
	local vy = vel.Y
	local heading = unitOr(flat(b.heading), FORWARD)
	local dashT = b.dashT
	local ease = num(b.ease, 0)
	local move = flat(i.move)
	local mmag = math.min(1, move.Magnitude)
	local cruise = m.maxH * m.ribbon

	if dashT > 0 then
		dashT = math.max(0, dashT - dt)
		local dir = unitOr(flat(b.dashDir), heading)
		heading = dir
		vh = dir * cruise * m.dashMult
		vy = 0
		if dashT <= 0 then
			ease = D.EaseOut
		end
	else
		ease = math.max(0, ease - dt)
		local want = if mmag > 0.05 then move.Unit else heading
		heading = turnToward(heading, want, math.rad(F.TurnRate) * dt)
		local flapping = (i.flap or i.flapPressed) and not m.noFlap
		local hovering = m.hover and mmag <= 0.05 and not flapping and not b.grounded
		local target: number
		if b.grounded and not flapping then
			target = F.Waddle * mmag
		elseif hovering then
			target = 0
		elseif m.ribbon > 1 then
			target = cruise * math.max(mmag, 0.8) -- the wind carries you even with the stick released
		elseif mmag > 0.05 then
			target = m.maxH * mmag
		else
			target = F.Drift
		end
		local speed = vh.Magnitude
		if speed > cruise + 0.01 and speed > target then
			-- above cruise: a dash eases back fast, a ribbon exit glides down
			local rate = if ease > 0 then m.maxH * (m.dashMult - 1) / D.EaseOut else F.OverDecel
			speed = math.max(target, speed - rate * dt)
		elseif hovering then
			speed = approach(speed, 0, F.HoverBrake, dt)
		else
			speed = approach(speed, target, m.accelH, dt)
		end
		vh = heading * speed + m.pull
		-- vertical
		if i.flapPressed and not m.noFlap then
			vy = math.max(vy, m.flap)
		end
		if flapping then
			vy = approach(vy, m.climb, F.ClimbAccel, dt)
		elseif b.grounded then
			vy = approach(vy, -F.GroundSink, F.SinkAccel * 2, dt)
		elseif hovering then
			vy = approach(vy, 0, F.SinkAccel, dt)
		else
			vy = approach(vy, -m.sink, F.SinkAccel, dt)
		end
	end

	local pos = b.pos
	local bx = bounds or Sky.bounds()
	if pos.Y >= bx.max.Y then
		vy = math.min(vy, if pos.Y > bx.max.Y + 2 then -F.EdgePush * 0.5 else 0)
	end
	local x, zz = vh.X, vh.Z
	if pos.X > bx.max.X then
		x = math.min(x, -F.EdgePush)
	elseif pos.X < bx.min.X then
		x = math.max(x, F.EdgePush)
	end
	if pos.Z > bx.max.Z then
		zz = math.min(zz, -F.EdgePush)
	elseif pos.Z < bx.min.Z then
		zz = math.max(zz, F.EdgePush)
	end
	return Vector3.new(x, vy, zz), heading, dashT, ease
end

function Flight.step(b: Body, i: Input, m: Mods, dt: number, bounds: Bounds?, groundY: number): Body
	local vel, heading, dashT, ease = Flight.velocity(b, i, m, dt, bounds)
	local pos = b.pos + vel * dt
	local grounded = false
	if pos.Y <= groundY then
		pos = Vector3.new(pos.X, groundY, pos.Z)
		if vel.Y < 0 then
			vel = Vector3.new(vel.X, 0, vel.Z)
		end
		grounded = true
	end
	return { pos = pos, vel = vel, heading = heading, grounded = grounded, dashT = dashT, dashDir = b.dashDir, ease = ease }
end

function Flight.staminaMax(wings: any): number
	local t = ST.Max
	local k = if type(wings) == "number" and wings == wings then math.clamp(math.floor(wings), 1, #t) else 1
	return t[k]
end

function Flight.stamina(s: Stamina, climbing: boolean, fill: number, max: number, dt: number): Stamina
	local v = s.value
	local puffed = s.puffed
	if climbing and not puffed then
		v -= ST.Drain * (1 + ST.FillDrain * math.clamp(fill, 0, 1)) * dt
		if v <= 0 then
			v = 0
			puffed = true
		end
	else
		v = math.min(max, v + ST.Regen * dt)
		if puffed and v >= ST.PuffedResume then
			puffed = false
		end
	end
	return { value = v, puffed = puffed }
end

return Flight
