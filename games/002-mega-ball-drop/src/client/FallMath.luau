--!strict
--[[
	FallMath: PURE helpers for the fall feedback and HUD (no services, no Instances). QA can require it headlessly.

	FallMath.Rungs                         { 10, 25, 50, 100, 200, 400, 800 } (GDD §10 combo ladder)
	FallMath.rung(hits): number            index of the highest rung reached (0 = none)
	FallMath.stage(hits): string           "Fall" (1-24) | "Hot" (25-49) | "Blazing" (50+)
	FallMath.rungShake(i): number          0.05 + 0.02 * i, max 0.25 (studs)
	FallMath.plinkPitch(step): number      C-major pentatonic, steps 1..15 = 3 octaves (PlaybackSpeed)
	FallMath.chimePitch(rung): number      one semitone higher per rung
	FallMath.pourPitch(n): number          the glug-pop rises across a pour
	FallMath.binChord(tier): string        "Soft" | "Two" | "Triad" | "Big" (bin tier 1..6)
	FallMath.fitDistance(halfW, halfH, fovDeg, aspect): number   camera distance to frame a box
	FallMath.lerp(a, b, t), FallMath.damp(a, b, rate, dt)
	FallMath.mult(n): string               "0.5", "7.5", "25", "1.2K" (bin labels, weight badges)
	FallMath.ringMult(rings): number       2^rings (owner patch 3; Formula.ringMult when set via FallMath.formula)
	FallMath.upgradeValues(id, level): (now: string, next: string)   effect text values for the panel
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

-- A multiplier for labels: "0.5", "7.5", "1.25", "25", then 1.2K / 3.4M above 1,000 (short form).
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

-- owner patch 3: rings DOUBLE per ring: x2^n ("x2", "x4", "x8" ... "x1024"). Formula.ringMult wins when the shared
-- Formula has it (the server's number); this module stays pure (no requires) for headless tests.
FallMath.formula = nil :: any
function FallMath.ringMult(rings: number): number
	local n = math.max(0, math.floor(rings))
	local F = FallMath.formula
	if type(F) == "table" and type(F.ringMult) == "function" then
		local ok, v = pcall(F.ringMult, n)
		if ok and type(v) == "number" then
			return v
		end
	end
	return 2 ^ n
end

local function num(n: number): string
	if math.abs(n - math.floor(n)) < 1e-6 then
		return tostring(math.floor(n))
	end
	return FallMath.mult(n)
end

function FallMath.upgradeValues(id: string, level: number): (string, string)
	if id == "binPower" then
		return num(1 + 0.25 * (level - 1)), num(1 + 0.25 * level)
	elseif id == "ringReach" then
		return num(0.4 * (level - 1)), num(0.4 * level)
	end
	return num(level), num(level + 1)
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
