--!strict
--[[
	HudMath: PURE client math for Knock Out the Vacuum (ui-engineer). No services, no Instances (CFrame / Vector3
	datatypes only), so QA can require it on a headless server.

	HudMath.money(n): string                      1234 -> "1,234", 123456 -> "123.4K" (no "$"; Content adds it)
	HudMath.hpFrac(hp, max): number               0..1 (0 when max <= 0)
	HudMath.hpPercent(hp, max): number            whole percent, 1 while hp > 0 (never shows 0 % on a live boss)
	HudMath.oneMoreHit(hp, max, dmg): boolean     hp > 0 and (hp <= 3 x dmg or hp <= 2 % of max)
	HudMath.nextGun(owned, guns, coins, maxTier): { tier, price, have, frac, canBuy }?   the next gun to buy
	HudMath.gunCard(tier, owned, equipped, coins, price, maxTier): "equipped"|"equip"|"buy"|"funds"|"locked"
	HudMath.koLeft(koUntil, now): number          whole seconds until respawn (0 = up)
	HudMath.active(untilOrFlag, now): boolean     an attribute that is `true` or a server time still ahead
	HudMath.pushSample(buf, t, cf, keep?)         time-ordered pivot samples (keeps the newest `keep`, 40)
	HudMath.pivotAt(buf, t): CFrame?              pivot interpolated at t (clamped to the buffer ends)
	HudMath.pushState(hist, rec, keep?)           rec = { at, state, attack?, tellLen? }, ordered by `at`
	HudMath.stateAt(hist, t): rec?                the newest record with at <= t (else the oldest)
	HudMath.ringRadius(shockAt, now, r0, r1, speed): number?   the slam ring radius now (nil before/after)
	HudMath.tellAlpha(endsAt, len, now): number   0..1 tell progress
	HudMath.nearestOnBox(cf, size, shape, o, d): (Vector3, number)   the box point nearest the ray, and its angle
	                                              (degrees) from the ray direction seen from o
	HudMath.assist(o, d, boxes, cone, weakCone, weak): (name?, Vector3?, boolean)   soft aim assist: weak spots
	                                              within weakCone first, then any box within cone (nearest angle)
	HudMath.fallbackMult(box, gassed, suction): (number, string)   used only when Shared.Rules has no mult
	HudMath.popKey(kind): string                  "Hit" | "Crit" | "Gassed" | "Blocked" (Content.Pops key)
	HudMath.merge(pops, now, kind, amount, window?): (entry, isNew)   merge floating numbers per kind (0.15 s)
	HudMath.yawOnly(cf): CFrame                   a flat (yaw-only) CFrame at the same position
]]

local HudMath = {}

function HudMath.money(n: number?): string
	local v = math.floor((tonumber(n) or 0) + 0.5)
	if v ~= v then
		v = 0
	end
	local neg = v < 0
	v = math.abs(v)
	local s: string
	if v >= 1e9 then
		s = string.format("%.1fB", math.floor(v / 1e8) / 10)
	elseif v >= 1e6 then
		s = string.format("%.1fM", math.floor(v / 1e5) / 10)
	elseif v >= 1e5 then
		s = string.format("%.1fK", math.floor(v / 1e2) / 10)
	else
		s = tostring(v)
		local k: number
		repeat
			s, k = string.gsub(s, "^(%d+)(%d%d%d)", "%1,%2")
		until k == 0
	end
	s = string.gsub(s, "%.0([KMB])$", "%1")
	return if neg then "-" .. s else s
end

function HudMath.hpFrac(hp: number?, max: number?): number
	local m = tonumber(max) or 0
	if m <= 0 then
		return 0
	end
	return math.clamp((tonumber(hp) or 0) / m, 0, 1)
end

function HudMath.hpPercent(hp: number?, max: number?): number
	local f = HudMath.hpFrac(hp, max)
	if f <= 0 then
		return 0
	end
	return math.max(1, math.floor(f * 100 + 0.5))
end

