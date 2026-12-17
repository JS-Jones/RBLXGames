--!strict
--[[
	FallMath: PURE helpers for the fall feedback and HUD (no services, no Instances). QA can require it headlessly.
	Forked from game 002 (ring code removed; peg points and the plunge rule added).

	FallMath.Rungs                         { 10, 25, 50, 100, 200, 400, 800 } (002's combo ladder)
	FallMath.rung(hits): number            index of the highest rung reached (0 = none)
	FallMath.stage(hits): string           "Fall" (1-24) | "Hot" (25-49) | "Blazing" (50+)
	FallMath.rungShake(i): number          0.05 + 0.02 * i, max 0.25 (studs)
	FallMath.plinkPitch(step): number      C-major pentatonic, steps 1..15 = 3 octaves (PlaybackSpeed)
	FallMath.chimePitch(rung): number      one semitone higher per rung
	FallMath.pourPitch(n): number          the glug-pop rises across a pour
	FallMath.binChord(tier): string        "Soft" | "Two" | "Triad" | "Big" (bin tier 1..6)
	FallMath.fitDistance(halfW, halfH, fovDeg, aspect): number   camera distance to frame a box
	FallMath.lerp(a, b, t), FallMath.damp(a, b, rate, dt)
	FallMath.mult(n): string               "1.25", "4", "1.2K" (bin labels, gate pops)
	FallMath.Pts                           points per scoring event kind (Sim.Kinds: Peg 2, Kicker 4, Bumper 13 ...)
	FallMath.pts(kind, overrides?): number the points of one scoring event (0 = not scoring)
	FallMath.PlungeMin                     1.0: a Cruise segment at least this long starts the Plunge stage
	FallMath.cruiseLeft(events, i, t0, landT): number   seconds until the event after event i (or the landing)
	FallMath.frameWindow(ys, window): (lo, hi)  the lead cluster: lowest y .. lowest + window (camera framing)
	FallMath.fill(template, params): string  string.format with a params array/map, never errors
]]

local FallMath = {}

FallMath.Rungs = { 10, 25, 50, 100, 200, 400, 800 }

function FallMath.rung(hits: number): number
	local r = 0
	for i, at in FallMath.Rungs do
		if hits >= at then
			r = i
		end
	end
	return r
end

function FallMath.stage(hits: number): string
	if hits >= 50 then
		return "Blazing"
	elseif hits >= 25 then
		return "Hot"
	end
	return "Fall"
end

function FallMath.rungShake(i: number): number
	return math.min(0.05 + 0.02 * i, 0.25)
end

local PENTA = { 0, 2, 4, 7, 9 }

function FallMath.plinkPitch(step: number): number
	local s = math.clamp(math.floor(step), 1, 15) - 1
	local semis = 12 * (s // 5) + PENTA[(s % 5) + 1]
	return 2 ^ (semis / 12)
end

function FallMath.chimePitch(rung: number): number
	return 2 ^ ((math.max(rung, 1) - 1) / 12)
end

function FallMath.pourPitch(n: number): number
	return 0.9 + math.min(n, 40) * 0.015
end

function FallMath.binChord(tier: number): string
	if tier >= 6 then
		return "Big"
	elseif tier >= 5 then
		return "Triad"
	elseif tier >= 3 then
		return "Two"
	end
	return "Soft"
end

function FallMath.fitDistance(halfW: number, halfH: number, fovDeg: number, aspect: number): number
	local tanV = math.tan(math.rad(fovDeg) / 2)
	local a = if aspect > 0 then aspect else 1.78
	return math.max(halfH / tanV, halfW / (tanV * a))
end

function FallMath.lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

function FallMath.damp(a: number, b: number, rate: number, dt: number): number
	return b + (a - b) * math.exp(-rate * dt)
end

function FallMath.mult(n: number): string
	if n ~= n then
		return "0"
	end
	local a = math.abs(n)
	if a >= 1000 then
		local units = { { 1e12, "T" }, { 1e9, "B" }, { 1e6, "M" }, { 1e3, "K" } }
		for _, u in units do
			if a >= u[1] then
				local r = math.floor(n / u[1] * 10) / 10
				return (if r == math.floor(r) then tostring(math.floor(r)) else string.format("%.1f", r)) .. u[2]
			end
		end
	end
	local r = math.floor(n * 100 + 0.5) / 100
	if r == math.floor(r) then
		return tostring(math.floor(r))
	end
	local s = string.format("%.2f", r)
	s = string.gsub(s, "0+$", "")
	return s
end

-- Points per scoring event (GDD §5.8). Kinds are 002's Sim.Kinds, unchanged in rev 005-1.
FallMath.Pts = {
	[2] = 1, -- Peg
	[4] = 1, -- side Kicker
	[13] = 3, -- Bumper
	[14] = 2, -- Spinner
	[15] = 2, -- BouncePad
	[17] = 4, -- Portal
	[18] = 3, -- CometPeg
	[19] = 10, -- VortexIn
	[21] = 5, -- GoldPeg
}

function FallMath.pts(kind: number, overrides: { [number]: number }?): number
	if overrides and type(overrides[kind]) == "number" then
		return overrides[kind]
	end
	return FallMath.Pts[kind] or 0
end

FallMath.PlungeMin = 1.0

-- Seconds from event i to the next event (or to the landing when it is the last one). events[i].t are offsets.
function FallMath.cruiseLeft(events: { any }, i: number, _t0: number, landT: number): number
	local e = events[i]
	if not e then
		return 0
	end
	local nxt = events[i + 1]
	local tEnd = if nxt then nxt.t else landT
	return math.max(0, tEnd - e.t)
end

-- The lead cluster for the camera: the lowest ball up to `window` studs above it.
function FallMath.frameWindow(ys: { number }, window: number): (number, number)
	local lo = math.huge
	for _, y in ys do
		lo = math.min(lo, y)
	end
	if lo == math.huge then
		return 0, 0
	end
	local hi = lo
	for _, y in ys do
		if y <= lo + window then
			hi = math.max(hi, y)
		end
	end
	return lo, hi
end

function FallMath.fill(template: string, params: any): string
	if type(params) ~= "table" then
		if params == nil then
			return template
		end
		params = { params }
	end
	local list = {}
	if #params > 0 then
		for i, v in params do
			list[i] = v
		end
	else
		for _, v in params do
			table.insert(list, v)
		end
	end
	local ok, res = pcall(string.format, template, table.unpack(list))
	return if ok then res else template
end

return FallMath
