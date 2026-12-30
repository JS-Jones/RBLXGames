--!strict
--[[
	Avatar: seated duellists' arms hold and follow their forks, and they lean with the pull (ui-engineer).
	Works on R15 and R6 (and any rig with those joint names) by setting the joints' Transform (Motor6D or AnimationConstraint) after the Animator each
	frame (RunService.Stepped), so the sit animation still drives the legs. Purely local and visual: every client
	poses every seated duellist it can see (players and bots alike).

	Avatar.rig(character): Rig?          finds the joints (nil if it has no arms we know)
	Avatar.pose(rig, right: Vector3?, left: Vector3?, lean: number, nod: number)
	    right / left: world points the hands reach for (nil = leave that arm to the animation)
	    lean: -1 (leaning back, pulling hard) .. 1 (leaning in to reach); nod: 0..1 munch nod
	Avatar.reset(rig)                    clears our Transforms (the animation takes over again)
	Avatar.aim(J, restDir, target): CFrame   PURE: the joint rotation that points restDir (joint space) at target
	Avatar.handWorld(rig, which): Vector3?   where the hand is now (tests)
	Avatar.palm(rig, which): Vector3?        where our Transforms put the palm (forward kinematics, tests)
	Avatar.shoulder(rig, which): Vector3?    the shoulder joint (world)
	Avatar.elbowAt(S, t, a, b, pole): Vector3   PURE two-bone solve (R15 arms bend at the elbow; R6 arms are straight)
	Avatar.LeanAngle, Avatar.NodAngle    radians at lean 1 / nod 1
]]

local Avatar = {}

Avatar.LeanAngle = math.rad(16)
Avatar.NodAngle = math.rad(22)
Avatar.Overreach = 1.3 -- an arm only reaches for targets within 1.3x its length

