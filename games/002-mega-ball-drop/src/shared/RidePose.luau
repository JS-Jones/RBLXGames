--!strict
--[[
	RidePose: the slide ride pose as joint Transform CFrames (owner: ui-engineer, client-only visual; contract §1.6).
	Pure: no services, no Instances (QA requires it headlessly).

	RidePose.fill(out, rig: "R15" | "R6", t: number, bank: number)   writes { [jointName]: CFrame } into out
	RidePose.transforms(rig, t, bank): a fresh table (tests).
		Seated on the slide: the hips drop to the slide surface, legs out in front (knees soft), leaning back a little;
		both arms up in a "wheee" V that waves (the arms swing out of phase), a little bounce from the ride, and the
		whole body leans into the turns (bank, radians: + = lean left). The head stays nearer level than the body.
		R15 (Motor6D or AnimationConstraint joints, same names); R6: RootJoint, hips and shoulders.
	RidePose.bank(yawRate): the target lean (radians, clamped to +-0.45) for a turn rate in rad/s (+ = turning left).
	RidePose.Drop: how far the hips drop (studs) to sit.
]]

local StationPose = require(script.Parent.StationPose)

local RidePose = {}

local rad = math.rad
local sin = math.sin
local abs = math.abs
local aim = StationPose.aim

RidePose.Drop = 1.65
RidePose.MaxBank = 0.45

function RidePose.bank(yawRate: number): number
	if yawRate ~= yawRate then
		return 0
	end
	return math.clamp(yawRate * 0.35, -RidePose.MaxBank, RidePose.MaxBank)
end

function RidePose.fill(out: { [string]: CFrame }, rig: string, t: number, bank: number)
	if bank ~= bank then
		bank = 0
	end
	bank = math.clamp(bank, -RidePose.MaxBank, RidePose.MaxBank)
	local bounce = 0.12 * abs(sin(t * 8.5))
	local wave = sin(t * 7)
	if rig == "R15" then
		out.Root = CFrame.new(0, -RidePose.Drop + bounce, 0) * CFrame.Angles(rad(14), 0, bank)
		out.Waist = CFrame.Angles(-rad(4), 0, bank * 0.5)
		out.Neck = CFrame.Angles(-rad(8), 0, -bank * 0.8)
		out.RightHip = CFrame.Angles(rad(80), 0, rad(4))
		out.LeftHip = CFrame.Angles(rad(80), 0, -rad(4))
		out.RightKnee = CFrame.Angles(-rad(14), 0, 0)
		out.LeftKnee = CFrame.Angles(-rad(14), 0, 0)
		out.RightAnkle = CFrame.Angles(rad(15), 0, 0)
		out.LeftAnkle = CFrame.Angles(rad(15), 0, 0)
		out.RightShoulder = aim(0.55 + 0.15 * wave, 0.85, -0.12)
		out.LeftShoulder = aim(-(0.55 - 0.15 * wave), 0.85, -0.12)
		out.RightElbow = CFrame.Angles(rad(16 + 12 * wave), 0, 0)
		out.LeftElbow = CFrame.Angles(rad(16 - 12 * wave), 0, 0)
		out.RightWrist = CFrame.Angles(0, 0, rad(20) * wave)
		out.LeftWrist = CFrame.Angles(0, 0, rad(20) * wave)
	elseif rig == "R6" then
		-- RootJoint's frame: parent-up = local +Z, parent-right = local -X (so a left lean is about local Y, negated)
		out.RootJoint = CFrame.new(0, 0, -RidePose.Drop + bounce) * CFrame.Angles(0, -bank, 0)
		out["Right Hip"] = CFrame.Angles(0, 0, rad(85))
		out["Left Hip"] = CFrame.Angles(0, 0, -rad(85))
		out["Right Shoulder"] = CFrame.Angles(-rad(35 + 10 * wave), 0, rad(165))
		out["Left Shoulder"] = CFrame.Angles(-rad(35 - 10 * wave), 0, -rad(165))
	end
end

function RidePose.transforms(rig: string, t: number, bank: number): { [string]: CFrame }
	local out: { [string]: CFrame } = {}
	RidePose.fill(out, rig, t, bank)
	return out
end

return RidePose
