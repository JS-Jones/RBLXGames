--!strict
--[[
	Game/Boss: K.O. Nozzle's brain (GDD §5.1-§5.2, contract v2 §5.1-§5.2, advisor #2 items 1, 5, 6). ONE invisible
	anchored Part (Den.BossRoot) moved kinematically on the floor plane; its CFrame IS the pivot. No Humanoid, no
	physics. Clients draw the mesh from the Pivot/PivotT attributes (20 Hz) at serverNow - ViewDelay.

	States: IDLE (nobody to fight: centre, shadow-box) · ROAM · TELL · ACTIVE (Suction pull) · RECOVER · GASSED · KO · FLEX
	The pivot never translates in TELL / ACTIVE / RECOVER / GASSED (yaw only while a tell tracks).

	Boss.reset()   Boss.step(dt)   Boss.pivot(): CFrame   Boss.state(): string   Boss.target(): Actor?
	Boss.setPivot(cf)   Boss.setState(s)   Boss.turnToward(p, degPerSec, dt)   Boss.knockOut()   Boss.flex()
	Boss.begin(name, target?)        starts a tell now (tests use it)
	Boss.boxesAt(t): { Box }          the rewound hit boxes at server time t (pivot interpolated, FK cached per 1/60 s)
	Boss.flagsAt(t): { gassed, suction, glovesOn, state, attack }
	Boss.info(): table (tests)
	Root attributes: BossState, StateAt, Attack, TellEndsAt, ImpactAt, TellLen, TellCF, Target, Combo, ShockAt, ShockCF,
	Pivot, PivotT (Attack/TellEndsAt/ImpactAt/TellCF are written BEFORE BossState; SetAttribute only on change)
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Rules = require(ReplicatedStorage.Shared.Rules)
local BossRig = require(ReplicatedStorage.Shared.BossRig)
local Ctx = require(script.Parent.Ctx)
local Attacks = require(script.Attacks)

local Boss = {}
Boss.Attacks = Attacks

type Sample = { t: number, pivot: CFrame, state: string, attack: string, stateAt: number, tellLen: number }

local B = Config.Boss
local pivot = CFrame.new()
local state = "IDLE"
local stateAt = 0
local attack = ""
local target: any = nil
local lastSwitch = -1e9
local aggroAcc = 0
local combo = 0
local last1, last2 = "", ""
local hist: { Sample } = {}
local pivotAcc = 1
local fk: { [number]: { BossRig.Box } } = {}
local stillSince = 0

local function root(): BasePart?
	return Ctx.root
end

local function setStateRaw(s: string)
	local now = Ctx.now()
	state = s
	stateAt = now
	local r = root()
	Ctx.attr(r, "StateAt", now)
	Ctx.attr(r, "BossState", s)
end

function Boss.pivot(): CFrame
	return pivot
end
function Boss.state(): string
	return state
end
function Boss.target(): any
	return target
end
function Boss.combo(): number
	return combo
end

local function clampToRing(p: Vector3): Vector3
	local r = Ctx.ring
	return Vector3.new(math.clamp(p.X, r.min.X, r.max.X), Ctx.floorY, math.clamp(p.Z, r.min.Z, r.max.Z))
end

function Boss.setPivot(cf: CFrame)
	local p = clampToRing(cf.Position)
	local look = Rules.flat(cf.LookVector)
	if look.Magnitude < 1e-3 or p ~= p then
		look = Vector3.new(1, 0, 0)
	end
	pivot = CFrame.lookAt(p, p + look.Unit)
	local r = root()
	if r then
		r.CFrame = pivot
	end
end

function Boss.setState(s: string)
	setStateRaw(s)
end

function Boss.turnToward(p: Vector3, degPerSec: number, dt: number)
	Boss.setPivot(Rules.yawToward(pivot, p, degPerSec * dt))
end

-- rewind buffer ---------------------------------------------------------------------------------------------
local function record()
	local now = Ctx.now()
	local s: Sample = { t = now, pivot = pivot, state = state, attack = attack, stateAt = stateAt, tellLen = (root() and root():GetAttribute("TellLen") or 1) :: number }
	local n = #hist
	if n > 0 and hist[n].t == now then
		hist[n] = s
	else
		table.insert(hist, s)
	end
	while #hist > 2 and hist[1].t < now - B.HistoryTime do
		table.remove(hist, 1)
	end
end
Boss.record = record

local function sampleAt(t: number): (Sample, CFrame)
	local n = #hist
	if n == 0 then
		local s: Sample = { t = t, pivot = pivot, state = state, attack = attack, stateAt = stateAt, tellLen = 1 }
		return s, pivot
	end
	if t >= hist[n].t then
		return hist[n], hist[n].pivot
	end
	for i = n - 1, 1, -1 do
		local s0, s1 = hist[i], hist[i + 1]
		if s0.t <= t then
			local span = s1.t - s0.t
			local k = if span > 1e-6 then (t - s0.t) / span else 1
			return s0, s0.pivot:Lerp(s1.pivot, k)
		end
	end
	return hist[1], hist[1].pivot
end

function Boss.flagsAt(t: number): { [string]: any }
	local s = sampleAt(t)
	return {
		state = s.state,
		attack = s.attack,
		gassed = s.state == "GASSED",
		suction = s.attack == "Suction" and (s.state == "TELL" or s.state == "ACTIVE"),
		glovesOn = BossRig.glovesOn(s.state, s.attack),
	}
end

function Boss.boxesAt(t: number): { BossRig.Box }
	local key = math.floor(t * 60)
	local c = fk[key]
	if c then
		return c
	end
	local s, pv = sampleAt(t)
	local pose = BossRig.pose(s.state, s.attack, t - s.stateAt, s.tellLen)
	local boxes = BossRig.hitboxes(pv, BossRig.solve(pose), BossRig.glovesOn(s.state, s.attack))
	fk[key] = boxes
	return boxes
end

local function pruneFk()
	local minKey = math.floor((Ctx.now() - B.HistoryTime - 0.2) * 60)
	for k in fk do
		if k < minKey then
			fk[k] = nil
		end
	end
end

-- aggro (the twist) -----------------------------------------------------------------------------------------
local function eligible(a: any, now: number): boolean
	if not a.inFight or not Ctx.S.Actors.isUp(a) or a.afk then
		return false
	end
	if a.ragdollUntil > now or a.protectedUntil > now then
		return false
	end
	if a.rookieUntil > now and now < a.rookieFrom + Config.Grace.startDelay then
		return false -- the rookie window: he starts on a new fighter ~5 s in (GDD rev 5)
	end
	local p = Ctx.S.Actors.pos(a)
	return p ~= nil and Ctx.inCorner(p) <= 0
end
Boss.eligible = eligible

local function loudness(a: any, now: number): number
	local sum = 0
	local keep = {}
	for _, e in a.loud do
		if e.t >= now - B.AggroWindow then
			sum += e.d
			table.insert(keep, e)
		end
	end
	a.loud = keep
	return sum
end

local function updateAggro(now: number)
	local cands = {}
	local byId = {}
	for _, a in Ctx.S.Actors.fighters() do
		if eligible(a, now) then
			local p = Ctx.S.Actors.pos(a) :: Vector3
			table.insert(cands, { id = a.h.id, loud = loudness(a, now), dist = Rules.flat(p - pivot.Position).Magnitude })
			byId[a.h.id] = a
		end
	end
	local cur = if target then target.h.id else nil
	local id = Rules.aggro(cands, cur, lastSwitch, now)
	local nt = if id then byId[id] else nil
	if nt ~= target then
		if nt then
			lastSwitch = now
		end
		target = nt
		Ctx.attr(root(), "Target", if nt then nt.h.id else 0)
		if nt then
			Ctx.emit(nt.h, "target", { id = nt.h.id })
		end
	end
end

-- movement ----------------------------------------------------------------------------------------------------
local function moveToward(goal: Vector3, dt: number, stopAt: number)
	local before = pivot.Position
	Boss.turnToward(goal, B.Turn, dt)
	local d = Rules.flat(goal - pivot.Position)
	if d.Magnitude > stopAt and Rules.offAngle(pivot, goal) < 60 then
		local step = math.min(B.Crawl * dt, d.Magnitude - stopAt)
		Boss.setPivot(pivot + Rules.flat(pivot.LookVector).Unit * step)
	end
	if (pivot.Position - before).Magnitude > 0.05 then
		stillSince = Ctx.now()
	end
end

local function begin(name: string, t: any)
	Attacks.begin(name, t)
	attack = name
	last2, last1 = last1, name
	setStateRaw("TELL")
end

function Boss.begin(name: string, t: any?)
	begin(name, t or target)
end

local function nearCount(): number
	local n = 0
	for _, a in Ctx.S.Actors.fighters() do
		local p = Ctx.S.Actors.pos(a)
		if p and Ctx.S.Actors.isUp(a) and Rules.flat(p - pivot.Position).Magnitude <= Config.Pick.CrowdRange then
			n += 1
		end
	end
	return n
end

local function roam(dt: number, now: number)
	if not target then
		setStateRaw("IDLE")
		return
	end
	local p = Ctx.S.Actors.pos(target) :: Vector3
	local F = Rules.frontPoint(pivot)
	local dist = Rules.flat(p - F).Magnitude
	local wedge = Rules.area("Haymaker", pivot)
	local pick = Rules.pickAttack({
		dist = dist,
		off = Rules.offAngle(pivot, p),
		inWedge = Rules.inArea(wedge, p),
		nearCount = nearCount(),
		roamed = now - stateAt,
		last1 = last1,
		last2 = last2,
		oneShotOk = now + Attacks.tellLen("Haymaker", target) >= Attacks.lastOneShot() + B.OneShotGap
			and now + Attacks.tellLen("Slam", target) >= Attacks.lastOneShot() + B.OneShotGap,
	})
	if pick then
		begin(pick, target)
		return
	end
	moveToward(p, dt, Config.Pick.HaymakerRange - 6 + -B.FrontZ)
end

function Boss.step(dt: number)
	local now = Ctx.now()
	aggroAcc += dt
	if state ~= "KO" and state ~= "FLEX" and aggroAcc >= B.AggroEvery then
		aggroAcc = 0
		updateAggro(now)
	end
	if state == "IDLE" then
		if target then
			setStateRaw("ROAM")
		else
			local c = (Ctx.ring.min + Ctx.ring.max) / 2
			moveToward(Vector3.new(c.X, Ctx.floorY, c.Z), dt, B.IdleRadius)
		end
	elseif state == "ROAM" then
		roam(dt, now)
	elseif state == "TELL" then
		Attacks.track(dt)
		local c = Attacks.cur()
		if c and now >= c.impactAt then
			Attacks.impact()
			if c.name == "Suction" then
				setStateRaw("ACTIVE")
			else
				setStateRaw("RECOVER")
			end
		elseif not c then
			setStateRaw("ROAM")
		end
	elseif state == "ACTIVE" then
		Attacks.suctionStep(dt)
		if Attacks.suctionDone() then
			Attacks.finishSuction()
			for _, a in Ctx.S.Actors.all() do
				if a.pullUntil > now then
					Ctx.S.Ragdoll.cancelPull(a)
				end
			end
			setStateRaw("RECOVER")
		end
	elseif state == "RECOVER" then
		if now - stateAt >= B.Recover then
			combo += 1
			Ctx.attr(root(), "Combo", combo)
			Attacks.clearCur()
			if combo >= B.Combo then
				combo = 0
				attack = ""
				Ctx.attr(root(), "Attack", "")
				setStateRaw("GASSED")
				Ctx.emitAll("gassed", {})
			else
				setStateRaw("ROAM")
			end
		end
	elseif state == "GASSED" then
		if now - stateAt >= B.Gassed then
			setStateRaw("ROAM")
		end
	elseif state == "FLEX" then
		if now - stateAt >= B.FlexTime then
			setStateRaw("ROAM")
		end
	end
	Attacks.shockStep()
	record()
	pruneFk()
	pivotAcc += dt
	if pivotAcc >= B.PivotEvery then
		pivotAcc = 0
		local r = root()
		if r then
			r:SetAttribute("PivotT", now)
			r:SetAttribute("Pivot", pivot)
		end
	end
end

local function writePivot()
	local r = root()
	if r then
		r:SetAttribute("PivotT", Ctx.now())
		r:SetAttribute("Pivot", pivot)
	end
end

function Boss.knockOut()
	Attacks.cancelAll()
	Ctx.S.KOs.releaseAll()
	attack = ""
	setStateRaw("KO")
	record()
	writePivot()
end

function Boss.flex()
	Attacks.cancelAll()
	attack = ""
	setStateRaw("FLEX")
	record()
	writePivot()
end

function Boss.reset()
	Attacks.reset()
	target = nil
	lastSwitch = -1e9
	aggroAcc = 1
	combo = 0
	last1, last2 = "", ""
	attack = ""
	table.clear(hist)
	table.clear(fk)
	Boss.setPivot(Ctx.bossStart)
	local r = root()
	Ctx.attr(r, "Attack", "")
	Ctx.attr(r, "Target", 0)
	Ctx.attr(r, "Combo", 0)
	Ctx.attr(r, "ShockAt", 0)
	setStateRaw("FLEX")
	record()
	writePivot()
	stillSince = Ctx.now()
end

function Boss.info(): { [string]: any }
	local c = Attacks.cur()
	return {
		state = state,
		attack = attack,
		pivot = pivot,
		pos = pivot.Position,
		target = if target then target.h.id else nil,
		combo = combo,
		impactAt = if c then c.impactAt else nil,
		tell = if c then c.tell else nil,
		stateAt = stateAt,
		still = Ctx.now() - stillSince,
	}
end

return Boss
