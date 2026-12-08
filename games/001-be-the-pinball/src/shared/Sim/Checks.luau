--!strict
--!native
--!optimize 2
--[[
	Sim/Checks: the M1 table acceptance checks as functions (GDD 2.2; design/contract.md 12.1).
	Owner: gameplay-engineer (WP-Table). Every check returns a table with ok: boolean and detail: string, plus fields.
	Long checks take opts.yield = true: they call task.wait() whenever they have used 0.2 s of CPU since the last yield.

	Checks.tunnelSweep({ balls, radius, seed, simTime, yield }) -> { failures, examples, steps }
	Checks.reach({ side }) -> { tipBestY, pivotBestY }
	Checks.fallTime() -> { seconds }
	Checks.relaunch() -> { toPlunger, toLaunchable }
	Checks.camera() -> { cases = { { aspect, fov, minMargin, ok } } }
	Checks.stuck({ drops, seed, yield }) -> { stuckBalls, longestSlow }
	Checks.calibrateSkill({ yield }?) -> { [lane] = { speed, lo, hi, reachable } }
	Checks.skillShot(lane) -> { ok }
	Checks.cradle() -> { stopTime }
	Checks.rampWindow({ side, maxDelay?, layout? }) -> { steps, ms, from, to, hits, runs }
		-- from a ball cradled on that flipper: release FLIP, wait k steps (k = 0 .. maxDelay / Step), press for 0.3 s;
		-- which k make the Spine Ramp (RampEnter within 2.5 s)? steps = the longest contiguous run of such k.
	Checks.layout() -> { problems }
	Checks.perf({ seconds }) -> { msPerSimSecond, msPerFrameAt60 }
	Checks.rivalBump() -> { cases }   -- GDD 26.5 two-ball pushes: equal head-on, GIANT 3.24x, Iron Shell x0.7, the
	                                    minimum separation, no pass-through at 600 studs/s, and the no-rival baseline
	Checks.runAll({ quick }?) -> { [name] = result }
	Checks.randomFreePoint(rng, radius, layout?) -> (x, y)   -- shared with Sim/Bot
]]

local Config = require(script.Parent.Parent.Config)
local Layout = require(script.Parent.Parent.Layout)
local CameraMath = require(script.Parent.Parent.CameraMath)
local Sim = require(script.Parent)
local Collide = require(script.Parent.Collide)

local Checks = {}

local STEP = Config.Physics.Step
type Result = { [string]: any }

local function makeYielder(enabled: boolean?): () -> ()
	if not enabled then
		return function() end
	end
	local last = os.clock()
	return function()
		if os.clock() - last >= 0.2 then
			task.wait()
			last = os.clock()
		end
	end
end

local function pointInTriangle(px: number, py: number, a: Vector2, b: Vector2, c: Vector2): boolean
	local function sgn(p1x: number, p1y: number, p2: Vector2, p3: Vector2): number
		return (p1x - p3.X) * (p2.Y - p3.Y) - (p2.X - p3.X) * (p1y - p3.Y)
	end
	local d1 = sgn(px, py, a, b)
	local d2 = sgn(px, py, b, c)
	local d3 = sgn(px, py, c, a)
	local hasNeg = d1 < 0 or d2 < 0 or d3 < 0
	local hasPos = d1 > 0 or d2 > 0 or d3 > 0
	return not (hasNeg and hasPos)
end

local function flipperDistance(layout: Layout.LayoutData, leftDeg: number, x: number, y: number): number
	local best = math.huge
	for _, side in { "L", "R" } do
		local def = (layout.flippers :: any)[side]
		local d = Collide.flipper(def, Collide.flipperDeg(def, leftDeg), x, y)
		if d < best then
			best = d
		end
	end
	return best
end

function Checks.randomFreePoint(rng: Random, radius: number, layout: Layout.LayoutData?): (number, number)
	local L = layout or Layout.Default
	local b = L.bounds
	for _ = 1, 10000 do
		local x = rng:NextNumber(b.x0 + 1, b.x1 - 1)
		local y = rng:NextNumber(b.y0 + 1, b.y1 - 1)
		local ok = not (x > L.launchLane.x0 and y < 11)
			and not pointInTriangle(x, y, L.slings.L.a, L.slings.L.b, L.slings.L.c)
			and not pointInTriangle(x, y, L.slings.R.a, L.slings.R.b, L.slings.R.c)
			and Layout.distanceToSolid(L, x, y) >= radius + 0.5
			and flipperDistance(L, Config.Flipper.RestDeg, x, y) >= radius + 0.5
		if ok then
			return x, y
		end
	end
	return 0, 150
end

local function segIntersect(
	p0x: number,
	p0y: number,
	p1x: number,
	p1y: number,
	ax: number,
	ay: number,
	bx: number,
	by: number
): boolean
	local function orient(ox: number, oy: number, px: number, py: number, qx: number, qy: number): number
		return (px - ox) * (qy - oy) - (py - oy) * (qx - ox)
	end
	local d1 = orient(ax, ay, bx, by, p0x, p0y)
	local d2 = orient(ax, ay, bx, by, p1x, p1y)
	local d3 = orient(p0x, p0y, p1x, p1y, ax, ay)
	local d4 = orient(p0x, p0y, p1x, p1y, bx, by)
	return ((d1 > 0 and d2 < 0) or (d1 < 0 and d2 > 0)) and ((d3 > 0 and d4 < 0) or (d3 < 0 and d4 > 0))
end

