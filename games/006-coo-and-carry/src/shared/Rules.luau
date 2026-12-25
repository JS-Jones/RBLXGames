--!strict
--[[
	Shared/Rules: small PURE rules shared by the client and the server (contract §1.2, §5). No services, no Instances.
	Rules.dashCooldown(wings): number          the Wings tier's dash cooldown (Config.Dash.Cooldown)
	Rules.dashUse(s, now): (ok, s')            s = { charges, max, cooldown, nextAt }; one charge refills per cooldown
	Rules.dashState(s, now): (charges, nextAt) s with the refills applied (HUD wipe)
	Rules.segSphere(a, b, c, r): number?       first contact fraction 0..1 of segment a->b with sphere (c, r)
	Rules.segDist(a, b, c): number             closest distance from point c to segment a->b
	Rules.flat(v): Vector3     Rules.unit(v): boolean (|v| ~ 1, finite)     Rules.tier(t, n): number (clamped 1..#t)
	Rules.loosePos(item, t): Vector3           a loose item's deterministic path (contract §5.5): the horizontal v0
	                                           decays (Loose.PopDecay), v0.Y decays too, the fall is CrateFall/LetterFall
	Rules.canSnatch(a, b, ctx): (ok, reason?)  contract §5.7; a, b = { key, fledgling, zone, load, ruffledUntil,
	                                           dizzyUntil, npc, letters? } ; (b eligible with 3+ load OR a letter; lane = both in the Big Order approach lane); ctx = { now, pairUntil, npcUntil }
	                                           reasons: self fledgling zone target carry empty ruffled pair npc dizzy
	Rules.packActors(list): buffer             Stream (contract §5.9): per entity u8 id, u8 kind*16+state,
	Rules.unpackActors(buf): { Actor }         3 x f32 pos, i16 yaw (deg x 100), i16 vy (x 10)
	                                           Actor = { id, kind (1 hawk, 2 Postbird), state, pos, yaw (deg), vy }
	Rules.HawkState = { rest = 0, telegraph = 1, dive = 2, leave = 3 }   Rules.NpcState = { fly = 0, perched = 1, dizzy = 2 }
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

---------------------------------------------------------------- loose items (contract §5.5, advice 8)
function Rules.loosePos(item: any, t: number): Vector3
	local dt = math.max(0, t - item.t0)
	local k = Config.Loose.PopDecay
	local f = (1 - math.exp(-k * dt)) / k
	local fall = if item.kind == "letter" then Config.Loose.LetterFall else Config.Loose.CrateFall
	local v0 = item.v0 :: Vector3
	return item.p0 + Vector3.new(v0.X * f, v0.Y * f - fall * dt, v0.Z * f)
end

---------------------------------------------------------------- the Snatch (contract §5.7; gdd 10)
function Rules.canSnatch(a: any, b: any, ctx: any): (boolean, string?)
	local S = Config.Snatch
	local now = ctx.now
	if a.key == b.key then
		return false, "self"
	end
	if a.npc then
		return false, "npc" -- Postbirds never snatch (decision 5)
	end
	if a.fledgling or b.fledgling then
		return false, "fledgling"
	end
	-- the high sky, or (decision 47) both birds in a running Big Order's approach lane (any height, never a Safe Roof)
	local lane = a.lane == true and b.lane == true
	if a.zone ~= "high" and not (lane or a.lane == true) then
		return false, "zone"
	end
	if not lane and (a.zone ~= "high" or b.zone ~= "high") then
		return false, if a.zone == "high" or a.lane == true then "target" else "zone"
	end
	if (a.dizzyUntil or 0) > now then
		return false, "dizzy"
	end
	if (a.load or 0) < S.MinCarry then
		return false, "carry"
	end
	-- the target carries 3+ weight of goods, or a letter (decision 44: a Snatch on a crate-less bird takes a letter)
	if (b.load or 0) < S.MinCarry and (b.npc or (b.letters or 0) <= 0) then
		return false, "empty"
	end
	if (b.ruffledUntil or 0) > now then
		return false, "ruffled"
	end
	if b.npc then
		if (ctx.npcUntil or 0) > now then
			return false, "npclock"
		end
	elseif (ctx.pairUntil or 0) > now then
		return false, "pair"
	end
	return true, nil
end

---------------------------------------------------------------- the actor stream (contract §5.9)
Rules.HawkState = { rest = 0, telegraph = 1, dive = 2, leave = 3 }
Rules.NpcState = { fly = 0, perched = 1, dizzy = 2 }
local ENTITY = 18

function Rules.packActors(list: { any }): buffer
	local b = buffer.create(#list * ENTITY)
	for i, e in list do
		local o = (i - 1) * ENTITY
		buffer.writeu8(b, o, math.clamp(e.id, 0, 255))
		buffer.writeu8(b, o + 1, math.clamp(e.kind, 0, 15) * 16 + math.clamp(e.state, 0, 15))
		buffer.writef32(b, o + 2, e.pos.X)
		buffer.writef32(b, o + 6, e.pos.Y)
		buffer.writef32(b, o + 10, e.pos.Z)
		local yaw = ((e.yaw or 0) + 180) % 360 - 180
		buffer.writei16(b, o + 14, math.clamp(math.round(yaw * 100), -32768, 32767))
		buffer.writei16(b, o + 16, math.clamp(math.round((e.vy or 0) * 10), -32768, 32767))
	end
	return b
end

function Rules.unpackActors(b: buffer): { any }
	local out = {}
	local n = buffer.len(b) // ENTITY
	for i = 1, n do
		local o = (i - 1) * ENTITY
		local ks = buffer.readu8(b, o + 1)
		table.insert(out, {
			id = buffer.readu8(b, o),
			kind = ks // 16,
			state = ks % 16,
			pos = Vector3.new(buffer.readf32(b, o + 2), buffer.readf32(b, o + 6), buffer.readf32(b, o + 10)),
			yaw = buffer.readi16(b, o + 14) / 100,
			vy = buffer.readi16(b, o + 16) / 10,
		})
	end
	return out
end

return Rules
