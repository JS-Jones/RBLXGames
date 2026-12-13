--!strict
--[[
	PowerPose: the Supersize power-up as Motor6D / AnimationConstraint Transforms (owner 2026-12-13: "some sort of
	animation and effect for when people supersize"). Pure: no services, no Instances (tests/91 checks it headlessly).
	One shot of PowerPose.Length s (u = seconds since the Supersize):
	  0.00-0.55  gather: a deep crouch, fists pulled to the hips, chest down, head down
	  0.55-0.80  burst: spring up onto the toes, arms thrown up in a wide V, head back (the shockwave moment)
	  0.80-2.10  roar: arms high, a fast power shake, a slight rise
	  2.10-2.60  settle: everything eases back to identity (the Animator takes over)

	PowerPose.fill(out, rig: "R15" | "R6", u: number)   writes { [jointName]: CFrame } into out (empty after Length)
	PowerPose.transforms(rig, u): { [jointName]: CFrame }
	PowerPose.Length = 2.6   PowerPose.BurstAt = 0.55 (the effect sync point)
]]

local StationPose = require(script.Parent.StationPose)

local PowerPose = {}
PowerPose.Length = 2.6
PowerPose.BurstAt = 0.55

local rad, sin, pi = math.rad, math.sin, math.pi
local aim = StationPose.aim

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- crouch (0..1) and arms-up (0..1) weights for time u
local function weights(u: number): (number, number, number)
	local crouch, up, shake
	if u < 0.55 then
		crouch, up = smooth(u / 0.45), 0
	elseif u < 0.8 then
		local k = smooth((u - 0.55) / 0.25)
		crouch, up = 1 - k, k
	elseif u < 2.1 then
		crouch, up = 0, 1
	else
		crouch, up = 0, 1 - smooth((u - 2.1) / 0.5)
	end
	shake = if u >= 0.8 and u < 2.1 then sin(u * 2 * pi * 11) else 0
	return crouch, up, shake
end

function PowerPose.fill(out: { [string]: CFrame }, rig: string, u: number)
	if u ~= u or u < 0 or u >= PowerPose.Length then
		return
	end
	local c, a, s = weights(u)
	local jolt = rad(3) * s * a
	if rig == "R15" then
		-- root: down in the crouch, a hop at the burst
		local hop = if u >= 0.55 and u < 0.95 then 0.5 * sin(pi * (u - 0.55) / 0.4) else 0
		out.Root = CFrame.new(0, -0.9 * c + hop + 0.1 * a, 0) * CFrame.Angles(-rad(18) * c, 0, 0)
		out.Waist = CFrame.Angles(-rad(14) * c + rad(8) * a + jolt, 0, 0)
		out.Neck = CFrame.Angles(-rad(20) * c + rad(22) * a + jolt, 0, 0)
		local h = rad(70) * c
		out.RightHip = CFrame.Angles(h, 0, rad(8) * c)
		out.LeftHip = CFrame.Angles(h, 0, -rad(8) * c)
		out.RightKnee = CFrame.Angles(-2 * h, 0, 0)
		out.LeftKnee = CFrame.Angles(-2 * h, 0, 0)
		out.RightAnkle = CFrame.Angles(h - rad(15) * a, 0, 0)
		out.LeftAnkle = CFrame.Angles(h - rad(15) * a, 0, 0)
		-- arms: fists at the hips (down, back, out) -> a wide V overhead
		local dx = 0.35 + 0.35 * a
		local dy = -0.9 + 1.75 * a
		local dz = 0.35 * c - 0.1 * a
		out.RightShoulder = aim(dx, dy, dz) * CFrame.Angles(0, 0, jolt)
		out.LeftShoulder = aim(-dx, dy, dz) * CFrame.Angles(0, 0, -jolt)
		local elbow = rad(100) * c + rad(10) * a
		out.RightElbow = CFrame.Angles(elbow, 0, 0)
		out.LeftElbow = CFrame.Angles(elbow, 0, 0)
		out.RightWrist = CFrame.Angles(-rad(20) * c, 0, 0)
		out.LeftWrist = CFrame.Angles(-rad(20) * c, 0, 0)
	elseif rig == "R6" then
		-- R6 limb joints swing forward about local Z (right +, left -); RootJoint's parent-up = local +Z
		local hop = if u >= 0.55 and u < 0.95 then 0.5 * sin(pi * (u - 0.55) / 0.4) else 0
		out.RootJoint = CFrame.new(0, 0, -0.6 * c + hop) * CFrame.Angles(rad(15) * c, 0, 0)
		local h = rad(60) * c
		out["Right Hip"] = CFrame.Angles(0, 0, h)
		out["Left Hip"] = CFrame.Angles(0, 0, -h)
		local arm = -rad(25) * c + rad(165) * a + jolt
		out["Right Shoulder"] = CFrame.Angles(0, 0, arm) * CFrame.Angles(rad(25) * a, 0, 0)
		out["Left Shoulder"] = CFrame.Angles(0, 0, -arm) * CFrame.Angles(rad(25) * a, 0, 0)
		out.Neck = CFrame.Angles(-rad(20) * a + rad(15) * c, 0, 0)
	end
end

function PowerPose.transforms(rig: string, u: number): { [string]: CFrame }
	local out: { [string]: CFrame } = {}
	PowerPose.fill(out, rig, u)
	return out
end

return PowerPose
