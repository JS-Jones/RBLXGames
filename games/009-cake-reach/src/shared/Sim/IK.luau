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
	face: number,
	hip: Vector3,
	torsoLen: number,
	upper: number,
	fore: number,
	arm: number,
	side: number,
	maxLean: number,
	give: number,
	tuck: number,
	belly: Vector3,
	bellyR: number,
	pivot: Vector3,
	mouth: Vector3,
	handR: number,
	slack: number,
}

export type Pose = {
	face: number,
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

-- x = where the hip is (Config.HipX if nil); face = -1 (left, toward the table) or 1 (right). Everything below works
-- facing left; facing right is the same, mirrored about the hip.
function IK.rig(cfg: any, x: number?, face: number?): Rig
	local hx = x or cfg.HipX
	return {
		face = face or -1,
		hip = Vector3.new(hx, cfg.HipY, cfg.HipZ),
		torsoLen = cfg.TorsoLen,
		upper = cfg.UpperArm,
		fore = cfg.ForeArm,
		arm = (cfg.UpperArm + cfg.ForeArm) * (cfg.ArmStretch or 1), -- the longest reach
		side = cfg.ShoulderSide,
		maxLean = math.rad(cfg.MaxLean),
		give = cfg.ArmStretch or 1,
		tuck = cfg.ArmTuck or 1,
		belly = Vector3.new(hx - cfg.BellyForward, cfg.HipY + cfg.BellyUp, cfg.HipZ),
		pivot = Vector3.new(hx - cfg.LeanPivotForward, cfg.LeanPivotY, cfg.HipZ),
		mouth = Vector3.new(hx - cfg.MouthForward, cfg.HipY + cfg.MouthUp, cfg.HipZ),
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

local function smooth(e0: number, e1: number, x: number): number
	local t = math.clamp((x - e0) / (e1 - e0), 0, 1)
	return t * t * (3 - 2 * t)
end

-- How far back the hand may go at a height: over his lap and head, but never down beside or behind the chair.
local function backLimit(r: Rig, y: number): number
	return r.hip.X - 2.2 + 2.2 * smooth(0.7, 2.4, y)
end

local function clampLeft(r: Rig, target: Vector3): Vector3
	local t = target
	-- never behind the chair or through the back wall, never far toward the camera
	t = Vector3.new(math.min(t.X, backLimit(r, t.Y)), t.Y, math.clamp(t.Z, -4.3, 3.8))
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
	local limitX = backLimit(r, t.Y)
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

-- Two-bone IK with a soft elbow: the arm keeps its length over most of the reach, gives a little at full stretch
-- (r.give) and draws in a little when the hand is close (r.tuck), so the elbow never folds to a sharp corner. It bends
-- out to his side and slightly down; for a hand near the floor the arm is one line past his knee. Measured against the
-- body, lap and shins over the whole reach: the arm stays outside them.
local function elbowOf(r: Rig, s: Vector3, h: Vector3): (Vector3, number)
	local d = h - s
	local len = d.Magnitude
	local rest = r.upper + r.fore
	local k = if len > rest * 0.98 then math.min(len / (rest * 0.98), r.give) else math.clamp(len / (rest * 0.86), r.tuck, 1)
	local a, b = r.upper * k, r.fore * k
	local reach = math.clamp(len, math.abs(a - b) + 1e-3, a + b - 1e-3)
	local dir = if len > 1e-4 then d / len else Vector3.new(-1, 0, 0)
	local x = (a * a - b * b + reach * reach) / (2 * reach)
	local y = math.sqrt(math.max(0, a * a - x * x))
	local side = if r.side >= 0 then Vector3.zAxis else -Vector3.zAxis
	local out = side - dir * side:Dot(dir)
	if out.Magnitude < 1e-3 then
		out = UP - dir * UP:Dot(dir)
	end
	out = out.Unit
	-- "up" across the arm, always the world's up (a little forward, so it never flips as the hand passes overhead)
	local lift = Vector3.new(-0.25, 1, 0)
	local up = lift - dir * lift:Dot(dir)
	up = if up.Magnitude > 1e-3 then up.Unit else out
	local ang = math.rad(-12 * smooth(1, 3.5, h.Y))
	local bend = out * math.cos(ang) + up * math.sin(ang)
	return s + dir * x + bend.Unit * y, math.clamp(len / rest, 0, 1)
end

local function mirror(r: Rig, v: Vector3): Vector3
	return Vector3.new(2 * r.hip.X - v.X, v.Y, v.Z)
end

function IK.clampTarget(r: Rig, target: Vector3): Vector3
	return if r.face > 0 then mirror(r, clampLeft(r, mirror(r, target))) else clampLeft(r, target)
end

local function solveLeft(r: Rig, hand: Vector3, look: Vector3): Pose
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
		face = -1,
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

function IK.solve(r: Rig, hand: Vector3, look: Vector3): Pose
	if r.face <= 0 then
		return solveLeft(r, hand, look)
	end
	local p = solveLeft(r, mirror(r, hand), mirror(r, look))
	local out: any = table.clone(p :: any)
	for _, k in { "hip", "shoulder", "elbow", "hand", "head", "mouth", "belly" } do
		out[k] = mirror(r, out[k])
	end
	for _, k in { "torsoDir", "headLook" } do
		out[k] = Vector3.new(-out[k].X, out[k].Y, out[k].Z)
	end
	out.face = 1
	return out
end

return IK
