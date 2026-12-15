--!strict
--[[
	Shared/Flight: PURE pigeon flight + DASH (contract §4.2, GDD §5). The client Pilot, the headless bots and the
	server Guard use the same numbers (Config.Flight / Config.Dash). No services, no Instances.

	Body  = { pos, vel, heading (flat unit), grounded, dashT (s left), dashDir (flat unit) }
	Input = { move (camera-relative world XZ, |move| <= 1), flap (held), flapPressed (this frame) }
	Mods  = { maxH, climb, sink, accelH, dashMult, dashTime, hover?, netted? }
	Zone  = { kind = "free" | "sealed" | "pushOut" | "goal", center, radius }

	Flight.mods(d): Mods            d = { speedMult, climbMult, slowMult?, sink?, hover?, netted? }
	Flight.live(get, wget, now, pos?): Mods   the card-aware mods from the replicated attributes (Pilot, bots, Guard):
	                                get(key) = a player attribute, wget(key) = a workspace attribute. SpeedMult x
	                                HeadStart (fly, GateAt..+HeadStart: x1.4) x FlockBoost x Jammer (flat within
	                                JammerRadius of the tower: x0.7) x Shield Breaker (SlowUntil: x0.7); ClimbMult;
	                                Sink; Hover; NetUntil (netted: sinks at NetDrop, no flap)
	Flight.velocity(b, i, m, dt, z, bounds): (vel, heading, dashT)   the new velocity (Pilot feeds LinearVelocity)
	Flight.step(b, i, m, dt, z, bounds, groundY): Body                 velocity + integrate (bots, tests)
	Flight.dash(b, i, m): Body       starts a dash (dashT = dashTime, dashDir = move or heading)
	Flight.guardSpeed(m): number     the 3D speed cap the Guard budget uses
	Flight.body(pos, heading?): Body a resting body
]]

local Config = require(script.Parent.Config)

local F = Config.Flight
local D = Config.Dash

export type Body = { pos: Vector3, vel: Vector3, heading: Vector3, grounded: boolean, dashT: number, dashDir: Vector3 }
export type Input = { move: Vector3, flap: boolean, flapPressed: boolean }
export type Mods = {
	maxH: number,
	climb: number,
	sink: number,
	accelH: number,
	dashMult: number,
	dashTime: number,
	hover: boolean?,
	netted: boolean?,
}
export type Zone = { kind: string, center: Vector3, radius: number }
export type Bounds = { min: Vector3, max: Vector3 }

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

-- rotate a flat unit vector toward another by at most maxRad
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

function Flight.mods(d: { speedMult: number?, climbMult: number?, slowMult: number?, sink: number?, hover: boolean?, netted: boolean? }?): Mods
	local x = d or {}
	local speed = (x.speedMult or 1) * (x.slowMult or 1)
	return {
		maxH = F.MaxH * speed,
		climb = F.Climb * (x.climbMult or 1),
		sink = x.sink or F.Sink,
		accelH = F.AccelH,
		dashMult = D.Mult,
		dashTime = D.Time,
		hover = x.hover == true,
		netted = x.netted == true,
	}
end

local function num(v: any, default: number): number
	return if type(v) == "number" and v == v then v else default
end

function Flight.live(get: (string) -> any, wget: (string) -> any, now: number, pos: Vector3?): Mods
	local CP, CT = Config.Cards.Pigeon, Config.Cards.Turret
	local slow = 1
	if get("PigeonState") == "fly" then
		local gate = num(wget("GateAt"), -math.huge)
		if now < gate + num(get("HeadStart"), 0) then
			slow *= CP.HeadStartMult
		end
		local jr = num(wget("JammerRadius"), 0)
		if jr > 0 and pos then
			local pivot = Config.Field.TowerPivot
			local dx, dz = pos.X - pivot.X, pos.Z - pivot.Z
			if dx * dx + dz * dz <= jr * jr then
				slow *= CT.JammerMult
			end
		end
	end
	slow *= num(get("FlockBoost"), 1)
	if now < num(get("SlowUntil"), 0) then
		slow *= CT.SlowMult
	end
	return Flight.mods({
		speedMult = num(get("SpeedMult"), 1),
		climbMult = num(get("ClimbMult"), 1),
		slowMult = slow,
		sink = num(get("Sink"), F.Sink),
		hover = get("Hover") == true,
		netted = now < num(get("NetUntil"), 0),
	})
end

function Flight.body(pos: Vector3, heading: Vector3?): Body
	local h = unitOr(flat(heading or FORWARD), FORWARD)
	return { pos = pos, vel = Vector3.zero, heading = h, grounded = false, dashT = 0, dashDir = h }
end

function Flight.guardSpeed(m: Mods): number
	return math.sqrt(m.maxH * m.maxH + m.climb * m.climb)
end

function Flight.dash(b: Body, i: Input, m: Mods): Body
	local mv = flat(i.move)
	local dir = if mv.Magnitude > 0.05 then mv.Unit else unitOr(flat(b.heading), FORWARD)
	return {
		pos = b.pos,
		vel = dir * m.maxH * m.dashMult,
		heading = dir,
		grounded = false,
		dashT = m.dashTime,
		dashDir = dir,
	}
