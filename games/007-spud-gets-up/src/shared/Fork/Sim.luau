--!strict
--!native
--!optimize 2
--[[
	Fork/Sim: the pure, deterministic 2D fork simulation (design/advice.md + addendum, binding). Owner: gameplay-engineer.
	No services, no trig, no clocks, no randomness: only + - * / and sqrt. Runs the same on the client, the server
	(Verify) and in headless tests. Plane: x right, y up, studs. One step = Tuning.Step (1/240 s).

	MODEL
	- Chair: one rigid body (mass 1, rotates, critically damped righting spring); colliders Tuning.ChairCircles. The
	  wheels don't roll (friction 0.8). The fork's pivot is the chair's centre of mass, so the fork only pushes the
	  chair (no torque). Modes: "free", or "pinned" (the cake phase: the chair never moves).
	- Fork: the tip is a light particle (TipMass) driven toward pivot + D by a force-limited PD drive (slider force
	  along the fork, hinge force across it). D chases the player's aim at limited speeds (DriveLinSpeed, DriveAngSpeed).
	  Rigid stops HardMin..HardMax. Fork head = tine circle at the tip + neck circle NeckBack behind it; the shaft is
	  a capsule from the pivot to the neck, with a swept-wedge test against terrain corners.
	- HOLD (input hold = true): a tine within DigRange of a grip/rot surface, approaching slower than DigMaxApproach,
	  digs: the tip becomes a world anchor the fork pivots around, so 100% of the drive goes into the chair. It breaks on
	  release (no bonus impulse), on force ((pull/1.6mg)^2 + (shear/3.2mg)^2 > 1 averaged over 4 steps, from CatchGrace
	  after the dig forms; Creak at 70%),
	  on the catch jerk (the fork taut, i.e. in tension, while the chair moves faster than CatchJerk) and on rot
	  (RotGrip s). While dug, the drive itself never loads the dig past DigDriveCap of its limit (your own pull never
	  rips it). After a rip, HOLD must be pressed again. Slip materials never dig. Not holding = plain friction.
	- Cakes: flat pills (two circles), mass 0.25, no rotation; pushed, dragged or hooked, never speared.
	- Rules inside the sim (decision 9): `pinned` clears on the step the first cake is eaten (RootsOut). rules bit 1
	  (the prologue): the step that eats the last live cake freezes the sim (frozen 1, the turn); it thaws on a HOLD
	  press after TurnMinFirst (TurnMinSeen once turnSeen) or by itself at TurnLength, then turnSeen = 1. rules bit 2:
	  a touching chair whose centre enters the summit box freezes it (frozen 2); a HOLD press after SummitMin thaws it
	  and clears bit 2 (STAY A WHILE). Frozen: nothing moves; only stepN and the input latch run. After a thaw HOLD
	  must be pressed again before a dig.
	- Moving surfaces and wind are pure functions of worldN (steps simulated while not frozen) and the course:
	  Sim.polyFrame, Sim.surfaceVelocity, Sim.wind. M1: rest frames, no wind (M2 adds behaviour, not state).
	  Digs are stored in the polygon's own frame. Dynamic polygons (kind rot, spring, root) carry a fixed record
	  { rotT, rotOff, sag, sagV } in the checkpoint; static ones carry nothing.

	API
	Sim.new(course: Course.Data, opts: { mode: ("free" | "pinned")?, tuning: {[string]: any}?, eaten: {number}?,
	        turnSeen: boolean?, rules: number?, summit: { x0, x1, y }? }?): Sim
	    -- course = Course.load(json) (Fork/Course); the chair starts at course.chair, the fork head at course.aim.
	       eaten = cake indices already eaten; rules = 1 (turn) + 2 (summit, needs summit)
	Sim.place(sim, x, y, c, s)            -- chair at (x, y) at rest, upright (c, s), the fork at its rest offset; every
	                                         velocity, the dig, the input and the dynamic records zero. Keeps stepN,
	                                         worldN, cakes and the rule flags (rejoin, reset, WIGGLE)
	Sim.setInput(sim, aimX: number, aimY: number, hold: boolean)
	    -- the aim is a WORLD-frame offset (studs) of the fork head from the pivot (the chair's centre). Quantised to
	       1/AimQuant stud and latched at the next block boundary (every InputEvery steps); the drive clamps its length
	       to ReachMin..ReachMax. The client keeps its own aim offset (relative mouse / drag / stick) and sends it here.
	Sim.step(sim)                         -- exactly one step
	Sim.advance(sim, dt): number          -- accumulator; at most MaxStepsPerFrame steps; returns the steps taken
	Sim.render(sim): RenderState          -- interpolated between the last two steps (alpha = leftover time / Step);
	                                         the same table every call (copy it if you keep it)
	Sim.takeEvents(sim): { Event }        -- the events since the last call, in order
	    Event = { kind, step, ... }:
	      "Plant"   { x, y, poly, mat }            -- a dig formed
	      "Unplant" { x, y, reason }               -- reason "release" | "force" | "jerk" | "rot"
	      "Slip"    { x, y, mat }                  -- HOLD on a slip surface (or a too-fast hit): the tines skid
	      "Creak"   { load }                       -- a dig went over 70% of its limit
	      "Crumble" { x, y }                       -- a rot dig is about to let go
	      "Land"    { speed, x, y }                -- the chair touched down after flying
	      "CakeEaten" { cake }, "CakeDropped" { cake }, "CakeRespawn" { cake }
	      "RootsOut" {}, "Freeze" { why = "turn" | "summit" }, "Thaw" { why }
	Sim.setMode(sim, "free" | "pinned")
	Sim.setTuning(sim, patch)             -- live tuning (the TunePanel); marks the sim tuned (never verified)
	Sim.checkpoint(sim): { number }       -- every piece of hidden state, as a flat array
	                                         [1] Tuning.Id, [2] tuned (0/1), [3] cakes, [4] dynamic polys, then FIELDS
	                                         (stepN at [5]; Sim.index[name] = position), 8 per cake, 4 per dynamic poly
	Sim.checkpointSize(sim): number       -- its length for this course
	Sim.restore(sim, cp)                  -- exact; also resets the accumulator, the events and the input log
	Sim.takeInputLog(sim): InputLog       -- { start = first block index, x = {int}, y = {int}, h = {0|1} }; clears it
	Sim.replay(sim, log, blocks)          -- steps blocks*InputEvery steps feeding the logged inputs (Verify, tests)
	Sim.hash(sim): number                 -- a quick digest of the checkpoint (tests)
	Sim.digest(sim): number               -- exact: 32-bit FNV-1a over the checkpoint's bytes (string.pack "<d")
	Sim.fixtureDigest(course, blocks): number -- the loading fixture: scripted integer-LCG input from the course start
	                                         (pinned, rules 0), then Sim.digest. The same on every device that computes alike
	Sim.polyFrame(sim, poly): (ox, oy, c, s) -- the polygon's frame now (M1: the rest frame 0, 0, 1, 0)
	Sim.wind(sim): (number, number)       -- the wind acceleration on the chair now (M1: 0, 0)
	Sim.energy(sim): number               -- kinetic + gravity + the righting and drive springs (tests)
	Sim.surfaceVelocity(sim, poly): (number, number)  -- hook: (0, 0) for static terrain

	RenderState = { chairX, chairY, chairCos, chairSin, tipX, tipY, neckX, neckY, aimX, aimY (drive target, world),
	                dug: boolean, load: number (0..1, >= 0.7 creaks), rot: number (0..1 of the current rot dig),
	                mode: "free" | "pinned", cakes = { { x, y, state } } }   cake state: 0 live, 1 eaten, 2 dropped
	Fields a client may read directly: sim.stepN, sim.worldN, sim.dug, sim.digPoly, sim.cvx, sim.cvy, sim.chairTouch,
sim.pinned, sim.frozen, sim.turnSeen.
]]

local Tuning = require(script.Parent.Tuning)
local Collide = require(script.Parent.Collide)

local Sim = {}

export type Event = { [string]: any }
export type InputLog = { start: number, x: { number }, y: { number }, h: { number } }
export type RenderState = { [string]: any }
export type Sim = { [string]: any }

-- Scalar state, in checkpoint order. Everything else is a per-cake / per-poly array, or derived inside a step.
-- Tuning.Id 3: this layout is final (decision 14). Add fields only with a new Id.
local FIELDS = {
	"stepN", "worldN", "pinned", "frozen", "frozenAt", "turnSeen", "rules", "sumX0", "sumX1", "sumY",
	"cx", "cy", "cvx", "cvy", "cc", "cs", "cw",
	"tx", "ty", "tvx", "tvy",
	"dx", "dy",
	"aimX", "aimY", "hold", "pAimX", "pAimY", "pHold",
	"dug", "digPoly", "digLx", "digLy", "digNx", "digNy", "digStep", "needPress", "creak", "crumble",
	"l1x", "l1y", "l2x", "l2y", "l3x", "l3y", "l4x", "l4y", "loadI", "loadFrac",
	"slipTouch", "chairTouch", "airSteps",
}
local CAKE_FIELDS = 8 -- x, y, vx, vy, state, timer, spawnX, spawnY
local DYN_FIELDS = 4 -- rotT, rotOff, sag, sagV (per dynamic polygon, in course order)
local DYNAMIC = { rot = true, spring = true, root = true }
local HEADER = 4

Sim.index = {} :: { [string]: number }
for i, f in FIELDS do
	Sim.index[f] = HEADER + i
end

local function copyTuning(patch: { [string]: any }?): { [string]: any }
	local t: { [string]: any } = table.clone(Tuning :: any)
	if patch then
		for k, v in patch do
			t[k] = v
		end
	end
	return t
end

-- sin and cos of a small angle by series (no trig functions: bit-identical everywhere)
local function smallCos(a: number): number
	local a2 = a * a
	return 1 - a2 / 2 + a2 * a2 / 24 - a2 * a2 * a2 / 720
end
local function smallSin(a: number): number
	local a2 = a * a
	return a - a * a2 / 6 + a * a2 * a2 / 120 - a * a2 * a2 * a2 / 5040
end

-- a signed angle stand-in from (cos, sin): equal to the angle for small angles, monotonic over the full turn
local function angleProxy(c: number, s: number): number
	if c >= 0 then
		return s
	elseif s >= 0 then
		return 2 - s
	end
	return -2 - s
end

local function derive(sim: Sim)
	local t = sim.t
	local h = t.Step
	sim.h = h
	sim.mg = t.ChairMass * t.Gravity
	local a = t.DriveAngSpeed * h
	sim.angCos = smallCos(a)
	sim.angSin = smallSin(a)
	sim.leadCos = smallCos(t.DriveMaxLead)
	sim.leadSin = smallSin(t.DriveMaxLead)
	local wr = 4 / t.RightingPeriod
	sim.rightK = t.ChairInertia * wr * wr
	sim.rightC = 2 * t.ChairInertia * wr
	sim.rotGripSteps = math.floor(t.RotGrip / h + 0.5)
	sim.rotCrumbleSteps = math.floor(t.RotCrumble / h + 0.5)
	sim.rotResetSteps = math.floor(t.RotReset / h + 0.5)
	sim.graceSteps = math.floor(t.CatchGrace / h + 0.5)
	sim.turnFirstSteps = math.floor(t.TurnMinFirst / h + 0.5)
	sim.turnSeenSteps = math.floor(t.TurnMinSeen / h + 0.5)
	sim.turnLenSteps = math.floor(t.TurnLength / h + 0.5)
	sim.summitSteps = math.floor(t.SummitMin / h + 0.5)
end

function Sim.snapshotPrev(sim: Sim)
	local p = sim.prev
	p.cx, p.cy, p.cc, p.cs, p.tx, p.ty, p.dx, p.dy = sim.cx, sim.cy, sim.cc, sim.cs, sim.tx, sim.ty, sim.dx, sim.dy
	local pc = p.cakes
	for i = 1, sim.nCakes do
		local b = (i - 1) * CAKE_FIELDS
		pc[2 * i - 1], pc[2 * i] = sim.cakes[b + 1], sim.cakes[b + 2]
	end
end

function Sim.new(course: any, opts: { mode: string?, tuning: { [string]: any }?, eaten: { number }?, turnSeen: boolean?, rules: number?, summit: any? }?): Sim
	local o = opts or {}
	local t = copyTuning(o.tuning)
	local world = course.world
	if not world then
		world = Collide.compile(course.polys, t.Materials)
		course.world = world
	end
	local sim: Sim = {
		t = t,
		tuned = if o.tuning then 1 else 0,
		course = course,
		world = world,
		events = {},
		acc = 0,
		cakes = {},
		dyn = {},
		dynIx = {},
		dynS = {},
		ddvx = 0,
		ddvy = 0,
		fRadial = 0,
		prevTx = 0,
		prevTy = 0,
		prev = { cakes = {} },
		cbuf = {},
		renderOut = { cakes = {} },
	}
	derive(sim)
	for _, f in FIELDS do
		sim[f] = 0
	end
	sim.cx, sim.cy = course.chair.x, course.chair.y
	sim.cc, sim.cs = 1, 0
	local ax, ay = course.aim.x, course.aim.y
	sim.tx, sim.ty = sim.cx + ax, sim.cy + ay
	sim.dx, sim.dy = ax, ay
	local q = t.AimQuant
	sim.aimX, sim.aimY = math.floor(ax * q + 0.5), math.floor(ay * q + 0.5)
	sim.pAimX, sim.pAimY = sim.aimX, sim.aimY
	sim.pinned = if o.mode == "pinned" then 1 else 0
	sim.turnSeen = if o.turnSeen then 1 else 0
	local rules = o.rules or 0
	if o.summit then
		sim.sumX0, sim.sumX1, sim.sumY = o.summit.x0, o.summit.x1, o.summit.y
	elseif (rules // 2) % 2 == 1 then
		rules -= 2 -- no box, no summit rule
	end
	sim.rules = rules
	sim.loadI = 1
	for i = 1, world.n do
		if DYNAMIC[world.kind[i]] then
			table.insert(sim.dyn, i)
			sim.dynIx[i] = #sim.dyn
		end
	end
	sim.dynS = table.create(#sim.dyn * DYN_FIELDS, 0)
	local cakes = sim.cakes
	for i, c in course.cakes or {} do
		local b = (i - 1) * CAKE_FIELDS
		cakes[b + 1], cakes[b + 2], cakes[b + 3], cakes[b + 4] = c.x, c.y, 0, 0
		cakes[b + 5], cakes[b + 6], cakes[b + 7], cakes[b + 8] = 0, 0, c.x, c.y
	end
	sim.nCakes = #(course.cakes or {})
	for _, i in o.eaten or {} do
		if i >= 1 and i <= sim.nCakes then
			cakes[(i - 1) * CAKE_FIELDS + 5] = 1
		end
	end
	sim.log = { start = 0, x = {}, y = {}, h = {} }
	Sim.snapshotPrev(sim)
	return sim
end

function Sim.setMode(sim: Sim, mode: string)
	sim.pinned = if mode == "pinned" then 1 else 0
	if sim.pinned == 1 then
		sim.cvx, sim.cvy, sim.cw = 0, 0, 0
	end
end

function Sim.setTuning(sim: Sim, patch: { [string]: any })
	for k, v in patch do
		sim.t[k] = v
	end
	sim.tuned = 1
	derive(sim)
end

function Sim.setInput(sim: Sim, aimX: number, aimY: number, hold: boolean)
	local t = sim.t
	local q = t.AimQuant
	local lim = t.ReachMax * q
	sim.pAimX = math.clamp(math.floor(aimX * q + 0.5), -lim, lim)
	sim.pAimY = math.clamp(math.floor(aimY * q + 0.5), -lim, lim)
	sim.pHold = if hold then 1 else 0
end

-- Moving surfaces: pure functions of sim.worldN and the course (never the clock). M1: every polygon rests.
function Sim.polyFrame(_sim: Sim, _poly: number): (number, number, number, number)
	return 0, 0, 1, 0
end

function Sim.surfaceVelocity(_sim: Sim, _poly: number): (number, number)
	return 0, 0
end

-- Wind on the chair only (gdd F8): a pure function of sim.worldN, the chair's height and the course. M1: none.
function Sim.wind(_sim: Sim): (number, number)
	return 0, 0
end

-- the dig anchor and its normal in world space (stored in the polygon's frame)
local function anchor(sim: Sim): (number, number, number, number)
	if sim.dynIx[sim.digPoly] == nil then
		return sim.digLx, sim.digLy, sim.digNx, sim.digNy
	end
	local ox, oy, c, s = Sim.polyFrame(sim, sim.digPoly)
	local lx, ly, nx, ny = sim.digLx, sim.digLy, sim.digNx, sim.digNy
	return ox + c * lx - s * ly, oy + s * lx + c * ly, c * nx - s * ny, s * nx + c * ny
end

local function emit(sim: Sim, ev: Event)
	ev.step = sim.stepN
	table.insert(sim.events, ev)
end

function Sim.takeEvents(sim: Sim): { Event }
	local e = sim.events
	sim.events = {}
	return e
end

local function nextBlock(sim: Sim): number
	local n = sim.t.InputEvery
	return (sim.stepN + n - 1) // n
end

function Sim.takeInputLog(sim: Sim): InputLog
	local l = sim.log
	sim.log = { start = nextBlock(sim), x = {}, y = {}, h = {} }
	return l
end

local function unplant(sim: Sim, reason: string)
	sim.dug = 0
	sim.loadFrac = 0
	sim.creak = 0
	sim.crumble = 0
	sim.l1x, sim.l1y, sim.l2x, sim.l2y, sim.l3x, sim.l3y, sim.l4x, sim.l4y = 0, 0, 0, 0, 0, 0, 0, 0
	-- the tip keeps the chair's velocity: no bonus impulse
	sim.tvx, sim.tvy = sim.cvx, sim.cvy
	if reason ~= "release" and sim.t.RedigNeedsPress then
		sim.needPress = 1
	end
	emit(sim, { kind = "Unplant", x = sim.tx, y = sim.ty, reason = reason })
end

-- The drive target D chases the aim at limited linear and angular speeds.
local function updateDrive(sim: Sim)
	local t = sim.t
	local q = t.AimQuant
	local ax, ay = sim.aimX / q, sim.aimY / q
	local dx, dy = sim.dx, sim.dy
	local ld = math.sqrt(dx * dx + dy * dy)
	local ux, uy = 1, 0
	if ld > 1e-9 then
		ux, uy = dx / ld, dy / ld
	end
	local la = math.sqrt(ax * ax + ay * ay)
	local vx, vy = ux, uy
	if la > 1e-6 then
		vx, vy = ax / la, ay / la
	end
	la = math.clamp(la, t.ReachMin, t.ReachMax)
	local linStep = t.DriveLinSpeed * sim.h
	local nl = ld + math.clamp(la - ld, -linStep, linStep)
	local dot = ux * vx + uy * vy
	if dot >= sim.angCos then
		ux, uy = vx, vy
	else
		local cross = ux * vy - uy * vx
		local s = if cross >= 0 then sim.angSin else -sim.angSin
		local c = sim.angCos
		local nx, ny = ux * c - uy * s, ux * s + uy * c
		local n = math.sqrt(nx * nx + ny * ny)
		ux, uy = nx / n, ny / n
	end
	-- no wind-up: D never leads the real fork by more than DriveMaxLead (angle) or DriveMaxLeadLen (length), so a
	-- blocked fork doesn't snap round when it comes free
	local fx, fy = sim.tx - sim.cx, sim.ty - sim.cy
	local fl = math.sqrt(fx * fx + fy * fy)
	if fl > 1e-6 then
		fx, fy = fx / fl, fy / fl
		local cdot = fx * ux + fy * uy
		if cdot < sim.leadCos then
			local s = if fx * uy - fy * ux >= 0 then sim.leadSin else -sim.leadSin
			local c = sim.leadCos
			ux, uy = fx * c - fy * s, fx * s + fy * c
		end
		nl = math.clamp(nl, fl - t.DriveMaxLeadLen, fl + t.DriveMaxLeadLen)
		nl = math.clamp(nl, t.ReachMin, t.ReachMax)
	end
	local ndx, ndy = ux * nl, uy * nl
	sim.ddvx, sim.ddvy = (ndx - dx) / sim.h, (ndy - dy) / sim.h
	sim.dx, sim.dy = ndx, ndy
end

local function rotateChair(sim: Sim, a: number)
	local c, s = sim.cc, sim.cs
	local nc, ns = c - s * a, s + c * a
	local n = math.sqrt(nc * nc + ns * ns)
	sim.cc, sim.cs = nc / n, ns / n
end

-- A contact on the rigid chair at world point (px, py), normal n, depth pen: the normal correction only.
-- Returns the impulse-like lambda (studs * mass) for the friction pass.
local function chairNormal(sim: Sim, px: number, py: number, nx: number, ny: number, pen: number): number
	local t = sim.t
	local im, iI = 1 / t.ChairMass, 1 / t.ChairInertia
	local rx, ry = px - sim.cx, py - sim.cy
	local rn = rx * ny - ry * nx
	local lam = pen / (im + rn * rn * iI)
	sim.cx += nx * lam * im
	sim.cy += ny * lam * im
	rotateChair(sim, rn * lam * iI)
	return lam
end

-- Friction on one chair contact: undo the tangential slide of the body point (local lx, ly) since the start of the
-- step (ppx, ppy), up to mu * lam. Run after every normal correction so the contacts don't drag each other.
local function chairFriction(sim: Sim, lx: number, ly: number, ppx: number, ppy: number, nx: number, ny: number, lam: number, mu: number)
	local t = sim.t
	local im, iI = 1 / t.ChairMass, 1 / t.ChairInertia
	local rx, ry = lx * sim.cc - ly * sim.cs, lx * sim.cs + ly * sim.cc
	local mx, my = sim.cx + rx - ppx, sim.cy + ry - ppy
	local mn = mx * nx + my * ny
	local tx, ty = mx - mn * nx, my - mn * ny
	local tl = math.sqrt(tx * tx + ty * ty)
	if tl > 1e-12 then
		local ux, uy = tx / tl, ty / tl
		local rt = rx * uy - ry * ux
		local wt = im + rt * rt * iI
		local lt = math.min(tl / wt, mu * lam)
		sim.cx -= ux * lt * im
		sim.cy -= uy * lt * im
		rotateChair(sim, -rt * lt * iI)
	end
end

-- A contact on the fork rod at parameter s (0 = pivot, 1 = tip). wc / wt = the chair and tip inverse masses
-- (0 when pinned or dug). (mx, my) = how far that rod point moved this step (for friction).
local function rodContact(sim: Sim, s: number, wc: number, wt: number, nx: number, ny: number, pen: number, mu: number, mx: number, my: number)
	local a, b = 1 - s, s
	local w = a * a * wc + b * b * wt
	if w < 1e-12 then
		return
	end
	local lam = pen / w
	sim.cx += nx * lam * a * wc
	sim.cy += ny * lam * a * wc
	sim.tx += nx * lam * b * wt
	sim.ty += ny * lam * b * wt
	local fx, fy = mx + nx * pen, my + ny * pen
	local fn = fx * nx + fy * ny
	local tx, ty = fx - fn * nx, fy - fn * ny
	local tl = math.sqrt(tx * tx + ty * ty)
	if tl > 1e-12 then
		local lt = math.min(tl / w, mu * lam)
		local ux, uy = tx / tl, ty / tl
		sim.cx -= ux * lt * a * wc
		sim.cy -= uy * lt * a * wc
		sim.tx -= ux * lt * b * wt
		sim.ty -= uy * lt * b * wt
	end
end

local function slipCue(sim: Sim, poly: number)
	if sim.slipTouch == 0 then
		sim.slipTouch = 1
		emit(sim, { kind = "Slip", x = sim.tx, y = sim.ty, mat = sim.world.mat[poly] })
	end
end

local function tryDig(sim: Sim, poly: number, dist: number, nx: number, ny: number, preVx: number, preVy: number)
	local t = sim.t
	local w = sim.world
	local kind = w.kind[poly]
	if kind == "slip" then
		slipCue(sim, poly)
		return
	end
	if dist - t.TipRadius > t.DigRange then
		return
	end
	local k = sim.dynIx[poly]
	if kind == "rot" and k and sim.dynS[(k - 1) * DYN_FIELDS + 1] >= sim.rotGripSteps then
		return
	end
	local svx, svy = Sim.surfaceVelocity(sim, poly)
	local rvx, rvy = preVx - svx, preVy - svy
	if rvx * rvx + rvy * rvy > t.DigMaxApproach * t.DigMaxApproach then
		slipCue(sim, poly)
		return
	end
	sim.dug = 1
	sim.digPoly = poly
	if k == nil then
		sim.digLx, sim.digLy, sim.digNx, sim.digNy = sim.tx, sim.ty, nx, ny
	else
		local ox, oy, c, s = Sim.polyFrame(sim, poly)
		local rx, ry = sim.tx - ox, sim.ty - oy
		sim.digLx, sim.digLy = c * rx + s * ry, -s * rx + c * ry
		sim.digNx, sim.digNy = c * nx + s * ny, -s * nx + c * ny
	end
	sim.digStep = sim.stepN
	sim.tvx, sim.tvy = svx, svy
	sim.loadI = 1
	sim.creak, sim.crumble, sim.loadFrac = 0, 0, 0
	emit(sim, { kind = "Plant", x = sim.tx, y = sim.ty, poly = poly, mat = w.mat[poly] })
end

-- A cake circle against a body circle with inverse mass wb. Moves the cake; returns the normal (cake side) and how
-- far the body must move (along -n).
local function cakeBody(sim: Sim, x: number, y: number, ox: number, oy: number, orad: number, wb: number): (number, number, number, number)
	local t = sim.t
	local dx, dy = x - ox, y - oy
	local d2 = dx * dx + dy * dy
	local rr = t.CakeRadius + orad
	if d2 >= rr * rr or d2 < 1e-12 then
		return 0, 0, 0, 0
	end
	local d = math.sqrt(d2)
	local nx, ny = dx / d, dy / d
	local wc = 1 / t.CakeMass
	local lam = (rr - d) / (wc + wb)
	return nx, ny, lam * wc, lam * wb
end

-- a respawning cake waits until the fork and the chair are clear of its spawn point
local function spawnClear(sim: Sim, x: number, y: number): boolean
	local t = sim.t
	local reach = t.CakeHalfWidth + t.CakeRadius + 0.3
	local fx, fy = sim.tx - sim.cx, sim.ty - sim.cy
	local l2 = fx * fx + fy * fy
	local u = if l2 > 1e-9 then math.clamp(((x - sim.cx) * fx + (y - sim.cy) * fy) / l2, 0, 1) else 0
	local dx, dy = x - (sim.cx + fx * u), y - (sim.cy + fy * u)
	if dx * dx + dy * dy < (reach + t.NeckRadius) ^ 2 then
		return false
	end
	for _, cc in t.ChairCircles do
		local ox = sim.cx + cc.x * sim.cc - cc.y * sim.cs
		local oy = sim.cy + cc.x * sim.cs + cc.y * sim.cc
		if (x - ox) ^ 2 + (y - oy) ^ 2 < (reach + cc.r) ^ 2 then
			return false
		end
	end
	return true
end

local function stepCakes(sim: Sim, wc: number, wt: number): boolean
	local ate = false
	local t = sim.t
	local h = sim.h
	local cakes = sim.cakes
	local g = t.Gravity
	local w = sim.world
	local r = t.CakeRadius
	local hw = t.CakeHalfWidth
	local cakeMu = t.Materials.cake.friction
	for i = 1, sim.nCakes do
		local b = (i - 1) * CAKE_FIELDS
		local state = cakes[b + 5]
		if state == 0 then
			local px, py = cakes[b + 1], cakes[b + 2]
			local vx, vy = cakes[b + 3], cakes[b + 4] - g * h
			local sp = math.sqrt(vx * vx + vy * vy)
			if sp > t.CakeSpeedCap then
				vx, vy = vx * t.CakeSpeedCap / sp, vy * t.CakeSpeedCap / sp
			end
			cakes[b + 1], cakes[b + 2] = px + vx * h, py + vy * h
			-- the fork and the chair first (they push and drag), then the terrain has the last word
			local fdx, fdy = sim.tx - sim.cx, sim.ty - sim.cy
			local fl = math.sqrt(fdx * fdx + fdy * fdy)
			local s0 = if fl > t.NeckBack then (fl - t.NeckBack) / fl else 0
			local tipMx, tipMy = sim.tx - sim.prevTx, sim.ty - sim.prevTy
			for side = -1, 1, 2 do
				local x, y = cakes[b + 1] + side * hw, cakes[b + 2]
				-- the tine: pushes, and drags the cake along with friction
				local nx, ny, mc, mb = cakeBody(sim, x, y, sim.tx, sim.ty, t.TipRadius, wt)
				if mc > 0 then
					cakes[b + 1] += nx * mc
					cakes[b + 2] += ny * mc
					sim.tx -= nx * mb
					sim.ty -= ny * mb
					local rmx, rmy = (cakes[b + 1] - px) - tipMx, (cakes[b + 2] - py) - tipMy
					local rn = rmx * nx + rmy * ny
					local tx, ty = rmx - rn * nx, rmy - rn * ny
					local tl = math.sqrt(tx * tx + ty * ty)
					if tl > 1e-12 then
						local cut = math.min(tl, cakeMu * (mc + mb) * 2)
						cakes[b + 1] -= tx / tl * cut
						cakes[b + 2] -= ty / tl * cut
					end
					x, y = cakes[b + 1] + side * hw, cakes[b + 2]
				end
				-- the neck and the shaft: a point on the rod
				local sx, sy = fdx * s0, fdy * s0
				local sl2 = sx * sx + sy * sy
				if sl2 > 1e-9 then
					local u = math.clamp(((x - sim.cx) * sx + (y - sim.cy) * sy) / sl2, 0, 1)
					local rad = if u >= 1 then t.NeckRadius else t.ShaftRadius
					local s = u * s0
					local wr = (1 - s) * (1 - s) * wc + s * s * wt
					local nx2, ny2, mc2, mb2 = cakeBody(sim, x, y, sim.cx + sx * u, sim.cy + sy * u, rad, wr)
					if mc2 > 0 then
						cakes[b + 1] += nx2 * mc2
						cakes[b + 2] += ny2 * mc2
						if wr > 1e-12 then
							local lam = mb2 / wr
							sim.cx -= nx2 * lam * (1 - s) * wc
							sim.cy -= ny2 * lam * (1 - s) * wc
							sim.tx -= nx2 * lam * s * wt
							sim.ty -= ny2 * lam * s * wt
						end
						x, y = cakes[b + 1] + side * hw, cakes[b + 2]
					end
				end
				-- the chair (translation only)
				for _, cc in t.ChairCircles do
					local ox = sim.cx + cc.x * sim.cc - cc.y * sim.cs
					local oy = sim.cy + cc.x * sim.cs + cc.y * sim.cc
					local nx3, ny3, mc3, mb3 = cakeBody(sim, x, y, ox, oy, cc.r, wc)
					if mc3 > 0 then
						cakes[b + 1] += nx3 * mc3
						cakes[b + 2] += ny3 * mc3
						sim.cx -= nx3 * mb3
						sim.cy -= ny3 * mb3
						x, y = cakes[b + 1] + side * hw, cakes[b + 2]
					end
				end
			end
			-- terrain
			for side = -1, 1, 2 do
				local x, y = cakes[b + 1] + side * hw, cakes[b + 2]
				local list = Collide.query(w, x - r, y - r, x + r, y + r)
				for _, pi in list do
					local d, nx, ny = Collide.pointPoly(w, pi, cakes[b + 1] + side * hw, cakes[b + 2])
					if d < r then
						local pen = r - d
						cakes[b + 1] += nx * pen
						cakes[b + 2] += ny * pen
						local mx, my = cakes[b + 1] - px, cakes[b + 2] - py
						local mn = mx * nx + my * ny
						local tx, ty = mx - mn * nx, my - mn * ny
						local tl = math.sqrt(tx * tx + ty * ty)
						if tl > 1e-12 then
							local lt = math.min(tl, math.min(w.friction[pi], t.CakeFriction) * pen)
							cakes[b + 1] -= tx / tl * lt
							cakes[b + 2] -= ty / tl * lt
						end
					end
				end
			end
			local nvx, nvy = (cakes[b + 1] - px) / h, (cakes[b + 2] - py) / h
			local nsp = math.sqrt(nvx * nvx + nvy * nvy)
			if nsp > t.CakeSpeedCap then
				nvx, nvy = nvx * t.CakeSpeedCap / nsp, nvy * t.CakeSpeedCap / nsp
			end
			cakes[b + 3], cakes[b + 4] = nvx, nvy
			local mx = sim.cx + t.MouthX * sim.cc - t.MouthY * sim.cs
			local my = sim.cy + t.MouthX * sim.cs + t.MouthY * sim.cc
			local ex, ey = cakes[b + 1] - mx, cakes[b + 2] - my
			if ex * ex + ey * ey < t.MouthRadius * t.MouthRadius then
				cakes[b + 5] = 1
				cakes[b + 3], cakes[b + 4] = 0, 0
				emit(sim, { kind = "CakeEaten", cake = i })
				ate = true
			elseif cakes[b + 2] < cakes[b + 8] - t.CakeDropBelow then
				cakes[b + 5] = 2
				cakes[b + 6] = t.CakeRespawnSteps
				emit(sim, { kind = "CakeDropped", cake = i })
			end
		elseif state == 2 then
			cakes[b + 6] = math.max(0, cakes[b + 6] - 1)
			if cakes[b + 6] <= 0 and spawnClear(sim, cakes[b + 7], cakes[b + 8]) then
				cakes[b + 1], cakes[b + 2], cakes[b + 3], cakes[b + 4] = cakes[b + 7], cakes[b + 8], 0, 0
				cakes[b + 5], cakes[b + 6] = 0, 0
				emit(sim, { kind = "CakeRespawn", cake = i })
			end
		end
	end
	return ate
end

function Sim.step(sim: Sim)
	local t = sim.t
	local h = sim.h
	local g = t.Gravity
	local w = sim.world
	local mc, mt = t.ChairMass, t.TipMass
	local pinned = sim.pinned == 1

	-- 0. input (sampled every InputEvery steps, indexed by step)
	local press = false
	if sim.stepN % t.InputEvery == 0 then
		press = sim.pHold == 1 and sim.hold == 0
		sim.aimX, sim.aimY, sim.hold = sim.pAimX, sim.pAimY, sim.pHold
		local log = sim.log
		table.insert(log.x, sim.aimX)
		table.insert(log.y, sim.aimY)
		table.insert(log.h, sim.hold)
	end
	if sim.frozen ~= 0 then
		-- the turn or the summit: nothing moves; a HOLD press (or the turn's own end) thaws it
		local el = sim.stepN - sim.frozenAt
		if sim.frozen == 1 then
			local min = if sim.turnSeen == 1 then sim.turnSeenSteps else sim.turnFirstSteps
			if (press and el >= min) or el >= sim.turnLenSteps then
				sim.frozen = 0
				sim.turnSeen = 1
				sim.needPress = 1
				emit(sim, { kind = "Thaw", why = "turn" })
			end
		elseif press and el >= sim.summitSteps then
			sim.frozen = 0
			sim.needPress = 1
			if (sim.rules // 2) % 2 == 1 then
				sim.rules -= 2
			end
			emit(sim, { kind = "Thaw", why = "summit" })
		end
		sim.stepN += 1
		return
	end
	if sim.hold == 0 then
		sim.needPress = 0
		if sim.dug == 1 then
			unplant(sim, "release")
		end
	end
	local dug = sim.dug == 1

	-- 1. the drive target
	updateDrive(sim)

	-- 2. the drive force on the tip (the chair gets the opposite)
	local wc = if pinned then 0 else 1 / mc
	local wt = if dug then 0 else 1 / mt
	local fx, fy = 0, 0
	local ux, uy = sim.tx - sim.cx, sim.ty - sim.cy
	local L = math.sqrt(ux * ux + uy * uy)
	if L > 1e-9 then
		ux, uy = ux / L, uy / L
	else
		ux, uy, L = 1, 0, 1e-9
	end
	if wc + wt > 0 then
		-- polar PD: the hinge turns the fork toward D's angle, the slider runs it toward D's length
		local meff = 1 / (wc + wt)
		local om = t.DriveOmega
		local k, c = om * om, 2 * t.DriveDamping * om
		local px, py = -uy, ux
		local ld = math.sqrt(sim.dx * sim.dx + sim.dy * sim.dy)
		local vx, vy = sim.dx / ld, sim.dy / ld
		local angErr = angleProxy(ux * vx + uy * vy, ux * vy - uy * vx)
		local rvx, rvy = sim.tvx - sim.cvx, sim.tvy - sim.cvy
		local vr, vt = rvx * ux + rvy * uy, rvx * px + rvy * py
		local wantR, wantT = sim.ddvx * ux + sim.ddvy * uy, sim.ddvx * px + sim.ddvy * py
		-- (- k L angErr^2: the radial half of the hinge spring's gradient, so the drive stays a true spring)
		local fr = meff * (k * (ld - L - L * angErr * angErr) + c * (wantR - vr))
		local ft = meff * (k * L * angErr + c * (wantT - vt))
		local frMax = t.SliderForce * sim.mg
		local ftMax = t.HingeTorque * sim.mg * t.ReachMax / math.max(L, t.ReachMin)
		fr = math.clamp(fr, -frMax, frMax)
		ft = math.clamp(ft, -ftMax, ftMax)
		fx, fy = fr * ux + ft * px, fr * uy + ft * py
		if dug and t.DigDriveCap > 0 then
			-- the optional cap: the arm can't pull harder than the tines hold
			-- the load includes the tip's own weight, as in the break test below
			local _, _, nx, ny = anchor(sim)
			local lx, ly = fx, fy - mt * g
			local pull = math.max(0, lx * nx + ly * ny)
			local shear = math.abs(-lx * ny + ly * nx)
			local a, b = pull / (t.DigNormalLimit * sim.mg), shear / (t.DigShearLimit * sim.mg)
			local frac = math.sqrt(a * a + b * b)
			if frac > t.DigDriveCap then
				local sc = t.DigDriveCap / frac
				fx, fy, fr = fx * sc, fy * sc, fr * sc
			end
		end
		sim.fRadial = fr -- > 0: pushing the tip out (compression), < 0: pulling it in (tension)
	else
		sim.fRadial = 0
	end

	-- 3. integrate
	local pcx, pcy, pcc, pcs = sim.cx, sim.cy, sim.cc, sim.cs
	local ptx, pty = sim.tx, sim.ty
	sim.prevTx, sim.prevTy = ptx, pty
	if not pinned then
		local wx, wy = Sim.wind(sim)
		local cvx = sim.cvx + (-fx / mc + wx) * h
		local cvy = sim.cvy + (-fy / mc - g + wy) * h
		local sp = math.sqrt(cvx * cvx + cvy * cvy)
		if sp > t.ChairSpeedCap then
			cvx, cvy = cvx * t.ChairSpeedCap / sp, cvy * t.ChairSpeedCap / sp
		end
		sim.cvx, sim.cvy = cvx, cvy
		-- righting spring on an angle proxy that is monotonic over the full turn (no trig)
		local c, s = sim.cc, sim.cs
		local th
		if c >= 0 then
			th = s
		elseif s >= 0 then
			th = 2 - s
		else
			th = -2 - s
		end
		local cw = sim.cw + (-sim.rightK * th - sim.rightC * sim.cw) / t.ChairInertia * h
		cw /= 1 + t.AngularDamping * h
		sim.cw = math.clamp(cw, -t.ChairSpinCap, t.ChairSpinCap)
		sim.cx += sim.cvx * h
		sim.cy += sim.cvy * h
		rotateChair(sim, sim.cw * h)
	else
		sim.cvx, sim.cvy, sim.cw = 0, 0, 0
	end
	local preCvx, preCvy = sim.cvx, sim.cvy
	if dug then
		sim.tx, sim.ty = anchor(sim)
		sim.tvx, sim.tvy = Sim.surfaceVelocity(sim, sim.digPoly)
	else
		local tvx = sim.tvx + fx / mt * h
		local tvy = sim.tvy + (fy / mt - g) * h
		local rx, ry = tvx - sim.cvx, tvy - sim.cvy
		local sp = math.sqrt(rx * rx + ry * ry)
		if sp > t.TipSpeedCap then
			tvx, tvy = sim.cvx + rx * t.TipSpeedCap / sp, sim.cvy + ry * t.TipSpeedCap / sp
		end
		sim.tvx, sim.tvy = tvx, tvy
		sim.tx += tvx * h
		sim.ty += tvy * h
	end
	local preTvx, preTvy = sim.tvx, sim.tvy

	-- 4. the fork's rigid stops
	local hardPull = false
	local llx, lly = 0, 0
	do
		local dx, dy = sim.tx - sim.cx, sim.ty - sim.cy
		local d = math.sqrt(dx * dx + dy * dy)
		if d > 1e-9 and wc + wt > 0 then
			local err = 0
			if d > t.HardMax then
				err = d - t.HardMax
				hardPull = true
			elseif d < t.HardMin then
				err = d - t.HardMin
			end
			if err ~= 0 then
				local nx, ny = dx / d, dy / d
				local lam = err / (wc + wt)
				sim.cx += nx * lam * wc
				sim.cy += ny * lam * wc
				sim.tx -= nx * lam * wt
				sim.ty -= ny * lam * wt
				if dug then
					-- the force the rod puts on the anchor: toward the chair when stretched
					local f = lam * wc * mc / (h * h)
					llx, lly = -nx * f, -ny * f
				end
			end
		end
	end

	-- 5. terrain contacts: the chair
	local touched = false
	local impact, impX, impY = 0, 0, 0
	if not pinned then
		local cbuf = sim.cbuf
		local nC = 0
		for _, ci in t.ChairCircles do
			local x = sim.cx + ci.x * sim.cc - ci.y * sim.cs
			local y = sim.cy + ci.x * sim.cs + ci.y * sim.cc
			local r = ci.r
			local list = Collide.query(w, x - r - 0.1, y - r - 0.1, x + r + 0.1, y + r + 0.1)
			for _, i in list do
				x = sim.cx + ci.x * sim.cc - ci.y * sim.cs
				y = sim.cy + ci.x * sim.cs + ci.y * sim.cc
				local d, nx, ny = Collide.pointPoly(w, i, x, y)
				if d < r + t.Slop then
					touched = true
				end
				if d < r then
					local vn = -(preCvx * nx + preCvy * ny)
					if vn > impact then
						impact, impX, impY = vn, x - nx * r, y - ny * r
					end
					-- the contact point in the chair frame, and where that body point was at the start of the step
					local qx, qy = x - nx * r - sim.cx, y - ny * r - sim.cy
					local lx, ly = qx * sim.cc + qy * sim.cs, -qx * sim.cs + qy * sim.cc
					local lam = chairNormal(sim, x - nx * r, y - ny * r, nx, ny, r - d)
					nC += 1
					local k = nC * 8
					cbuf[k - 7], cbuf[k - 6] = lx, ly
					cbuf[k - 5], cbuf[k - 4] = pcx + lx * pcc - ly * pcs, pcy + lx * pcs + ly * pcc
					cbuf[k - 3], cbuf[k - 2], cbuf[k - 1] = nx, ny, lam
					cbuf[k] = math.min(t.ChairFriction, w.friction[i])
				end
			end
		end
		for _ = 1, 2 do
			for c = 1, nC do
				local k = c * 8
				chairFriction(sim, cbuf[k - 7], cbuf[k - 6], cbuf[k - 5], cbuf[k - 4], cbuf[k - 3], cbuf[k - 2], cbuf[k - 1] * 0.5, cbuf[k])
			end
		end
	end

	-- the tine, the neck and the shaft
	local digCandidate, digDist, digNx, digNy = 0, 0, 0, 0
	local tipTouch = false
	do
		local r = t.TipRadius
		if not dug then
			local list = Collide.query(w, sim.tx - r - 0.3, sim.ty - r - 0.3, sim.tx + r + 0.3, sim.ty + r + 0.3)
			for _, i in list do
				local d, nx, ny = Collide.pointPoly(w, i, sim.tx, sim.ty)
				if d < r + t.DigRange then
					tipTouch = true
					if digCandidate == 0 or d < digDist then
						digCandidate, digDist, digNx, digNy = i, d, nx, ny
					end
				end
				if d < r then
					rodContact(sim, 1, wc, wt, nx, ny, r - d, w.friction[i], sim.tx - ptx, sim.ty - pty)
				end
			end
		end
		local fdx, fdy = sim.tx - sim.cx, sim.ty - sim.cy
		local fl = math.sqrt(fdx * fdx + fdy * fdy)
		if fl > t.NeckBack + 0.01 then
			local s0 = (fl - t.NeckBack) / fl
			local nkx, nky = sim.cx + fdx * s0, sim.cy + fdy * s0
			local pnx, pny = pcx + (ptx - pcx) * s0, pcy + (pty - pcy) * s0
			local nr = t.NeckRadius
			local list = Collide.query(w, math.min(sim.cx, nkx) - 1, math.min(sim.cy, nky) - 1, math.max(sim.cx, nkx) + 1, math.max(sim.cy, nky) + 1)
			for _, i in list do
				local d, nx, ny = Collide.pointPoly(w, i, nkx, nky)
				if d < nr then
					rodContact(sim, s0, wc, wt, nx, ny, nr - d, w.friction[i], nkx - pnx, nky - pny)
					fdx, fdy = sim.tx - sim.cx, sim.ty - sim.cy
					nkx, nky = sim.cx + fdx * s0, sim.cy + fdy * s0
				end
			end
			for _, i in list do
				local pen, nx, ny, u = Collide.shaftPoly(w, i, sim.cx, sim.cy, nkx, nky, pcx, pcy, pnx, pny, t.ShaftRadius)
				if pen > 0 then
					local s = u * s0
					local qx, qy = sim.cx + (nkx - sim.cx) * u, sim.cy + (nky - sim.cy) * u
					local qpx, qpy = pcx + (pnx - pcx) * u, pcy + (pny - pcy) * u
					rodContact(sim, s, wc, wt, nx, ny, pen, math.min(t.ShaftFriction, w.friction[i]), qx - qpx, qy - qpy)
					fdx, fdy = sim.tx - sim.cx, sim.ty - sim.cy
					nkx, nky = sim.cx + fdx * s0, sim.cy + fdy * s0
				end
			end
		end
		if not tipTouch then
			sim.slipTouch = 0
		end
	end

	-- cakes (the first one eaten frees the chair; the last one starts the turn: rules, not messages)
	local ate = sim.nCakes > 0 and stepCakes(sim, wc, wt)
	if dug then
		sim.tx, sim.ty = anchor(sim)
	end

	-- 6. velocities from positions
	if not pinned then
		sim.cvx, sim.cvy = (sim.cx - pcx) / h, (sim.cy - pcy) / h
		sim.cw = (pcc * sim.cs - pcs * sim.cc) / h
	else
		sim.cx, sim.cy, sim.cc, sim.cs = pcx, pcy, pcc, pcs
		sim.cvx, sim.cvy, sim.cw = 0, 0, 0
	end
	if not dug then
		sim.tvx, sim.tvy = (sim.tx - ptx) / h, (sim.ty - pty) / h
	end
	-- the caps again, after the position corrections (a deep overlap never turns into a launch)
	do
		local sp = math.sqrt(sim.cvx * sim.cvx + sim.cvy * sim.cvy)
		if sp > t.ChairSpeedCap then
			sim.cvx, sim.cvy = sim.cvx * t.ChairSpeedCap / sp, sim.cvy * t.ChairSpeedCap / sp
		end
		local rx, ry = sim.tvx - sim.cvx, sim.tvy - sim.cvy
		local rs = math.sqrt(rx * rx + ry * ry)
		if not dug and rs > t.TipSpeedCap then
			sim.tvx, sim.tvy = sim.cvx + rx * t.TipSpeedCap / rs, sim.cvy + ry * t.TipSpeedCap / rs
		end
	end

	-- 7. HOLD: form or test the dig
	if sim.dug == 0 then
		if sim.hold == 1 and sim.needPress == 0 and digCandidate > 0 then
			tryDig(sim, digCandidate, digDist, digNx, digNy, preTvx, preTvy)
		end
	else
		local poly = sim.digPoly
		-- the load the tip puts on the surface: drive + tip weight + the rigid stop
		local lx, ly = fx + llx, fy - mt * g + lly
		local li = sim.loadI
		if li == 1 then
			sim.l1x, sim.l1y = lx, ly
		elseif li == 2 then
			sim.l2x, sim.l2y = lx, ly
		elseif li == 3 then
			sim.l3x, sim.l3y = lx, ly
		else
			sim.l4x, sim.l4y = lx, ly
		end
		sim.loadI = li % 4 + 1
		local ax = (sim.l1x + sim.l2x + sim.l3x + sim.l4x) / 4
		local ay = (sim.l1y + sim.l2y + sim.l3y + sim.l4y) / 4
		local wax, way, nx, ny = anchor(sim)
		local pull = math.max(0, ax * nx + ay * ny)
		local shear = math.abs(-ax * ny + ay * nx)
		local a = pull / (t.DigNormalLimit * sim.mg)
		local b = shear / (t.DigShearLimit * sim.mg)
		local ratio = a * a + b * b
		local frac = math.sqrt(ratio)
		sim.loadFrac = frac
		-- the catch jerk: the fork going taut (in tension, or on its rigid stop) while the chair moves faster
		-- than CatchJerk relative to the anchor
		local svx, svy = Sim.surfaceVelocity(sim, poly)
		local rvx, rvy = preCvx - svx, preCvy - svy
		local braking = sim.fRadial < 0 or hardPull -- taut: the fork in tension (a vault pushes, so it never rips)
		local fast = rvx * rvx + rvy * rvy > t.CatchJerk * t.CatchJerk
		if fast and braking then
			unplant(sim, "jerk")
		elseif ratio > 1 and sim.stepN - sim.digStep >= sim.graceSteps then
			unplant(sim, "force")
		else
			if frac >= t.DigCreakAt then
				if sim.creak == 0 then
					sim.creak = 1
					emit(sim, { kind = "Creak", load = frac })
				end
			elseif frac < t.DigCreakAt * 0.85 then
				sim.creak = 0
			end
			local k = sim.dynIx[poly]
			if w.kind[poly] == "rot" and k then
				local rb = (k - 1) * DYN_FIELDS
				local ds = sim.dynS
				ds[rb + 1] += 1
				ds[rb + 2] = 0
				if ds[rb + 1] >= sim.rotCrumbleSteps and sim.crumble == 0 then
					sim.crumble = 1
					emit(sim, { kind = "Crumble", x = wax, y = way })
				end
				if ds[rb + 1] >= sim.rotGripSteps then
					unplant(sim, "rot")
				end
			end
		end
	end
	-- rot patches recover after RotReset off
	local ds = sim.dynS
	for k, i in sim.dyn do
		local b = (k - 1) * DYN_FIELDS
		if ds[b + 1] > 0 and not (sim.dug == 1 and sim.digPoly == i) then
			ds[b + 2] += 1
			if ds[b + 2] >= sim.rotResetSteps then
				ds[b + 1] = 0
				ds[b + 2] = 0
			end
		end
	end

	-- 8. landing
	if touched then
		if sim.airSteps >= t.LandMinAir and impact >= t.LandMinSpeed then
			emit(sim, { kind = "Land", speed = impact, x = impX, y = impY })
		end
		sim.airSteps = 0
		sim.chairTouch = 1
	else
		sim.airSteps += 1
		sim.chairTouch = 0
	end

	-- 9. the rules
	if ate then
		if sim.pinned == 1 then
			sim.pinned = 0
			emit(sim, { kind = "RootsOut" })
		end
		if sim.rules % 2 == 1 then
			local left = false
			for i = 1, sim.nCakes do
				if sim.cakes[(i - 1) * CAKE_FIELDS + 5] ~= 1 then
					left = true
				end
			end
			if not left then
				sim.frozen, sim.frozenAt = 1, sim.stepN + 1
				emit(sim, { kind = "Freeze", why = "turn" })
			end
		end
	end
	if sim.frozen == 0 and (sim.rules // 2) % 2 == 1 and touched and sim.cx >= sim.sumX0 and sim.cx <= sim.sumX1 and sim.cy >= sim.sumY and sim.cy <= sim.sumY + t.SummitBoxHeight then
		sim.frozen, sim.frozenAt = 2, sim.stepN + 1
		emit(sim, { kind = "Freeze", why = "summit" })
	end
	sim.worldN += 1
	sim.stepN += 1
end

function Sim.advance(sim: Sim, dt: number): number
	local t = sim.t
	sim.acc += dt
	local n = 0
	while sim.acc >= sim.h do
		if n >= t.MaxStepsPerFrame then
			sim.acc = 0
			break
		end
		Sim.snapshotPrev(sim)
		Sim.step(sim)
		sim.acc -= sim.h
		n += 1
	end
	return n
end

function Sim.render(sim: Sim): RenderState
	local t = sim.t
	local a = math.clamp(sim.acc / sim.h, 0, 1)
	local p = sim.prev
	local o = sim.renderOut
	o.chairX, o.chairY = p.cx + (sim.cx - p.cx) * a, p.cy + (sim.cy - p.cy) * a
	local c, s = p.cc + (sim.cc - p.cc) * a, p.cs + (sim.cs - p.cs) * a
	local n = math.sqrt(c * c + s * s)
	if n < 1e-9 then
		c, s, n = sim.cc, sim.cs, 1
	end
	o.chairCos, o.chairSin = c / n, s / n
	o.tipX, o.tipY = p.tx + (sim.tx - p.tx) * a, p.ty + (sim.ty - p.ty) * a
	local fx, fy = o.tipX - o.chairX, o.tipY - o.chairY
	local fl = math.sqrt(fx * fx + fy * fy)
	if fl > 1e-9 then
		o.neckX, o.neckY = o.tipX - fx / fl * t.NeckBack, o.tipY - fy / fl * t.NeckBack
	else
		o.neckX, o.neckY = o.tipX, o.tipY
	end
	o.aimX = o.chairX + p.dx + (sim.dx - p.dx) * a
	o.aimY = o.chairY + p.dy + (sim.dy - p.dy) * a
	o.dug = sim.dug == 1
	o.load = sim.loadFrac
	local dk = if sim.dug == 1 then sim.dynIx[sim.digPoly] else nil
	o.rot = if dk and sim.world.kind[sim.digPoly] == "rot" then sim.dynS[(dk - 1) * DYN_FIELDS + 1] / sim.rotGripSteps else 0
	o.mode = if sim.pinned == 1 then "pinned" else "free"
	local cakes = o.cakes
	local pc = p.cakes
	for i = 1, sim.nCakes do
		local b = (i - 1) * CAKE_FIELDS
		local e = cakes[i]
		if not e then
			e = { x = 0, y = 0, state = 0 }
			cakes[i] = e
		end
		e.x = pc[2 * i - 1] + (sim.cakes[b + 1] - pc[2 * i - 1]) * a
		e.y = pc[2 * i] + (sim.cakes[b + 2] - pc[2 * i]) * a
		e.state = sim.cakes[b + 5]
	end
	return o
end

function Sim.checkpoint(sim: Sim): { number }
	local cp = { sim.t.Id, sim.tuned, sim.nCakes, #sim.dyn }
	for _, f in FIELDS do
		table.insert(cp, sim[f])
	end
	for i = 1, sim.nCakes * CAKE_FIELDS do
		table.insert(cp, sim.cakes[i])
	end
	for i = 1, #sim.dyn * DYN_FIELDS do
		table.insert(cp, sim.dynS[i])
	end
	return cp
end

function Sim.checkpointSize(sim: Sim): number
	return HEADER + #FIELDS + sim.nCakes * CAKE_FIELDS + #sim.dyn * DYN_FIELDS
end

function Sim.restore(sim: Sim, cp: { number })
	assert(cp[1] == sim.t.Id, "checkpoint is from another Tuning.Id")
	assert(cp[3] == sim.nCakes and cp[4] == #sim.dyn, "checkpoint is for another course")
	sim.tuned = math.max(sim.tuned, cp[2])
	local k = HEADER
	for _, f in FIELDS do
		k += 1
		sim[f] = cp[k]
	end
	for i = 1, sim.nCakes * CAKE_FIELDS do
		k += 1
		sim.cakes[i] = cp[k]
	end
	for i = 1, #sim.dyn * DYN_FIELDS do
		k += 1
		sim.dynS[i] = cp[k]
	end
	sim.acc = 0
	sim.events = {}
	sim.log = { start = nextBlock(sim), x = {}, y = {}, h = {} }
	Sim.snapshotPrev(sim)
end

function Sim.replay(sim: Sim, log: InputLog, blocks: number)
	local t = sim.t
	for b = 1, blocks do
		local x, y, hd = log.x[b], log.y[b], log.h[b]
		if x == nil then
			break
		end
		sim.pAimX, sim.pAimY, sim.pHold = x, y, hd
		for _ = 1, t.InputEvery do
			Sim.step(sim)
		end
	end
end

function Sim.hash(sim: Sim): number
	local cp = Sim.checkpoint(sim)
	local hsh = 0
	for i, v in cp do
		hsh = (hsh * 31 + v * 1000003 * (i % 7 + 1)) % 1e12
	end
	return hsh
end

function Sim.place(sim: Sim, x: number, y: number, c: number, s: number)
	local t = sim.t
	sim.cx, sim.cy, sim.cc, sim.cs = x, y, c, s
	sim.cvx, sim.cvy, sim.cw = 0, 0, 0
	sim.dx, sim.dy = t.RestAimX, t.RestAimY
	sim.tx, sim.ty = x + t.RestAimX, y + t.RestAimY
	sim.tvx, sim.tvy = 0, 0
	local q = t.AimQuant
	sim.aimX, sim.aimY = math.floor(t.RestAimX * q + 0.5), math.floor(t.RestAimY * q + 0.5)
	sim.pAimX, sim.pAimY = sim.aimX, sim.aimY
	sim.hold, sim.pHold = 0, 0
	sim.dug, sim.digPoly, sim.digLx, sim.digLy, sim.digNx, sim.digNy, sim.digStep = 0, 0, 0, 0, 0, 0, 0
	sim.needPress, sim.creak, sim.crumble = 0, 0, 0
	sim.l1x, sim.l1y, sim.l2x, sim.l2y, sim.l3x, sim.l3y, sim.l4x, sim.l4y = 0, 0, 0, 0, 0, 0, 0, 0
	sim.loadI, sim.loadFrac = 1, 0
	sim.slipTouch, sim.chairTouch, sim.airSteps = 0, 0, 0
	for i = 1, #sim.dynS do
		sim.dynS[i] = 0
	end
	sim.ddvx, sim.ddvy, sim.fRadial = 0, 0, 0
	sim.prevTx, sim.prevTy = sim.tx, sim.ty
	sim.acc = 0
	sim.events = {}
	Sim.snapshotPrev(sim)
end

-- 32-bit FNV-1a over the exact bytes of the checkpoint. h * 16777619 = (h << 24) + h * 403, both exact in doubles.
function Sim.digest(sim: Sim): number
	local h = 2166136261
	for _, v in Sim.checkpoint(sim) do
		local bytes = string.pack("<d", v)
		for i = 1, 8 do
			h = bit32.bxor(h, string.byte(bytes, i))
			h = (bit32.lshift(h, 24) + h * 403) % 4294967296
		end
	end
	return h
end

-- The loading fixture (advice 9): blocks of scripted input from the course start, every number an integer until the
-- sim quantises it. Pinned, so the first cake eaten frees the chair inside the fixture.
function Sim.fixtureDigest(course: any, blocks: number): number
	local sim = Sim.new(course, { mode = "pinned" })
	local q = sim.t.AimQuant
	local lim = math.floor(sim.t.ReachMax * q)
	local seed = 12345
	local function rnd(n: number): number
		seed = (seed * 48271) % 2147483647
		return seed % n
	end
	local ax, ay, gx, gy, hold = 3 * q, q, 3 * q, q, false
	for b = 1, blocks do
		if b % 20 == 1 then
			gx, gy = rnd(2 * lim + 1) - lim, rnd(2 * lim + 1) - lim
			hold = rnd(3) ~= 0
		end
		ax += math.clamp(gx - ax, -24, 24)
		ay += math.clamp(gy - ay, -24, 24)
		Sim.setInput(sim, ax / q, ay / q, hold)
		for _ = 1, sim.t.InputEvery do
			Sim.step(sim)
		end
	end
	return Sim.digest(sim)
end

function Sim.energy(sim: Sim): number
	local t = sim.t
	local g = t.Gravity
	local e = 0.5 * t.ChairMass * (sim.cvx * sim.cvx + sim.cvy * sim.cvy) + 0.5 * t.ChairInertia * sim.cw * sim.cw + t.ChairMass * g * sim.cy
	if sim.dug == 0 then
		e += 0.5 * t.TipMass * (sim.tvx * sim.tvx + sim.tvy * sim.tvy) + t.TipMass * g * sim.ty
	end
	-- the righting spring and the drive store energy like springs while they are off target
	if sim.pinned == 0 then
		local th = angleProxy(sim.cc, sim.cs)
		e += 0.5 * sim.rightK * th * th
	end
	local wc = if sim.pinned == 1 then 0 else 1 / t.ChairMass
	local wt = if sim.dug == 1 then 0 else 1 / t.TipMass
	if wc + wt > 0 then
		local ux, uy = sim.tx - sim.cx, sim.ty - sim.cy
		local L = math.sqrt(ux * ux + uy * uy)
		local ld = math.sqrt(sim.dx * sim.dx + sim.dy * sim.dy)
		if L > 1e-9 and ld > 1e-9 then
			ux, uy = ux / L, uy / L
			local vx, vy = sim.dx / ld, sim.dy / ld
			local ang = angleProxy(ux * vx + uy * vy, ux * vy - uy * vx)
			-- a force-limited spring: quadratic up to its force limit, linear beyond (the clamp)
			local k = t.DriveOmega * t.DriveOmega / (wc + wt)
			local function spring(err: number, fmax: number): number
				local a = math.abs(err)
				local e0 = fmax / k
				if a <= e0 then
					return 0.5 * k * a * a
				end
				return 0.5 * k * e0 * e0 + fmax * (a - e0)
			end
			e += spring(ld - L, t.SliderForce * sim.mg)
			e += spring(L * ang, t.HingeTorque * sim.mg * t.ReachMax / math.max(L, t.ReachMin))
		end
	end
	for i = 1, sim.nCakes do
		local b = (i - 1) * CAKE_FIELDS
		if sim.cakes[b + 5] == 0 then
			local vx, vy = sim.cakes[b + 3], sim.cakes[b + 4]
			e += 0.5 * t.CakeMass * (vx * vx + vy * vy) + t.CakeMass * g * sim.cakes[b + 2]
		end
	end
	return e
end

return Sim