function HudMath.oneMoreHit(hp: number?, max: number?, dmg: number?): boolean
	local h = tonumber(hp) or 0
	if h <= 0 then
		return false
	end
	local d = tonumber(dmg) or 0
	return h <= d * 3 or HudMath.hpFrac(h, max) <= 0.02
end

export type Gun = { [string]: any }

function HudMath.nextGun(owned: number?, guns: { Gun }?, coins: number?, maxTier: number?): { [string]: any }?
	local list = guns or {}
	local tier = math.max(1, (tonumber(owned) or 1) + 1)
	local cap = math.min(#list, tonumber(maxTier) or #list)
	if tier > cap then
		return nil
	end
	local g = list[tier]
	local price = tonumber(g and g.price) or 0
	local have = math.max(0, tonumber(coins) or 0)
	return {
		tier = tier,
		price = price,
		have = have,
		frac = if price > 0 then math.clamp(have / price, 0, 1) else 1,
		canBuy = have >= price,
	}
end

function HudMath.gunCard(tier: number, owned: number?, equipped: number?, coins: number?, price: number?, maxTier: number?): string
	local o = tonumber(owned) or 1
	if tier <= o then
		return if tier == equipped then "equipped" else "equip"
	end
	if tier == o + 1 and tier <= (tonumber(maxTier) or math.huge) then
		return if (tonumber(coins) or 0) >= (tonumber(price) or 0) then "buy" else "funds"
	end
	return "locked"
end

function HudMath.koLeft(koUntil: any, now: number): number
	local t = tonumber(koUntil) or 0
	if t <= now then
		return 0
	end
	return math.ceil(t - now)
end

function HudMath.active(v: any, now: number): boolean
	if v == true then
		return true
	end
	local t = tonumber(v)
	return t ~= nil and t > now
end

export type Sample = { t: number, cf: CFrame }

function HudMath.pushSample(buf: { Sample }, t: number, cf: CFrame, keep: number?)
	local n = #buf
	if n > 0 and buf[n].t >= t then
		if buf[n].t == t then
			buf[n].cf = cf
			return
		end
		-- out of order (rare): insert in place
		local i = n
		while i > 1 and buf[i - 1].t > t do
			i -= 1
		end
		table.insert(buf, i, { t = t, cf = cf })
	else
		table.insert(buf, { t = t, cf = cf })
	end
	local k = keep or 40
	while #buf > k do
		table.remove(buf, 1)
	end
end

function HudMath.pivotAt(buf: { Sample }, t: number): CFrame?
	local n = #buf
	if n == 0 then
		return nil
	end
	if t <= buf[1].t then
		return buf[1].cf
	end
	if t >= buf[n].t then
		return buf[n].cf
	end
	for i = n - 1, 1, -1 do
		local a = buf[i]
		if a.t <= t then
			local b = buf[i + 1]
			local span = b.t - a.t
			local alpha = if span > 0 then (t - a.t) / span else 1
			return a.cf:Lerp(b.cf, alpha)
		end
	end
	return buf[n].cf
end

export type StateRec = { at: number, state: string, attack: string?, tellLen: number? }

function HudMath.pushState(hist: { StateRec }, rec: StateRec, keep: number?)
	local n = #hist
	if n > 0 and hist[n].at == rec.at and hist[n].state == rec.state then
		hist[n] = rec
	else
		local i = n + 1
		while i > 1 and hist[i - 1].at > rec.at do
			i -= 1
		end
		table.insert(hist, i, rec)
	end
	local k = keep or 16
	while #hist > k do
		table.remove(hist, 1)
	end
end

function HudMath.stateAt(hist: { StateRec }, t: number): StateRec?
	for i = #hist, 1, -1 do
		if hist[i].at <= t then
			return hist[i]
		end
	end
	return hist[1]
end

function HudMath.ringRadius(shockAt: number?, now: number, r0: number, r1: number, speed: number): number?
	local at = tonumber(shockAt) or 0
	if at <= 0 or now < at then
		return nil
	end
	local r = r0 + (now - at) * speed
	if r > r1 then
		return nil
	end
	return r
end

function HudMath.tellAlpha(endsAt: number?, len: number?, now: number): number
	local l = tonumber(len) or 0
	if l <= 0 then
		return 1
	end
	return math.clamp(1 - ((tonumber(endsAt) or now) - now) / l, 0, 1)
end

-- the box point nearest a ray (o, unit d), and the angle (deg) between d and the direction from o to that point
function HudMath.nearestOnBox(cf: CFrame, size: Vector3, shape: string?, o: Vector3, d: Vector3): (Vector3, number)
	local c = cf.Position
	local along = math.max(0, (c - o):Dot(d))
	local q = o + d * along -- the ray point nearest the box centre
	local p: Vector3
	if shape == "ball" then
		local r = math.min(size.X, size.Y, size.Z) / 2
		local off = q - c
		p = if off.Magnitude > r then c + off.Unit * r else q
	else
		local l = cf:PointToObjectSpace(q)
		local h = size / 2
		p = cf:PointToWorldSpace(Vector3.new(math.clamp(l.X, -h.X, h.X), math.clamp(l.Y, -h.Y, h.Y), math.clamp(l.Z, -h.Z, h.Z)))
	end
	local v = p - o
	if v.Magnitude < 1e-4 then
		return p, 0
	end
	local cos = math.clamp(v.Unit:Dot(d), -1, 1)
	return p, math.deg(math.acos(cos))
end

export type Box = { name: string, cf: CFrame, size: Vector3, shape: string? }

function HudMath.assist(o: Vector3, d: Vector3, boxes: { Box }, cone: number, weakCone: number, weak: { [string]: boolean }): (string?, Vector3?, boolean)
	local bestW, bestWp, bestWa = nil, nil, math.huge
	local best, bestP, bestA = nil, nil, math.huge
	for _, b in boxes do
		local p, a = HudMath.nearestOnBox(b.cf, b.size, b.shape, o, d)
		if (p - o):Dot(d) > 0 then
			if weak[b.name] and a <= weakCone and a < bestWa then
				bestW, bestWp, bestWa = b.name, p, a
			end
			if a <= cone and a < bestA then
				best, bestP, bestA = b.name, p, a
			end
		end
	end
	if bestW then
		return bestW, bestWp, true
	end
	return best, bestP, false
end

local WEAK = { Tooth = true, Vent = true }

function HudMath.fallbackMult(box: string, gassed: boolean, suction: boolean): (number, string)
	if WEAK[box] then
		return if gassed then 3 else 2, if gassed then "x3" else "crit"
	end
	if box == "FloorHead" and suction then
		return 2, "crit"
	end
	if box == "GloveL" or box == "GloveR" or box == "Glove" then
		return 0.5, "hit"
	end
	return if gassed then 1.5 else 1, "hit"
end

function HudMath.popKey(kind: string?): string
	if kind == "crit" then
		return "Crit"
	elseif kind == "x3" then
		return "Gassed"
	elseif kind == "blocked" then
		return "Blocked"
	end
	return "Hit"
end

export type Pop = { kind: string, amount: number, at: number, id: number }

-- merge numbers of the same kind landing within `window` s into one pop (fast guns)
function HudMath.merge(pops: { [string]: Pop }, now: number, kind: string, amount: number, window: number?): (Pop, boolean)
	local cur = pops[kind]
	if cur and now - cur.at <= (window or 0.15) then
		cur.amount += amount
		cur.at = now
		return cur, false
	end
	local id = (if cur then cur.id else 0) + 1
	local e = { kind = kind, amount = amount, at = now, id = id }
	pops[kind] = e
	return e, true
end

function HudMath.yawOnly(cf: CFrame): CFrame
	local look = cf.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude < 1e-3 then
		return CFrame.new(cf.Position)
	end
	return CFrame.lookAt(cf.Position, cf.Position + flat.Unit)
end

return HudMath
