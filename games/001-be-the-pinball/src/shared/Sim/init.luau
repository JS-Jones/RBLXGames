--!strict
--!native
--!optimize 2
--[[
	Sim: the pure, deterministic 2D pinball sim (GDD 5; design/contract.md 3.3). Owner: gameplay-engineer (WP-Table).
	No services, no task/tick/os.clock. Its only randomness is a Random it owns (stuck-kick spread, Nest exit is the
	runtime's). Fixed step Config.Physics.Step (1/240 s).

	Sim.new(opts: { layout: LayoutData?, seed: number?, rules: Rules? }?): Sim       -- state Off
	Sim.setRules(sim, patch)                -- shallow-merges into sim.rules
	Sim.placeInPlunger(sim, lockFor?)       -- state Plunger at plungerRest, v = 0, charge 0
	Sim.setFlip(sim, down)                  -- Play: swings both flippers (target set at once), Flip/FlipRelease;
	                                           Plunger: charge / launch; other states: recorded (flippers still swing)
	Sim.setNudge(sim, sx, sy)               -- raw stick (table axes: +x right, +y up-table); deadzone applied inside
	Sim.launch(sim, charge, auto?)          -- direct launch (ball save / AFK auto-launch: no skill snap when auto)
	Sim.step(sim)                           -- exactly one Config.Physics.Step
	Sim.advance(sim, dt): number            -- accumulator; at most MaxStepsPerFrame steps; excess dropped
	Sim.setRadius(sim, r)                   -- pending until it fits (GDD 5.11); emits SizeApplied
	Sim.hold(sim, state, x?, y?)            -- "Held" | "Tunnel" | "Nest": frozen, no gravity or collisions
	Sim.release(sim, x, y, vx, vy)          -- back to Play
	Sim.impulse(sim, vx, vy, mode)          -- "add" | "set"; ignored unless Play
	Sim.setAttractor(sim, x, y, range, accel) / Sim.clearAttractor(sim)
	Sim.setRivals(sim, rivals: { Rival }?)  -- rival orbs in Play (GDD 26.5): elastic pushes on this ball only, emits
	                                           RivalBump { slot, speed }; nil = none (the solo sim, bit for bit)
	Sim.setVerdict(sim, verdict)            -- "Save" | "Next" | "Over" after a Drain (contract 3.3)
	Sim.takeEvents(sim): { SimEvent }
	Sim.flipperGeometry(sim, side): (px, py, tipX, tipY)
	Sim.flipperTableDeg(sim, side): number  -- that flipper's table-frame angle now
	Sim.clone(sim): Sim                     -- deep copy (shares the read-only layout and broadphase)
	Sim.reset(sim)                          -- to Off, clears events and stats
	Sim.isTiny(sim) / Sim.isGiant(sim): boolean

	Flipper contacts: inside the active window a contact on the upper face is a flip hit
	(v = n*S + tangent*(v.tangent)*KeepTangent, n = the upper-face normal at contact). The flipper tip outruns the
	ball (about 600 studs/s vs 220), so after a hit the rest of that swing only pushes the ball's position ("carries" it)
	and keeps the hit velocity; timing still sets the aim, and nothing passes through the bone.

	Scoring contacts (GDD 26.10, contract 16.4): BumperHit { id = "L" | "R" | "C" | "Nest" }, SlingHit { side },
	PostHit { id = the Layout Post circle id } when the approach speed is >= Post.MinApproach, once per Post.Cooldown
	per post. RampEnter never fires for a GIANT ball (GDD 26.8).
]]

local Config = require(script.Parent.Config)
local Layout = require(script.Parent.Layout)
local Collide = require(script.Collide)

export type SimState = "Off" | "Plunger" | "Play" | "Ramp" | "Tunnel" | "Nest" | "Held" | "Draining"
export type Verdict = "Save" | "Next" | "Over"
export type SimEventKind =
	"ChargeStart"
	| "ChargeInWindow"
	| "Launch"
	| "GateReturn"
	| "Flip"
	| "FlipRelease"
	| "FlipHit"
	| "BumperHit"
	| "PostHit"
	| "RivalBump"
	| "SlingHit"
	| "LaneRoll"
	| "RampEnter"
	| "RampExit"
	| "KickbackFire"
	| "EyeEnter"
	| "Drain"
	| "StuckKick"
	| "BallRescue"
	| "SizeApplied"
	| "PlungerReady"
	| "AutoLaunch"
export type SimEvent = {
	kind: SimEventKind,
	t: number,
	x: number,
	y: number,
	side: ("L" | "R")?,
	id: string?, -- BumperHit: "L" | "R" | "C" | "Nest" (the Nest Skull); PostHit: the Layout Post circle id (e.g. "SepPostL")
	lane: number?,
	eye: number?,
	charge: number?,
	inWindow: boolean?,
	perfect: boolean?,
	param: number?,
	speed: number?,
	radius: number?,
	slot: number?, -- RivalBump: the rival's orb slot
	vt: number?, -- RivalBump: set by the runtime (the rival's view time in server time), not by the sim
}
-- A rival orb as this client sees it (contract 16.4, GDD 26.5): interpolated position and velocity at view time
export type Rival = { slot: number, x: number, y: number, vx: number, vy: number, r: number }
export type Rules = {
	perfectWindow: number,
	chargeTime: number,
	skillLane: number,
	skillWindow: { number }?,
	skillSpeed: number?,
	kickbackL: boolean,
	kickbackR: boolean,
	kickbackUnlimited: boolean,
	nestOpen: boolean,
	knockMult: number, -- GDD 26.4 Iron Shell: rival pushes on this ball x this (1 = normal)
}
export type SimStats = {
	flips: number,
	flipHits: number,
	perfects: number,
	bumpers: number,
	posts: number,
	slings: number,
	lanes: number,
	ramps: number,
	stuckKicks: number,
	rescues: number,
	maxY: number,
}
type Attractor = { x: number, y: number, range: number, accel: number }
export type Sim = {
	rivals: { Rival }?, -- nil = no rivals: the sim is exactly the solo sim
	rivalT: number, -- sim.t when rivals were set (they are extrapolated from then)
	bumpT: { [number]: number }, -- per rival slot: sim.t of the last RivalBump event
	launchT: number, -- sim.t of the last plunger launch (rivals are ignored for Pvp.LaunchGrace after it)
	t: number,
	x: number,
	y: number,
	vx: number,
	vy: number,
	radius: number,
	targetRadius: number,
	state: SimState,
	stateT: number,
	charge: number,
	charging: boolean,
	flipHeld: boolean,
	pressT: number,
	flipperDeg: number,
	touchingFlipper: boolean,
	inputLockedUntil: number,
	rules: Rules,
	stats: SimStats,
	outbox: { SimEvent },
	-- internal (read-only outside Sim)
	layout: Layout.LayoutData,
	bp: Collide.Broadphase,
	rng: Random,
	acc: number,
	nudgeX: number,
	nudgeY: number,
	nudging: boolean,
	attractor: Attractor?,
	touchL: boolean,
	touchR: boolean,
	touchAtPressL: boolean,
	touchAtPressR: boolean,
	hitPressL: number,
	hitPressR: number,
	perfectPress: number,
	bumperT: { [string]: number },
	postT: { [string]: number },
	slingT: { [string]: number },
	laneT: { number },
	stuckT: number,
	drainT: number,
	verdict: Verdict?,
	autoLaunchAt: number,
	readyEmitted: boolean,
	windowEmitted: boolean,
	insideSolid: boolean,
}

local Sim = {}

local PH = Config.Physics
local FL = Config.Flipper
local STEP = PH.Step
local GRAVITY = PH.Gravity
local MAX_SPEED = PH.MaxSpeed
local DRAG = PH.Drag
local REST_DEG = FL.RestDeg
local UP_DEG = FL.UpDeg
local UP_SPEED = (UP_DEG - REST_DEG) / FL.UpTime
local DOWN_SPEED = (UP_DEG - REST_DEG) / FL.DownTime
local REST_THRESHOLD = 6 -- approach speeds below this settle with no bounce (resting contact)
local FRICTION_MIN_APPROACH = 20 -- wall friction applies to real impacts only, not to rolling contact
local SLING_COOLDOWN = 0.15
local POST = Config.Post
local LANE_COOLDOWN = 0.5
local TOUCH_SLACK = 0.6
local NORMAL_R = Config.Ball.Radius

local function defaultRules(): Rules
	return {
		perfectWindow = FL.PerfectWindow,
		chargeTime = Config.Plunger.ChargeTime,
		skillLane = 0,
		skillWindow = nil,
		skillSpeed = nil,
		kickbackL = false,
		kickbackR = false,
		kickbackUnlimited = false,
		nestOpen = true,
		knockMult = 1,
	}
end

local function newStats(): SimStats
	return {
		flips = 0,
		flipHits = 0,
		perfects = 0,
		bumpers = 0,
		posts = 0,
		slings = 0,
		lanes = 0,
		ramps = 0,
		stuckKicks = 0,
		rescues = 0,
		maxY = 0,
	}
end

local bpCache: { [any]: Collide.Broadphase } = {}
local function broadphaseFor(layout: Layout.LayoutData): Collide.Broadphase
	local bp = bpCache[layout]
	if not bp then
		bp = Collide.compile(layout)
		bpCache[layout] = bp
	end
	return bp
end

function Sim.new(opts: { layout: Layout.LayoutData?, seed: number?, rules: Rules? }?): Sim
	local o = opts or {}
	local layout = o.layout or Layout.Default
	local rest = layout.plungerRest
	local sim: Sim = {
		t = 0,
		x = rest.X,
		y = rest.Y,
		vx = 0,
		vy = 0,
		radius = NORMAL_R,
		targetRadius = NORMAL_R,
		state = "Off",
		stateT = 0,
		charge = 0,
		charging = false,
		flipHeld = false,
		pressT = -math.huge,
		flipperDeg = REST_DEG,
		touchingFlipper = false,
		inputLockedUntil = 0,
		rules = o.rules or defaultRules(),
		stats = newStats(),
		outbox = {},
		layout = layout,
		bp = broadphaseFor(layout),
		rng = Random.new(o.seed or 1),
		acc = 0,
		nudgeX = 0,
		nudgeY = 0,
		nudging = false,
		attractor = nil,
		touchL = false,
		touchR = false,
		touchAtPressL = false,
		touchAtPressR = false,
		hitPressL = -1,
		hitPressR = -1,
		perfectPress = -1,
		bumperT = { L = -math.huge, R = -math.huge, C = -math.huge, Nest = -math.huge },
		postT = {},
		rivals = nil,
		rivalT = 0,
		bumpT = {},
		launchT = -math.huge,
		slingT = { L = -math.huge, R = -math.huge },
		laneT = { -math.huge, -math.huge, -math.huge, -math.huge },
		stuckT = 0,
		drainT = 0,
		verdict = nil,
		autoLaunchAt = math.huge,
		readyEmitted = true,
		windowEmitted = false,
		insideSolid = false,
	}
	return sim
end

local function emit(sim: Sim, kind: SimEventKind): SimEvent
	local ev: SimEvent = { kind = kind, t = sim.t, x = sim.x, y = sim.y }
	table.insert(sim.outbox, ev)
	return ev
end

local function setState(sim: Sim, s: SimState)
	sim.state = s
	sim.stateT = 0
end

function Sim.isTiny(sim: Sim): boolean
	return sim.radius < NORMAL_R - 0.5
end

function Sim.isGiant(sim: Sim): boolean
	return sim.radius > NORMAL_R + 0.5
end

local function clampSpeed(sim: Sim)
	local s2 = sim.vx * sim.vx + sim.vy * sim.vy
	if s2 > MAX_SPEED * MAX_SPEED then
		local k = MAX_SPEED / math.sqrt(s2)
		sim.vx *= k
		sim.vy *= k
	end
end

function Sim.setRules(sim: Sim, patch: { [string]: any })
	local r = sim.rules :: any
	for k, v in patch do
		r[k] = v
	end
end

function Sim.placeInPlunger(sim: Sim, lockFor: number?)
	local rest = sim.layout.plungerRest
	setState(sim, "Plunger")
	sim.x, sim.y = rest.X, rest.Y
	sim.vx, sim.vy = 0, 0
	sim.charge = 0
	sim.charging = false
	sim.windowEmitted = false
	sim.inputLockedUntil = sim.t + (lockFor or 0)
	sim.readyEmitted = false
	sim.autoLaunchAt = math.huge
	sim.verdict = nil
	sim.stuckT = 0
end

local function doLaunch(sim: Sim, charge: number, auto: boolean)
	local P = Config.Plunger
	charge = math.clamp(charge, 0, 1)
	local speed = P.SpeedMin + (P.SpeedMax - P.SpeedMin) * charge
	local inWindow = false
	local rules = sim.rules
	local win = rules.skillWindow
	if not auto and rules.skillLane > 0 and win and charge >= win[1] and charge <= win[2] then
		inWindow = true
		local snap = rules.skillSpeed
		if snap and snap > 0 then
			speed = snap
		end
	end
	local rest = sim.layout.plungerRest
	setState(sim, "Play")
	sim.x, sim.y = rest.X, rest.Y
	sim.vx, sim.vy = 0, speed
	sim.charging = false
	sim.charge = charge
	sim.autoLaunchAt = math.huge
	sim.stuckT = 0
	sim.launchT = sim.t
	local ev = emit(sim, if auto then "AutoLaunch" else "Launch")
	ev.charge = charge
	ev.inWindow = inWindow
	ev.speed = speed
end

function Sim.launch(sim: Sim, charge: number, auto: boolean?)
	if sim.state ~= "Plunger" then
		return
	end
	doLaunch(sim, charge, auto == true)
end

function Sim.setFlip(sim: Sim, down: boolean)
	if down == sim.flipHeld then
		return
	end
	sim.flipHeld = down
	local st = sim.state
	if st == "Plunger" then
		if sim.t < sim.inputLockedUntil or sim.autoLaunchAt < math.huge then
			sim.charging = false
			return
		end
		if down then
			sim.charging = true
			sim.charge = 0
			sim.windowEmitted = false
			emit(sim, "ChargeStart")
		elseif sim.charging then
			sim.charging = false
			if sim.charge >= Config.Plunger.MinCharge then
				doLaunch(sim, sim.charge, false)
			else
				sim.charge = 0
			end
		end
		return
	end
	if st == "Off" then
		return
	end
	if down then
		sim.pressT = sim.t
		sim.touchAtPressL = sim.touchL
		sim.touchAtPressR = sim.touchR
		if st == "Play" then
			sim.stats.flips += 1
		end
		emit(sim, "Flip")
	else
		emit(sim, "FlipRelease")
	end
end

function Sim.setNudge(sim: Sim, sx: number, sy: number)
	if sx ~= sx or sy ~= sy then
		sx, sy = 0, 0
	end
	local m = math.sqrt(sx * sx + sy * sy)
	local dz = Config.Nudge.Deadzone
	if m <= dz then
		sim.nudgeX, sim.nudgeY, sim.nudging = 0, 0, false
		return
	end
	local mag = math.min(1, (m - dz) / (1 - dz))
	sim.nudgeX, sim.nudgeY = sx / m * mag, sy / m * mag
	sim.nudging = true
end

function Sim.setRadius(sim: Sim, r: number)
	if r ~= r or r <= 0 then
		return
	end
	sim.targetRadius = r
end

function Sim.hold(sim: Sim, state: "Held" | "Tunnel" | "Nest", x: number?, y: number?)
	setState(sim, state)
	if x and y then
		sim.x, sim.y = x, y
	end
	sim.vx, sim.vy = 0, 0
	sim.charging = false
end

function Sim.release(sim: Sim, x: number, y: number, vx: number, vy: number)
	setState(sim, "Play")
	sim.x, sim.y, sim.vx, sim.vy = x, y, vx, vy
	clampSpeed(sim)
	sim.stuckT = 0
end

function Sim.impulse(sim: Sim, vx: number, vy: number, mode: "add" | "set")
	if sim.state ~= "Play" or vx ~= vx or vy ~= vy then
		return
	end
	if mode == "set" then
		sim.vx, sim.vy = vx, vy
	else
		sim.vx += vx
		sim.vy += vy
	end
	clampSpeed(sim)
end

function Sim.setAttractor(sim: Sim, x: number, y: number, range: number, accel: number)
	sim.attractor = { x = x, y = y, range = range, accel = accel }
end

function Sim.clearAttractor(sim: Sim)
	sim.attractor = nil
end

function Sim.setVerdict(sim: Sim, verdict: Verdict)
	sim.verdict = verdict
end

function Sim.takeEvents(sim: Sim): { SimEvent }
	local out = sim.outbox
	sim.outbox = {}
	return out
end

function Sim.flipperTableDeg(sim: Sim, side: "L" | "R"): number
	return if side == "L" then sim.flipperDeg else 180 - sim.flipperDeg
end

function Sim.flipperGeometry(sim: Sim, side: "L" | "R"): (number, number, number, number)
	local def = sim.layout.flippers[side]
	local a = math.rad(Sim.flipperTableDeg(sim, side))
	return def.px, def.py, def.px + math.cos(a) * def.length, def.py + math.sin(a) * def.length
end

function Sim.reset(sim: Sim)
	setState(sim, "Off")
	sim.outbox = {}
	sim.stats = newStats()
	sim.vx, sim.vy = 0, 0
	sim.charging = false
	sim.charge = 0
	sim.verdict = nil
	sim.autoLaunchAt = math.huge
	sim.stuckT = 0
	sim.attractor = nil
	sim.rivals = nil
	table.clear(sim.bumpT)
end

-- Rival orbs for ball-to-ball pushes (GDD 26.5). Call once per frame with the rivals in state Play (never your own
-- ball); nil or {} removes them. Between calls each rival moves on at its velocity for at most RIVAL_AHEAD_MAX.
function Sim.setRivals(sim: Sim, rivals: { Rival }?)
	sim.rivals = if rivals and #rivals > 0 then rivals else nil
	sim.rivalT = sim.t
end

function Sim.clone(sim: Sim): Sim
	local c = table.clone(sim) :: any
	c.rules = table.clone(sim.rules)
	if sim.rules.skillWindow then
		c.rules.skillWindow = table.clone(sim.rules.skillWindow)
	end
	c.stats = table.clone(sim.stats)
	c.outbox = table.clone(sim.outbox)
	c.rng = sim.rng:Clone()
	c.bumperT = table.clone(sim.bumperT)
	c.postT = table.clone(sim.postT)
	c.bumpT = table.clone(sim.bumpT)
	c.slingT = table.clone(sim.slingT)
	c.laneT = table.clone(sim.laneT)
	if sim.attractor then
		c.attractor = table.clone(sim.attractor)
	end
	return c :: Sim
end

---------------------------------------------------------------------------------------------------------------------
-- Collision response
---------------------------------------------------------------------------------------------------------------------
local function bounce(sim: Sim, nx: number, ny: number, vn: number, e: number, friction: boolean)
	if -vn < REST_THRESHOLD then
		e = 0
	end
	local vx, vy = sim.vx - (1 + e) * vn * nx, sim.vy - (1 + e) * vn * ny
	if friction and -vn > FRICTION_MIN_APPROACH then
		local vn2 = vx * nx + vy * ny
		local tx, ty = vx - vn2 * nx, vy - vn2 * ny
		local k = 1 - PH.WallFriction
		vx, vy = vn2 * nx + tx * k, vn2 * ny + ty * k
	end
	sim.vx, sim.vy = vx, vy
end

local function kick(sim: Sim, nx: number, ny: number, power: number, keep: number)
	local vn = sim.vx * nx + sim.vy * ny
	local tx, ty = sim.vx - vn * nx, sim.vy - vn * ny
	if Sim.isTiny(sim) then
		power *= Config.ShrinkKickMult
	end
	sim.vx = tx * keep + nx * power
	sim.vy = ty * keep + ny * power
	clampSpeed(sim)
end

local function angleDiff(a: number, b: number): number
	return math.abs((a - b + 180) % 360 - 180)
end

-- returns true if the ball left Play (eye entry)
local function respondStatic(sim: Sim, rec: Collide.Rec, nx: number, ny: number): boolean
	local vn = sim.vx * nx + sim.vy * ny
	local kind = rec.kind
	if kind == "Bumper" or kind == "NestSkull" then
		if kind == "NestSkull" and sim.rules.nestOpen and sim.radius <= Config.Nest.MaxRadiusToEnter + 1e-6 then
			local deg = math.deg(math.atan2(sim.y - rec.cy, sim.x - rec.cx))
			for _, eye in sim.layout.eyes do
				if angleDiff(deg, eye.angleDeg) <= eye.halfWidthDeg then
					Sim.hold(sim, "Tunnel", eye.x, eye.y)
					local ev = emit(sim, "EyeEnter")
					ev.eye = eye.index
					return true
				end
			end
		end
		local id = rec.bid
		if sim.t - (sim.bumperT[id] or -math.huge) >= Config.Bumper.Cooldown then
			sim.bumperT[id] = sim.t
			kick(sim, nx, ny, Config.Bumper.Kick, Config.Bumper.KeepTangent)
			sim.stats.bumpers += 1
			local ev = emit(sim, "BumperHit")
			ev.id = id
			ev.speed = math.sqrt(sim.vx * sim.vx + sim.vy * sim.vy)
		elseif vn < 0 then
			bounce(sim, nx, ny, vn, rec.e, false)
		end
		return false
	end
	if kind == "Sling" and nx * rec.knx + ny * rec.kny > 0.5 then
		local approach = -(sim.vx * rec.knx + sim.vy * rec.kny)
		local side = rec.bid
		if approach >= Config.Sling.MinApproach and sim.t - (sim.slingT[side] or -math.huge) >= SLING_COOLDOWN then
			sim.slingT[side] = sim.t
			kick(sim, rec.knx, rec.kny, Config.Sling.Kick, Config.Sling.KeepTangent)
			sim.stats.slings += 1
			local ev = emit(sim, "SlingHit")
			ev.side = side :: any
			return false
		end
	end
	if kind == "Post" and -vn >= POST.MinApproach then
		-- GDD 26.10: every post scores (per-post cooldown; the server checks it again on the claim's t)
		local pid = rec.id
		if sim.t - (sim.postT[pid] or -math.huge) >= POST.Cooldown then
			sim.postT[pid] = sim.t
			sim.stats.posts += 1
			local ev = emit(sim, "PostHit")
			ev.id = pid
		end
	end
	if vn < 0 then
		bounce(sim, nx, ny, vn, rec.e, kind == "Wall" or kind == "Gate")
	end
	return false
end

local function flipperContact(sim: Sim, side: "L" | "R", omega: number)
	local def = sim.layout.flippers[side]
	local deg = if side == "L" then sim.flipperDeg else 180 - sim.flipperDeg
	local dist, nx, ny, u = Collide.flipper(def, deg, sim.x, sim.y)
	local pen = sim.radius - dist
	if pen <= -TOUCH_SLACK then
		return
	end
	if side == "L" then
		sim.touchL = true
	else
		sim.touchR = true
	end
	if pen <= 0 then
		return
	end
	sim.x += nx * pen
	sim.y += ny * pen
	local px, py, dx, dy, ux, uy = Collide.flipperFrame(def, deg)
	local w = if side == "L" then omega else -omega -- this flipper's CCW angular speed (rad/s)
	local qx, qy = sim.x - nx * sim.radius - px, sim.y - ny * sim.radius - py
	local svx, svy = -w * qy, w * qx
	local upper = nx * ux + ny * uy > 0.2
	local pressT = sim.pressT
	local active = sim.flipHeld and sim.state == "Play" and sim.t - pressT <= FL.ActiveWindow
	local hitPress = sim.hitPressL -- one flip hit per press, across both flippers
	if upper and active then
		if hitPress ~= pressT then
			-- FLIP HIT
			local tParam = math.clamp(u / def.length, 0, 1)
			local S = FL.ImpulseMin + (FL.ImpulseMax - FL.ImpulseMin) * tParam
			if Sim.isTiny(sim) then
				S *= FL.ShrinkMult
			end
			local b = (def.pivotR - def.tipR) / def.length
			local a = math.sqrt(1 - b * b)
			local fnx, fny = dx * b + ux * a, dy * b + uy * a
			local approach = -(sim.vx * fnx + sim.vy * fny)
			local touchAtPress = if side == "L" then sim.touchAtPressL else sim.touchAtPressR
			local perfect = sim.t - pressT <= sim.rules.perfectWindow + 1e-9
				and not touchAtPress
				and tParam >= FL.PerfectMinT
				and approach >= FL.PerfectMinApproach
				and sim.perfectPress ~= pressT
			if perfect then
				S *= FL.PerfectMult
				sim.perfectPress = pressT
				sim.stats.perfects += 1
			end
			local vt = sim.vx * dx + sim.vy * dy
			sim.vx = fnx * S + dx * vt * FL.KeepTangent
			sim.vy = fny * S + dy * vt * FL.KeepTangent
			clampSpeed(sim)
			sim.hitPressL = pressT
			sim.hitPressR = pressT
			sim.stats.flipHits += 1
			local ev = emit(sim, "FlipHit")
			ev.side = side
			ev.param = tParam
			ev.perfect = perfect
			ev.speed = math.sqrt(sim.vx * sim.vx + sim.vy * sim.vy)
			return
		elseif w ~= 0 then
			-- carried by the rest of the swing: position only, never into the bone
			local vn = sim.vx * nx + sim.vy * ny
			if vn < 0 then
				sim.vx -= vn * nx
				sim.vy -= vn * ny
			end
			return
		end
	end
	-- cradle: a held, resting flipper damps a ball near its pivot so it settles in the V (GDD 2.2 criterion 9)
	if sim.flipHeld and w == 0 and u < FL.CradleZone * def.length then
		local k = math.exp(-FL.CradleDamping * PH.Step)
		sim.vx *= k
		sim.vy *= k
	end
	local rvx, rvy = sim.vx - svx, sim.vy - svy
	local rvn = rvx * nx + rvy * ny
	if rvn < 0 then
		local e = PH.FlipperRestitution
		if -rvn < REST_THRESHOLD then
			e = 0
		end
		local dvn = -(1 + e) * rvn
		rvx += dvn * nx
		rvy += dvn * ny
		-- dead rubber: Coulomb friction on the tangential (relative) speed, proportional to the normal impulse
		local tx, ty = rvx - (rvx * nx + rvy * ny) * nx, rvy - (rvx * nx + rvy * ny) * ny
		local ts = math.sqrt(tx * tx + ty * ty)
		if ts > 1e-6 then
			local k = math.max(0, 1 - FL.ContactFriction * dvn / ts)
			rvx -= tx * (1 - k)
			rvy -= ty * (1 - k)
		end
		sim.vx, sim.vy = rvx + svx, rvy + svy
		clampSpeed(sim)
	end
end

local function resolve(sim: Sim, omega: number): boolean
	local cands = Collide.candidates(sim.bp, sim.x, sim.y)
	local recDistance = Collide.recDistance
	sim.insideSolid = false
	for iter = 1, 2 do
		for i = 1, #cands do
			local rec = cands[i]
			local d, nx, ny = recDistance(rec, sim.x, sim.y)
			local pen = sim.radius - d
			if pen > 0 then
				if rec.isGate then
					local side = (sim.x - rec.ax) * rec.gnx + (sim.y - rec.ay) * rec.gny
					if side <= 0 or sim.vx * rec.gnx + sim.vy * rec.gny > 0 then
						continue
					end
					nx, ny = rec.gnx, rec.gny
					pen = sim.radius + rec.r - side
				end
				if iter == 2 and pen > sim.radius then
					sim.insideSolid = true
				end
				sim.x += nx * pen
				sim.y += ny * pen
				if respondStatic(sim, rec, nx, ny) then
					return true
				end
			end
		end
		if sim.layout.solidFlippers ~= false then
			flipperContact(sim, "L", omega)
			flipperContact(sim, "R", omega)
		end
	end
	return false
end

---------------------------------------------------------------------------------------------------------------------
-- Size
---------------------------------------------------------------------------------------------------------------------
local function inBox(b: Layout.Box, x: number, y: number, pad: number?): boolean
	local p = pad or 0
	return x >= b.x0 - p and x <= b.x1 + p and y >= b.y0 - p and y <= b.y1 + p
end

local function fits(sim: Sim, r: number): boolean
	local L = sim.layout
	if inBox(L.launchLane, sim.x, sim.y) or inBox(L.rampChannel, sim.x, sim.y) then
		return false
	end
	if inBox(L.inlanes.L, sim.x, sim.y) or inBox(L.inlanes.R, sim.x, sim.y) then
		return false
	end
	if inBox(L.outlanes.L, sim.x, sim.y) or inBox(L.outlanes.R, sim.x, sim.y) then
		return false
	end
	if Layout.distanceToSolid(L, sim.x, sim.y) < r + 0.05 then
		return false
	end
	if L.solidFlippers ~= false then
		for _, side in { "L", "R" } do
			local def = L.flippers[side]
			local d = Collide.flipper(def, Sim.flipperTableDeg(sim, side :: any), sim.x, sim.y)
			if d < r + 0.05 then
				return false
			end
		end
	end
	return true
end

local function applyPendingSize(sim: Sim)
	local target = sim.targetRadius
	if target == sim.radius then
		return
	end
	if target > sim.radius then
		if sim.state ~= "Play" or not fits(sim, target) then
			return
		end
	elseif sim.state == "Tunnel" or sim.state == "Nest" then
		return
	end
	sim.radius = target
	local ev = emit(sim, "SizeApplied")
	ev.radius = target
end

---------------------------------------------------------------------------------------------------------------------
-- Step
---------------------------------------------------------------------------------------------------------------------
local function rescue(sim: Sim)
	sim.stats.rescues += 1
	Sim.placeInPlunger(sim, 0)
	emit(sim, "BallRescue")
end

local function drain(sim: Sim)
	setState(sim, "Draining")
	sim.vx, sim.vy = 0, 0
	sim.drainT = sim.t
	sim.verdict = nil
	sim.charging = false
	if not sim.rules.kickbackUnlimited then
		sim.rules.kickbackL = false
		sim.rules.kickbackR = false
	end
	emit(sim, "Drain")
end

local function triggers(sim: Sim, prevY: number)
	local L = sim.layout
	local x, y = sim.x, sim.y
	-- drain
	-- a big ball rests on the Bottom rail with its centre at 1 + radius (8.2 for a GIANT), so the drain line rises with
	-- the radius; otherwise a GIANT that falls through the flippers would sit at the bottom for ever
	if y < L.drainY + math.max(0, sim.radius - NORMAL_R) and x < L.launchLane.x0 then
		drain(sim)
		return
	end
	-- weak launch fell back to the plunger
	local rest = L.plungerRest
	if x > L.launchLane.x0 and y <= rest.Y + 0.5 and sim.vy <= 0 then
		Sim.placeInPlunger(sim, 0)
		sim.readyEmitted = true
		emit(sim, "GateReturn")
		return
	end
	-- rollover lanes
	local ry = L.rolloverY
	if (prevY - ry) * (y - ry) <= 0 and prevY ~= y then
		for _, lane in L.lanes do
			if x > lane.x0 and x < lane.x1 then
				if sim.t - sim.laneT[lane.index] >= LANE_COOLDOWN then
					sim.laneT[lane.index] = sim.t
					sim.stats.lanes += 1
					local ev = emit(sim, "LaneRoll")
					ev.lane = lane.index
				end
				break
			end
		end
	end
	-- ramp
	local my = L.rampMakeY
	local ch = L.rampChannel
	-- GDD 26.8: a GIANT (14.4 studs at GiantRadius 7.2) must never ride the ramp, whether or not it fits the channel
	if prevY < my and y >= my and sim.vy > 0 and x >= ch.x0 and x <= ch.x1 and not Sim.isGiant(sim) then
		sim.stats.ramps += 1
		emit(sim, "RampEnter")
		setState(sim, "Ramp")
		sim.vx, sim.vy = 0, 0
		return
	end
	-- kickbacks
	if sim.vy < 0 then
		local rules = sim.rules
		if rules.kickbackL and inBox(L.kickback.L, x, y) then
			sim.x = (L.kickback.L.x0 + L.kickback.L.x1) / 2 + 0.5
			local a = math.rad(Config.Game.KickbackAimDeg.L)
			sim.vx, sim.vy = math.sin(a) * Config.Game.KickbackSpeed, math.cos(a) * Config.Game.KickbackSpeed
			if not rules.kickbackUnlimited then
				rules.kickbackL, rules.kickbackR = false, false
			end
			local ev = emit(sim, "KickbackFire")
			ev.side = "L"
		elseif rules.kickbackR and inBox(L.kickback.R, x, y) then
			sim.x = (L.kickback.R.x0 + L.kickback.R.x1) / 2 - 0.5
			-- aimed inward (QA-08): a straight-up R shot rode the right wall and fell back into its own outlane
			local a = math.rad(Config.Game.KickbackAimDeg.R)
			sim.vx, sim.vy = -math.sin(a) * Config.Game.KickbackSpeed, math.cos(a) * Config.Game.KickbackSpeed
			if not rules.kickbackUnlimited then
				rules.kickbackL, rules.kickbackR = false, false
			end
			local ev = emit(sim, "KickbackFire")
			ev.side = "R"
		end
	end
end

-- GDD 26.5: an elastic push on OUR ball only (the rival's client resolves its own side). Restitution Pvp.Restitution,
-- masses radius^MassExponent (a GIANT 7.2 weighs 3.24 normal balls), at least Pvp.MinSepSpeed of separation, then x
-- rules.knockMult (Iron Shell). After a push that rival is a ghost for RIVAL_GHOST: its replicated velocity still
-- points at us until its own bounce arrives (Net.InterpDelay later), so it would keep ploughing into our ball. One push
-- per contact, one RivalBump each (at most 4 per second per rival, the server's cap). No pushes for Pvp.LaunchGrace
-- after our own launch, and none from a rival still in the launch lane.
local PVP = (Config :: any).Pvp or {}
local RIVAL_E = PVP.Restitution or 0.9
local RIVAL_MIN_SEP = PVP.MinSepSpeed or 40
local RIVAL_EXPO = PVP.MassExponent or 2
local RIVAL_AHEAD_MAX = 0.1
local RIVAL_GHOST = 0.25
-- QA round 5: at round start every ball shares the launch lane, so our ball ignores rivals for this long after its own
-- launch, and ignores any rival whose centre is still in the launch lane
local RIVAL_LAUNCH_GRACE = PVP.LaunchGrace or 2.0
local LANE_PAD = 2 -- studs around the launch lane box (its rails, and the gate's low end at x 90)
local LANE_TOP_PAD = 16 -- above the box top (280): the gate (106, 280)-(90, 272) and the start of the arc exit

local function rivalContacts(sim: Sim)
	if sim.t - sim.launchT < RIVAL_LAUNCH_GRACE then
		return
	end
	local rivals = sim.rivals :: { Rival }
	local lane = sim.layout.launchLane
	-- QA-21: the whole launch lane, its top and the gate (padded up into the arc exit): no pushes for a ball in there,
	-- ours or a rival's, so a bump can never send our ball back to the plunger (a late GateReturn desyncs the server)
	local lx0, lx1, ly0, ly1 = lane.x0 - LANE_PAD, lane.x1 + LANE_PAD, lane.y0, lane.y1 + LANE_TOP_PAD
	if sim.x >= lx0 and sim.x <= lx1 and sim.y >= ly0 and sim.y <= ly1 then
		return
	end
	local ahead = math.clamp(sim.t - sim.rivalT, 0, RIVAL_AHEAD_MAX)
	for _, rv in rivals do
		local last = sim.bumpT[rv.slot]
		if last and sim.t - last < RIVAL_GHOST then
			continue
		end
		local rx, ry = rv.x + rv.vx * ahead, rv.y + rv.vy * ahead
		if rx >= lx0 and rx <= lx1 and ry >= ly0 and ry <= ly1 then
			continue
		end
		local dx, dy = sim.x - rx, sim.y - ry
		local rr = sim.radius + rv.r
		local d2 = dx * dx + dy * dy
		if d2 < rr * rr then
			local d = math.sqrt(d2)
			local nx, ny = 0, 1
			if d > 1e-6 then
				nx, ny = dx / d, dy / d
			end
			sim.x += nx * (rr - d)
			sim.y += ny * (rr - d)
			local vn = (sim.vx - rv.vx) * nx + (sim.vy - rv.vy) * ny
			if vn < 0 then
				local m1, m2 = sim.radius ^ RIVAL_EXPO, rv.r ^ RIVAL_EXPO
				local share = m2 / (m1 + m2) -- our share of the exchange (the rival's client applies the rest)
				-- both sides together separate at RIVAL_E * |vn|, at least RIVAL_MIN_SEP
				local sep = math.max(RIVAL_E * -vn, RIVAL_MIN_SEP)
				local dv = (-vn + sep) * share
				dv *= sim.rules.knockMult or 1
				sim.vx += nx * dv
				sim.vy += ny * dv
				clampSpeed(sim)
				sim.bumpT[rv.slot] = sim.t
				local ev = emit(sim, "RivalBump")
				ev.slot = rv.slot
				ev.speed = dv
			end
		end
	end
end

local function playStep(sim: Sim, prevDeg: number, newDeg: number)
	local dt = STEP
	-- forces
	local ax, ay = 0, -GRAVITY
	if sim.nudging then
		local sx, sy = sim.nudgeX, sim.nudgeY
		local m = math.sqrt(sx * sx + sy * sy)
		if m > 0 then
			local along = (sim.vx * sx + sim.vy * sy) / m
			if along < Config.Nudge.MaxAssistSpeed then
				ax += Config.Nudge.Accel * sx
				ay += Config.Nudge.Accel * sy
			end
		end
	end
	local at = sim.attractor
	if at then
		local dx, dy = at.x - sim.x, at.y - sim.y
		local d = math.sqrt(dx * dx + dy * dy)
		if d < at.range and d > 0.5 then
			ax += dx / d * at.accel
			ay += dy / d * at.accel
		end
	end
	sim.vx += ax * dt
	sim.vy += ay * dt
	local f = 1 - DRAG * dt
	sim.vx *= f
	sim.vy *= f
	clampSpeed(sim)

	local prevY = sim.y
	local dDeg = newDeg - prevDeg
	local omega = math.rad(dDeg) / dt
	local n = 1
	if dDeg ~= 0 then
		local travel = math.abs(math.rad(dDeg)) * (FL.Length + FL.TipRadius)
		n = math.max(1, math.ceil(travel / PH.FlipperMaxTipTravelPerCheck))
	end
	sim.touchL, sim.touchR = false, false
	local hdt = dt / n
	for i = 1, n do
		sim.flipperDeg = prevDeg + dDeg * i / n
		sim.x += sim.vx * hdt
		sim.y += sim.vy * hdt
		if resolve(sim, omega) then
			sim.flipperDeg = newDeg
			return
		end
	end
	sim.flipperDeg = newDeg
	sim.touchingFlipper = sim.touchL or sim.touchR
	if sim.rivals then
		rivalContacts(sim)
	end

	local x, y = sim.x, sim.y
	local b = sim.layout.bounds
	if x ~= x or y ~= y or x < b.x0 - 1 or x > b.x1 + 1 or y > b.y1 + 1 or y < b.y0 - 6 or sim.insideSolid then
		rescue(sim)
		return
	end
	if y > sim.stats.maxY then
		sim.stats.maxY = y
	end
	triggers(sim, prevY)
	if sim.state ~= "Play" then
		return
	end
	-- stuck ball
	local speed = math.sqrt(sim.vx * sim.vx + sim.vy * sim.vy)
	-- GDD 5.10 exempts a ball on a flipper; we exempt only a HELD flipper (the cradle) and a GIANT ball resting in the
	-- flipper V (GDD 23), so nothing can rest forever against a lowered flipper
	local exempt = sim.touchingFlipper and (sim.flipHeld or Sim.isGiant(sim))
	if speed < PH.StuckSpeed and not exempt then
		sim.stuckT += dt
		-- a GIANT wedges in the left orbit (13-14 studs wide), so its kick comes sooner: it only lasts 10 s
		if sim.stuckT >= (if Sim.isGiant(sim) then PH.StuckTimeGiant else PH.StuckTime) then
			sim.stuckT = 0
			local tx, ty = PH.StuckTarget.X - sim.x, PH.StuckTarget.Y - sim.y
			local base = math.atan2(ty, tx)
			local spread = math.rad(PH.StuckSpreadDeg)
			local ang = base + (sim.rng:NextNumber() * 2 - 1) * spread
			sim.vx, sim.vy = math.cos(ang) * PH.StuckKick, math.sin(ang) * PH.StuckKick
			sim.stats.stuckKicks += 1
			emit(sim, "StuckKick")
		end
	else
		sim.stuckT = 0
	end
end

local function plungerStep(sim: Sim)
	local rest = sim.layout.plungerRest
	sim.x, sim.y, sim.vx, sim.vy = rest.X, rest.Y, 0, 0
	if not sim.readyEmitted and sim.t >= sim.inputLockedUntil and sim.autoLaunchAt == math.huge then
		sim.readyEmitted = true
		emit(sim, "PlungerReady")
	end
	if sim.t >= sim.autoLaunchAt then
		doLaunch(sim, Config.Game.BallSaveCharge, true)
		return
	end
	if sim.charging then
		local ct = math.max(sim.rules.chargeTime, 0.05)
		sim.charge = math.min(1, sim.charge + STEP / ct)
		local win = sim.rules.skillWindow
		if not sim.windowEmitted and sim.rules.skillLane > 0 and win and sim.charge >= win[1] then
			sim.windowEmitted = true
			local ev = emit(sim, "ChargeInWindow")
			ev.charge = sim.charge
		end
	end
end

local function drainingStep(sim: Sim)
	local v = sim.verdict
	if not v then
		return
	end
	local G = Config.Game
	local since = sim.t - sim.drainT
	if v == "Save" then
		if since >= G.BallSaveRelaunchAt then
			local autoAt = math.max(sim.drainT + G.BallSaveAutoLaunchAt, sim.t + 0.3)
			Sim.placeInPlunger(sim, autoAt - sim.t)
			sim.readyEmitted = true
			sim.autoLaunchAt = autoAt
		end
	elseif v == "Next" then
		if since >= G.BallReadyAt then
			Sim.placeInPlunger(sim, math.max(0, sim.drainT + G.RelaunchReady - sim.t))
		end
	elseif v == "Over" then
		if since >= G.DrainAnimTime then
			setState(sim, "Off")
			sim.verdict = nil
		end
	end
end

local function rampStep(sim: Sim)
	local L = sim.layout
	local rideTime = Config.Ramp.RideTime
	if sim.stateT >= rideTime then
		local exit = L.rampExit
		Sim.release(sim, exit.pos.X, exit.pos.Y, exit.vel.X, exit.vel.Y)
		emit(sim, "RampExit")
		return
	end
	local p = Layout.rampPoint(sim.stateT / rideTime)
	sim.x, sim.y = p.X, p.Y
end

function Sim.step(sim: Sim)
	sim.t += STEP
	sim.stateT += STEP
	local st = sim.state
	local want = sim.flipHeld and st ~= "Plunger" and st ~= "Off"
	local prevDeg = sim.flipperDeg
	local newDeg
	if want then
		newDeg = math.min(UP_DEG, prevDeg + UP_SPEED * STEP)
	else
		newDeg = math.max(REST_DEG, prevDeg - DOWN_SPEED * STEP)
	end
	if st == "Play" then
		playStep(sim, prevDeg, newDeg)
	else
		sim.flipperDeg = newDeg
		sim.touchL, sim.touchR, sim.touchingFlipper = false, false, false
		if st == "Plunger" then
			plungerStep(sim)
		elseif st == "Draining" then
			drainingStep(sim)
		elseif st == "Ramp" then
			rampStep(sim)
		end
	end
	applyPendingSize(sim)
end

function Sim.advance(sim: Sim, dt: number): number
	if dt ~= dt or dt <= 0 then
		return 0
	end
	sim.acc += dt
	local maxSteps = PH.MaxStepsPerFrame
	local steps = 0
	while sim.acc >= STEP and steps < maxSteps do
		sim.acc -= STEP
		Sim.step(sim)
		steps += 1
	end
	if sim.acc >= STEP then
		sim.acc = 0 -- excess time is dropped, never spiralled
	end
	return steps
end

return Sim