-- a joint: a Motor6D, or an AnimationConstraint (Roblox's newer avatar joints). Both have Transform, applied
-- between the joint frames: Part1's frame = Part0.CFrame * C0 * Transform * C1:Inverse()
export type Joint = { inst: any, Part0: BasePart, Part1: BasePart, C0: CFrame, C1: CFrame }
type Arm = {
	motor: Joint,
	rest: Vector3,
	straight: { Joint },
	hand: BasePart,
	-- R15 two-bone chain (nil on R6: one straight arm)
	elbow: Joint?,
	a: number?,
	b: number?,
	restUpper: Vector3?,
	restLower: Vector3?,
	handLocal: Vector3?,
}
export type Rig = { kind: string, model: Model, arms: { [string]: Arm }, lean: Joint?, neck: Joint?, root: BasePart?, ik: { [string]: { ik: IKControl, target: BasePart } }? }

local function joint(inst: Instance?): Joint?
	if not inst then
		return nil
	end
	if inst:IsA("Motor6D") then
		local p0, p1 = inst.Part0, inst.Part1
		if p0 and p1 then
			return { inst = inst, Part0 = p0, Part1 = p1, C0 = inst.C0, C1 = inst.C1 }
		end
	elseif inst:IsA("AnimationConstraint") then
		local a0, a1 = inst.Attachment0, inst.Attachment1
		local p0 = a0 and a0.Parent
		local p1 = a1 and a1.Parent
		if a0 and a1 and p0 and p1 and p0:IsA("BasePart") and p1:IsA("BasePart") then
			return { inst = inst, Part0 = p0, Part1 = p1, C0 = a0.CFrame, C1 = a1.CFrame }
		end
	end
	return nil
end

local function motor(model: Model, partName: string, name: string): Joint?
	local p = model:FindFirstChild(partName)
	local m = p and p:FindFirstChild(name)
	if not (m and (m:IsA("Motor6D") or m:IsA("AnimationConstraint"))) then
		-- some rigs keep the joints elsewhere (newer avatars: under the part or a folder)
		for _, d in model:GetDescendants() do
			if d.Name == name and (d:IsA("Motor6D") or d:IsA("AnimationConstraint")) then
				m = d
				break
			end
		end
	end
	return joint(m)
end

local function restDir(m: Joint, handLocal: Vector3): Vector3
	-- the vector from the joint to the hand, in the joint's own frame at rest
	local v = m.C1:Inverse() * handLocal
	return if v.Magnitude > 1e-4 then v.Unit else Vector3.new(0, -1, 0)
end

function Avatar.rig(character: Model?): Rig?
	if not character then
		return nil
	end
	local arms: { [string]: Arm } = {}
	local kind = "R6"
	if character:FindFirstChild("UpperTorso") then
		kind = "R15"
		for _, s in { "Right", "Left" } do
			local sh = motor(character, s .. "UpperArm", s .. "Shoulder")
			local el = motor(character, s .. "LowerArm", s .. "Elbow")
			local wr = motor(character, s .. "Hand", s .. "Wrist")
			local hand = character:FindFirstChild(s .. "Hand")
			if sh and el and hand and hand:IsA("BasePart") then
				local lower = el.Part1 :: BasePart
				local handLocal = el.C0.Position + Vector3.new(0, -(lower.Size.Y + hand.Size.Y * 0.5), 0)
				-- the two-bone chain: shoulder -> elbow (upper arm), elbow -> the palm (lower arm + hand)
				local palm = if wr then wr.C0.Position + Vector3.new(0, -hand.Size.Y * 0.5, 0) else Vector3.new(0, -lower.Size.Y * 0.5 - 0.3, 0)
				local up = el.C0.Position - sh.C1.Position
				local lo = palm - el.C1.Position
				arms[s] = {
					motor = sh,
					rest = restDir(sh, handLocal),
					straight = if wr then { wr } else {},
					hand = hand,
					elbow = el,
					a = up.Magnitude,
					b = lo.Magnitude,
					restUpper = sh.C1:VectorToObjectSpace(up).Unit,
					restLower = el.C1:VectorToObjectSpace(lo).Unit,
					handLocal = palm,
				}
			end
		end
	else
		for _, s in { "Right", "Left" } do
			local sh = motor(character, "Torso", s .. " Shoulder")
			if sh then
				local arm = sh.Part1 :: BasePart
				arms[s] = { motor = sh, rest = restDir(sh, Vector3.new(0, -arm.Size.Y * 0.5, 0)), straight = {}, hand = arm }
			end
		end
	end
	if next(arms) == nil then
		return nil
	end
	local lean = if kind == "R15" then motor(character, "UpperTorso", "Waist") else motor(character, "HumanoidRootPart", "RootJoint")
	local neck = if kind == "R15" then motor(character, "Head", "Neck") else motor(character, "Torso", "Neck")
	local root = character:FindFirstChild("HumanoidRootPart")
	local rig: Rig = { kind = kind, model = character, arms = arms, lean = lean, neck = neck, root = if root and root:IsA("BasePart") then root else nil }
	-- newer avatars (AnimationConstraint joints) are posed by the engine's own IK instead of Transform writes
	local sh = arms.Right or arms.Left
	if sh and sh.motor.inst:IsA("AnimationConstraint") then
		local hum = character:FindFirstChildOfClass("Humanoid")
		if hum then
			rig.ik = {}
			for side, arm in arms do
				local holder = Instance.new("Part")
				holder.Name = "DuelIKTarget" .. side
				holder.Anchored = true
				holder.CanCollide = false
				holder.CanQuery = false
				holder.CanTouch = false
				holder.Transparency = 1
				holder.Size = Vector3.new(0.1, 0.1, 0.1)
				holder.CFrame = arm.hand.CFrame
				holder.Parent = workspace:FindFirstChild("DuelClient") or workspace
				local ik = Instance.new("IKControl")
				ik.Name = "DuelArm" .. side
				ik.Type = Enum.IKControlType.Position
				ik.ChainRoot = arm.motor.Part1
				ik.EndEffector = arm.hand
				ik.Target = holder
				ik.Weight = 1
				ik.Parent = hum
				rig.ik[side] = { ik = ik, target = holder }
			end
		end
	end
	return rig
end

function Avatar.aim(J: CFrame, rest: Vector3, target: Vector3): CFrame
	local d = J:VectorToObjectSpace(target - J.Position)
	if d.Magnitude < 1e-4 then
		return CFrame.identity
	end
	local t = d.Unit
	local c = math.clamp(rest:Dot(t), -1, 1)
	local axis = rest:Cross(t)
	if axis.Magnitude < 1e-5 then
		return if c > 0 then CFrame.identity else CFrame.fromAxisAngle(Vector3.xAxis, math.pi)
	end
	return CFrame.fromAxisAngle(axis.Unit, math.acos(c))
end

-- composes a bend over the animation's Transform; if no Animator overwrote it since last frame, our previous bend
-- is taken off first, so it never accumulates
local applied: { [any]: { wrote: CFrame, off: CFrame } } = setmetatable({}, { __mode = "k" }) :: any

local function bend(j: Joint?, axisWorld: Vector3, angle: number)
	if not j or not j.inst.Parent then
		return
	end
	local m = j.inst
	local base = m.Transform
	local a = applied[m]
	if a and base == a.wrote then
		base = a.off:Inverse() * base
	end
	local J = j.Part0.CFrame * j.C0
	local axis = J:VectorToObjectSpace(axisWorld)
	if axis.Magnitude < 1e-4 then
		return
	end
	local off = CFrame.fromAxisAngle(axis.Unit, angle)
	local wrote = off * base
	m.Transform = wrote
	applied[m] = { wrote = wrote, off = off }
end

function Avatar.pose(rig: Rig, right: Vector3?, left: Vector3?, lean: number, nod: number)
	local frame = if rig.root then rig.root.CFrame else rig.model:GetPivot()
	local rightAxis = frame.RightVector
	-- lean first, so the arms aim from where the shoulders really are
	bend(rig.lean, rightAxis, -math.clamp(lean, -1, 1) * Avatar.LeanAngle)
	bend(rig.neck, rightAxis, -math.clamp(nod, 0, 1) * Avatar.NodAngle)
	for s, target in { Right = right, Left = left } do
		local arm = rig.arms[s]
		local ik = rig.ik and rig.ik[s]
		if ik and target and arm then
			local m = arm.motor
			local J = m.Part0.CFrame * m.C0
			if (target - J.Position).Magnitude > 2.2 * Avatar.Overreach then
				target = nil
			end
		end
		if ik then
			ik.ik.Enabled = target ~= nil
			if target then
				ik.target.CFrame = CFrame.new(target)
			end
		elseif arm and target then
			local m = arm.motor
			local J = m.Part0.CFrame * m.C0
			local reach = (arm.a and arm.b) and (arm.a :: number) + (arm.b :: number) or 2.1
			if (target - J.Position).Magnitude > reach * Avatar.Overreach then
				-- out of reach (the left hand, mostly): leave this arm to the animation
				continue
			end
			local el = arm.elbow
			if el and arm.a and arm.b and arm.restUpper and arm.restLower then
				-- two bones: the elbow bends down and out so the palm lands on the target
				local out = if s == "Right" then rightAxis else -rightAxis
				local pole = -frame.UpVector + out * 0.7 - frame.LookVector * 0.2
				local E = Avatar.elbowAt(J.Position, target, arm.a, arm.b, pole)
				local Ts = Avatar.aim(J, arm.restUpper, E)
				m.inst.Transform = Ts
				local upperCF = J * Ts * m.C1:Inverse()
				local Je = upperCF * el.C0
				el.inst.Transform = Avatar.aim(Je, arm.restLower, target)
			else
				m.inst.Transform = Avatar.aim(J, arm.rest, target)
			end
			for _, j in arm.straight do
				j.inst.Transform = CFrame.identity
			end
		end
	end
end

-- PURE: where the elbow goes for a shoulder S, a target t, bone lengths a (upper) and b (lower) and a pole direction
-- (the side the elbow bends towards). Out of reach: the arm points straight at the target.
function Avatar.elbowAt(S: Vector3, t: Vector3, a: number, b: number, pole: Vector3): Vector3
	local d = t - S
	local L = d.Magnitude
	if L < 1e-4 then
		return S + pole.Unit * a
	end
	local n = d / L
	local dist = math.clamp(L, math.abs(a - b) + 1e-3, a + b - 1e-3)
	local cosA = math.clamp((a * a + dist * dist - b * b) / (2 * a * dist), -1, 1)
	local sinA = math.sqrt(1 - cosA * cosA)
	local perp = pole - n * pole:Dot(n)
	if perp.Magnitude < 1e-4 then
		perp = n:Cross(Vector3.xAxis)
		if perp.Magnitude < 1e-4 then
			perp = n:Cross(Vector3.zAxis)
		end
	end
	perp = perp.Unit
	return S + (n * cosA + perp * sinA) * a
end

-- a shoulder joint's world position (where the arm swings from)
function Avatar.shoulder(rig: Rig, which: string): Vector3?
	local arm = rig.arms[which]
	if not arm then
		return nil
	end
	return (arm.motor.Part0.CFrame * arm.motor.C0).Position
end

-- the palm's world position from the Transforms we wrote (forward kinematics; tests: the pose without waiting
-- for the engine to move the parts)
function Avatar.palm(rig: Rig, which: string): Vector3?
	local arm = rig.arms[which]
	if not arm then
		return nil
	end
	local m = arm.motor
	local J = m.Part0.CFrame * m.C0
	local upperCF = J * m.inst.Transform * m.C1:Inverse()
	local el = arm.elbow
	if el and arm.handLocal then
		local Je = upperCF * el.C0
		local lowerCF = Je * el.inst.Transform * el.C1:Inverse()
		return lowerCF * arm.handLocal
	end
	local part1 = m.Part1
	return upperCF * Vector3.new(0, -part1.Size.Y * 0.5, 0)
end

function Avatar.reset(rig: Rig)
	if rig.ik then
		for _, k in rig.ik do
			k.ik:Destroy()
			k.target:Destroy()
		end
		rig.ik = nil
	end
	for _, j in { rig.lean, rig.neck } do
		local m = j and j.inst
		local a = m and applied[m]
		if m and a and m.Parent then
			if m.Transform == a.wrote then
				m.Transform = a.off:Inverse() * m.Transform
			end
			applied[m] = nil
		end
	end
	for _, arm in rig.arms do
		if arm.motor.inst.Parent then
			arm.motor.inst.Transform = CFrame.identity
		end
		if arm.elbow and arm.elbow.inst.Parent then
			arm.elbow.inst.Transform = CFrame.identity
		end
		for _, j in arm.straight do
			if j.inst.Parent then
				j.inst.Transform = CFrame.identity
			end
		end
	end
end

function Avatar.handWorld(rig: Rig, which: string): Vector3?
	local arm = rig.arms[which]
	if not arm then
		return nil
	end
	if rig.kind == "R15" then
		return arm.hand.Position
	end
	return (arm.hand.CFrame * CFrame.new(0, -arm.hand.Size.Y * 0.5, 0)).Position
end

return Avatar
