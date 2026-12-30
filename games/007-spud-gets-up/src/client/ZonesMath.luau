--!strict
--[[
	ZonesMath: which built zones are parented into the world (ui-engineer; contract 6 "Streaming"). PURE.
	The camera's zone and its neighbours are in; the others stay built but parented to nil. The camera's zone only
	changes once the camera is Band studs past the zone line (hysteresis), so hovering on a line never thrashes.

	ZonesMath.zoneAt(zones, y): number              zones = house.json zones { n, y0, y1 }; below zone 1 = 0 (prologue)
	ZonesMath.camZone(zones, y, current?, band?): number
	ZonesMath.want(zones, camZone): { [number]: boolean }   the zone numbers to parent (camZone - 1 .. camZone + 1)
	ZonesMath.Band = 40
]]

local ZonesMath = {}

ZonesMath.Band = 40

function ZonesMath.zoneAt(zones: { any }, y: number): number
	local n = 0
	for _, z in zones do
		if z.n >= 1 and y >= z.y0 then
			n = math.max(n, z.n)
		end
	end
	return n
end

local function find(zones: { any }, n: number): any
	for _, z in zones do
		if z.n == n then
			return z
		end
	end
	return nil
end

function ZonesMath.camZone(zones: { any }, y: number, current: number?, band: number?): number
	local b = band or ZonesMath.Band
	local raw = ZonesMath.zoneAt(zones, y)
	if current == nil or raw == current then
		return raw
	end
	local z = find(zones, current)
	if not z then
		return raw
	end
	local lo = if current >= 1 then z.y0 - b else -math.huge
	local hi = if current >= 1 then z.y1 + b else b
	if y >= lo and y <= hi then
		return current
	end
	return raw
end

function ZonesMath.want(zones: { any }, camZone: number): { [number]: boolean }
	local out = {}
	for _, z in zones do
		if math.abs(z.n - camZone) <= 1 then
			out[z.n] = true
		end
	end
	return out
end

return ZonesMath
