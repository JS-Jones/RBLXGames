--!strict
--[[
	IK: the shared rig's pure maths (gameplay engineer). No instances: tests call these directly.

	IK.rig(cfg): Rig                      the rig's fixed points from Config (hip, lean pivot at the seat's front
	                                      edge, shoulder, belly, mouth); the whole body leans about the pivot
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
	pivot: Vector3,
	mouth: Vector3,
	handR: number,
	slack: number,
}

export type Pose = {
	hip: Vector3,
	belly: Vector3,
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
local HEAD_UP = 1.6 -- head centre above the shoulder line

function IK.rig(cfg: any): Rig
	return {
		hip = Vector3.new(cfg.HipX, cfg.HipY, cfg.HipZ),
		torsoLen = cfg.TorsoLen,
		upper = cfg.UpperArm,
		fore = cfg.ForeArm,
		arm = cfg.UpperArm + cfg.ForeArm,
		side = cfg.ShoulderSide,
		maxLean = math.rad(cfg.MaxLean),
		belly = Vector3.new(cfg.HipX - cfg.BellyForward, cfg.HipY + cfg.BellyUp, cfg.HipZ),
		pivot = Vector3.new(cfg.HipX - cfg.LeanPivotForward, cfg.LeanPivotY, cfg.HipZ),
		mouth = Vector3.new(cfg.HipX - cfg.MouthForward, cfg.HipY + cfg.MouthUp, cfg.HipZ),
		bellyR = cfg.BellyR,
		handR = cfg.HandRadius,
		slack = cfg.ReachSlack,
	}
end

-- The body leans as one piece about the seat's front edge (r.pivot), tipping toward `flat` by angle a.
local function lean(r: Rig, q: Vector3, flat: Vector3, a: number): Vector3
	local v = q - r.pivot
	local vu = v.Y
	local vf = v:Dot(flat)
	local vp = v - UP * vu - flat * vf
	return r.pivot + (UP * math.cos(a) + flat * math.sin(a)) * vu + (flat * math.cos(a) - UP * math.sin(a)) * vf + vp
end

local function flatOf(to: Vector3): Vector3
	local f = Vector3.new(to.X, 0, to.Z)
	return if f.Magnitude < 1e-4 then Vector3.new(-1, 0, 0) else f.Unit
end

-- The reaching shoulder at a lean (toward the camera, +Z, by r.side).
local function shoulderAt(r: Rig, flat: Vector3, a: number): Vector3
	return lean(r, r.hip + Vector3.new(0, r.torsoLen, r.side), flat, a)
end

-- The smallest lean that lets the arm reach `hand` (plus a little natural lean toward far things).
local function leanFor(r: Rig, hand: Vector3): (number, Vector3)
	local to = hand - r.hip
	local flat = flatOf(to)
	local need = function(a: number): number
		return (hand - shoulderAt(r, flat, a)).Magnitude - r.arm * 0.98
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
	local dist = to.Magnitude
	local extra = math.clamp((dist - r.arm * 0.6) / r.arm, 0, 1) * math.rad(12)
	a = math.min(r.maxLean, a + extra)
	return a, flat
end

function IK.clampTarget(r: Rig, target: Vector3): Vector3
	local t = target
	-- never behind the chair or through the back wall, never far toward the camera
	t = Vector3.new(math.min(t.X, r.hip.X + 0.6), t.Y, math.clamp(t.Z, -4.3, 3.8))
	-- inside reach: lean as far as allowed, then keep within the arm
	for _ = 1, 2 do
		local la0, lf0 = leanFor(r, t)
		local s = shoulderAt(r, lf0, la0)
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
	local la, lf = leanFor(r, t)
	local belly = lean(r, r.belly, lf, la)
	local b = t - belly
	if b.Magnitude < minB then
		t = belly + (if b.Magnitude > 1e-4 then b.Unit else Vector3.new(-1, 0, 0)) * minB
	end
	t = Vector3.new(math.min(t.X, limitX), t.Y, t.Z)
	local dx, dz = t.X - belly.X, t.Z - belly.Z
	local rest = minB * minB - dx * dx - dz * dz
	if rest > 0 and math.abs(t.Y - belly.Y) < math.sqrt(rest) then
		local up = belly.Y + math.sqrt(rest)
		local down = belly.Y - math.sqrt(rest)
		t = Vector3.new(t.X, if t.Y < belly.Y and down >= r.handR + 0.02 then down else up, t.Z)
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
	local a, flat = leanFor(r, hand)
	local s = shoulderAt(r, flat, a)
	local e, stretch = elbowOf(r, s, hand)
	local dir = UP * math.cos(a) + flat * math.sin(a)
	local hip = lean(r, r.hip, flat, a)
	local head = lean(r, r.hip + Vector3.new(0, r.torsoLen + HEAD_UP, 0), flat, a)
	local face = look - head
	if face.Magnitude < 1e-4 then
		face = Vector3.new(-1, 0, 0)
	end
	local f = face.Unit
	local fwd = Vector3.new(-1, 0, 0)
	if f:Dot(fwd) < 0.2 then
		f = (f + fwd * (0.2 - f:Dot(fwd)) * 2).Unit
	end
	return {
		hip = hip,
		torsoDir = dir,
		shoulder = s,
		elbow = e,
		hand = hand,
		head = head,
		headLook = f,
		mouth = lean(r, r.mouth, flat, a),
		belly = lean(r, r.belly, flat, a),
		lean = math.deg(a),
		stretch = stretch,
	}
end

return IK