local function pointSegDist(px: number, py: number, ax: number, ay: number, bx: number, by: number): number
	local dx, dy = bx - ax, by - ay
	local l2 = dx * dx + dy * dy
	local t = if l2 > 0 then math.clamp(((px - ax) * dx + (py - ay) * dy) / l2, 0, 1) else 0
	local qx, qy = ax + dx * t - px, ay + dy * t - py
	return math.sqrt(qx * qx + qy * qy)
end

-- the signed side of (x, y) relative to a flipper axis, and whether it projects onto the bone
local function flipperSide(def: any, deg: number, x: number, y: number): (number, boolean)
	local px, py, dx, dy, ux, uy = Collide.flipperFrame(def, deg)
	local rx, ry = x - px, y - py
	local u = rx * dx + ry * dy
	return rx * ux + ry * uy, u >= 0 and u <= def.length
end

---------------------------------------------------------------------------------------------------------------------
-- 2: no tunnelling
---------------------------------------------------------------------------------------------------------------------
function Checks.tunnelSweep(opts: { balls: number?, radius: number?, seed: number?, simTime: number?, yield: boolean? }?): Result
	local o = opts or {}
	local balls = o.balls or 10000
	local radius = o.radius or 4
	local simTime = o.simTime or 0.5
	local rng = Random.new(o.seed or 1)
	local yielder = makeYielder(o.yield)
	local L = Layout.Default
	local bp = Collide.compile(L)
	local failures = 0
	local examples: { string } = {}
	local totalSteps = 0
	local nSteps = math.floor(simTime / STEP + 0.5)
	local function fail(msg: string)
		failures += 1
		if #examples < 8 then
			table.insert(examples, msg)
		end
	end
	for ball = 1, balls do
		local sim = Sim.new({ seed = ball })
		sim.radius, sim.targetRadius = radius, radius
		local x, y = Checks.randomFreePoint(rng, radius, L)
		local ang = rng:NextNumber() * math.pi * 2
		Sim.release(sim, x, y, math.cos(ang) * 300, math.sin(ang) * 300)
		local nextToggle = rng:NextNumber(0.05, 0.3)
		for _ = 1, nSteps do
			if sim.t >= nextToggle then
				Sim.setFlip(sim, not sim.flipHeld)
				nextToggle = sim.t + rng:NextNumber(0.05, 0.3)
			end
			local p0x, p0y, deg0 = sim.x, sim.y, sim.flipperDeg
			Sim.step(sim)
			totalSteps += 1
			local rescued = false
			for _, ev in sim.outbox do
				if ev.kind == "BallRescue" then
					rescued = true
				end
			end
			sim.outbox = {}
			if rescued then
				fail(string.format("ball %d r%.1f rescued near (%.1f, %.1f)", ball, radius, p0x, p0y))
				break
			end
			if sim.state ~= "Play" then
				break -- drained, ramp, tunnel, gate return: the ball left the free sim legitimately
			end
			local p1x, p1y = sim.x, sim.y
			local b = L.bounds
			if p1x < b.x0 or p1x > b.x1 or p1y < b.y0 or p1y > b.y1 then
				fail(string.format("ball %d r%.1f left bounds at (%.1f, %.1f)", ball, radius, p1x, p1y))
				break
			end
			local bad: string? = nil
			local worstPen = 0
			for _, rec in Collide.candidates(bp, p1x, p1y) do
				if rec.t == 1 then
					if segIntersect(p0x, p0y, p1x, p1y, rec.ax, rec.ay, rec.bx, rec.by) then
						local up = (p1x - rec.ax) * rec.gnx + (p1y - rec.ay) * rec.gny > 0
						if not (rec.isGate and up) then
							bad = "crossed " .. rec.id
						end
					end
				elseif rec.t == 2 then
					if pointSegDist(rec.cx, rec.cy, p0x, p0y, p1x, p1y) < rec.r then
						bad = "entered " .. rec.id
					end
				else
					local d = Collide.recDistance(rec, p1x, p1y)
					if d < 0 then
						bad = "outside " .. rec.id
					end
				end
				if not rec.isGate then
					local d = Collide.recDistance(rec, p1x, p1y)
					local pen = radius - d
					if pen > worstPen then
						worstPen = pen
					end
				end
			end
			for _, side in { "L", "R" } do
				local def = (L.flippers :: any)[side]
				local s0, on0 = flipperSide(def, Collide.flipperDeg(def, deg0), p0x, p0y)
				local s1, on1 = flipperSide(def, Collide.flipperDeg(def, sim.flipperDeg), p1x, p1y)
				if on0 and on1 and ((s0 > 0 and s1 < 0) or (s0 < 0 and s1 > 0)) then
					bad = "crossed Flipper" .. side
				end
				local d = Collide.flipper(def, Collide.flipperDeg(def, sim.flipperDeg), p1x, p1y)
				local pen = radius - d
				if pen > worstPen then
					worstPen = pen
				end
			end
			if bad then
				fail(string.format("ball %d r%.1f %s at (%.1f, %.1f)", ball, radius, bad, p1x, p1y))
				break
			end
			if worstPen > 0.25 * radius then
				fail(string.format("ball %d r%.1f penetration %.2f at (%.1f, %.1f)", ball, radius, worstPen, p1x, p1y))
				break
			end
		end
		yielder()
	end
	return {
		ok = failures == 0,
		detail = string.format("%d balls r%.1f, %d steps, %d failures", balls, radius, totalSteps, failures),
		failures = failures,
		examples = examples,
		steps = totalSteps,
	}
end

