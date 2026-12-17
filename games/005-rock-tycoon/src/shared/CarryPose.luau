--!strict
--[[
	CarryPose: the two-arm overhead carry as Motor6D Transform CFrames (owner: gameplay-engineer; contract §1.2). Pure.

	CarryPose.transforms(rig: "R15" | "R6", t: number, carry: number): { [jointName]: CFrame }
		R15 joints: LeftShoulder, RightShoulder, LeftElbow, RightElbow (upper arms up ~165 deg, elbows bent ~35 deg,
		a slight inward roll so the hands meet under the ball). R6: "Left Shoulder", "Right Shoulder".
		Adds a +-3 deg bob (t in seconds). A heavier stack (carry) lowers the arms a little (max 10 deg).
	Clients apply these to every character whose player has Carry > 0, in RunService.PreSimulation, after the Animator.
	carry <= 0 returns an empty table (no pose).
]]

local CarryPose = {}

local rad = math.rad

function CarryPose.transforms(rig: string, t: number, carry: number): { [string]: CFrame }
	local out: { [string]: CFrame } = {}
	if carry <= 0 then
		return out
	end
	local bob = math.sin(t * 7) * 3
	local load = math.min(10, (carry - 1) * 0.5)
	local lift = rad(165 - load + bob)
	if rig == "R6" then
		-- R6 shoulder C0s are rotated 90 deg about Y: raising the arm forward/up is a rotation about the local Z axis
		out["Right Shoulder"] = CFrame.Angles(0, 0, lift)
		out["Left Shoulder"] = CFrame.Angles(0, 0, -lift)
		return out
	end
	local roll = rad(12)
	out.RightShoulder = CFrame.Angles(lift, 0, 0) * CFrame.Angles(0, 0, roll)
	out.LeftShoulder = CFrame.Angles(lift, 0, 0) * CFrame.Angles(0, 0, -roll)
	local elbow = rad(35 + bob * 0.5)
	out.RightElbow = CFrame.Angles(elbow, 0, 0)
	out.LeftElbow = CFrame.Angles(elbow, 0, 0)
	return out
end

return CarryPose
