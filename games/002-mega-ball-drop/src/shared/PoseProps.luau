--!strict
--[[
	PoseProps: helpers for the code-driven character poses (owner: ui-engineer). Shared so tests and the render scene
	use exactly what the client uses.

	PoseProps.isJoint(inst): boolean                  a Motor6D or an AnimationConstraint (both have .Transform)
	PoseProps.joints(char, into?): ({ [name]: Instance }, count)
	                                                  every pose joint of a character by name (R15 joints are
	                                                  AnimationConstraints since Roblox's avatar joint upgrade, R6 ones
	                                                  Motor6Ds; poses must handle both)
	PoseProps.rigOf(char): "R15" | "R6"
	PoseProps.hands(char): (Vector3?, Vector3?)       right and left hand (grip) positions
	PoseProps.buildBarbell(color): Model             a client-side barbell (Metal bar + 2 coloured plates + collars),
	                                                  anchored, no collision/query/touch. PrimaryPart "Bar" (cylinder
	                                                  along X). Holds Attachment "Fx" with ParticleEmitter "Sparkle"
	                                                  (Enabled = false; call :Emit(n)).
	PoseProps.barbellCFrame(right, left, up): CFrame  the bar's CFrame between the hands (X along the bar)
	PoseProps.solve(char, map)                        offline forward kinematics: anchors every part and places it
	                                                  from the HumanoidRootPart through the joints with the given
	                                                  Transforms (tests and render stills; the live client lets the
	                                                  engine do this)
]]

local PoseProps = {}

function PoseProps.isJoint(inst: Instance): boolean
	return inst:IsA("Motor6D") or inst.ClassName == "AnimationConstraint"
end

function PoseProps.joints(char: Instance, into: { [string]: Instance }?): ({ [string]: Instance }, number)
	local out = into or {}
	table.clear(out)
	local n = 0
	for _, d in char:GetDescendants() do
		if PoseProps.isJoint(d) then
			out[d.Name] = d
			n += 1
		end
	end
	return out, n
end

function PoseProps.rigOf(char: Instance): string
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum and hum.RigType == Enum.HumanoidRigType.R6 then
		return "R6"
	end
	return "R15"
end

local function grip(char: Instance, r15: string, r6: string): Vector3?
	local h = char:FindFirstChild(r15)
	if h and h:IsA("BasePart") then
		return h.Position
	end
	local a = char:FindFirstChild(r6)
	if a and a:IsA("BasePart") then
		return (a.CFrame * CFrame.new(0, -a.Size.Y * 0.5 + 0.2, 0)).Position
	end
	return nil
end

function PoseProps.hands(char: Instance): (Vector3?, Vector3?)
	return grip(char, "RightHand", "Right Arm"), grip(char, "LeftHand", "Left Arm")
end

local function piece(m: Model, name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = Enum.PartType.Cylinder
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = m
	return p
end

function PoseProps.buildBarbell(color: Color3): Model
	local m = Instance.new("Model")
	m.Name = "Barbell"
	local metal = Color3.fromRGB(190, 200, 220)
	local bar = piece(m, "Bar", Vector3.new(5.4, 0.28, 0.28), CFrame.identity, metal, Enum.Material.Metal)
	for _, sx in { -1, 1 } do
		piece(m, "Plate", Vector3.new(0.4, 1.7, 1.7), CFrame.new(sx * 2.15, 0, 0), color, Enum.Material.SmoothPlastic)
		piece(m, "Plate", Vector3.new(0.3, 1.25, 1.25), CFrame.new(sx * 2.5, 0, 0), color, Enum.Material.SmoothPlastic)
		piece(m, "Collar", Vector3.new(0.2, 0.5, 0.5), CFrame.new(sx * 1.85, 0, 0), metal, Enum.Material.Metal)
	end
	m.PrimaryPart = bar
	local a = Instance.new("Attachment")
	a.Name = "Fx"
	a.Parent = bar
	local e = Instance.new("ParticleEmitter")
	e.Name = "Sparkle"
	e.Enabled = false
	e.Color = ColorSequence.new(Color3.new(1, 1, 1), color)
	e.LightEmission = 0.8
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 0) })
	e.Lifetime = NumberRange.new(0.4, 0.8)
	e.Speed = NumberRange.new(4, 9)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Drag = 3
	e.Parent = a
	return m
end

function PoseProps.barbellCFrame(right: Vector3, left: Vector3, up: Vector3): CFrame
	local across = right - left
	if across.Magnitude < 1e-3 then
		across = Vector3.xAxis
	end
	local x = across.Unit
	local y = up - x * x:Dot(up)
	if y.Magnitude < 1e-3 then
		y = Vector3.yAxis - x * x.Y
		if y.Magnitude < 1e-3 then
			y = Vector3.zAxis
		end
	end
	y = y.Unit
	return CFrame.fromMatrix((right + left) * 0.5, x, y, x:Cross(y))
end

-- part0, part1, offset0 (in part0), offset1 (in part1) of a joint
local function ends(j: Instance): (BasePart?, BasePart?, CFrame, CFrame)
	if j:IsA("Motor6D") then
		return j.Part0, j.Part1, j.C0, j.C1
	end
	local jj = j :: any
	local a0, a1 = jj.Attachment0, jj.Attachment1
	if a0 and a1 then
		return a0.Parent, a1.Parent, a0.CFrame, a1.CFrame
	end
	return nil, nil, CFrame.identity, CFrame.identity
end

function PoseProps.solve(char: Model, map: { [string]: CFrame })
	local root = char:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return
	end
	for _, d in char:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
		elseif d:IsA("Constraint") and not PoseProps.isJoint(d) then
			(d :: any).Enabled = false
		end
	end
	local joints = {}
	for _, d in char:GetDescendants() do
		if PoseProps.isJoint(d) then
			table.insert(joints, d)
		end
	end
	local placed: { [BasePart]: boolean } = { [root] = true }
	for _ = 1, 20 do
		local moved = false
		for _, j in joints do
			local p0, p1, o0, o1 = ends(j)
			if p0 and p1 and placed[p0] and not placed[p1] then
				p1.CFrame = p0.CFrame * o0 * (map[j.Name] or CFrame.identity) * o1:Inverse()
				placed[p1] = true
				moved = true
			end
		end
		if not moved then
			break
		end
	end
end

return PoseProps