---------------------------------------------------------------------------------------------------------------------
-- 3: reach
---------------------------------------------------------------------------------------------------------------------
local function dropOnFlipper(side: "L" | "R", tParam: number): Sim.Sim
	local L = Layout.Default
	local def = (L.flippers :: any)[side]
	local px, py, dx, dy = Collide.flipperFrame(def, def.restDeg)
	local cx, cy = px + dx * def.length * tParam, py + dy * def.length * tParam
	local sim = Sim.new({ seed = 3 })
	Sim.release(sim, cx, cy + 16, 0, -60)
	return sim
end

local function reachFor(side: "L" | "R", tParam: number): number
	-- predicted contact time with the resting flipper
	local probe = dropOnFlipper(side, tParam)
	local tc = 0
	for _ = 1, 240 do
		Sim.step(probe)
		if (side == "L" and probe.touchL) or (side == "R" and probe.touchR) then
			tc = probe.t
			break
		end
	end
	local best = 0
	for k = -20, 20 do
		local press = tc + k * 0.005
		local sim = dropOnFlipper(side, tParam)
		local pressed = false
		local released = false
		local maxY = 0
		local steps = math.floor(4 / STEP)
		for _ = 1, steps do
			if not pressed and sim.t >= press then
				Sim.setFlip(sim, true)
				pressed = true
			elseif pressed and not released and sim.t >= press + 0.35 then
				Sim.setFlip(sim, false)
				released = true
			end
			Sim.step(sim)
			sim.outbox = {}
			if sim.state == "Play" or sim.state == "Ramp" then
				if sim.y > maxY then
					maxY = sim.y
				end
			elseif sim.state ~= "Tunnel" then
				break
			end
		end
		if maxY > best then
			best = maxY
		end
	end
	return best
end

function Checks.reach(opts: { side: ("L" | "R")? }?): Result
	local side = (opts and opts.side) or "L"
	local tip = reachFor(side, 0.95)
	local pivot = reachFor(side, 0.2)
	local ok = tip >= 280 and pivot >= 120
	return {
		ok = ok,
		detail = string.format("%s tip best y %.1f (>= 280), pivot best y %.1f (>= 120)", side, tip, pivot),
		tipBestY = tip,
		pivotBestY = pivot,
	}
end

---------------------------------------------------------------------------------------------------------------------
-- 4: fall time
---------------------------------------------------------------------------------------------------------------------
function Checks.fallTime(): Result
	local sim = Sim.new({ layout = Layout.Empty })
	Sim.release(sim, 0, 300, 0, 0)
	local t0 = sim.t
	for _ = 1, 10 * 240 do
		Sim.step(sim)
		if sim.y <= 40 then
			break
		end
	end
	local s = sim.t - t0
	return {
		ok = s >= 2.4 and s <= 2.9,
		detail = string.format("fall 300 -> 40 in %.3f s (2.4-2.9)", s),
		seconds = s,
	}
end

---------------------------------------------------------------------------------------------------------------------
-- 5: relaunch
---------------------------------------------------------------------------------------------------------------------
function Checks.relaunch(): Result
	local sim = Sim.new()
	Sim.release(sim, 0, 9, 0, -20)
	local drainT = -1
	local toPlunger, toLaunchable = math.huge, math.huge
	local verdictSent = false
	for _ = 1, 5 * 240 do
		Sim.step(sim)
		for _, ev in Sim.takeEvents(sim) do
			if ev.kind == "Drain" then
				drainT = ev.t
			elseif ev.kind == "PlungerReady" and drainT >= 0 then
				toLaunchable = ev.t - drainT
			end
		end
		if drainT >= 0 and not verdictSent and sim.t >= drainT + 0.15 then
			Sim.setVerdict(sim, "Next")
			verdictSent = true
		end
		if drainT >= 0 and sim.state == "Plunger" and toPlunger == math.huge then
			toPlunger = sim.t - drainT
		end
		if toLaunchable < math.huge then
			break
		end
	end
	return {
		ok = toPlunger <= 1.0 + 1e-6 and toLaunchable <= 1.1 + 1e-6,
		detail = string.format("drain -> plunger %.3f s (<= 1.0), -> launchable %.3f s (<= 1.1)", toPlunger, toLaunchable),
		toPlunger = toPlunger,
		toLaunchable = toLaunchable,
	}
end

---------------------------------------------------------------------------------------------------------------------
-- 6: camera framing
---------------------------------------------------------------------------------------------------------------------
function Checks.camera(): Result
	local L = Layout.Default
	local pts: { Vector3 } = {}
	for _, side in { "L", "R" } do
		local def = (L.flippers :: any)[side]
		for _, deg in { def.restDeg, def.upDeg } do
			local px, py, dx, dy = Collide.flipperFrame(def, deg)
			table.insert(pts, Layout.toWorld(px + dx * def.length, py + dy * def.length, 0))
		end
		table.insert(pts, Layout.toWorld(def.px, def.py, 0))
	end
	local setups = {
		{ aspect = 4 / 3, touch = true },
		{ aspect = 16 / 9, touch = false },
		{ aspect = 19.5 / 9, touch = true },
	}
	local cases = {}
	local allOk = true
	local margin = Config.Camera.FramingMargin
	for _, s in setups do
		local minMargin = math.huge
		for _, by in { 20, 60, 99 } do
			for _, bx in { -60, 0, 60 } do
				local target = CameraMath.target({
					ballX = bx,
					ballY = by,
					ballVY = -100,
					touch = s.touch,
					aspect = s.aspect,
					mode = "Auto",
				})
				local cf = CameraMath.cframe(target)
				for _, p in pts do
					local u, v, front = CameraMath.project(cf, target.vFov, s.aspect, p)
					local m = if front then math.min(u, 1 - u, v, 1 - v) else -1
					if m < minMargin then
						minMargin = m
					end
				end
			end
		end
		local ok = minMargin >= margin
		allOk = allOk and ok
		table.insert(cases, { aspect = s.aspect, fov = CameraMath.fov(s.touch), minMargin = minMargin, ok = ok })
	end
	local parts = {}
	for _, c in cases do
		table.insert(parts, string.format("%.2f:%.2f", c.aspect, c.minMargin))
	end
	return { ok = allOk, detail = "aspect:minMargin " .. table.concat(parts, ", "), cases = cases }
