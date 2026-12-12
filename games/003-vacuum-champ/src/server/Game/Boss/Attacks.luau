--!strict
--[[
	Game/Boss/Attacks: tells, impacts, the Suction pull + BAGGED and the Canvas Slam shockwave (GDD §5.2-§5.3,
	contract v2 §5.5, advisor #2 items 4, 5, 7). Every area is Rules.area(attack, TellCF): THE decal = THE hitbox.

	Attacks.begin(name, target?)   writes Attack, TellEndsAt, ImpactAt, TellCF (then the brain writes BossState = TELL)
	Attacks.impact()               judged AT ImpactAt (interpolated history): inside at impact AND at impact - 0.1
	Attacks.track(dt)              Haymaker: yaw follows the target <= 60 deg/s until the lock, TellCF follows
	Attacks.suctionStep(dt)        pulls everyone inside the trapezoid toward the floor head; <= 5 studs = BAGGED
	Attacks.shockStep()            the ring: judged at Tr + 0.2, hit only if grounded in EVERY sample over [Tr-0.1, Tr+0.2]
	Attacks.cancelAll()            a boss KO / fight end clears tells, pulls and the ring
	Attacks.cur(): { name, tell, tellCF, impactAt, trackUntil, suctionUntil, ... }
	Attacks.lastOneShot(): number  ImpactAt of the last one-shot (fairness 4)
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(ReplicatedStorage.Lib.Kit.Server)
local Config = require(ReplicatedStorage.Shared.Config)
local Rules = require(ReplicatedStorage.Shared.Rules)
local Ctx = require(script.Parent.Parent.Ctx)

local Attacks = {}

type Cur = {
	name: string,
	tell: number,
	tellCF: CFrame,
	impactAt: number,
	trackUntil: number,
	target: any,
	watch: { [any]: boolean },
	suctionUntil: number,
	locked: boolean,
}

local cur: Cur? = nil
local lastOneShotAt = -1e9
local shock: { at: number, center: Vector3, judged: { [any]: boolean }, endAt: number }? = nil

function Attacks.cur(): Cur?
	return cur
end

function Attacks.lastOneShot(): number
	return lastOneShotAt
end

function Attacks.shock(): any
	return shock
end

local function root(): BasePart?
	return Ctx.root
end

local function clearLine(from: Vector3, to: Vector3): boolean
	local d = to - from
	if d.Magnitude < 0.1 then
		return true
	end
	return workspace:Raycast(from, d, Ctx.solidParams()) == nil
end
Attacks.clearLine = clearLine

local function tellLen(name: string, target: any): number
	local base = (Config.Attacks :: any)[name].tell
	if target and Ctx.S.Actors.isRookie(target, Ctx.now()) then
		return base * Config.Grace.tellMult
	end
	return base
end
Attacks.tellLen = tellLen

function Attacks.begin(name: string, target: any)
	local now = Ctx.now()
	local tell = tellLen(name, target)
	local pivot = Ctx.S.Boss.pivot()
	local spec = (Config.Attacks :: any)[name]
	local c: Cur = {
		name = name,
		tell = tell,
		tellCF = pivot,
		impactAt = now + tell,
		trackUntil = if spec.track then now + spec.track * (tell / spec.tell) else now,
		target = target,
		watch = {},
		suctionUntil = 0,
		locked = false,
	}
	cur = c
	-- who has a one-shot aimed at them (fairness stats): anyone inside the area at the start (Haymaker: also at the lock)
	if spec.oneShot or name == "Suction" then
		local area = Rules.area(name, pivot)
		for _, a in Ctx.S.Actors.fighters() do
			local p = Ctx.S.Actors.pos(a)
			if Ctx.S.Actors.canBeHit(a, now) and p and Rules.inArea(area, p) then
				c.watch[a] = true
			end
		end
	end
	local r = root()
	-- the order matters (adv. 7): Attack, TellEndsAt, ImpactAt, TellCF BEFORE BossState
	Ctx.attr(r, "Attack", name)
	Ctx.attr(r, "TellEndsAt", c.impactAt)
	Ctx.attr(r, "ImpactAt", c.impactAt)
	Ctx.attr(r, "TellLen", tell)
	Ctx.attr(r, "TellCF", pivot)
end

function Attacks.track(_dt: number)
	local c = cur
	if not c or c.name ~= "Haymaker" then
		return
	end
	local now = Ctx.now()
	if now >= c.trackUntil then
		if not c.locked then
			c.locked = true
			local area = Rules.area(c.name, c.tellCF)
			for _, a in Ctx.S.Actors.fighters() do
				local p = Ctx.S.Actors.pos(a)
				if Ctx.S.Actors.canBeHit(a, now) and p and Rules.inArea(area, p) then
					c.watch[a] = true
				end
			end
		end
		return
	end
	local t = c.target
	local p = t and Ctx.S.Actors.isUp(t) and Ctx.S.Actors.pos(t)
	if p then
		Ctx.S.Boss.turnToward(p, Config.Boss.TrackTurn, _dt)
		c.tellCF = Ctx.S.Boss.pivot()
		Ctx.attr(root(), "TellCF", c.tellCF)
	end
end

local function insideAt(a: any, area: Rules.Area, t: number): boolean
	local p0 = Ctx.S.Actors.posAt(a, t)
	local p1 = Ctx.S.Actors.posAt(a, t - Config.Fair.Grace)
	return p0 ~= nil and p1 ~= nil and Rules.inArea(area, p0) and Rules.inArea(area, p1)
end

function Attacks.impact(): { hit: { any }, ragdoll: { any }, bagged: { any } }
	local out = { hit = {}, ragdoll = {}, bagged = {} }
	local c = cur
	if not c then
		return out
	end
	local t = c.impactAt
	local spec = (Config.Attacks :: any)[c.name]
	if c.name == "Suction" then
		c.suctionUntil = t + spec.pull
		return out
	end
	local area = Rules.area(c.name, c.tellCF)
	local from = area.cf.Position + Vector3.new(0, 4, 0)
	for _, a in Ctx.S.Actors.fighters() do
		if Ctx.S.Actors.canBeHit(a, t) and insideAt(a, area, t) then
			local p = Ctx.S.Actors.posAt(a, t) :: Vector3
			if clearLine(from, Vector3.new(p.X, Ctx.floorY + 2.5, p.Z)) then
				local res = Ctx.S.KOs.ko(a, if c.name == "Slam" then "slam" else "punch")
				if res == "ko" then
					table.insert(out.hit, a)
				elseif res == "bonked" then
					table.insert(out.ragdoll, a)
				end
			end
		end
	end
	if spec.oneShot then
		lastOneShotAt = t
		local st = Ctx.stats.oneShot[c.name] or { seen = 0, esc = 0 }
		Ctx.stats.oneShot[c.name] = st
		for a in c.watch do
			a.oneShotsSeen += 1
			st.seen += 1
			if not table.find(out.hit, a) and not table.find(out.ragdoll, a) then
				a.oneShotsEscaped += 1
				st.esc += 1
			end
		end
	end
	if c.name == "Slam" then
		local R = spec.ring
		shock = { at = t, center = area.cf.Position, judged = {}, endAt = t + (R.r1 - R.r0) / R.speed + Config.Fair.ShockAfter + 0.3 }
		Ctx.attr(root(), "ShockAt", t)
		Ctx.attr(root(), "ShockCF", area.cf)
	end
	return out
end

function Attacks.suctionStep(_dt: number): { any }
	local bagged = {}
	local c = cur
	if not c or c.name ~= "Suction" or c.suctionUntil <= 0 then
		return bagged
	end
	local now = Ctx.now()
	local spec = Config.Attacks.Suction
	local area = Rules.area("Suction", c.tellCF)
	local fh = Rules.floorHead(c.tellCF)
	local fhFlat = Vector3.new(fh.X, Ctx.floorY, fh.Z)
	for _, a in Ctx.S.Actors.fighters() do
		local p = Ctx.S.Actors.pos(a)
		if p and Ctx.S.Actors.isUp(a) then
			local pulled = a.pullUntil > now
			local hittable = Ctx.S.Actors.canBeHit(a, now)
			local inside = Rules.inArea(area, p)
			if hittable and (inside or pulled) and Rules.flat(p - fhFlat).Magnitude <= spec.bagDist then
				if Ctx.S.KOs.ko(a, "bagged") == "ko" then
					table.insert(bagged, a)
				end
			elseif hittable and inside and clearLine(fh + Vector3.new(0, 1.5, 0), Vector3.new(p.X, Ctx.floorY + 2.5, p.Z)) then
				if not pulled or a.pullTo ~= fhFlat then
					Ctx.S.Ragdoll.pull(a, fhFlat, spec.pullSpeed, c.suctionUntil - now)
				end
			elseif pulled and not inside then
				Ctx.S.Ragdoll.cancelPull(a)
			end
		end
	end
	return bagged
end

-- the fairness stats for a finished Suction: aimed = inside the cone at the start; escaped = not bagged
function Attacks.finishSuction()
	local c = cur
	if not c or c.name ~= "Suction" or c.locked then
		return
	end
	c.locked = true
	local st = Ctx.stats.oneShot.Suction or { seen = 0, esc = 0 }
	Ctx.stats.oneShot.Suction = st
	for a in c.watch do
		a.oneShotsSeen += 1
		st.seen += 1
		if not a.bagged and a.koUntil == 0 then
			a.oneShotsEscaped += 1
			st.esc += 1
		end
	end
end

function Attacks.suctionDone(): boolean
	local c = cur
	return c == nil or c.name ~= "Suction" or (c.suctionUntil > 0 and Ctx.now() >= c.suctionUntil)
end

function Attacks.shockStep()
	local s = shock
	if not s then
		return
	end
	local now = Ctx.now()
	local R = Config.Attacks.Slam.ring
	local F = Config.Fair
	for _, a in Ctx.S.Actors.fighters() do
		if not s.judged[a] then
			local p = Ctx.S.Actors.pos(a)
			local Tr = p and Rules.ringCross(s.at, Rules.flat(p - s.center).Magnitude)
			if Tr and now >= Tr + F.ShockAfter then
				local pt = Ctx.S.Actors.posAt(a, Tr)
				local d = if pt then Rules.flat(pt - s.center).Magnitude else -1
				if math.abs(d - Rules.ringRadius(s.at, Tr)) <= R.thick then
					s.judged[a] = true
					if Ctx.S.Actors.canBeHit(a, Tr) and Ctx.S.Actors.groundedOver(a, Tr - F.ShockBefore, Tr + F.ShockAfter) then
						local away = Rules.flat((pt :: Vector3) - s.center)
						local dir = if away.Magnitude > 0.1 then away.Unit else Vector3.new(1, 0, 0)
						Ctx.S.Ragdoll.bonk(a, Config.Attacks.Slam.ragdoll, dir * Config.Attacks.Slam.knock + Vector3.new(0, 10, 0))
						a.ragdolls += 1
						Ctx.emit(a.h, "ragdolled", { cause = "shockwave" })
					else
						Ctx.emit(a.h, "jumped", {})
						pcall(Kit.count, a.h, "jumps", 1)
					end
				end
			end
		end
	end
	if now > s.endAt then
		shock = nil
	end
end

function Attacks.clearCur()
	cur = nil
end

function Attacks.cancelAll()
	cur = nil
	shock = nil
	for _, a in Ctx.S.Actors.all() do
		if a.pullUntil > 0 then
			Ctx.S.Ragdoll.cancelPull(a)
		end
	end
	local r = root()
	Ctx.attr(r, "Attack", "")
	Ctx.attr(r, "ShockAt", 0)
end

function Attacks.reset()
	cur = nil
	shock = nil
	lastOneShotAt = -1e9
end

return Attacks
