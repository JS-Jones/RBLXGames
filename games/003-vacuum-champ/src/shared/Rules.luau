--!strict
--[[
	Rules: PURE game rules shared by the server, the client and the tests (contract v2 §3.1). Owner: gameplay-engineer.
	No instances, no time source: callers pass everything in.

	Rules.gun(tier): Gun     Rules.dps(tier): number     Rules.effectiveTier(equipped, hotUntil, now): (tier, golden)
	Rules.crowd(n)           Rules.maxHP(bestDps: { number }): number      Rules.rescale(hp, oldMax, newMax): number
	Rules.mult(kind, ctx): (number, string)   ctx = { gassed, suction, guard, front, crit? }; kind from Config.BossBoxes
	Rules.pelletDamage(g, hits, dist): number   Rules.respawnDelay(n): number   Rules.earnPerMinute(bestDps): number
	Rules.packAmount(key, bestDps): number
	Rules.dpsCap(g, golden): number            the rolling 1 s damage cap (advisor #2 item 2)
	Rules.area(attack, tellCF): Area           THE decal = THE hit area (client decal builders use the same Area)
	Rules.inArea(a, p): boolean                flat XZ
	Rules.ringRadius(shockAt, t): number       Rules.ringCross(shockAt, dist): number?   (Tr: when the ring reaches dist)
	Rules.frontPoint(pivot): Vector3           Rules.floorHead(pivot): Vector3
	Rules.pickAttack(ctx): string              GDD §5.2 attack choice (M1: Haymaker, Suction, Slam)
	Rules.aggro(cands, current, lastSwitch, now): number?   the loudest fighter, else the nearest; <= 1 switch / 3 s
	Rules.holster(signedDepth, wasHolstered): boolean   2-stud hysteresis at the Corner edge (depth > 0 = inside)
	Rules.yawToward(cf, target, maxDeg): CFrame     Rules.flat(v): Vector3
	Rules.binSlot(i): CFrame                    pivot-local slot inside the clear bin (BAGGED avatars)
]]
local Config = require(script.Parent.Config)

local Rules = {}

export type Gun = {
	key: string,
	tier: number,
	damage: number,
	rate: number,
	dps: number,
	spread: number,
	price: number,
	pellets: number?,
	falloff: { full: number, half: number }?,
	crit: number?,
	projectile: number?,
	splash: number?,
	spinUp: number?,
	walkMult: number?,
	arcEvery: number?,
}

export type Area = {
	kind: string, -- "wedge" | "disc" | "trapezoid"
	cf: CFrame, -- world origin of the shape, facing its forward (-Z = forward)
	r: number?,
	deg: number?,
	len: number?,
	w0: number?,
	w1: number?,
}

local guns: { Gun } = {}
for i, g in Config.Guns do
	local gg = g :: any
	guns[i] = {
		key = gg.key,
		tier = i,
		damage = gg.damage,
		rate = gg.rate,
		dps = gg.damage * (gg.pellets or 1) * gg.rate,
		spread = gg.spread,
		price = gg.price,
		pellets = gg.pellets,
		falloff = gg.falloff,
		crit = gg.crit,
		projectile = gg.projectile,
		splash = gg.splash,
		spinUp = gg.spinUp,
		walkMult = gg.walkMult,
		arcEvery = gg.arcEvery,
	}
end

function Rules.gun(tier: number): Gun
	return guns[math.clamp(math.floor(tier), 1, #guns)]
end

function Rules.gunCount(): number
	return #guns
end

function Rules.dps(tier: number): number
	return Rules.gun(tier).dps
end

function Rules.effectiveTier(equipped: number, hotUntil: number, now: number): (number, boolean)
	if hotUntil > now then
		if equipped >= #guns - 1 then
			return equipped, true
		end
		return math.min(#guns, equipped + 2), false
	end
	return equipped, false
end

function Rules.crowd(n: number): number
	local c = Config.HP.Crowd
	return c[math.clamp(n, 1, #c)]
end

function Rules.maxHP(bestDps: { number }): number
	local n = math.max(1, #bestDps)
	local sum = 0
	for _, d in bestDps do
		sum += d
	end
	local avg = if #bestDps > 0 then sum / #bestDps else Rules.dps(1)
	local hp = Config.HP.Base * n * Rules.crowd(n) * avg ^ Config.HP.Exponent
	return math.max(Config.HP.Min, math.floor(hp + 0.5))
end

function Rules.rescale(hp: number, oldMax: number, newMax: number): number
	if oldMax <= 0 or hp <= 0 then
		return hp
	end
	local frac = hp / oldMax
	if frac < Config.HP.FreezeBelow then
		return hp
	end
	return frac * newMax
end

-- kind: "body" | "tooth" | "vent" | "floorHead" | "glove"
function Rules.mult(kind: string, ctx: { gassed: boolean?, suction: boolean?, guard: boolean?, front: boolean?, crit: number? }): (number, string)
	local M = Config.Mult
	if kind == "tooth" or kind == "vent" then
		if ctx.gassed then
			return math.max(M.weakGassed, ctx.crit or 0), "x3"
		end
		return ctx.crit or M.weak, "crit"
	elseif kind == "floorHead" then
		if ctx.suction then
			return ctx.crit or M.floorHead, "crit"
		end
		return if ctx.gassed then M.bodyGassed else M.body, "hit"
	elseif kind == "glove" then
		if ctx.guard then
			return M.guard, "blocked"
		end
		return M.glove, "blocked"
	end
	if ctx.guard and ctx.front then
		return M.guard, "blocked"
	end
	return if ctx.gassed then M.bodyGassed else M.body, "hit"
end

function Rules.pelletDamage(g: Gun, hits: number, dist: number): number
	local f = g.falloff
	local scale = 1
	if f then
		if dist >= f.half then
			scale = 0.5
		elseif dist > f.full then
			scale = 1 - 0.5 * (dist - f.full) / (f.half - f.full)
		end
	end
	return g.damage * math.clamp(hits, 0, g.pellets or 1) * scale
end

function Rules.dpsCap(g: Gun, golden: boolean): number
	local S = Config.Shots
	return (g.dps + g.damage * math.max(1, g.pellets or 1)) * S.CapMult * (if golden then 1.5 else 1) * S.CapSlack
end

function Rules.respawnDelay(n: number): number
	local r = Config.Respawn
	return r[math.clamp(n, 1, #r)]
end

function Rules.earnPerMinute(bestDps: number): number
	return Config.EarnPerDpsMinute * bestDps
end

function Rules.packAmount(key: string, bestDps: number): number
	local p = (Config.Robux.products :: any)[key]
	if not p or not p.minutes then
		return 0
	end
	return math.max(p.min or 0, math.floor(p.minutes * Rules.earnPerMinute(bestDps)))
end

-- geometry -----------------------------------------------------------------------------------------------------
function Rules.flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function flatCF(cf: CFrame): CFrame
	local look = Rules.flat(cf.LookVector)
	if look.Magnitude < 1e-3 then
		look = Vector3.new(0, 0, -1)
	end
	local p = cf.Position
	return CFrame.lookAt(p, p + look.Unit)
end

function Rules.frontPoint(pivot: CFrame): Vector3
	return (flatCF(pivot) * CFrame.new(0, 0, Config.Boss.FrontZ)).Position
end

function Rules.floorHead(pivot: CFrame): Vector3
	return (flatCF(pivot) * CFrame.new(Config.FloorHeadPoint)).Position
end

function Rules.area(attack: string, tellCF: CFrame): Area
	local spec = (Config.Areas :: any)[attack]
	assert(spec, "no area for " .. attack)
	local origin = flatCF(tellCF) * CFrame.new(0, 0, spec.z)
	return { kind = spec.kind, cf = origin, r = spec.r, deg = spec.deg, len = spec.len, w0 = spec.w0, w1 = spec.w1 }
end

function Rules.inArea(a: Area, p: Vector3): boolean
	local l = a.cf:PointToObjectSpace(Vector3.new(p.X, a.cf.Position.Y, p.Z))
	local x, z = l.X, -l.Z -- z = forward distance
	if a.kind == "disc" then
		return x * x + z * z <= (a.r :: number) ^ 2
	elseif a.kind == "wedge" then
		local d2 = x * x + z * z
		if d2 > (a.r :: number) ^ 2 then
			return false
		end
		if d2 < 1e-6 then
			return true
		end
		local ang = math.deg(math.atan2(math.abs(x), z))
		return ang <= (a.deg :: number) / 2
	elseif a.kind == "trapezoid" then
		local len = a.len :: number
		if z < 0 or z > len then
			return false
		end
		local half = ((a.w0 :: number) + ((a.w1 :: number) - (a.w0 :: number)) * z / len) / 2
		return math.abs(x) <= half
	end
	return false
end

function Rules.ringRadius(shockAt: number, t: number): number
	local R = Config.Attacks.Slam.ring
	return R.r0 + R.speed * (t - shockAt)
end

-- the time the ring's centre line reaches `dist`, or nil if it never does
function Rules.ringCross(shockAt: number, dist: number): number?
	local R = Config.Attacks.Slam.ring
	if dist < R.r0 - R.thick / 2 or dist > R.r1 + R.thick / 2 then
		return nil
	end
	return shockAt + math.max(0, dist - R.r0) / R.speed
end

function Rules.yawToward(cf: CFrame, target: Vector3, maxDeg: number): CFrame
	local p = cf.Position
	local want = Rules.flat(target - p)
	local look = Rules.flat(cf.LookVector)
	if want.Magnitude < 1e-3 or look.Magnitude < 1e-3 then
		return cf
	end
	want, look = want.Unit, look.Unit
	local cur = math.atan2(-look.X, -look.Z)
	local goal = math.atan2(-want.X, -want.Z)
	local diff = (goal - cur + math.pi) % (2 * math.pi) - math.pi
	local step = math.clamp(diff, -math.rad(maxDeg), math.rad(maxDeg))
	return CFrame.new(p) * CFrame.Angles(0, cur + step, 0)
end

-- the unsigned angle (deg) between his facing and a point
function Rules.offAngle(pivot: CFrame, p: Vector3): number
	local d = Rules.flat(p - pivot.Position)
	local look = Rules.flat(pivot.LookVector)
	if d.Magnitude < 1e-3 or look.Magnitude < 1e-3 then
		return 0
	end
	return math.deg(math.acos(math.clamp(d.Unit:Dot(look.Unit), -1, 1)))
end

-- attack choice ---------------------------------------------------------------------------------------------
-- ctx = { dist (target to F), off (deg off his facing), inWedge (target inside the Haymaker wedge now), nearCount (players within CrowdRange of the pivot),
--         roamed (s in ROAM), last1, last2, oneShotOk }
-- returns the attack to start NOW, or nil to keep roaming
function Rules.pickAttack(ctx: { [string]: any }): string?
	local P = Config.Pick
	local pick: string? = nil
	if ctx.nearCount >= P.CrowdCount or ctx.off > P.BehindDeg then
		pick = "Slam"
	elseif ctx.inWedge then
		pick = "Haymaker"
	elseif ctx.dist > P.HaymakerRange and ctx.dist <= P.SuctionRange and ctx.off <= P.SuctionAim then
		pick = "Suction"
	elseif ctx.roamed >= Config.Boss.RoamMax then
		if ctx.dist > P.KiteRange then
			pick = "Slam"
		elseif ctx.dist <= P.HaymakerRange then
			pick = "Haymaker"
		else
			pick = "Suction"
		end
	end
	if pick and ctx.last1 == pick and ctx.last2 == pick then
		pick = if pick == "Slam" then "Suction" else "Slam"
	end
	if pick and not ctx.oneShotOk and (Config.Attacks :: any)[pick].oneShot then
		if ctx.roamed >= Config.Boss.RoamMax and pick ~= "Suction" and not (ctx.last1 == "Suction" and ctx.last2 == "Suction") then
			return "Suction" -- the one-shot gap holds; a pull keeps the pressure on
		end
		return nil
	end
	return pick
end

-- cands = { { id, loud (damage in the window), dist } }
function Rules.aggro(cands: { { id: number, loud: number, dist: number } }, current: number?, lastSwitch: number, now: number): number?
	if #cands == 0 then
		return nil
	end
	local best: { id: number, loud: number, dist: number }? = nil
	for _, c in cands do
		if c.loud > 0 and (best == nil or c.loud > best.loud or (c.loud == best.loud and c.dist < best.dist)) then
			best = c
		end
	end
	if best == nil then
		for _, c in cands do
			if best == nil or c.dist < best.dist then
				best = c
			end
		end
	end
	assert(best, "best")
	local curValid = false
	for _, c in cands do
		if c.id == current then
			curValid = true
		end
	end
	if curValid and best.id ~= current and now - lastSwitch < Config.Boss.AggroSwitch then
		return current
	end
	return best.id
end

function Rules.holster(depth: number, wasHolstered: boolean): boolean
	if depth >= 1 then
		return true
	elseif depth <= -1 then
		return false
	end
	return wasHolstered
end

-- pivot-local CFrame of bin slot i (BAGGED avatars tumble inside the clear bin)
function Rules.binSlot(i: number): CFrame
	local box = nil
	for _, b in Config.BossBoxes do
		if b.name == "Bin" then
			box = b
		end
	end
	local c = if box then box.pos else Vector3.new(0, 8.8, -3.65)
	local a = (i - 1) * (2 * math.pi / 6)
	return CFrame.new(c + Vector3.new(math.cos(a) * 1.6, -1.5 + math.floor((i - 1) / 6) * 1.6, math.sin(a) * 1.6))
end

return Rules
