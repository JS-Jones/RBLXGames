--!strict
--[[
	Game/Nozzle: K.O. Nozzle's brain (GDD 5, contract 7). ONE invisible anchored part (Den.NozzleRoot) moved kinematically
	on the floor plane; its CFrame IS the model pivot (the floor point under the body centre, facing -Z). Clients draw
	the model and time poses from the attributes. Every state has a failsafe; nothing yields.

	Nozzle.spawn()  Nozzle.reset()  Nozzle.step(dt)
	Nozzle.state(): string   Nozzle.cf(): CFrame   Nozzle.target(): Actor?   Nozzle.info(): table (tests)
	Nozzle.setState(s, secs?)   Nozzle.setPivot(cf)
	Nozzle.knockDown()  Nozzle.bell()  Nozzle.flex()   Nozzle.requestSniff(at, a): boolean
	Nozzle.beginAttack(name, target?)   (WINDUP now; tests use it)
	Nozzle.speedMult(): number
	Root attributes: State, Attack, TellEndsAt, Gauge, GaugeMax, TargetId, Rage, BinCount, BinFull, Scale, Bell3
	(Attack and TellEndsAt are written BEFORE State; SetAttribute only on change: adv. 7).
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Rules = require(ReplicatedStorage.Shared.Rules)
local Ctx = require(script.Parent.Ctx)
local Nav = require(script.Nav)
local Attacks = require(script.Attacks)

local N = Config.Nozzle

local Nozzle = {}
Nozzle.Nav = Nav
Nozzle.Attacks = Attacks

type St = {
	state: string,
	untilT: number,
	pivot: CFrame,
	target: any?,
	attack: string,
	tellEnds: number,
	windupAt: number,
	gauge: number,
	gaugeMax: number,
	huntLock: number,
	rageUntil: number,
	repickAt: number,
	lostSince: number,
	progressPos: Vector3,
	progressAt: number,
	hopTimes: { number },
	hopFrom: CFrame,
	hopTo: CFrame,
	hopT0: number,
	sniffAt: Vector3?,
	sniffActor: any?,
	sniffing: boolean,
	patrolI: number,
	brainAcc: number,
	sightAcc: number,
	attackHit: boolean,
	goal: Vector3?,
	prowlFor: any?,
}

local st: St

local function fresh(): St
	return {
		state = "PATROL",
		untilT = 0,
		pivot = Ctx.nozzleStart,
		target = nil,
		attack = "",
		tellEnds = 0,
		windupAt = 0,
		gauge = N.Combo[1],
		gaugeMax = N.Combo[1],
		huntLock = 0,
		rageUntil = 0,
		repickAt = 0,
		lostSince = 0,
		progressPos = Ctx.nozzleStart.Position,
		progressAt = 0,
		hopTimes = {},
		hopFrom = Ctx.nozzleStart,
		hopTo = Ctx.nozzleStart,
		hopT0 = 0,
		sniffAt = nil,
		sniffActor = nil,
		sniffing = false,
		patrolI = 1,
		brainAcc = 0,
		sightAcc = 0,
		attackHit = false,
		goal = nil,
		prowlFor = nil,
	}
end
st = fresh()

local function root(): BasePart?
	return Ctx.root
end

local function bell(): number
	return if Ctx.S.Bells then Ctx.S.Bells.current() else 1
end

local function write()
	local r = root()
	if not r then
		return
	end
	local p = st.pivot
	if st.state ~= "HOP" then
		p = CFrame.new(p.Position.X, Ctx.floorY, p.Position.Z) * p.Rotation
	end
	r.CFrame = p
	Ctx.attr(r, "Gauge", st.gauge)
	Ctx.attr(r, "GaugeMax", st.gaugeMax)
	Ctx.attr(r, "TargetId", if st.target then st.target.h.id else 0)
	Ctx.attr(r, "Rage", st.rageUntil > Ctx.now())
	Ctx.attr(r, "Bell3", bell() >= 3)
	Ctx.attr(r, "Scale", N.Scale)
	local n = if Ctx.S.Bin then Ctx.S.Bin.count() else 0
	Ctx.attr(r, "BinCount", n)
	Ctx.attr(r, "BinFull", n >= N.BinFullAt)
end

function Nozzle.setState(s: string, secs: number?)
	local now = Ctx.now()
	local fail = ({ WINDUP = N.MaxWindup, ATTACK = N.MaxAttack, SNIFF = N.MaxSniff, HOP = N.MaxHop, PROWL = N.ProwlMax } :: any)[s]
	st.state = s
	st.untilT = if secs then now + secs elseif fail then now + fail else 0
	if s ~= "WINDUP" and s ~= "ATTACK" then
		Ctx.attr(root(), "Attack", "")
	end
	Ctx.attr(root(), "State", s)
	workspace:SetAttribute("NozzleState", s)
	st.progressPos = st.pivot.Position
	st.progressAt = now
end

function Nozzle.state(): string
	return st.state
end

function Nozzle.cf(): CFrame
	return st.pivot
end

function Nozzle.setPivot(cf: CFrame)
	st.pivot = CFrame.new(cf.Position.X, Ctx.floorY, cf.Position.Z) * cf.Rotation
	st.progressPos = st.pivot.Position
	st.progressAt = Ctx.now()
	write()
end

function Nozzle.target(): any?
	return st.target
end

function Nozzle.info(): { [string]: any }
	return {
		state = st.state,
		pos = st.pivot.Position,
		target = if st.target then st.target.h.id else nil,
		gauge = st.gauge,
		attack = st.attack,
		hops = Ctx.stats.hops,
		stuck = Ctx.stats.stuck,
		snaps = Ctx.stats.snaps,
	}
end

function Nozzle.spawn()
	st = fresh()
	st.pivot = Ctx.nozzleStart
	Nozzle.setState("PATROL")
	write()
end

function Nozzle.reset()
	Nozzle.spawn()
	Ctx.attr(root(), "TellEndsAt", 0)
end

function Nozzle.speedMult(): number
	local m = 1
	local n = if Ctx.S.Bin then Ctx.S.Bin.count() else 0
	if n >= N.BinFullAt then
		m *= N.BinFullMult
	else
		m *= 1 - N.BinSlowPer * n
	end
	if st.rageUntil > Ctx.now() then
		m *= N.RageMult
	end
	return m
end

local function huntSpeed(): number
	return N.Hunt[bell()] * Ctx.S.Bells.scaling().hunt * Nozzle.speedMult()
end

local function patrolSpeed(): number
	return N.Patrol[bell()] * Nozzle.speedMult()
end

local function validTarget(a: any?): boolean
	if a == nil then
		return false
	end
	local A = Ctx.S.Actors
	return A.isFree(a) and not A.isProtected(a) and a.h.present
end

local function canSee(a: any): boolean
	local p = Ctx.S.Actors.pos(a)
	if not p then
		return false
	end
	local d = Rules.flat(p - st.pivot.Position).Magnitude
	if d > N.SightRange then
		return false
	end
	if bell() >= 3 then
		return true
	end
	local head = (st.pivot * Rules.nozzleGeometry().head).Position
	return Nav.lineClear(head, p, Ctx.floorY + 3)
end

-- the nearest visible, reachable free target; also returns an unreachable one (for PROWL)
local function pickTarget(): (any?, any?)
	local best, bd = nil, math.huge
	local hidden, hd = nil, math.huge
	for _, a in Ctx.S.Actors.all() do
		if validTarget(a) and canSee(a) then
			local p = Ctx.S.Actors.pos(a) :: Vector3
			local d = Rules.flat(p - st.pivot.Position).Magnitude
			if Nav.reachable(p) then
				if d < bd then
					best, bd = a, d
				end
			elseif d < hd then
				hidden, hd = a, d
			end
		end
	end
	return best, hidden
end

local function startHop(toward: Vector3)
	local i = Nav.nearestToward(st.pivot.Position, toward, 1)
	if not i then
		return
	end
	local now = Ctx.now()
	Ctx.stats.hops += 1
	table.insert(st.hopTimes, now)
	while #st.hopTimes > 0 and st.hopTimes[1] < now - N.HopsWindow do
		table.remove(st.hopTimes, 1)
	end
	st.hopFrom = st.pivot
	local to = Nav.node(i)
	st.hopTo = Rules.yawToward(CFrame.new(to) * st.pivot.Rotation, toward, 180)
	st.hopT0 = now
	Nozzle.setState("HOP", N.HopTime)
end

local function snapToNode(toward: Vector3?)
	local i = Nav.nearest(st.pivot.Position, false)
	if i then
		Ctx.stats.snaps += 1
		local cf = CFrame.new(Nav.node(i)) * st.pivot.Rotation
		if toward then
			cf = Rules.yawToward(cf, toward, 180)
		end
		st.pivot = cf
		st.progressPos = cf.Position
		st.progressAt = Ctx.now()
	end
end

local function safetyCheck()
	local p = st.pivot.Position
	local bad = p.X ~= p.X or p.Z ~= p.Z or not Nav.inBounds(p)
	if not bad and Ctx.S.Doors and Ctx.S.Doors.inGap(p) then
		bad = true
	end
	if bad then
		snapToNode(nil)
	end
end

local function applySteer(dt: number)
	local total = 0
	if Ctx.S.Bin then
		for _, a in Ctx.S.Bin.occupants() do
			total += math.clamp(a.steer, -1, 1)
		end
	end
	if total ~= 0 then
		local deg = math.clamp(total * N.SteerPer, -N.SteerCap, N.SteerCap) * dt
		-- steer "right" (dir +1) turns him clockwise seen from above
		st.pivot = st.pivot * CFrame.Angles(0, -math.rad(deg), 0)
	end
end

-- returns true when he is blocked within body reach of the goal (counts as arrived: his head reaches ~10 studs ahead)
local function moveToward(goal: Vector3, speed: number, dt: number): boolean
	local wp = Nav.waypoint(st.pivot.Position, goal)
	st.goal = goal
	local cf, _blocked, hit = Nav.steer(st.pivot, wp, speed, dt, N.TurnRate)
	st.pivot = cf
	return hit and Rules.flat(goal - cf.Position).Magnitude <= N.CastForward + N.CastRadius + N.LookAhead
end

local function checkStuck(goal: Vector3?)
	local now = Ctx.now()
	if now - st.progressAt < N.StuckTime then
		return
	end
	local moved = Rules.flat(st.pivot.Position - st.progressPos).Magnitude
	local far = goal ~= nil and Rules.flat(goal - st.pivot.Position).Magnitude > N.StuckMinGoal
	local reach = goal ~= nil and Nav.reachable(goal)
	st.progressPos = st.pivot.Position
	st.progressAt = now
	if moved < N.StuckDist and far and reach and goal then
		Ctx.stats.stuck += 1
		if #st.hopTimes >= N.HopsMax - 1 then
			st.target = nil
			st.hopTimes = {}
			startHop(goal)
			st.repickAt = now + 2
		else
			startHop(goal)
		end
	end
end

local function behindActor(): any?
	for _, a in Ctx.S.Actors.all() do
		if Ctx.S.Actors.isFree(a) then
			local p = Ctx.S.Actors.pos(a)
			if p then
				local rel = st.pivot:PointToObjectSpace(p)
				if rel.Z > 0 and Rules.flat(p - st.pivot.Position).Magnitude <= N.TurnToBack then
					return a
				end
			end
		end
	end
	return nil
end

function Nozzle.beginAttack(name: string, target: any?)
	local spec = (Config.Attacks :: any)[name]
	if not spec then
		return
	end
	local now = Ctx.now()
	st.attack = name
	st.target = target or st.target
	st.tellEnds = now + spec.tell
	st.windupAt = now
	local r = root()
	Ctx.attr(r, "Attack", name)
	Ctx.attr(r, "TellEndsAt", st.tellEnds)
	Nozzle.setState("WINDUP", spec.tell + 0.3)
	if target then
		Ctx.S.Scoring.tip(target.h, if name == "Suction" then "FirstSuction" else "FirstRearUp")
	end
end

function Nozzle.windupInfo(): (string, number, number)
	return st.attack, st.windupAt, st.tellEnds
end

local function moves(): { string }
	return N.Moves[bell()] or N.Moves[1]
end

local function tryAttack(): boolean
	local a = st.target
	if not validTarget(a) or Ctx.now() < st.huntLock then
		return false
	end
	local p = Ctx.S.Actors.pos(a)
	if not p then
		return false
	end
	local o = Attacks.punchOrigin(st.pivot)
	local dist = Rules.flat(p - o.Position).Magnitude
	local m = Attacks.mouth(st.pivot)
	local mdist = Rules.flat(p - m.Position).Magnitude
	local range = Rules.suctionRange(a.size, Ctx.S.Bells.scaling().suction)
	local name = Rules.pickAttack({
		moves = moves(),
		dist = dist,
		suctionRange = range,
		targetDown = Ctx.S.Ragdoll.isDown(a) and mdist <= range,
		followUp = st.gauge < st.gaugeMax,
	})
	if name == "Suction" and mdist > range * 0.9 then
		return false
	end
	if name then
		Nozzle.beginAttack(name, a)
		return true
	end
	return false
end

local function gassed()
	local b = bell()
	local secs = N.Gassed[b] + Ctx.S.Bells.scaling().gassedAdd
	Nozzle.setState("GASSED", math.max(1, secs))
	Ctx.emitAll("gassed", {})
	for _, a in Ctx.S.Actors.all() do
		if a.h.present then
			Ctx.S.Scoring.tip(a.h, "FirstGassed")
		end
	end
end

local function finishAttack()
	st.gauge -= 1
	if st.attack == "Haymaker" and not st.attackHit then
		st.gauge = 0
		Ctx.emitAll("whiff", {})
	end
	if st.gauge <= 0 then
		gassed()
	else
		Nozzle.setState("HUNT")
	end
end

local function resolveNow()
	local name = st.attack
	if name == "Suction" then
		st.attackHit = false
		Nozzle.setState("ATTACK", Config.Attacks.Suction.duration)
	else
		local res = Attacks.resolve(name, st.pivot)
		st.attackHit = #res.hit > 0
		Nozzle.setState("ATTACK", N.PunchTime)
	end
end

function Nozzle.requestSniff(at: Vector3, a: any): boolean
	local s = st.state
	if s ~= "PATROL" and s ~= "HUNT" and s ~= "PROWL" then
		return false
	end
	st.sniffAt = at
	st.sniffActor = a
	st.sniffing = false
	Nozzle.setState("SNIFF")
	st.untilT = Ctx.now() + N.MaxSniff + 4 -- travel time + the sniff itself
	Ctx.emit(a.h, "sniff", { at = at })
	return true
end

function Nozzle.knockDown()
	st.target = nil
	Nozzle.setState("KNOCKED_DOWN", N.Knockdown)
end

function Nozzle.bell()
	st.gauge = N.Combo[bell()]
	st.gaugeMax = st.gauge
	Nozzle.setState("BELL", N.BellFlex)
end

function Nozzle.flex()
	Nozzle.setState("FLEX", 999)
end

local function stepHunt(dt: number)
	local now = Ctx.now()
	if now >= st.repickAt or not validTarget(st.target) then
		local best, hidden = pickTarget()
		if best then
			if st.target ~= best then
				st.target = best
			end
			st.lostSince = 0
		elseif validTarget(st.target) and Nav.reachable(Ctx.S.Actors.pos(st.target) :: Vector3) then
			-- keep chasing a target we just lost sight of
			if st.lostSince == 0 then
				st.lostSince = now
			end
		else
			st.target = nil
			if hidden then
				st.prowlFor = hidden
				Nozzle.setState("PROWL")
				return
			end
		end
		st.repickAt = now + 0.25
	end
	local a = st.target
	if not a or (st.lostSince > 0 and now - st.lostSince > N.LostAfter) then
		st.target = nil
		st.lostSince = 0
		Nozzle.setState("PATROL")
		return
	end
	if tryAttack() then
		return
	end
	local p = Ctx.S.Actors.pos(a) :: Vector3
	if not moveToward(p, huntSpeed(), dt) then
		checkStuck(p)
	end
end

local function stepPatrol(dt: number)
	local now = Ctx.now()
	if now >= st.repickAt then
		st.repickAt = now + 0.25
		local best, hidden = pickTarget()
		if best then
			st.target = best
			st.lostSince = 0
			Nozzle.setState("HUNT")
			return
		elseif hidden then
			st.prowlFor = hidden
			Nozzle.setState("PROWL")
			return
		end
	end
	local order = Nav.patrol()
	if #order == 0 then
		return
	end
	if st.patrolI > #order then
		st.patrolI = 1
	end
	local goal = Nav.node(order[st.patrolI])
	if Ctx.S.Gloves and Ctx.S.Gloves.inArmedZone(goal) then
		st.patrolI = st.patrolI % #order + 1
		return
	end
	if Rules.flat(goal - st.pivot.Position).Magnitude <= N.NodeArrive then
		st.patrolI = st.patrolI % #order + 1
		return
	end
	if moveToward(goal, patrolSpeed(), dt) then
		st.patrolI = st.patrolI % #order + 1
		return
	end
	checkStuck(goal)
end

local function stepProwl(dt: number)
	local a = st.prowlFor
	local now = Ctx.now()
	if now >= st.repickAt then
		st.repickAt = now + 0.25
		local best = pickTarget()
		if best then
			st.target = best
			Nozzle.setState("HUNT")
			return
		end
	end
	if not validTarget(a) or now >= st.untilT then
		Nozzle.setState("PATROL")
		return
	end
	local p = Ctx.S.Actors.pos(a) :: Vector3
	local i = Nav.nearest(p, false)
	local goal = if i then Nav.node(i) else p
	if Rules.flat(goal - st.pivot.Position).Magnitude > N.NodeArrive and not moveToward(goal, huntSpeed(), dt) then
		checkStuck(goal)
	else
		st.pivot = Rules.yawToward(st.pivot, p, N.TurnRate * dt)
	end
end

local function stepSniff(dt: number)
	local now = Ctx.now()
	local at = st.sniffAt
	if not at then
		Nozzle.setState("HUNT")
		return
	end
	if not st.sniffing then
		local m = Attacks.mouth(st.pivot)
		local i = Nav.nearest(at, false)
		local goal = if i then Nav.node(i) else at
		local close = Rules.flat(m.Position - at).Magnitude <= Config.Sniff.MouthGap + 4
		if close or Rules.flat(goal - st.pivot.Position).Magnitude <= N.NodeArrive or now >= st.untilT - N.MaxSniff then
			st.sniffing = true
			st.untilT = now + Config.Sniff.Duration
			Ctx.attr(root(), "Attack", "Sniff")
			Ctx.attr(root(), "TellEndsAt", now)
			Ctx.emitAll("sniffing", { at = at })
		elseif moveToward(goal, huntSpeed(), dt) then
			st.untilT = now + N.MaxSniff -- blocked at the mouth: start sniffing next tick
		end
		return
	end
	st.pivot = Rules.yawToward(st.pivot, at, N.TurnRate * dt)
	Attacks.suctionStep(st.pivot, true, 70)
	if now >= st.untilT then
		st.sniffAt = nil
		st.sniffing = false
		Nozzle.setState("GASSED", Config.Sniff.GassedAfter)
	end
end

local function stepHop()
	local now = Ctx.now()
	local t = math.clamp((now - st.hopT0) / N.HopTime, 0, 1)
	local cf = st.hopFrom:Lerp(st.hopTo, t)
	st.pivot = cf + Vector3.new(0, math.sin(t * math.pi) * N.HopHeight, 0)
	if t >= 1 then
		st.pivot = st.hopTo
		if Nav.overlaps(st.pivot) then
			snapToNode(nil)
		end
		Nozzle.setState(if st.target then "HUNT" else "PATROL")
	end
end

function Nozzle.step(dt: number)
	local now = Ctx.now()
	local s = st.state
	if s == "FLEX" then
		write()
		return
	end
	if s == "BELL" or s == "KNOCKED_DOWN" then
		if now >= st.untilT then
			if s == "KNOCKED_DOWN" then
				st.rageUntil = now + N.RageTime
				st.gauge = N.Combo[bell()]
				st.gaugeMax = st.gauge
				Ctx.emitAll("getup", {})
			end
			Nozzle.setState("HUNT")
		end
	elseif s == "GASSED" then
		if now >= st.untilT then
			st.gauge = N.Combo[bell()]
			st.gaugeMax = st.gauge
			st.huntLock = now + N.HuntAfterGassed
			Nozzle.setState("HUNT")
		end
	elseif s == "WINDUP" then
		local a = st.target
		if a then
			local p = Ctx.S.Actors.pos(a)
			if p then
				st.pivot = Rules.yawToward(st.pivot, p, N.WindupTurn * dt)
			end
		end
		if now >= st.tellEnds then
			resolveNow()
		elseif now >= st.untilT then
			Nozzle.setState("HUNT")
		end
	elseif s == "ATTACK" then
		if st.attack == "Suction" then
			Attacks.suctionStep(st.pivot, false)
		end
		if now >= st.untilT then
			finishAttack()
		end
	elseif s == "HOP" then
		stepHop()
	elseif s == "SNIFF" then
		stepSniff(dt)
	else
		-- he turns to face anyone close behind him (the latch is on his back) unless busy
		local b = behindActor()
		if b and validTarget(b) and st.target ~= b then
			st.target = b
			st.lostSince = 0
			st.repickAt = now + 1
			if s ~= "HUNT" then
				Nozzle.setState("HUNT")
			end
		end
		if st.state == "HUNT" then
			stepHunt(dt)
		elseif st.state == "PATROL" then
			stepPatrol(dt)
		elseif st.state == "PROWL" then
			stepProwl(dt)
		end
		applySteer(dt)
	end
	if st.state ~= "HOP" then
		safetyCheck()
	end
	write()
end

-- tests and debugging only
function Nozzle.debugState(): any
	return st
end

return Nozzle
