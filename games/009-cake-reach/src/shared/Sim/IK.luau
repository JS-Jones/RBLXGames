--!strict
--[[
	IK: the shared rig's pure maths (gameplay engineer). No instances: tests call these directly.

	IK.rig(cfg): Rig                      the rig's fixed points from Config (hip, upright shoulder, belly)
	IK.clampTarget(rig, target): Vector3  where the hand may actually go: inside reach, above the floor, outside the
	                                      belly, never behind the chair
	IK.solve(rig, hand, look): Pose       the seated body for a hand position: torso lean, shoulder, elbow, head and
	                                      mouth. look = the point the head faces.
	Pose = { hip, torsoDir, shoulder, elbow, hand, head, headLook, mouth, lean (degrees), stretch (0..1) }
]]

local IK = {}

export type Rig = {
	hip: Vector3,
	torsoLen: number,
	upper: number,
	fore: number,
	arm: number,
	side: number,
	maxLean: number,
	belly: Vector3,
	bellyR: number,
	handR: number,
	slack: number,
}

export type Pose = {
	hip: Vector3,
	torsoDir: Vector3,
	shoulder: Vector3,
	elbow: Vector3,
	hand: Vector3,
	head: Vector3,
	headLook: Vector3,
	mouth: Vector3,
	lean: number,
	stretch: number,
}

local UP = Vector3.new(0, 1, 0)
local HEAD_UP = 1.15 -- head centre above the shoulder line
local HEAD_R = 0.95

function IK.rig(cfg: any): Rig
	return {
		hip = Vector3.new(cfg.HipX, cfg.HipY, cfg.HipZ),
		torsoLen = cfg.TorsoLen,
		upper = cfg.UpperArm,
		fore = cfg.ForeArm,
		arm = cfg.UpperArm + cfg.ForeArm,
		side = cfg.ShoulderSide,
		maxLean = math.rad(cfg.MaxLean),
		belly = Vector3.new(cfg.BellyX, cfg.BellyY, cfg.HipZ),
		bellyR = cfg.BellyR,
		handR = cfg.HandRadius,
		slack = cfg.ReachSlack,
	}
end

-- Rotate `UP` toward `toward` by angle a (radians), staying in the plane they span.
local function tilt(toward: Vector3, a: number): Vector3
	local flat = toward - UP * toward:Dot(UP)
	if flat.Magnitude < 1e-4 then
		flat = Vector3.new(-1, 0, 0)
	end
	flat = flat.Unit
	return UP * math.cos(a) + flat * math.sin(a)
end

-- The shoulder for a torso direction: the reaching shoulder sits toward the camera (+Z), turned with the lean.
local function shoulderOf(r: Rig, dir: Vector3): Vector3
	local base = r.hip + dir * r.torsoLen
	-- side offset perpendicular to the lean plane, always toward +Z
	return base + Vector3.new(0, 0, r.side)
end

-- The smallest lean that lets the arm reach `hand` (plus a little natural lean toward far things).
local function leanFor(r: Rig, hand: Vector3): (number, Vector3)
	local to = hand - r.hip
	local need = function(a: number): number
		local s = shoulderOf(r, tilt(to, a))
		return (hand - s).Magnitude - r.arm * 0.98
	end
	local a: number
	if need(0) <= 0 then
		a = 0
	elseif need(r.maxLean) > 0 then
		a = r.maxLean
	else
		local lo, hi = 0, r.maxLean
		for _ = 1, 14 do
			local mid = (lo + hi) / 2
			if need(mid) > 0 then
				lo = mid
			else
				hi = mid
			end
		end
		a = hi
	end
	-- a natural extra lean toward far or low things, up to 12 degrees
	local dist = to.Magnitude
	local extra = math.clamp((dist - r.arm * 0.6) / r.arm, 0, 1) * math.rad(12)
	a = math.min(r.maxLean, a + extra)
	return a, tilt(to, a)
end

