--!strict
--[[
	Game/Shots: server-authoritative, cheap hit registration (contract v2 §5.4, advisor #2 items 1-3, 7).
	Clients send only HITS: Shot(tier, t, origin, dir, box, pos, pellets), t = the time they RENDER the boss at
	(serverNow - ViewDelay), origin = their Head. Refusals are silent and counted in Ctx.stats.refused[reason].

	Shots.handle(h, tier, t, origin, dir, box, pos, pellets): (ok, reason | dmg)
		reasons: "phase" "ko" "actor" "down" "corner" "tier" "rate" "spin" "time" "origin" "range" "angle" "box" "los" "cap"
	Shots.fireState(h, on)         FireState remote: Firing attribute, Flurry spin-up clock, ends spawn protection
	Shots.validShot(a, boxName, t?): { tier, t, origin, dir, box, pos, pellets }   a valid shot from a's position (tests, bots)
	Shots.reset()
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(ReplicatedStorage.Lib.Kit.Server)
local Config = require(ReplicatedStorage.Shared.Config)
local Rules = require(ReplicatedStorage.Shared.Rules)
local BossRig = require(ReplicatedStorage.Shared.BossRig)
local Ctx = require(script.Parent.Ctx)

local Shots = {}

local S = Config.Shots

local function refuse(r: string): (boolean, any)
	return false, Ctx.refuse(r)
end

local function effective(a: any): (number, boolean)
	return Ctx.S.Guns.effective(a)
end

local function bucket(a: any, g: Rules.Gun, now: number): boolean
	local cap = math.max(2, g.rate * 0.5)
	local rate = g.rate * S.RateSlack
	a.tokens = math.min(cap, a.tokens + (now - a.tokensAt) * rate)
	a.tokensAt = now
	if a.tokens < 1 then
		return false
	end
	a.tokens -= 1
	return true
end

local function capOk(a: any, g: Rules.Gun, golden: boolean, now: number, dmg: number): number
	local sum = 0
	local keep = {}
	for _, e in a.capWin do
		if e.t > now - 1 then
			sum += e.d
			table.insert(keep, e)
		end
	end
	a.capWin = keep
	local allowed = math.max(0, Rules.dpsCap(g, golden) - sum)
	local d = math.min(dmg, allowed)
	if d > 0 then
		table.insert(a.capWin, { t = now, d = d })
	end
	return d
end

function Shots.fireState(h: any, on: boolean): string
	local a = Ctx.S.Actors.get(h)
	if not a then
		return "actor"
	end
	local now = Ctx.now()
	if on and not a.firing then
		a.fireOnAt = now
	end
	a.firing = on and Ctx.S.Actors.isUp(a)
	Kit.Handles.setAttr(h, "Firing", a.firing)
	if on then
		a.lastActive = now
	end
	return "ok"
end

function Shots.handle(h: any, tier: number, t: number, origin: Vector3, dir: Vector3, boxName: string, pos: Vector3, pellets: number): (boolean, any)
	local now = Ctx.now()
	-- 1. the fight and the shooter
	if not Kit.Rounds.isPlaying() then
		return refuse("phase")
	end
	if Ctx.S.Fight.isOver() then
		return refuse("ko")
	end
	local a = Ctx.S.Actors.get(h)
	if not a or not a.inFight then
		return refuse("actor")
	end
	if not Ctx.S.Actors.isUp(a) or a.ragdollUntil > now then
		return refuse("down")
	end
	-- 2. the gun
	local eff, golden = effective(a)
	if tier ~= eff then
		return refuse("tier")
	end
	local g = Rules.gun(eff)
	-- 4 (time first: everything below is judged at t)
	if t < now - S.Past or t > now + S.Future then
		return refuse("time")
	end
	t = math.min(t, now)
	local me = Ctx.S.Actors.posAt(a, t) or Ctx.S.Actors.pos(a)
	if not me then
		return refuse("actor")
	end
	if Ctx.inCorner(me) > 0 then
		return refuse("corner")
	end
	-- 3. rate (token bucket) + Flurry spin-up
	if g.spinUp and (not a.firing or now - a.fireOnAt < S.FlurrySpin) then
		return refuse("spin")
	end
	if not bucket(a, g, now) then
		return refuse("rate")
	end
	-- 4. origin, range, angle
	local flat = Rules.flat(origin - me).Magnitude
	if flat > S.OriginMax or math.abs(origin.Y - me.Y) > S.OriginUp then
		return refuse("origin")
	end
	local to = pos - origin
	if to.Magnitude > S.Range then
		return refuse("range")
	end
	if dir.Magnitude < 1e-3 or to.Magnitude < 1e-3 then
		return refuse("angle")
	end
	local ang = math.deg(math.acos(math.clamp(dir.Unit:Dot(to.Unit), -1, 1)))
	if ang > S.AngleMax then
		return refuse("angle")
	end
	-- 5. the rewound box (the highest-multiplier box containing pos wins; a wrong claim is not refused)
	local boxes = Ctx.S.Boss.boxesAt(t)
	local claimed = BossRig.box(boxes, boxName)
	local box = BossRig.hitTest(boxes, pos, S.Inflate, S.ToothInflate)
	if not box then
		return refuse("box")
	end
	if claimed and box.kind == "body" and claimed.kind ~= "body" and BossRig.inside(claimed, pos, S.Inflate) then
		box = claimed
	end
	-- 6. line of sight through the den's solid parts
	if workspace:Raycast(origin, to, Ctx.solidParams()) ~= nil then
		return refuse("los")
	end
	-- 7. damage
	local flags = Ctx.S.Boss.flagsAt(t)
	local front = Rules.offAngle(Ctx.S.Boss.pivot(), origin) < 90
	local mult, kind = Rules.mult(box.kind, { gassed = flags.gassed, suction = flags.suction, guard = false, front = front, crit = g.crit })
	local dmg
	if g.pellets then
		dmg = Rules.pelletDamage(g, pellets, to.Magnitude) * mult
	else
		dmg = g.damage * mult
	end
	if golden then
		dmg *= 1.5
	end
	dmg = capOk(a, g, golden, now, dmg)
	if dmg <= 0 then
		return refuse("cap")
	end
	-- 8. apply
	local applied = Ctx.S.Fight.damage(a, dmg, kind)
	if applied <= 0 then
		return refuse("ko")
	end
	Ctx.S.Cash.add(a, applied, kind ~= "hit" and kind ~= "blocked")
	a.shotsAccepted += 1
	a.lastActive = now
	if a.protectedUntil > now then
		a.protectedUntil = 0 -- spawn protection ends when you fire (fairness 5)
		Kit.Handles.setAttr(h, "ProtectedUntil", 0)
	end
	if not a.firing then
		a.firing = true
		a.fireOnAt = now
		Kit.Handles.setAttr(h, "Firing", true)
	end
	Ctx.stats.accepted += 1
	return true, applied
end

-- a valid Shot from a's current spot at box `boxName` (bots and tests)
function Shots.validShot(a: any, boxName: string, t: number?): { [string]: any }?
	local now = t or Ctx.now()
	local me = Ctx.S.Actors.pos(a)
	if not me then
		return nil
	end
	local boxes = Ctx.S.Boss.boxesAt(now)
	local b = BossRig.box(boxes, boxName) or BossRig.box(boxes, "Torso")
	if not b then
		return nil
	end
	local origin = Vector3.new(me.X, Ctx.floorY + 4.5, me.Z)
	local pos = b.cf.Position
	local eff = effective(a)
	return {
		tier = eff,
		t = now,
		origin = origin,
		dir = (pos - origin).Unit,
		box = b.name,
		pos = pos,
		pellets = Rules.gun(eff).pellets or 0,
	}
end

function Shots.reset() end

return Shots
