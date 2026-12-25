--!strict
--[[
	UI/HudMath: PURE HUD helpers (no services, no Instances) so QA can test them headlessly (learnings: ui-engineer).

	HudMath.coins(n): string                  "980", "12,400", "125K", "1.2M"
	HudMath.dist(d): string                   whole studs ("640")
	HudMath.bearing(heading, from, to): number   degrees to the target, relative to the flat heading; + = right,
	                                          in (-180, 180]. North = -Z.
	HudMath.yaw(heading): number              compass heading in degrees, 0 = north (-Z), 90 = east (+X)
	HudMath.strip(rel, half): (number, boolean)   x fraction 0..1 on the compass strip (half = degrees from the
	                                          centre to each edge) and whether it is ON the strip (off = pinned to the edge)
	HudMath.onTheWay(a?, b?, limit): boolean  both targets within `limit` degrees of each other (ON THE WAY +)
	HudMath.alt(y, top): number               0..1 altimeter fraction (0 = sea level, 1 = top), clamped
	HudMath.zone(zone): string                Content.Hud key: "Safe" | "HighSky" | "LowSky"
	HudMath.chips(s): { string }              ordered Content.Hud keys for the status chips:
	                                          s = { zone, fledgling, ruffled, dizzy, puffed, onTheWay }
	HudMath.objective(s): string              Content.Hints key for the one-line objective:
	                                          s = { tubes: string, load, perch: string }
	HudMath.tubes(s): { boolean }             the public Tubes attr ("10") -> { true, false }
	HudMath.fill(load, cap): number           0..1
	HudMath.home(s): (state, secs)            the HOME button (gdd §13): s = { load, tubes: string, now, nextAt,
	                                          homingUntil, intro }; state "ready" | "homing" | "cooldown" | "locked" |
	                                          "intro"; secs = seconds left (homing / cooldown), else 0
]]

local HudMath = {}

function HudMath.coins(n: number): string
	n = math.max(0, math.floor(n + 0.5))
	if n < 100000 then
		local s = tostring(n)
		local out = string.reverse((string.gsub(string.reverse(s), "(%d%d%d)", "%1,")))
		if string.sub(out, 1, 1) == "," then
			out = string.sub(out, 2)
		end
		return out
	elseif n < 1000000 then
		return string.format("%dK", math.floor(n / 1000))
	end
	local m = n / 1000000
	return if m < 10 then string.format("%.1fM", math.floor(m * 10) / 10) else string.format("%dM", math.floor(m))
end

function HudMath.dist(d: number): string
	return tostring(math.max(0, math.floor(d + 0.5)))
end

function HudMath.yaw(heading: Vector3): number
	local deg = math.deg(math.atan2(heading.X, -heading.Z))
	return (deg + 360) % 360
end

function HudMath.bearing(heading: Vector3, from: Vector3, to: Vector3): number
	local d = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
	if d.Magnitude < 1e-3 then
		return 0
	end
	local rel = HudMath.yaw(d) - HudMath.yaw(heading)
	rel = (rel + 180) % 360 - 180
	if rel == -180 then
		rel = 180
	end
	return rel
end

function HudMath.strip(rel: number, half: number): (number, boolean)
	local on = math.abs(rel) <= half
	local x = 0.5 + math.clamp(rel, -half, half) / (2 * half)
	return x, on
end

function HudMath.onTheWay(a: number?, b: number?, limit: number): boolean
	if a == nil or b == nil then
		return false
	end
	local d = math.abs(((a - b) + 180) % 360 - 180)
	return d <= limit
end

function HudMath.alt(y: number, top: number): number
	return math.clamp(y / math.max(1, top), 0, 1)
end

function HudMath.zone(zone: string): string
	if zone == "safe" then
		return "Safe"
	elseif zone == "high" then
		return "HighSky"
	end
	return "LowSky"
end

function HudMath.chips(s: { [string]: any }): { string }
	local out = { HudMath.zone(tostring(s.zone or "low")) }
	if s.puffed then
		table.insert(out, "Puffed")
	end
	if s.dizzy then
		table.insert(out, "Dizzy")
	end
	if s.ruffled then
		table.insert(out, "Ruffled")
	end
	if s.fledgling then
		table.insert(out, "Fledgling")
	end
	if s.onTheWay then
		table.insert(out, "OnTheWay")
	end
	if s.homing then
		table.insert(out, "Homing")
	end
	return out
end

function HudMath.tubes(s: any): { boolean }
	local out = {}
	if type(s) ~= "string" then
		return out
	end
	for i = 1, math.min(#s, 3) do
		out[i] = string.sub(s, i, i) == "1"
	end
	return out
end

function HudMath.objective(s: { [string]: any }): string
	local tubes = HudMath.tubes(s.tubes)
	for _, full in tubes do
		if full then
			return "Deliver"
		end
	end
	if (tonumber(s.load) or 0) > 0 then
		return "Chute"
	end
	return "Buy"
end

function HudMath.home(s: { [string]: any }): (string, number)
	local now = tonumber(s.now) or 0
	local hu = tonumber(s.homingUntil) or 0
	if hu > now then
		return "homing", hu - now
	end
	if s.intro then
		return "intro", 0
	end
	local tubes = tostring(s.tubes or "")
	if (tonumber(s.load) or 0) > 0 or string.find(tubes, "1", 1, true) ~= nil then
		return "locked", 0
	end
	local na = tonumber(s.nextAt) or 0
	if na > now then
		return "cooldown", na - now
	end
	return "ready", 0
end

function HudMath.fill(load: number, cap: number): number
	return if cap > 0 then math.clamp(load / cap, 0, 1) else 0
end

return HudMath
