--!strict
--[[
	StationPose rev 2: the AFK station poses as joint Transform CFrames (owner: ui-engineer, client-only visual;
	contract §1.8). Pure: no services, no Instances. QA can require it headlessly.

	StationPose.fill(out, rig: "R15" | "R6", kind: "Run" | "Lift", t: number): writes { [jointName]: CFrame } into out
	                         (the caller clears and reuses out, so the per-frame loop allocates no tables).
	StationPose.transforms(rig, kind, t): a fresh table (tests and one-offs). Unknown kinds or rigs give {} (no pose).
		Run  (treadmill): a run at 1.4 strides/s (2.8 footfalls/s): a 10 deg forward lean, thighs swing -30..+70 deg with
		     a high knee on the forward swing, arms pumping opposite at ~90 deg elbows, a hip/shoulder counter-twist and
		     a bounce on every footfall.
		Lift (weight rack): a push press, one rep per 1.8 s: a knee dip at the front rack (bar at the chin), drive the
		     bar overhead, a strain hold at lockout (arms tremble, head up), lower back to the rack.
	R15 joints work for both Motor6D and AnimationConstraint rigs (same names and frames; Roblox's avatar joint upgrade
	makes R15 joints AnimationConstraints). R6: shoulders, hips (and the RootJoint on the Lift dip).
	StationPose.Rate[kind]  cycles per second.     StationPose.Beat[kind]  tick sounds per second (footfalls / reps).
	StationPose.phase(kind, t): 0..1 within the current cycle.
	StationPose.press(p): 0 (rack) .. 1 (overhead) for a Lift phase p.  StationPose.StrainAt: the Lift phase where the
	strain hold starts (the client fires its strain sparkle when a lifter's phase crosses it).
	StationPose.aim(dx, dy, dz): the minimal rotation taking a hanging limb (0, -1, 0) to the direction (dx, dy, dz).
]]

local StationPose = {}

local rad = math.rad
local sin = math.sin
local cos = math.cos
local pi = math.pi
local max = math.max
local abs = math.abs

StationPose.Rate = { Run = 1.4, Lift = 1 / 1.8 }
StationPose.Beat = { Run = 2.8, Lift = 1 / 1.8 }
StationPose.StrainAt = 0.36

function StationPose.phase(kind: string, t: number): number
	local r = StationPose.Rate[kind]
	if not r then
		return 0
	end
	return (t * r) % 1
end

function StationPose.aim(dx: number, dy: number, dz: number): CFrame
	local m = math.sqrt(dx * dx + dy * dy + dz * dz)
	if m < 1e-6 then
		return CFrame.identity
	end
	dx, dy, dz = dx / m, dy / m, dz / m
	-- axis = (0, -1, 0) x d = (-dz, 0, dx); angle = acos(-dy)
	local ax, az = -dz, dx
	local am = math.sqrt(ax * ax + az * az)
	if am < 1e-6 then
		return if dy < 0 then CFrame.identity else CFrame.Angles(pi, 0, 0)
	end
	return CFrame.fromAxisAngle(Vector3.new(ax / am, 0, az / am), math.acos(math.clamp(-dy, -1, 1)))
end
local aim = StationPose.aim

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- Lift: 0 rack -> drive (0.12..0.36) -> 1 hold (strain) -> lower (0.60..0.88) -> 0 rest
function StationPose.press(p: number): number
	if p < 0.12 then
		return 0
	elseif p < StationPose.StrainAt then
		return smooth((p - 0.12) / (StationPose.StrainAt - 0.12))
	elseif p < 0.6 then
		return 1
	elseif p < 0.88 then
		return 1 - smooth((p - 0.6) / 0.28)
	end
	return 0
end

-- the knee dip before the drive: 0 -> 1 -> 0 over p 0..0.16
local function dip(p: number): number
	return if p < 0.16 then sin(pi * p / 0.16) else 0
end

-- front rack (elbows forward and out, bar at the chin) and lockout directions of the RIGHT upper arm
local RACK_X, RACK_Y, RACK_Z = 0.5, -0.45, -0.74
local TOP_X, TOP_Y, TOP_Z = 0.3, 0.95, -0.04

local function r15(out: { [string]: CFrame }, kind: string, t: number)
	local p = StationPose.phase(kind, t)
	if kind == "Run" then
		local a = p * 2 * pi
		local s, c = sin(a), cos(a)
		out.Root = CFrame.new(0, 0.22 * abs(s) - 0.06, 0) * CFrame.Angles(-rad(10), rad(5) * s, 0)
		out.Waist = CFrame.Angles(rad(2), -rad(10) * s, 0)
		out.Neck = CFrame.Angles(rad(8), rad(4) * s, 0)
		out.RightHip = CFrame.Angles(rad(20 + 50 * s), 0, 0)
		out.LeftHip = CFrame.Angles(rad(20 - 50 * s), 0, 0)
		-- the knee folds on the forward (recovery) swing: high knees
		out.RightKnee = CFrame.Angles(-rad(15 + 85 * max(0, c)), 0, 0)
		out.LeftKnee = CFrame.Angles(-rad(15 + 85 * max(0, -c)), 0, 0)
		out.RightAnkle = CFrame.Angles(-rad(12) * max(0, c), 0, 0)
		out.LeftAnkle = CFrame.Angles(-rad(12) * max(0, -c), 0, 0)
		out.RightShoulder = CFrame.Angles(rad(10) - rad(55) * s, 0, rad(6))
		out.LeftShoulder = CFrame.Angles(rad(10) + rad(55) * s, 0, -rad(6))
		out.RightElbow = CFrame.Angles(rad(85 + 15 * s), 0, 0)
		out.LeftElbow = CFrame.Angles(rad(85 - 15 * s), 0, 0)
	elseif kind == "Lift" then
		local u = StationPose.press(p)
		local d = dip(p)
		local strain = if p >= StationPose.StrainAt and p < 0.6 then 1 else 0
		local shake = rad(2.5) * strain * sin(t * 2 * pi * 9)
		local dx = RACK_X + (TOP_X - RACK_X) * u
		local dy = RACK_Y + (TOP_Y - RACK_Y) * u
		local dz = RACK_Z + (TOP_Z - RACK_Z) * u
		out.RightShoulder = aim(dx, dy, dz) * CFrame.Angles(0, 0, shake)
		out.LeftShoulder = aim(-dx, dy, dz) * CFrame.Angles(0, 0, shake)
		local elbow = rad(140 - 137 * u)
		out.RightElbow = CFrame.Angles(elbow, 0, 0)
		out.LeftElbow = CFrame.Angles(elbow, 0, 0)
		out.RightWrist = CFrame.Angles(-rad(30) * (1 - u), 0, 0)
		out.LeftWrist = CFrame.Angles(-rad(30) * (1 - u), 0, 0)
		-- head back to clear the bar, then up at it during the strain
		out.Neck = CFrame.Angles(rad(6 + 14 * u) + shake * 0.5, 0, 0)
		out.Waist = CFrame.Angles(rad(4) * u, 0, 0)
		out.Root = CFrame.new(0, -0.3 * d + 0.04 * strain, 0)
		local h = rad(28) * d
		out.RightHip = CFrame.Angles(h, 0, 0)
		out.LeftHip = CFrame.Angles(h, 0, 0)
		out.RightKnee = CFrame.Angles(-2 * h, 0, 0)
		out.LeftKnee = CFrame.Angles(-2 * h, 0, 0)
		out.RightAnkle = CFrame.Angles(h, 0, 0)
		out.LeftAnkle = CFrame.Angles(h, 0, 0)
	end
end

local function r6(out: { [string]: CFrame }, kind: string, t: number)
	local p = StationPose.phase(kind, t)
	-- R6 limb joints are rotated 90 deg about Y: a forward swing is about the local Z axis (right +, left -).
	if kind == "Run" then
		local swing = rad(50) * sin(p * 2 * pi)
		out["Right Hip"] = CFrame.Angles(0, 0, swing)
		out["Left Hip"] = CFrame.Angles(0, 0, swing)
		out["Right Shoulder"] = CFrame.Angles(0, 0, -swing)
		out["Left Shoulder"] = CFrame.Angles(0, 0, -swing)
	elseif kind == "Lift" then
		local u = StationPose.press(p)
		local strain = if p >= StationPose.StrainAt and p < 0.6 then 1 else 0
		local lift = rad(75 + 100 * u) + rad(2.5) * strain * sin(t * 2 * pi * 9)
		out["Right Shoulder"] = CFrame.Angles(0, 0, lift)
		out["Left Shoulder"] = CFrame.Angles(0, 0, -lift)
		-- RootJoint's frame has parent-up = local +Z
		out.RootJoint = CFrame.new(0, 0, -0.25 * dip(p))
	end
end

function StationPose.fill(out: { [string]: CFrame }, rig: string, kind: string, t: number)
	if rig == "R6" then
		r6(out, kind, t)
	elseif rig == "R15" then
		r15(out, kind, t)
	end
end

function StationPose.transforms(rig: string, kind: string, t: number): { [string]: CFrame }
	local out: { [string]: CFrame } = {}
	StationPose.fill(out, rig, kind, t)
	return out
end

return StationPose