end

---------------------------------------------------------------------------------------------------------------------
-- 7: no stuck ball
---------------------------------------------------------------------------------------------------------------------
function Checks.stuck(opts: { drops: number?, seed: number?, yield: boolean? }?): Result
	local o = opts or {}
	local drops = o.drops or 1000
	local rng = Random.new(o.seed or 2)
	local yielder = makeYielder(o.yield)
	local stuckBalls, longest = 0, 0
	local where: { string } = {}
	for i = 1, drops do
		local sim = Sim.new({ seed = i })
		local x, y = Checks.randomFreePoint(rng, 4)
		Sim.release(sim, x, y, 0, 0)
		local slow = 0
		local worst = 0
		for _ = 1, 15 * 240 do
			Sim.step(sim)
			sim.outbox = {}
			if sim.state ~= "Play" then
				break
			end
			local sp = math.sqrt(sim.vx * sim.vx + sim.vy * sim.vy)
			if sp < 6 and not (sim.touchingFlipper and sim.flipHeld) then
				slow += STEP
				if slow > worst then
					worst = slow
				end
			else
				slow = 0
			end
		end
		if worst > longest then
			longest = worst
		end
		if worst > 3 then
			stuckBalls += 1
			if #where < 5 then
				table.insert(where, string.format("(%.0f,%.0f)", sim.x, sim.y))
			end
		end
		yielder()
	end
	return {
		ok = stuckBalls == 0,
		detail = string.format(
			"%d drops, %d stuck, longest slow %.2f s %s",
			drops,
			stuckBalls,
			longest,
			table.concat(where, " ")
		),
		stuckBalls = stuckBalls,
		longestSlow = longest,
	}
end

---------------------------------------------------------------------------------------------------------------------
-- 8: skill shot
---------------------------------------------------------------------------------------------------------------------
-- launches at an exact speed; returns the first lane rolled within the skill time with no contact (0 = none)
local function laneForSpeed(speed: number): number
	local sim = Sim.new()
	Sim.placeInPlunger(sim, 0)
	local P = Config.Plunger
	Sim.launch(sim, (speed - P.SpeedMin) / (P.SpeedMax - P.SpeedMin), true)
	for _ = 1, math.floor(P.SkillShotTime / STEP) do
		Sim.step(sim)
		for _, ev in Sim.takeEvents(sim) do
			local k = ev.kind
			if k == "BumperHit" or k == "PostHit" or k == "SlingHit" or k == "FlipHit" or k == "GateReturn" or k == "Drain" then
				return 0
			elseif k == "LaneRoll" then
				return ev.lane or 0
			end
		end
		if sim.state ~= "Play" then
			return 0
		end
	end
	return 0
end

