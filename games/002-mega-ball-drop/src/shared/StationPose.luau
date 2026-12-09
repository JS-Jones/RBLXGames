--!strict
--[[
	StationPose: the AFK station poses as Motor6D Transform CFrames (owner: ui-engineer, client-only visual; contract §1.8).
	Pure: no services, no Instances. QA can require it headlessly.

	StationPose.transforms(rig: "R15" | "R6", kind: "Run" | "Lift" | "Jacks", t: number): { [jointName]: CFrame }
		Run   (treadmill): a jog at 2.8 strides/s: legs swing +-35 deg, knees bend on the back swing, arms pump opposite.
		Lift  (weight bench): a standing overhead press at 0.9 reps/s: arms from shoulder height to straight up,
		      elbows straighten at the top, a small knee dip at the bottom.
		Jacks (jumping jacks): 1.7 reps/s: arms sweep from the sides to overhead while the legs spread +-18 deg.
		Unknown kinds or rigs return an empty table (no pose).
	Clients apply these in RunService.PreSimulation (after the Animator), like CarryPose.
	StationPose.Rate[kind]: reps (or strides) per second; StationPose.phase(kind, t): 0..1 within the current rep.
]]

local StationPose = {}

local rad = math.rad
local sin = math.sin
local pi = math.pi

StationPose.Rate = { Run = 2.8, Lift = 0.9, Jacks = 1.7 }

function StationPose.phase(kind: string, t: number): number
	local r = StationPose.Rate[kind]
	if not r then
		return 0
	end
	return (t * r) % 1
end

-- 0 -> 1 -> 0 over one rep, eased (a smooth "up and back down")
local function updown(p: number): number
	return 0.5 - 0.5 * math.cos(p * 2 * pi)
end

local function r15(kind: string, t: number): { [string]: CFrame }
	local out: { [string]: CFrame } = {}
	local p = StationPose.phase(kind, t)
	if kind == "Run" then
		local s = sin(p * 2 * pi)
		local swing = rad(35) * s
		out.RightHip = CFrame.Angles(swing, 0, 0)
		out.LeftHip = CFrame.Angles(-swing, 0, 0)
		out.RightKnee = CFrame.Angles(-rad(40) * math.max(0, -s), 0, 0)
		out.LeftKnee = CFrame.Angles(-rad(40) * math.max(0, s), 0, 0)
		out.RightShoulder = CFrame.Angles(-swing * 1.1, 0, 0)
		out.LeftShoulder = CFrame.Angles(swing * 1.1, 0, 0)
		out.RightElbow = CFrame.Angles(rad(70), 0, 0)
		out.LeftElbow = CFrame.Angles(rad(70), 0, 0)
		out.Root = CFrame.new(0, 0.15 * math.abs(s), 0)
	elseif kind == "Lift" then
		local u = updown(p)
		local lift = rad(90 + 80 * u) -- shoulder height -> straight up
		out.RightShoulder = CFrame.Angles(lift, 0, 0) * CFrame.Angles(0, 0, rad(10))
		out.LeftShoulder = CFrame.Angles(lift, 0, 0) * CFrame.Angles(0, 0, -rad(10))
		local elbow = rad(80 * (1 - u))
		out.RightElbow = CFrame.Angles(elbow, 0, 0)
		out.LeftElbow = CFrame.Angles(elbow, 0, 0)
		local dip = rad(14) * (1 - u)
		out.RightHip = CFrame.Angles(dip, 0, 0)
		out.LeftHip = CFrame.Angles(dip, 0, 0)
		out.RightKnee = CFrame.Angles(-dip * 2, 0, 0)
		out.LeftKnee = CFrame.Angles(-dip * 2, 0, 0)
	elseif kind == "Jacks" then
		local u = updown(p)
		local arm = rad(170) * u
		out.RightShoulder = CFrame.Angles(0, 0, arm)
		out.LeftShoulder = CFrame.Angles(0, 0, -arm)
		local leg = rad(18) * u
		out.RightHip = CFrame.Angles(0, 0, leg)
		out.LeftHip = CFrame.Angles(0, 0, -leg)
		out.Root = CFrame.new(0, 0.9 * sin(p * pi), 0)
	end
	return out
end

local function r6(kind: string, t: number): { [string]: CFrame }
	local out: { [string]: CFrame } = {}
	local p = StationPose.phase(kind, t)
	-- R6 limb joints are rotated 90 deg about Y: a forward swing is a rotation about the local Z axis,
	-- a sideways raise about the local X axis.
	if kind == "Run" then
		local swing = rad(35) * sin(p * 2 * pi)
		out["Right Hip"] = CFrame.Angles(0, 0, swing)
		out["Left Hip"] = CFrame.Angles(0, 0, swing)
		out["Right Shoulder"] = CFrame.Angles(0, 0, -swing)
		out["Left Shoulder"] = CFrame.Angles(0, 0, -swing)
	elseif kind == "Lift" then
		local lift = rad(90 + 80 * updown(p))
		out["Right Shoulder"] = CFrame.Angles(0, 0, lift)
		out["Left Shoulder"] = CFrame.Angles(0, 0, -lift)
	elseif kind == "Jacks" then
		local u = updown(p)
		out["Right Shoulder"] = CFrame.Angles(rad(170) * u, 0, 0)
		out["Left Shoulder"] = CFrame.Angles(-rad(170) * u, 0, 0)
		out["Right Hip"] = CFrame.Angles(rad(18) * u, 0, 0)
		out["Left Hip"] = CFrame.Angles(-rad(18) * u, 0, 0)
	end
	return out
end

function StationPose.transforms(rig: string, kind: string, t: number): { [string]: CFrame }
	if rig == "R6" then
		return r6(kind, t)
	elseif rig == "R15" then
		return r15(kind, t)
	end
	return {}
end

return StationPose