end

-- the new velocity for this frame (does not move the body)
function Flight.velocity(b: Body, i: Input, m: Mods, dt: number, z: Zone?, bounds: Bounds?): (Vector3, Vector3, number)
	local vel = b.vel
	if vel ~= vel then
		vel = Vector3.zero
	end
	local vh = flat(vel)
	local vy = vel.Y
	local heading = unitOr(flat(b.heading), FORWARD)
	local dashT = b.dashT
	local move = flat(i.move)
	local mmag = math.min(1, move.Magnitude)

	if dashT > 0 then
		dashT = math.max(0, dashT - dt)
		local dir = unitOr(flat(b.dashDir), heading)
		heading = dir
		vh = dir * m.maxH * m.dashMult
		vy = 0
	else
		local want = if mmag > 0.05 then move.Unit else heading
		heading = turnToward(heading, want, math.rad(F.TurnRate) * dt)
		local target: number
		local hovering = m.hover == true and mmag <= 0.05 and not i.flap and not i.flapPressed and not b.grounded
		if b.grounded and not i.flap and not i.flapPressed then
			target = F.Waddle * mmag
		elseif mmag > 0.05 then
			target = m.maxH * mmag
		elseif hovering then
			target = 0 -- Hover: no stick = hold still
		else
			target = F.Drift
		end
		local speed = vh.Magnitude
		if speed > m.maxH + 0.01 then
			-- dash exit (or a knock): ease back to max over EaseOut, never a stop
			local rate = m.maxH * (m.dashMult - 1) / D.EaseOut
			speed = math.max(target, speed - rate * dt)
		else
			speed = approach(speed, target, m.accelH, dt)
		end
		vh = heading * speed
		-- vertical
		if m.netted then
			vy = approach(vy, -Config.Cards.Turret.NetDrop, F.SinkAccel * 2, dt) -- netted: no flap
		elseif hovering then
			vy = approach(vy, 0, F.SinkAccel, dt)
		else
			if i.flapPressed then
				vy = math.max(vy, F.FlapImpulse)
			end
			if i.flap or i.flapPressed then
				vy = approach(vy, m.climb, F.ClimbAccel, dt)
			elseif b.grounded then
				vy = approach(vy, -F.GroundSink, F.SinkAccel * 2, dt)
			else
				vy = approach(vy, -m.sink, F.SinkAccel, dt)
			end
		end
	end

	local pos = b.pos
	-- ceiling
	local ceiling = if bounds then bounds.max.Y else F.Ceiling
	if pos.Y >= ceiling then
		vy = math.min(vy, if pos.Y > ceiling + 2 then -F.EdgePush * 0.5 else 0)
	end
	-- soft field wall: push back inward at EdgePush
	if bounds then
		local x, zz = vh.X, vh.Z
		if pos.X > bounds.max.X then
			x = math.min(x, -F.EdgePush)
		elseif pos.X < bounds.min.X then
			x = math.max(x, F.EdgePush)
		end
		if pos.Z > bounds.max.Z then
			zz = math.min(zz, -F.EdgePush)
		elseif pos.Z < bounds.min.Z then
			zz = math.max(zz, F.EdgePush)
		end
		vh = Vector3.new(x, 0, zz)
	end
	-- nest zones
	if z and z.kind ~= "free" then
		local off = pos - z.center
		local dist = off.Magnitude
		local out = unitOr(off, Vector3.new(0, 1, 0))
		if z.kind == "sealed" or z.kind == "goal" then
			local wall = z.radius - F.NestSlack
			if dist > wall then
				local v = vh + Vector3.new(0, vy, 0)
				local outward = v:Dot(out)
				local want = -F.EdgePush * math.clamp((dist - wall) / F.NestSlack, 0.3, 1)
				if outward > want then
					v += out * (want - outward)
				end
				vh, vy = flat(v), v.Y
			end
		elseif z.kind == "pushOut" and dist < z.radius then
			local o = unitOr(flat(off), heading)
			local outward = vh:Dot(o)
			if outward < F.PushOut then
				vh += o * (F.PushOut - outward)
			end
		end
	end
	return Vector3.new(vh.X, vy, vh.Z), heading, dashT
end

function Flight.step(b: Body, i: Input, m: Mods, dt: number, z: Zone?, bounds: Bounds?, groundY: number): Body
	local vel, heading, dashT = Flight.velocity(b, i, m, dt, z, bounds)
	local pos = b.pos + vel * dt
	local grounded = false
	if pos.Y <= groundY then
		pos = Vector3.new(pos.X, groundY, pos.Z)
		if vel.Y < 0 then
			vel = Vector3.new(vel.X, 0, vel.Z)
		end
		grounded = true
	end
	return { pos = pos, vel = vel, heading = heading, grounded = grounded, dashT = dashT, dashDir = b.dashDir }
end

return Flight