function Checks.calibrateSkill(opts: { yield: boolean? }?): Result
	local yielder = makeYielder(opts and opts.yield)
	local lanes: { number } = {}
	local speeds: { number } = {}
	local s = 140
	while s <= 300 + 1e-6 do
		table.insert(speeds, s)
		table.insert(lanes, laneForSpeed(s))
		s += 0.25
		yielder()
	end
	local out: Result = {}
	local parts = {}
	for lane = 1, 4 do
		local bestLo, bestHi, bestLen = 0, 0, 0
		local i = 1
		while i <= #speeds do
			if lanes[i] == lane then
				local j = i
				while j + 1 <= #speeds and lanes[j + 1] == lane do
					j += 1
				end
				if j - i + 1 > bestLen then
					bestLen, bestLo, bestHi = j - i + 1, i, j
				end
				i = j + 1
			else
				i += 1
			end
		end
		if bestLen > 0 then
			local mid = speeds[(bestLo + bestHi) // 2]
			out[lane] = { speed = mid, lo = speeds[bestLo], hi = speeds[bestHi], reachable = bestLen >= 4 }
			table.insert(parts, string.format("%d: %.2f [%.2f-%.2f]", lane, mid, speeds[bestLo], speeds[bestHi]))
		else
			out[lane] = { speed = 0, lo = 0, hi = 0, reachable = false }
			table.insert(parts, string.format("%d: unreachable", lane))
		end
	end
	-- every run of >= 2 samples, for the record
	local runs = {}
	local i = 1
	while i <= #speeds do
		local j = i
		while j + 1 <= #speeds and lanes[j + 1] == lanes[i] do
			j += 1
		end
		if lanes[i] > 0 and j > i then
			table.insert(runs, string.format("L%d %.2f-%.2f", lanes[i], speeds[i], speeds[j]))
		end
		i = j + 1
	end
	out.runs = table.concat(runs, ", ")
	out.ok = true
	out.detail = table.concat(parts, "; ")
	return out
end

function Checks.skillShot(lane: number): Result
	local P = Config.Plunger
	local win = P.SkillWindow[lane]
	local speed = P.SkillSpeed[lane]
	if not win or not speed or speed <= 0 then
		return { ok = false, detail = string.format("lane %d not calibrated", lane) }
	end
	local sim = Sim.new()
	Sim.setRules(sim, { skillLane = lane, skillWindow = { win[1], win[2] }, skillSpeed = speed })
	Sim.placeInPlunger(sim, 0)
	Sim.launch(sim, (win[1] + win[2]) / 2, false)
	local got = 0
	local inWindow = false
	for _, ev in Sim.takeEvents(sim) do
		if ev.kind == "Launch" then
			inWindow = ev.inWindow == true
		end
	end
	for _ = 1, math.floor(P.SkillShotTime / STEP) do
		Sim.step(sim)
		local stop = false
		for _, ev in Sim.takeEvents(sim) do
			local k = ev.kind
			if k == "LaneRoll" then
				got = ev.lane or 0
				stop = true
			elseif k == "BumperHit" or k == "PostHit" or k == "SlingHit" or k == "FlipHit" then
				stop = true
			end
		end
		if stop or sim.state ~= "Play" then
			break
		end
	end
	return {
		ok = inWindow and got == lane,
		detail = string.format("lane %d: inWindow %s, rolled lane %d", lane, tostring(inWindow), got),
	}
end

---------------------------------------------------------------------------------------------------------------------
-- 9: cradle (the ball must roll, then stay below 3 studs/s in contact for 0.5 s; stopTime is when that calm began)
---------------------------------------------------------------------------------------------------------------------
function Checks.cradle(opts: { side: ("L" | "R")? }?): Result
	local side = (opts and opts.side) or "L"
	local L = Layout.Default
	local def = (L.flippers :: any)[side]
	local sim = Sim.new()
	Sim.hold(sim, "Held", 0, 150)
	Sim.setFlip(sim, true)
	for _ = 1, 48 do
		Sim.step(sim)
	end
	local px, py, dx, dy, ux, uy = Collide.flipperFrame(def, def.upDeg)
	local t = 0.9
	local localR = def.pivotR + (def.tipR - def.pivotR) * t
	local x = px + dx * def.length * t + ux * (localR + sim.radius + 0.05)
	local y = py + dy * def.length * t + uy * (localR + sim.radius + 0.05)
	Sim.release(sim, x, y, 0, 0)
	local t0 = sim.t
	local calmSince = -1
	local stopTime = math.huge
	local moved = false
	for _ = 1, 4 * 240 do
		Sim.step(sim)
		sim.outbox = {}
		local sp = math.sqrt(sim.vx * sim.vx + sim.vy * sim.vy)
		if sp >= 3 then
			moved = true -- it must actually roll before "stopped" counts
		end
		if sim.state == "Play" and moved and sp < 3 and sim.touchingFlipper then
			if calmSince < 0 then
				calmSince = sim.t
			elseif sim.t - calmSince >= 0.5 then
				stopTime = calmSince - t0
				break
			end
		else
			calmSince = -1
		end
		if sim.state ~= "Play" then
			break
		end
	end
	return {
		ok = stopTime <= 1.5,
		detail = string.format("%s cradle stop %.3f s (<= 1.5) at (%.1f, %.1f)", side, stopTime, sim.x, sim.y),
		stopTime = stopTime,
	}
end

local function cradled(side: "L" | "R", layout: Layout.LayoutData?): Sim.Sim?
	local L = layout or Layout.Default
	local def = (L.flippers :: any)[side]
	local sim = Sim.new({ layout = L })
	Sim.hold(sim, "Held", 0, 150)
	Sim.setFlip(sim, true)
	for _ = 1, 48 do
		Sim.step(sim)
	end
	local px, py, dx, dy, ux, uy = Collide.flipperFrame(def, def.upDeg)
	local t = 0.9
	local localR = def.pivotR + (def.tipR - def.pivotR) * t
	Sim.release(
		sim,
		px + dx * def.length * t + ux * (localR + sim.radius + 0.05),
		py + dy * def.length * t + uy * (localR + sim.radius + 0.05),
		0,
		0
	)
	local calm = 0
	for _ = 1, 4 * 240 do
		Sim.step(sim)
		sim.outbox = {}
		if sim.state ~= "Play" then
			return nil
		end
		local sp = math.sqrt(sim.vx * sim.vx + sim.vy * sim.vy)
		if sp < 3 and sim.touchingFlipper then
			calm += 1
			if calm >= 120 then
				return sim
			end
		else
			calm = 0
		end
	end
	return nil
end

function Checks.rampWindow(opts: { side: ("L" | "R")?, maxDelay: number?, yield: boolean?, layout: Layout.LayoutData? }?): Result
	local side: "L" | "R" = (opts and opts.side) or "R"
	local yielder = makeYielder(opts and opts.yield)
	local base = cradled(side, opts and opts.layout)
	if not base then
		return { ok = false, detail = side .. ": the ball never settled in the cradle", steps = 0, ms = 0, hits = 0, runs = "" }
	end
	local maxK = math.floor(((opts and opts.maxDelay) or 0.6) / STEP)
	local made: { boolean } = {}
	local hits = 0
	for k = 0, maxK do
		local sim = Sim.clone(base)
		sim.outbox = {}
		Sim.setFlip(sim, false)
		for _ = 1, k do
			Sim.step(sim)
		end
		local ok = false
		if sim.state == "Play" then
			Sim.setFlip(sim, true)
			local held = math.floor(0.3 / STEP)
			for i = 1, math.floor(2.5 / STEP) do
				if i == held then
					Sim.setFlip(sim, false)
				end
				Sim.step(sim)
				for _, ev in Sim.takeEvents(sim) do
					if ev.kind == "RampEnter" then
						ok = true
					end
				end
				if ok or sim.state ~= "Play" then
					break
				end
			end
		end
		made[k] = ok
		if ok then
			hits += 1
		end
		yielder()
	end
	local bestLo, bestLen = -1, 0
	local runs = {}
	local k = 0
	while k <= maxK do
		if made[k] then
			local j = k
			while j + 1 <= maxK and made[j + 1] do
				j += 1
			end
			table.insert(runs, string.format("%d-%d", k, j))
			if j - k + 1 > bestLen then
				bestLo, bestLen = k, j - k + 1
			end
			k = j + 1
		else
			k += 1
		end
	end
	local ms = bestLen * STEP * 1000
	return {
		ok = bestLen >= 6,
		detail = string.format(
			"%s ramp window %d steps (%.1f ms) at delay %d; %d of %d delays make it; runs %s",
			side,
			bestLen,
			ms,
			bestLo,
			hits,
			maxK + 1,
			if #runs > 0 then table.concat(runs, ",") else "none"
		),
		steps = bestLen,
		ms = ms,
		from = bestLo,
		to = bestLo + bestLen - 1,
		hits = hits,
		runs = table.concat(runs, ","),
	}
end

---------------------------------------------------------------------------------------------------------------------
-- GDD 4.3 clearances
---------------------------------------------------------------------------------------------------------------------
type Prim = { kind: string, id: string, samples: { Vector2 }, r: number, rec: Collide.Rec }

local function primitives(L: Layout.LayoutData): { Prim }
	local out: { Prim } = {}
	for _, rec in Collide.compile(L).recs do
		local samples: { Vector2 } = {}
		if rec.t == 1 then
			local len = math.sqrt(rec.len2)
			local n = math.max(1, math.ceil(len / 0.5))
			for i = 0, n do
				table.insert(samples, Vector2.new(rec.ax + rec.dx * i / n, rec.ay + rec.dy * i / n))
			end
			table.insert(out, { kind = "seg", id = rec.id, samples = samples, r = rec.r, rec = rec })
		elseif rec.t == 2 then
			table.insert(samples, Vector2.new(rec.cx, rec.cy))
			table.insert(out, { kind = "circle", id = rec.id, samples = samples, r = rec.r, rec = rec })
		else
			for d = 0, rec.span, 1 do
				local a = math.rad(rec.a0 + d)
				table.insert(samples, Vector2.new(rec.cx + rec.rf * math.cos(a), rec.cy + rec.rf * math.sin(a)))
			end
			table.insert(out, { kind = "arc", id = rec.id, samples = samples, r = 0, rec = rec })
		end
	end
	return out
end

function Checks.layout(): Result
	local L = Layout.Default
	local problems: { string } = {}
	-- gaps between static elements
	local prims = primitives(L)
	for i = 1, #prims do
		for j = i + 1, #prims do
			local a, b = prims[i], prims[j]
			local gap, at = math.huge, Vector2.zero
			for _, p in a.samples do
				local d = Collide.recDistance(b.rec, p.X, p.Y)
				if b.kind == "arc" then
					d = math.abs(d)
				end
				d -= a.r
				if d < gap then
					gap, at = d, p
				end
			end
			local inDrain = at.Y < L.drainY + 1
			local sealed = at.X >= L.launchLane.x0 - 1 and at.Y < 11
			-- inside the ramp channel above the make line nothing can rest: crossing it moving up starts the ramp,
			-- and the peaked cap closes it from above
			local ch = L.rampChannel
			local underRoof = at.X >= ch.x0 - 1.5 and at.X <= ch.x1 + 1.5 and at.Y > L.rampMakeY and at.Y <= ch.y1 + 0.5
			if gap > 3.4 and gap < 8 and not inDrain and not sealed and not underRoof then
				table.insert(problems, string.format("gap %.2f between %s and %s near (%.0f, %.0f)", gap, a.id, b.id, at.X, at.Y))
			end
		end
	end
	-- waypoints
	for i, w in L.waypoints do
		local d = Layout.distanceToSolid(L, w.X, w.Y)
		if d < 10 then
			table.insert(problems, string.format("waypoint %d is %.1f from a solid", i, d))
		end
	end
	-- edges
	local edges = Layout.computeEdges(L)
	local function key(e: { number }): string
		return e[1] .. "-" .. e[2]
	end
	local have, want = {}, {}
	for _, e in edges do
		have[key(e)] = true
	end
	for _, e in L.expectedEdges do
		want[key(e)] = true
		if not have[key(e)] then
			table.insert(problems, "missing edge " .. key(e))
		end
	end
	for _, e in edges do
		if not want[key(e)] then
			table.insert(problems, "extra edge " .. key(e))
		end
	end
	-- potion pads
	for id, p in L.pedestals do
		local d = Layout.distanceToSolid(L, p.x, p.y)
		if d < 14 then
			table.insert(problems, string.format("pedestal %s is %.1f from geometry", id, d))
		end
	end
	-- ramp path height over the open playfield (the final drop out of the jaws is excluded)
	local n = #L.rampPath
	local ch = L.rampChannel
	for k = 0, 400 do
		local u = k / 400
		local p = Layout.rampPoint(u)
		local lastSeg = (p - L.rampPath[n - 1]).Magnitude < 1e-6
			or (p.X > L.rampPath[n - 1].X and p.Y <= L.rampPath[n - 1].Y)
		local overField = p.X > L.bounds.x0 + 1 and p.X < L.playHalfWidth - 1 and p.Y < L.bounds.y1 - 1
		local inChannel = p.X >= ch.x0 - 1 and p.X <= ch.x1 + 1 and p.Y <= ch.y1 + 1
		if overField and not inChannel and not lastSeg and p.Z < 26 then
			if Layout.distanceToSolid(L, p.X, p.Y) > 12 then
				table.insert(problems, string.format("ramp path at h %.1f over (%.0f, %.0f)", p.Z, p.X, p.Y))
				break
			end
		end
	end
	-- a normal ball fits every lane, inlane, outlane, the orbit and the ramp channel
	local fitPoints = {
		{ "lane R1", -36, 280 },
		{ "lane O", -12, 280 },
		{ "lane A", 12, 280 },
		{ "lane R2", 36, 280 },
		{ "inlane L", -68, 85 },
		{ "inlane R", 68, 85 },
		{ "outlane L", -83, 80 },
		{ "outlane R", 83, 80 },
		{ "orbit", -82, 170 },
		{ "ramp channel", -66, 170 },
		{ "launch lane", 98, 150 },
	}
	for _, f in fitPoints do
		local d = Layout.distanceToSolid(L, f[2] :: number, f[3] :: number)
		if d < Config.Ball.Radius + 0.5 then
			table.insert(problems, string.format("%s: clearance %.1f < ball", f[1] :: string, d))
		end
	end
	return {
		ok = #problems == 0,
		detail = if #problems == 0 then "layout clear" else table.concat(problems, "; "),
		problems = problems,
	}
end

---------------------------------------------------------------------------------------------------------------------
-- GDD 26.5: rival pushes (two balls, no table: Layout.Empty)
---------------------------------------------------------------------------------------------------------------------
-- our ball (radius ownR) at (0, 150) moving ownVX; a rival (rivR) gap studs to its right moving rivVX; 0.1 s of sim.
-- Returns our vx after, our x after, the rival's x at the end, and the RivalBump count.
local function bumpCase(ownR: number, rivR: number, ownVX: number, rivVX: number, knock: number, gap: number)
	local sim = Sim.new({ layout = Layout.Empty })
	Sim.setRules(sim, { knockMult = knock })
	Sim.release(sim, 0, 150, ownVX, 0)
	sim.radius, sim.targetRadius = ownR, ownR
	local rx = ownR + rivR + gap
	local bumps = 0
	for _ = 1, 24 do
		-- the runtime re-sends rivals every frame; here every step, at the rival's true position
		Sim.setRivals(sim, { { slot = 7, x = rx, y = 150, vx = rivVX, vy = 0, r = rivR } })
		Sim.step(sim)
		rx += rivVX * STEP
		for _, ev in Sim.takeEvents(sim) do
			if ev.kind == "RivalBump" then
				bumps += 1
			end
		end
	end
	return sim.vx, sim.x, rx, bumps
end

function Checks.rivalBump(): Result
	local cases = {}
	local problems: { string } = {}
	local function case(name: string, ok: boolean, detail: string)
		table.insert(cases, { name = name, ok = ok, detail = detail })
		if not ok then
			table.insert(problems, name .. ": " .. detail)
		end
	end
	local R, G = Config.Ball.Radius, Config.Ball.GiantRadius
	local e = ((Config :: any).Pvp or {}).Restitution or 0.9
	-- equal masses head-on at 100 each: our share of (1 + e) * 200 is half
	local vx, _, _, bumps = bumpCase(R, R, 100, -100, 1, 1)
	local want = 100 - (1 + e) * 100
	case("equal head-on", math.abs(vx - want) < 3 and bumps == 1, string.format("vx %.1f (want %.1f), bumps %d", vx, want, bumps))
	-- GIANT vs normal: a normal ball hit by a GIANT changes speed 3.24x more than the GIANT does
	local vxN = bumpCase(R, G, 0, -100, 1, 1)
	local vxG = bumpCase(G, R, 0, -100, 1, 1)
	local ratio = math.abs(vxN) / math.max(1e-6, math.abs(vxG))
	local wantRatio = (G / R) ^ 2
	case("GIANT mass ratio", math.abs(ratio - wantRatio) < 0.1, string.format("normal hit by GIANT %.1f, GIANT hit by normal %.1f, ratio %.2f (want %.2f)", vxN, vxG, ratio, wantRatio))
	-- Iron Shell
	local knock = ((Config :: any).Abilities or {}).IronShellKnockMult or 0.7
	local vxI = bumpCase(R, R, 0, -100, knock, 1)
	local vxP = bumpCase(R, R, 0, -100, 1, 1)
	case("Iron Shell", math.abs(vxI / vxP - knock) < 0.02, string.format("push %.1f vs %.1f (x%.2f, want x%.2f)", vxI, vxP, vxI / vxP, knock))
	-- a slow touch still separates at the minimum speed (both clients together)
	local minSep = ((Config :: any).Pvp or {}).MinSepSpeed or 40
	local vxS = bumpCase(R, R, 0, -10, 1, 0.5)
	local wantS = -(10 + minSep) / 2
	case("minimum separation", math.abs(vxS - wantS) < 2, string.format("vx %.1f (want %.1f)", vxS, wantS))
	-- 600 studs/s closing speed: our ball never ends up past the rival
	local _, x, rx = bumpCase(R, R, 300, -300, 1, 1)
	case("no pass-through", x < rx, string.format("own x %.1f, rival x %.1f", x, rx))
	-- launch grace (QA round 5): no push within Pvp.LaunchGrace of our own launch, none from a rival in the launch lane
	do
		local sim = Sim.new({ layout = Layout.Empty })
		Sim.placeInPlunger(sim, 0)
		Sim.launch(sim, 0.5, true)
		Sim.release(sim, 0, 150, 0, 0)
		local n = 0
		for _ = 1, 24 do
			Sim.setRivals(sim, { { slot = 7, x = 7, y = 150, vx = -100, vy = 0, r = R } })
			Sim.step(sim)
			for _, ev in Sim.takeEvents(sim) do
				if ev.kind == "RivalBump" then
					n += 1
				end
			end
		end
		case("launch grace", n == 0, string.format("%d bumps in the 0.1 s after a launch", n))
		local lane = Layout.Default.launchLane
		local sim2 = Sim.new({ layout = Layout.Empty })
		Sim.release(sim2, lane.x0 - 3, 150, 0, 0)
		local m = 0
		for _ = 1, 24 do
			Sim.setRivals(sim2, { { slot = 7, x = lane.x0 + 4, y = 150, vx = 0, vy = 0, r = R } }) -- overlapping us, in the lane
			Sim.step(sim2)
			for _, ev in Sim.takeEvents(sim2) do
				if ev.kind == "RivalBump" then
					m += 1
				end
			end
		end
		case("launch-lane rival", m == 0, string.format("%d bumps from a rival in the launch lane", m))
		-- QA-21: our ball at the top of the lane by the gate, a rival just outside the lane: still no push
		local sim3 = Sim.new({ layout = Layout.Empty })
		Sim.release(sim3, 98, 274, 0, 0)
		local k = 0
		for _ = 1, 24 do
			Sim.setRivals(sim3, { { slot = 7, x = 98 - 2 * R + 1, y = 280, vx = 0, vy = 0, r = R } })
			Sim.step(sim3)
			for _, ev in Sim.takeEvents(sim3) do
				if ev.kind == "RivalBump" then
					k += 1
				end
			end
		end
		case("lane top (QA-21)", k == 0, string.format("%d bumps with our ball at the lane top", k))
	end
	-- no rivals: bit-for-bit the solo sim (setRivals(nil) every step vs never)
	local a, b = Sim.new({ seed = 11 }), Sim.new({ seed = 11 })
	Sim.release(a, 0, 250, 40, -30)
	Sim.release(b, 0, 250, 40, -30)
	local same = true
	for i = 1, 240 * 8 do
		if i % 120 == 0 then
			Sim.setFlip(a, i % 240 == 0)
			Sim.setFlip(b, i % 240 == 0)
		end
		Sim.setRivals(b, nil)
		Sim.step(a)
		Sim.step(b)
		if a.x ~= b.x or a.y ~= b.y or a.vx ~= b.vx or a.vy ~= b.vy or a.state ~= b.state then
			same = false
			break
		end
	end
	case("no-rival baseline", same, if same then "identical for 8 s" else "diverged")
	return {
		ok = #problems == 0,
		detail = if #problems == 0 then "rival pushes ok" else table.concat(problems, "; "),
		cases = cases,
		problems = problems,
	}
end

---------------------------------------------------------------------------------------------------------------------
-- 10: performance proxy
---------------------------------------------------------------------------------------------------------------------
function Checks.perf(opts: { seconds: number?, yield: boolean? }?): Result
	local seconds = (opts and opts.seconds) or 60
	local yielder = makeYielder(opts and opts.yield)
	local rng = Random.new(5)
	local sim = Sim.new({ seed = 5 })
	Sim.placeInPlunger(sim, 0)
	local cpu = 0
	local nextToggle = 0
	local steps = math.floor(seconds / STEP)
	local done = 0
	while done < steps do
		local chunk = math.min(240, steps - done)
		local t0 = os.clock()
		for _ = 1, chunk do
			if sim.state == "Plunger" then
				Sim.launch(sim, rng:NextNumber(0.5, 1), true)
			elseif sim.state == "Draining" or sim.state == "Off" then
				Sim.placeInPlunger(sim, 0)
			end
			if sim.t >= nextToggle then
				Sim.setFlip(sim, not sim.flipHeld)
				nextToggle = sim.t + rng:NextNumber(0.05, 0.5)
			end
			Sim.step(sim)
			sim.outbox = {}
		end
		cpu += os.clock() - t0
		done += chunk
		yielder()
	end
	local msPerSimSecond = cpu * 1000 / seconds
	local perFrame = msPerSimSecond / 60
	return {
		ok = perFrame <= 0.5,
		detail = string.format("%.3f ms per sim second, %.4f ms per 60 Hz frame (<= 0.5)", msPerSimSecond, perFrame),
		msPerSimSecond = msPerSimSecond,
		msPerFrameAt60 = perFrame,
	}
end

---------------------------------------------------------------------------------------------------------------------
function Checks.runAll(opts: { quick: boolean? }?): Result
	local quick = opts and opts.quick
	local scale = if quick then 0.1 else 1
	local out: Result = {}
	out.layout = Checks.layout()
	out.fallTime = Checks.fallTime()
	out.relaunch = Checks.relaunch()
	out.camera = Checks.camera()
	out.reachL = Checks.reach({ side = "L" })
	out.reachR = Checks.reach({ side = "R" })
	out.cradleL = Checks.cradle({ side = "L" })
	out.cradleR = Checks.cradle({ side = "R" })
	out.rampWindowL = Checks.rampWindow({ side = "L", yield = true })
	out.rampWindowR = Checks.rampWindow({ side = "R", yield = true })
	for _, lane in Config.Plunger.SkillLanes do
		out["skillShot" .. lane] = Checks.skillShot(lane)
	end
	out.stuck = Checks.stuck({ drops = math.floor(1000 * scale), seed = 2, yield = true })
	for _, r in { 4, 12, 1.6 } do
		out["tunnel" .. tostring(r)] = Checks.tunnelSweep({
			balls = math.floor(10000 * scale),
			radius = r,
			seed = 1,
			simTime = 0.5,
			yield = true,
		})
	end
	out.perf = Checks.perf({ seconds = 60 * scale, yield = true })
	return out
end

return Checks
