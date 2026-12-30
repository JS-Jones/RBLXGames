--!strict
--[[
	Avatar: seated duellists' arms hold and follow their forks, and they lean with the pull (ui-engineer).
	Works on R15 and R6 (and any rig with those joint names) by setting Motor6D.Transform after the Animator each
	frame (RunService.Stepped), so the sit animation still drives the legs. Purely local and visual: every client
	poses every seated duellist it can see (players and bots alike).

	Avatar.rig(character): Rig?          finds the joints (nil if it has no arms we know)
	Avatar.pose(rig, right: Vector3?, left: Vector3?, lean: number, nod: number)
	    right / left: world points the hands reach for (nil = leave that arm to the animation)
	    lean: -1 (leaning back, pulling hard) .. 1 (leaning in to reach); nod: 0..1 munch nod
	Avatar.reset(rig)                    clears our Transforms (the animation takes over again)
	Avatar.aim(J, restDir, target): CFrame   PURE: the joint rotation that points restDir (joint space) at target
	Avatar.handWorld(rig, which): Vector3?   where the hand is now (tests)
	Avatar.LeanAngle, Avatar.NodAngle    radians at lean 1 / nod 1
]]

local Avatar = {}

Avatar.LeanAngle = math.rad(16)
Avatar.NodAngle = math.rad(22)

type Arm = { motor: Motor6D, rest: Vector3, straight: { Motor6D }, hand: BasePart }
export type Rig = { kind: string, model: Model, arms: { [string]: Arm }, lean: Motor6D?, neck: Motor6D?, root: BasePart? }

local function motor(model: Model, partName: string, name: string): Motor6D?
	local p = model:FindFirstChild(partName)
	local m = p and p:FindFirstChild(name)
	return if m and m:IsA("Motor6D") and m.Part0 and m.Part1 then m else nil
end

local function restDir(m: Motor6D, handLocal: Vector3): Vector3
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
				local straight = { el }
				if wr then
					table.insert(straight, wr)
				end
				arms[s] = { motor = sh, rest = restDir(sh, handLocal), straight = straight, hand = hand }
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
	return { kind = kind, model = character, arms = arms, lean = lean, neck = neck, root = if root and root:IsA("BasePart") then root else nil }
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
local applied: { [Motor6D]: { wrote: CFrame, off: CFrame } } = setmetatable({}, { __mode = "k" }) :: any

local function bend(m: Motor6D?, axisWorld: Vector3, angle: number)
	if not m or not m.Part0 then
		return
	end
	local base = m.Transform
	local a = applied[m]
	if a and base == a.wrote then
		base = a.off:Inverse() * base
	end
	local J = (m.Part0 :: BasePart).CFrame * m.C0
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
		if arm and target then
			local m = arm.motor
			local J = (m.Part0 :: BasePart).CFrame * m.C0
			m.Transform = Avatar.aim(J, arm.rest, target)
			for _, j in arm.straight do
				j.Transform = CFrame.identity
			end
		end
	end
end

function Avatar.reset(rig: Rig)
	for _, m in { rig.lean, rig.neck } do
		local a = m and applied[m]
		if m and a and m.Parent then
			if m.Transform == a.wrote then
				m.Transform = a.off:Inverse() * m.Transform
			end
			applied[m] = nil
		end
	end
	for _, arm in rig.arms do
		if arm.motor.Parent then
			arm.motor.Transform = CFrame.identity
		end
		for _, j in arm.straight do
			if j.Parent then
				j.Transform = CFrame.identity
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
