--!strict
--[[
	Shared/Rules: small PURE rules shared by the client and the server (contract §1.2, §5). No services, no Instances.
	Rules.dashCooldown(wings): number          the Wings tier's dash cooldown (Config.Dash.Cooldown)
	Rules.dashUse(s, now): (ok, s')            s = { charges, max, cooldown, nextAt }; one charge refills per cooldown
	Rules.dashState(s, now): (charges, nextAt) s with the refills applied (HUD wipe)
	Rules.segSphere(a, b, c, r): number?       first contact fraction 0..1 of segment a->b with sphere (c, r)
	Rules.segDist(a, b, c): number             closest distance from point c to segment a->b
	Rules.flat(v): Vector3     Rules.unit(v): boolean (|v| ~ 1, finite)     Rules.tier(t, n): number (clamped 1..#t)
]]
local Config = require(script.Parent.Config)

local Rules = {}

export type DashState = { charges: number, max: number, cooldown: number, nextAt: number }

function Rules.flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

function Rules.tier(t: { any }, n: any): number
	local k = if type(n) == "number" and n == n then math.floor(n) else 1
	return math.clamp(k, 1, #t)
end

function Rules.dashCooldown(wings: any): number
	local cd = Config.Dash.Cooldown
	return cd[Rules.tier(cd, wings)]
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

function Rules.segSphere(a: Vector3, b: Vector3, c: Vector3, r: number): number?
	local d = b - a
	local f = a - c
	local aa = d:Dot(d)
	local cc = f:Dot(f) - r * r
	if cc <= 0 then
		return 0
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

return Rules
