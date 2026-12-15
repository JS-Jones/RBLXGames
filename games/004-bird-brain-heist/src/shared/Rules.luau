--!strict
--[[
	Shared/Rules: PURE game rules shared by server, client and bots (contract §4.2, §6). No services, no Instances.

	Rules.dashUse(s, now): (ok, s')       s = { charges, max, cooldown, nextAt }; charges refill one per `cooldown`
	                                      (counted from the dash that started the refill), sequentially
	Rules.dashState(s, now): (charges, nextAt)   s with the refills applied (for HUD pips / the cooldown wipe)
	Rules.lagPos(pos, vel, lag): Vector3  pos + vel x clamp(lag, 0, Config.Hit.MaxLag)
	Rules.hitRadius(scale, r, assist): number   2.2 x scale + r + 0.5 (+0.75 assist)
	Rules.segSphere(a, b, c, r): number?  first contact fraction 0..1 of segment a->b with sphere (c, r), nil = miss
	Rules.segDist(a, b, c): number        closest distance from point c to segment a->b
	Rules.volley(dir, n, spreadDeg): { Vector3 }   n unit directions in a flat V around dir (n = 1: dir)
	Rules.unit(v): boolean                |v| within 0.98..1.02 and finite
	Rules.flat(v): Vector3
	Rules.pickTurret(cands, last): number?   cands = { { id, turns, lastAt, roll } }: fewest turns -> longest since
	                                      last turn -> lowest roll; never `last` if anyone else is eligible
	Rules.inBox(p, min, max, slack?): boolean
	Rules.intercept(pivot, p, v, speed): Vector3   unit aim from the turret pivot to hit a bird at p moving at v (pass
	                                      the flat velocity), the shell leaving the Config.Turret.Barrel muzzle at
	                                      `speed` (closing-speed quadratic; no solution = aim at p)
]]

local Config = require(script.Parent.Config)

local Rules = {}

export type DashState = { charges: number, max: number, cooldown: number, nextAt: number }

function Rules.flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

function Rules.dashState(s: DashState, now: number): (number, number)
	local c, n = s.charges, s.nextAt
	local cd = math.max(0.05, s.cooldown)
	local guard = 0
	while c < s.max and now >= n and guard < 16 do
		c += 1
		n += cd
		guard += 1
	end
	return math.min(c, s.max), n
end

function Rules.dashUse(s: DashState, now: number): (boolean, DashState)
	local c, n = Rules.dashState(s, now)
	if c < 1 then
		return false, { charges = c, max = s.max, cooldown = s.cooldown, nextAt = n }
	end
	if c >= s.max then
		n = now + s.cooldown -- the refill starts from this dash
	end
	return true, { charges = c - 1, max = s.max, cooldown = s.cooldown, nextAt = n }
end

function Rules.lagPos(pos: Vector3, vel: Vector3, lag: number): Vector3
	return pos + vel * math.clamp(lag, 0, Config.Hit.MaxLag)
end

function Rules.hitRadius(scale: number, r: number, assist: boolean?): number
	return Config.Flight.Hitbox * scale + r + Config.Hit.Tolerance + (if assist then Config.Hit.Assist else 0)
end

function Rules.segSphere(a: Vector3, b: Vector3, c: Vector3, r: number): number?
	local d = b - a
	local f = a - c
	local aa = d:Dot(d)
	local cc = f:Dot(f) - r * r
	if cc <= 0 then
		return 0 -- starts inside
	end
	if aa < 1e-9 then
		return nil
	end
	local bb = 2 * f:Dot(d)
	local disc = bb * bb - 4 * aa * cc
	if disc < 0 then
		return nil
	end
	local t = (-bb - math.sqrt(disc)) / (2 * aa)
	if t >= 0 and t <= 1 then
		return t
	end
	return nil
end

function Rules.segDist(a: Vector3, b: Vector3, c: Vector3): number
	local d = b - a
	local len2 = d:Dot(d)
	if len2 < 1e-9 then
		return (c - a).Magnitude
	end
	local t = math.clamp((c - a):Dot(d) / len2, 0, 1)
	return (a + d * t - c).Magnitude
end

function Rules.unit(v: any): boolean
	if typeof(v) ~= "Vector3" then
		return false
	end
	local m = v.Magnitude
	return m == m and m >= 0.98 and m <= 1.02
end

function Rules.volley(dir: Vector3, n: number, spreadDeg: number): { Vector3 }
	local d = dir.Unit
	if n <= 1 then
		return { d }
	end
	local out = {}
	local up = Vector3.new(0, 1, 0)
	for k = 1, n do
		local off = (k - (n + 1) / 2) * spreadDeg
		local cf = CFrame.fromAxisAngle(up, math.rad(off))
		table.insert(out, (cf:VectorToWorldSpace(d)).Unit)
	end
	return out
end

function Rules.pickTurret(cands: { { id: number, turns: number, lastAt: number, roll: number } }, last: number?): number?
	local pool = {}
	for _, c in cands do
		if c.id ~= last then
			table.insert(pool, c)
		end
	end
	if #pool == 0 then
		pool = cands
	end
	local best = nil
	for _, c in pool do
		if
			not best
			or c.turns < best.turns
			or (c.turns == best.turns and c.lastAt < best.lastAt)
			or (c.turns == best.turns and c.lastAt == best.lastAt and c.roll < best.roll)
		then
			best = c
		end
	end
	return if best then best.id else nil
end

function Rules.intercept(pivot: Vector3, p: Vector3, v: Vector3, speed: number): Vector3
	local barrel = Config.Turret.Barrel
	local r = p - pivot
	if r.Magnitude < 1e-6 then
		return Vector3.new(0, 0, -1)
	end
	local a = v:Dot(v) - speed * speed
	local b = 2 * r:Dot(v) - 2 * barrel * speed
	local c = r:Dot(r) - barrel * barrel
	if math.abs(a) < 1e-6 then
		return r.Unit
	end
	local disc = b * b - 4 * a * c
	if disc < 0 then
		return r.Unit
	end
	local sq = math.sqrt(disc)
	local t1, t2 = (-b - sq) / (2 * a), (-b + sq) / (2 * a)
	local t = if t1 >= 0 and (t2 < 0 or t1 <= t2) then t1 elseif t2 >= 0 then t2 else 0
	local aim = p + v * t - pivot
	return if aim.Magnitude > 1e-6 then aim.Unit else r.Unit
end

function Rules.inBox(p: Vector3, min: Vector3, max: Vector3, slack: number?): boolean
	local s = slack or 0
	return p.X >= min.X - s and p.X <= max.X + s and p.Y >= min.Y - s and p.Y <= max.Y + s and p.Z >= min.Z - s and p.Z <= max.Z + s
end

return Rules
