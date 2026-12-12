--!strict
--[[
	Game/Bots: headless bot players for fakes (contract v2 §10, advisor #1 item 12, advisor #2 items 5-7).
	Virtual movers at WalkSpeed on the open den floor; they shoot through the REAL `Shot` remote path (t = the tick's
	Clock) and dodge with a reaction delay measured from the tell's StateAt.

	Bots.set(h, policy)   policies:
		"still"    stands where placed, fires
		"fair"     reacts 0.35 s after a tell starts, takes the shortest way out of the area, jumps every ring
		"fairLag"  "fair" seeing the boss 0.1 s late with 0.1 s of position lag (reacts 0.55 s, jumps 0.2 s late)
		"kiter"    holds 45-60 studs from him and strafes; dodges areas like "fair" but never jumps the ring
		"shooter"  reaction 0.35-0.7 s (seeded), ~60 % uptime, 20 % weak-spot shots, focuses GASSED
		"novice"   shooter + 25 % wrong-way dodges, never jumps
	Bots.step(dt)   Bots.moveVirtual(a, delta)   Bots.reset(seed?)   Bots.policy(h)
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(ReplicatedStorage.Lib.Kit.Server)
local Config = require(ReplicatedStorage.Shared.Config)
local Rules = require(ReplicatedStorage.Shared.Rules)
local Ctx = require(script.Parent.Ctx)

local Bots = {}

type Bot = {
	policy: string,
	react: number,
	jumpLead: number,
	wrongFor: number,
	wrong: boolean,
	fireAcc: number,
	pauseUntil: number,
	strafe: number,
	strafeUntil: number,
	range: number,
	jumpedFor: number,
}
local bots: { [number]: Bot } = {}
local rng = Random.new(11)

function Bots.reset(seed: number?)
	table.clear(bots)
	rng = Random.new(seed or 11)
end

function Bots.set(h: any, policy: string)
	local react = 0.35
	local lead = 0.15
	if policy == "fairLag" then
		react = 0.55
		lead = -0.05
	elseif policy == "shooter" or policy == "novice" then
		react = rng:NextNumber(0.35, 0.7)
		lead = rng:NextNumber(0.05, 0.2)
	end
	bots[h.id] = {
		policy = policy,
		react = react,
		jumpLead = lead,
		wrongFor = -1,
		wrong = false,
		fireAcc = 0,
		pauseUntil = 0,
		strafe = if rng:NextNumber() < 0.5 then 1 else -1,
		strafeUntil = 0,
		range = if policy == "kiter" then rng:NextNumber(46, 58) else rng:NextNumber(26, 34),
		jumpedFor = -1,
	}
	local a = Ctx.S.Actors.get(h)
	if a then
		a.policy = policy
	end
end

function Bots.policy(h: any): string?
	local b = bots[h.id]
	return b and b.policy
end

local function clampDen(p: Vector3): Vector3
	local d = Ctx.denBox
	return Vector3.new(math.clamp(p.X, d.min.X, d.max.X), Ctx.floorY, math.clamp(p.Z, d.min.Z, d.max.Z))
end

function Bots.moveVirtual(a: any, delta: Vector3)
	local p = a.virtual
	if not p then
		return
	end
	local d = Vector3.new(delta.X, 0, delta.Z)
	if d.Magnitude < 1e-4 then
		return
	end
	local from = Vector3.new(p.X, Ctx.floorY + 2.5, p.Z)
	local hit = workspace:Raycast(from, d.Unit * (d.Magnitude + 1), Ctx.solidParams())
	local step = d
	if hit then
		step = d.Unit * math.max(0, math.min(d.Magnitude, (hit.Position - from).Magnitude - 1))
	end
	a.virtual = clampDen(p + step)
	if step.Magnitude > 1e-3 then
		a.look = step.Unit
	end
end

local function walk(a: any, dir: Vector3, dt: number)
	if dir.Magnitude < 1e-3 then
		return
	end
	Bots.moveVirtual(a, dir.Unit * Config.WalkSpeed * dt)
end

local function goTo(a: any, goal: Vector3, dt: number)
	local d = Rules.flat(goal - (a.virtual :: Vector3))
	if d.Magnitude < 0.5 then
		return
	end
	Bots.moveVirtual(a, d.Unit * math.min(Config.WalkSpeed * dt, d.Magnitude))
end

-- the shortest way out of an area (24 directions, 1-stud steps)
local function escapeDir(area: Rules.Area, p: Vector3): Vector3
	local best, bestD = Vector3.zero, math.huge
	for i = 0, 23 do
		local ang = i * math.pi / 12
		local dir = Vector3.new(math.cos(ang), 0, math.sin(ang))
		for s = 1, 50 do
			local q = p + dir * s
			if not Rules.inArea(area, q) then
				if s < bestD then
					best, bestD = dir, s
				end
				break
			end
		end
	end
	return best
end

local function root(): BasePart?
	return Ctx.root
end

-- returns true while the bot is busy dodging
local function dodge(a: any, b: Bot, dt: number, now: number): boolean
	local r = root()
	if not r or b.policy == "still" then
		return false
	end
	local st = r:GetAttribute("BossState")
	local atk = r:GetAttribute("Attack")
	local at = r:GetAttribute("StateAt") :: number?
	local tellCF = r:GetAttribute("TellCF") :: CFrame?
	if type(atk) ~= "string" or atk == "" or not tellCF or not at then
		return false
	end
	local active = (st == "TELL") or (st == "ACTIVE" and atk == "Suction")
	if not active then
		return false
	end
	local started = if st == "TELL" then at else at - 0 -- ACTIVE: already reacting
	if st == "TELL" and now - started < b.react then
		return false
	end
	local area = Rules.area(atk, tellCF)
	local p = a.virtual :: Vector3
	if not Rules.inArea(area, p) and not (a.pullUntil > now) then
		return false
	end
	if b.wrongFor ~= at then
		b.wrongFor = at
		b.wrong = b.policy == "novice" and rng:NextNumber() < 0.25
	end
	local dir = escapeDir(area, p)
	if a.pullUntil > now then
		local away = Rules.flat(p - a.pullTo)
		dir = if dir.Magnitude > 0 then dir else (if away.Magnitude > 0.1 then away.Unit else Vector3.new(1, 0, 0))
	end
	if b.wrong then
		dir = -dir
	end
	walk(a, dir, dt)
	return true
end

-- a telegraph is live and its area is near this bot: hold still (outside it) until the impact
local function tellLive(a: any, _now: number): boolean
	local r = root()
	if not r then
		return false
	end
	local st = r:GetAttribute("BossState")
	local atk = r:GetAttribute("Attack")
	local tellCF = r:GetAttribute("TellCF") :: CFrame?
	if not (st == "TELL" or (st == "ACTIVE" and atk == "Suction")) or type(atk) ~= "string" or atk == "" or not tellCF then
		return false
	end
	local area = Rules.area(atk, tellCF)
	local p = a.virtual :: Vector3
	for _, d in { Vector3.new(4, 0, 0), Vector3.new(-4, 0, 0), Vector3.new(0, 0, 4), Vector3.new(0, 0, -4) } do
		if Rules.inArea(area, p + d) then
			return true
		end
	end
	return false
end

local function jumpRing(a: any, b: Bot, now: number)
	if b.policy == "novice" or b.policy == "still" or b.policy == "kiter" then
		return -- a kiter plays range, not timing: the anti-kite Slam is what it tests
	end
	local s = Ctx.S.Attacks.shock()
	if not s then
		return
	end
	if b.jumpedFor == s.at then
		return
	end
	local p = a.virtual :: Vector3
	local Tr = Rules.ringCross(s.at, Rules.flat(p - s.center).Magnitude)
	if Tr and now >= Tr - b.jumpLead - 0.3 then
		b.jumpedFor = s.at
		a.jumpFrom = math.max(now, Tr - b.jumpLead)
		a.jumpUntil = a.jumpFrom + 0.6
	end
end

local function aimBox(a: any, b: Bot): string
	local st = Ctx.S.Boss.state()
	local behind = Rules.offAngle(Ctx.S.Boss.pivot(), a.virtual :: Vector3) > 100
	if b.policy == "shooter" or b.policy == "novice" then
		local weak = rng:NextNumber() < (if st == "GASSED" then 0.6 else 0.2)
		if weak then
			return if behind then "Vent" else "Tooth"
		end
	end
	return "Torso"
end

local function fire(a: any, b: Bot, dt: number, now: number)
	local p = a.virtual :: Vector3
	if Ctx.inCorner(p) > 0 or not Kit.Rounds.isPlaying() then
		b.fireAcc = 0
		return
	end
	if (b.policy == "shooter" or b.policy == "novice") and now < b.pauseUntil then
		return
	end
	if (b.policy == "shooter" or b.policy == "novice") and rng:NextNumber() < dt * 0.25 then
		b.pauseUntil = now + rng:NextNumber(1, 3) -- ~60 % uptime
	end
	local tier = Ctx.S.Guns.effective(a)
	local g = Rules.gun(tier)
	b.fireAcc = math.min(b.fireAcc + g.rate * dt, 3)
	while b.fireAcc >= 1 do
		b.fireAcc -= 1
		local s = Ctx.S.Shots.validShot(a, aimBox(a, b), now)
		if s then
			Kit.Test.remote(a.h, "Shot", s.tier, s.t, s.origin, s.dir, s.box, s.pos, s.pellets)
		end
	end
end

local function position(a: any, b: Bot, dt: number, now: number)
	if b.policy == "still" then
		return
	end
	local p = a.virtual :: Vector3
	local bp = Ctx.S.Boss.pivot().Position
	local rel = Rules.flat(p - bp)
	if now >= b.strafeUntil then
		b.strafeUntil = now + rng:NextNumber(2, 5)
		if rng:NextNumber() < 0.4 then
			b.strafe = -b.strafe
		end
	end
	local dist = rel.Magnitude
	local radial = if dist > 0.1 then rel.Unit else Vector3.new(1, 0, 0)
	local tangent = Vector3.new(-radial.Z, 0, radial.X) * b.strafe
	local want = Vector3.zero
	if dist < b.range - 3 then
		want += radial
	elseif dist > b.range + 3 then
		want -= radial
	end
	if b.policy == "kiter" then
		want += tangent * 0.8
	elseif Ctx.S.Boss.state() == "GASSED" or b.policy == "shooter" then
		want += tangent * 0.3
	end
	if Ctx.inCorner(p) > 0 then
		want = Rules.flat(bp - p).Unit
	end
	local goal = clampDen(p + want * 4)
	if want.Magnitude > 0.1 then
		goTo(a, goal, dt)
	end
end

function Bots.step(dt: number)
	local now = Ctx.now()
	for _, a in Ctx.S.Actors.fighters() do
		local b = bots[a.h.id]
		if b and a.h.fake and a.virtual and Ctx.S.Actors.isUp(a) and a.ragdollUntil <= now then
			jumpRing(a, b, now)
			local busy = dodge(a, b, dt, now)
			if not busy and not (b.policy ~= "novice" and tellLive(a, now)) then
				position(a, b, dt, now) -- a dodger doesn't walk back into a live area
			end
			if not busy or b.policy == "still" then
				fire(a, b, dt, now)
			end
		end
	end
end

return Bots