function IK.clampTarget(r: Rig, target: Vector3): Vector3
	local t = target
	-- never behind the chair or through the back wall, never far toward the camera
	t = Vector3.new(math.min(t.X, r.hip.X + 0.6), t.Y, math.clamp(t.Z, -4.3, 3.8))
	-- inside reach: lean as far as allowed, then keep within the arm
	for _ = 1, 2 do
		local _, dir = leanFor(r, t)
		local s = shoulderOf(r, dir)
		local off = t - s
		local maxLen = r.arm * r.slack
		if off.Magnitude > maxLen then
			-- pull it in across the screen and keep its depth (the depth is what the player pointed at)
			local dz = math.clamp(off.Z, -maxLen * 0.95, maxLen * 0.95)
			local flat = Vector3.new(off.X, off.Y, 0)
			local allowed = math.sqrt(math.max(0, maxLen * maxLen - dz * dz))
			if flat.Magnitude > 1e-4 then
				flat = flat.Unit * math.min(flat.Magnitude, allowed)
			end
			t = s + flat + Vector3.new(0, 0, dz)
		end
	end
	-- above the floor
	if t.Y < r.handR + 0.02 then
		t = Vector3.new(t.X, r.handR + 0.02, t.Z)
	end
	-- outside the belly, and never behind the chair (resolved together: push over or under the belly)
	local limitX = r.hip.X + 0.6
	local minB = r.bellyR + r.handR + 0.05
	local b = t - r.belly
	if b.Magnitude < minB then
		t = r.belly + (if b.Magnitude > 1e-4 then b.Unit else Vector3.new(-1, 0, 0)) * minB
	end
	t = Vector3.new(math.min(t.X, limitX), t.Y, t.Z)
	local dx, dz = t.X - r.belly.X, t.Z - r.belly.Z
	local rest = minB * minB - dx * dx - dz * dz
	if rest > 0 and math.abs(t.Y - r.belly.Y) < math.sqrt(rest) then
		local up = r.belly.Y + math.sqrt(rest)
		local down = r.belly.Y - math.sqrt(rest)
		t = Vector3.new(t.X, if t.Y < r.belly.Y and down >= r.handR + 0.02 then down else up, t.Z)
	end
	return t
end

-- Two-bone IK with the elbow bending down and out (away from the body).
local function elbowOf(r: Rig, s: Vector3, h: Vector3): (Vector3, number)
	local d = h - s
	local len = d.Magnitude
	local a, b = r.upper, r.fore
	local reach = math.clamp(len, math.abs(a - b) + 1e-3, a + b - 1e-3)
	local dir = if len > 1e-4 then d / len else Vector3.new(-1, 0, 0)
	local x = (a * a - b * b + reach * reach) / (2 * reach)
	local y = math.sqrt(math.max(0, a * a - x * x))
	-- bend direction: down and slightly out toward the camera, perpendicular to the arm
	local hint = Vector3.new(0.35, -1, 0.45)
	local perp = hint - dir * hint:Dot(dir)
	if perp.Magnitude < 1e-4 then
		perp = Vector3.new(0, 0, 1)
	end
	perp = perp.Unit
	local stretch = math.clamp(len / (a + b), 0, 1)
	if len >= a + b then
		return s + dir * a, 1
	end
	return s + dir * x + perp * y, stretch
end

function IK.solve(r: Rig, hand: Vector3, look: Vector3): Pose
	local lean, dir = leanFor(r, hand)
	local s = shoulderOf(r, dir)
	local e, stretch = elbowOf(r, s, hand)
	local head = r.hip + dir * (r.torsoLen + HEAD_UP)
	local face = look - head
	-- the head turns toward the look point, but the neck only turns so far from facing -X
	local flatFace = Vector3.new(face.X, face.Y, face.Z)
	if flatFace.Magnitude < 1e-4 then
		flatFace = Vector3.new(-1, 0, 0)
	end
	local f = flatFace.Unit
	local fwd = Vector3.new(-1, 0, 0)
	if f:Dot(fwd) < 0.2 then
		f = (f + fwd * (0.2 - f:Dot(fwd)) * 2).Unit
	end
	local mouth = head + f * HEAD_R + Vector3.new(0, -0.3, 0)
	return {
		hip = r.hip,
		torsoDir = dir,
		shoulder = s,
		elbow = e,
		hand = hand,
		head = head,
		headLook = f,
		mouth = mouth,
		lean = math.deg(lean),
		stretch = stretch,
	}
end

return IK
