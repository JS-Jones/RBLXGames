--!strict
-- Owner request 2026-12-13: lift, treadmill and slide animations. Pure pose maths + the joints they drive exist on
-- real engine rigs (R15 joints are AnimationConstraints after Roblox's avatar joint upgrade; R6 are Motor6Ds).
local Shared = game:GetService("ReplicatedStorage").Shared
local StationPose = require(Shared.StationPose) :: any
local RidePose = require(Shared.RidePose) :: any
local PoseProps = require(Shared.PoseProps) :: any
local PowerPose = require(Shared.PowerPose) :: any
local Players = game:GetService("Players")

local function finite(cf: CFrame): boolean
	for _, v in { cf:GetComponents() } do
		if v ~= v or v == math.huge or v == -math.huge then
			return false
		end
	end
	return true
end

local rigs: { [string]: Model } = {}
local function rig(name: string): Model
	if not rigs[name] then
		local rt = if name == "R6" then Enum.HumanoidRigType.R6 else Enum.HumanoidRigType.R15
		local m = Players:CreateHumanoidModelFromDescription(Instance.new("HumanoidDescription"), rt)
		m:PivotTo(CFrame.new(0, 500, 0))
		m.Parent = workspace
		rigs[name] = m
	end
	return rigs[name]
end

local function maps(rigName: string): { { [string]: CFrame } }
	local out = {}
	for i = 0, 40 do
		local t = i * 0.0713
		table.insert(out, StationPose.transforms(rigName, "Run", t))
		table.insert(out, StationPose.transforms(rigName, "Lift", t))
		table.insert(out, RidePose.transforms(rigName, t, (i - 20) / 20))
		table.insert(out, PowerPose.transforms(rigName, 0.05 + i * 0.05))
	end
	return out
end

for _, rigName in { "R15", "R6" } do
	test(rigName .. ": every pose transform is finite and names a real joint", function()
		local joints, n = PoseProps.joints(rig(rigName))
		expect(n >= (if rigName == "R6" then 6 else 15), rigName .. " joints found: " .. n)
		for _, map in maps(rigName) do
			expect(next(map) ~= nil, "empty pose")
			for name, cf in map do
				expect(finite(cf), name .. " not finite")
				expect(joints[name] ~= nil, rigName .. " has no joint " .. name)
			end
		end
	end)
end

test("R15 joints are Motor6D or AnimationConstraint (both have Transform)", function()
	local joints = PoseProps.joints(rig("R15"))
	for _, name in { "Root", "Waist", "Neck", "RightShoulder", "LeftShoulder", "RightElbow", "LeftElbow", "RightHip", "LeftHip", "RightKnee", "LeftKnee" } do
		local j = joints[name]
		expect(j ~= nil, "missing " .. name)
		if j then
			expect(typeof((j :: any).Transform) == "CFrame", name .. " has no Transform")
		end
	end
end)

-- forward kinematics on a scratch rig: the poses do what they say
local function solved(rigName: string, map: { [string]: CFrame }): Model
	local m = Players:CreateHumanoidModelFromDescription(Instance.new("HumanoidDescription"), if rigName == "R6" then Enum.HumanoidRigType.R6 else Enum.HumanoidRigType.R15)
	m.Parent = workspace
	m:PivotTo(CFrame.new(0, 300, 0)) -- faces -Z
	PoseProps.solve(m, map)
	return m
end

test("Lift: the bar goes from the chin to overhead", function()
	for _, rigName in { "R15", "R6" } do
		local rack = solved(rigName, StationPose.transforms(rigName, "Lift", 0.95 / StationPose.Rate.Lift))
		local top = solved(rigName, StationPose.transforms(rigName, "Lift", 0.45 / StationPose.Rate.Lift))
		local hr, hl = PoseProps.hands(rack)
		local tr, tl = PoseProps.hands(top)
		local head = (top:FindFirstChild("Head") :: BasePart).Position
		expect(hr and hl and tr and tl, rigName .. " hands")
		if hr and hl and tr and tl then
			-- R6 arms (2 studs from a shoulder 1 below the head centre) top out ~0.3 above the head centre at full extension
			local over = if rigName == "R6" then 0.1 else 0.5
			expect(tr.Y > head.Y + over and tl.Y > head.Y + over, ("%s lockout hands not overhead (%.2f %.2f vs head %.2f)"):format(rigName, tr.Y, tl.Y, head.Y))
			if rigName == "R15" then
				local rackHead = (rack:FindFirstChild("Head") :: BasePart).Position
				expect(math.abs(hr.Y - rackHead.Y) < 1.6, "rack hands not near the chin")
				expect((hr - hl).Magnitude > 1.5, "hands too close for a bar")
			end
		end
		rack:Destroy()
		top:Destroy()
	end
end)

test("Run: legs alternate and the body leans forward", function()
	local a = solved("R15", StationPose.transforms("R15", "Run", 0.25 / StationPose.Rate.Run))
	local rk = (a:FindFirstChild("RightUpperLeg") :: BasePart).CFrame.UpVector
	local lk = (a:FindFirstChild("LeftUpperLeg") :: BasePart).CFrame.UpVector
	-- a thigh swung forward has its up vector tilted back (+Z) and the other way round
	expect(rk.Z > 0.3 and lk.Z < 0, "right thigh forward, left back")
	local up = (a:FindFirstChild("UpperTorso") :: BasePart).CFrame.UpVector
	expect(up.Z < -0.05, "forward lean")
	a:Destroy()
end)

test("Ride: seated low, legs forward, arms up, leans into the turn", function()
	local m = solved("R15", RidePose.transforms("R15", 0, 0))
	local root = (m:FindFirstChild("HumanoidRootPart") :: BasePart).Position
	local lt = (m:FindFirstChild("LowerTorso") :: BasePart).Position
	expect(root.Y - lt.Y > 1.2, "hips dropped to sit")
	local foot = (m:FindFirstChild("RightFoot") :: BasePart).Position
	expect(foot.Z < lt.Z - 1.5, "legs out in front")
	local hand = PoseProps.hands(m)
	local head = (m:FindFirstChild("Head") :: BasePart).Position
	expect(hand and hand.Y > head.Y, "arms up")
	m:Destroy()
	local left = solved("R15", RidePose.transforms("R15", 0, 0.4))
	local up = (left:FindFirstChild("UpperTorso") :: BasePart).CFrame.UpVector
	expect(up.X < -0.15, "bank + leans left (-X)")
	left:Destroy()
	expect(RidePose.bank(2) > 0 and RidePose.bank(-2) < 0, "turning left (+yaw rate) banks left")
	expect(math.abs(RidePose.bank(100)) <= RidePose.MaxBank and RidePose.bank(0 / 0) == 0, "bank clamped and NaN-safe")
end)

test("barbell prop builds and sits between the hands", function()
	local b = PoseProps.buildBarbell(Color3.new(1, 0, 0.5))
	expect(b.PrimaryPart ~= nil and b.PrimaryPart.Name == "Bar", "PrimaryPart Bar")
	for _, d in b:GetDescendants() do
		if d:IsA("BasePart") then
			expect(d.Anchored and not d.CanCollide and not d.CanQuery and not d.CanTouch, d.Name .. " must be inert")
		end
	end
	local cf = PoseProps.barbellCFrame(Vector3.new(1, 5, 0), Vector3.new(-1, 5, 0), Vector3.yAxis)
	expect((cf.Position - Vector3.new(0, 5, 0)).Magnitude < 1e-4 and cf.RightVector:Dot(Vector3.xAxis) > 0.99, "bar CFrame")
	expect(finite(PoseProps.barbellCFrame(Vector3.one, Vector3.one, Vector3.xAxis)), "degenerate hands stay finite")
	b:Destroy()
end)

test("StationPose rates and beats", function()
	expect(StationPose.Beat.Run == 2 * StationPose.Rate.Run, "two footfalls per stride")
	expect(StationPose.press(0) == 0 and StationPose.press(0.45) == 1, "press curve")
	expect(next(StationPose.transforms("R15", "Nope", 1)) == nil and next(StationPose.transforms("R9", "Run", 1)) == nil, "unknown = no pose")
end)

test("Supersize power-up: crouch, then arms overhead, then back to nothing", function()
	expect(next(PowerPose.transforms("R15", PowerPose.Length + 0.1)) == nil, "empty after Length")
	local crouch = solved("R15", PowerPose.transforms("R15", 0.5))
	local roar = solved("R15", PowerPose.transforms("R15", 1.4))
	local ch = (crouch:FindFirstChild("Head") :: BasePart).Position
	local rh = (roar:FindFirstChild("Head") :: BasePart).Position
	expect(ch.Y < rh.Y - 0.5, ("crouch lowers the head (%.2f vs %.2f)"):format(ch.Y, rh.Y))
	local tr, tl = PoseProps.hands(roar)
	expect(tr and tl and tr.Y > rh.Y and tl.Y > rh.Y, "roar: hands above the head")
	crouch:Destroy()
	roar:Destroy()
end)
