--!strict
--[[
	BossRig: PURE pose + forward kinematics + hit boxes for K.O. Nozzle (contract v2 §3.2, advisor #2 item 1).
	ONE source of truth: the server solves the same FK the client draws, so the box a player shoots is the box the
	server checks. Owner: gameplay-engineer. Pose numbers come from style.md "Joints and poses" (degrees, pitch + =
	nose up); the art-director may tune `BossRig.Poses` (hit boxes follow automatically).

	Frame: the pivot is the floor point under the body centre, facing -Z. Every node is authored IN PLACE in the crawl
	pose, so a node's world CFrame = pivot * solved[node] * (its crawl-pose pivot-local CFrame), and solved = identity
	in the crawl pose.

	BossRig.Joints: { { name, part0, part1, pivot: Vector3 } }   Motor6Ds (Spin Root->Wheels is client-only cosmetic)
	BossRig.Welds: { [node]: parentNode }                         GloveL/R -> Forearm, VacBody/Bin/Dust -> Torso
	BossRig.Nodes: { string }                                     the 14 mesh nodes (+ "Root")
	BossRig.pose(state, attack, tIn, tellLen?): Pose               joint -> Vector3(pitch, yaw, roll) in degrees.
		Deterministic in tIn (breathe, bob-and-weave and walk cycles are INSIDE it); clients add only a flinch
		<= 0.3 stud at the tooth (Neck <= 3 deg, no Torso yaw).
	BossRig.transforms(pose): { [joint]: CFrame }                  Motor6D.Transform values
	BossRig.solve(pose): { [node]: CFrame }                        node deltas relative to the crawl pose
	BossRig.glovesOn(state, attack): boolean                       red gloves shown (punch poses only)
	BossRig.hitboxes(pivot, solved, glovesOn): { Box }             world boxes from Config.BossBoxes
	BossRig.hitTest(boxes, p, inflate?, toothInflate?): Box?       the first (highest priority) box containing p
	BossRig.nodeCFrame(pivot, solved, node, localCF): CFrame
	Box = { name, kind, shape: "box" | "ball", cf: CFrame, size: Vector3 }
]]
local Config = require(script.Parent.Config)

local BossRig = {}

export type Pose = { [string]: Vector3 }
export type Box = { name: string, kind: string, shape: string, cf: CFrame, size: Vector3 }

BossRig.Nodes = {
	"Root", "Torso", "Legs", "Head", "UpperArmL", "UpperArmR", "ForearmL", "ForearmR", "GloveL", "GloveR",
	"VacBody", "Bin", "Dust", "Wand", "Wheels",
}

BossRig.Joints = {
	{ name = "Axle", part0 = "Root", part1 = "Legs", pivot = Vector3.new(0, 2.4, 7.5) },
	{ name = "Hip", part0 = "Legs", part1 = "Torso", pivot = Vector3.new(0, 9.8, 4.4) },
	{ name = "Neck", part0 = "Torso", part1 = "Head", pivot = Vector3.new(0, 12.4, -10.4) },
	{ name = "ShoulderL", part0 = "Torso", part1 = "UpperArmL", pivot = Vector3.new(-5.0, 11.9, -9.7) },
	{ name = "ShoulderR", part0 = "Torso", part1 = "UpperArmR", pivot = Vector3.new(5.0, 11.9, -9.7) },
	{ name = "ElbowL", part0 = "UpperArmL", part1 = "ForearmL", pivot = Vector3.new(-4.95, 7.2, -10.6) },
	{ name = "ElbowR", part0 = "UpperArmR", part1 = "ForearmR", pivot = Vector3.new(4.95, 7.2, -10.6) },
	{ name = "Inlet", part0 = "Torso", part1 = "Wand", pivot = Vector3.new(0, 11.9, -12.4) },
}
BossRig.Welds = { GloveL = "ForearmL", GloveR = "ForearmR", VacBody = "Torso", Bin = "Torso", Dust = "Torso", Wheels = "Root" }

local function V(p: number, y: number?, r: number?): Vector3
	return Vector3.new(p, y or 0, r or 0)
end

-- key poses (degrees). Missing joints = 0 (the crawl).
BossRig.Poses = {
	Crawl = {},
	Rear = { Axle = V(23), Hip = V(45), Neck = V(-55), ShoulderL = V(-65), ShoulderR = V(-65), ElbowL = V(150), ElbowR = V(150), Inlet = V(-68) },
	HayHit = { Axle = V(23), Hip = V(10), Neck = V(-30), ShoulderL = V(-65), ElbowL = V(150), ShoulderR = V(-40), ElbowR = V(-20), Inlet = V(-20) },
	SlamUp = { Axle = V(23), Hip = V(55), Neck = V(-40), ShoulderL = V(-150), ShoulderR = V(-150), ElbowL = V(-30), ElbowR = V(-30), Inlet = V(-68) },
	SlamHit = { Axle = V(10), Hip = V(-5), Neck = V(-40), ShoulderL = V(-30), ShoulderR = V(-30), ElbowL = V(-10), ElbowR = V(-10), Inlet = V(0) },
	Suction = { Hip = V(-6), Neck = V(5), ShoulderL = V(0, 0, -12), ShoulderR = V(0, 0, 12), ElbowL = V(-15), ElbowR = V(-15), Inlet = V(8) },
	Gassed = { Hip = V(-8), Neck = V(-25), ElbowL = V(-25), ElbowR = V(-25), Inlet = V(-4) },
	Ko = { Axle = V(0, 0, -95), Neck = V(20), ShoulderL = V(30), ShoulderR = V(30) },
	Flex = { Hip = V(45), Neck = V(10), ShoulderL = V(-150), ShoulderR = V(-150), ElbowL = V(-110), ElbowR = V(-110), Inlet = V(-68) },
}

local JOINT_NAMES = { "Axle", "Hip", "Neck", "ShoulderL", "ShoulderR", "ElbowL", "ElbowR", "Inlet" }

local function get(p: { [string]: Vector3 }, j: string): Vector3
	return p[j] or Vector3.zero
end

local function smooth(a: number): number
	a = math.clamp(a, 0, 1)
	return a * a * (3 - 2 * a)
end

local function blend(a: { [string]: Vector3 }, b: { [string]: Vector3 }, t: number): Pose
	local k = smooth(t)
	local out: Pose = {}
	for _, j in JOINT_NAMES do
		out[j] = get(a, j):Lerp(get(b, j), k)
	end
	return out
end

local function add(p: Pose, j: string, v: Vector3)
	p[j] = (p[j] or Vector3.zero) + v
end

local TAU = 2 * math.pi

-- deterministic cycles (advisor #2 item 1a): the server sees them too
local function breathe(p: Pose, t: number)
	add(p, "Hip", V(0.6 * math.sin(TAU * 0.4 * t)))
end

local function walk(p: Pose, t: number)
	local s = math.sin(TAU * 1.4 * t)
	add(p, "ShoulderL", V(12 * s))
	add(p, "ShoulderR", V(-12 * s))
	add(p, "ElbowL", V(if s > 0 then -8 * s else 0))
	add(p, "ElbowR", V(if s < 0 then 8 * s else 0))
end

local function weave(p: Pose, t: number)
	add(p, "Hip", V(0, 0, 7 * math.sin(TAU * 2 * t)))
	add(p, "Neck", V(0, 6 * math.sin(TAU * 2 * t + 1), 0))
end

local P = BossRig.Poses

function BossRig.pose(state: string, attack: string?, tIn: number, tellLen: number?): Pose
	local t = math.max(0, tIn)
	local out: Pose
	if state == "TELL" then
		local tl = tellLen or 1
		if attack == "Suction" then
			out = blend(P.Crawl, P.Suction, t / 0.3)
		else
			local up = if attack == "Slam" then P.SlamUp else P.Rear
			out = blend(P.Crawl, up, t / math.min(0.4, tl * 0.4))
			weave(out, t)
		end
	elseif state == "ACTIVE" then
		out = blend(P.Suction, P.Suction, 1)
		add(out, "Hip", V(0.8 * math.sin(TAU * 6 * t)))
	elseif state == "RECOVER" then
		if attack == "Haymaker" then
			out = if t < 0.25 then blend(P.Rear, P.HayHit, t / 0.25) else blend(P.HayHit, P.Crawl, (t - 0.25) / 0.35)
		elseif attack == "Slam" then
			out = if t < 0.2 then blend(P.SlamUp, P.SlamHit, t / 0.2) else blend(P.SlamHit, P.Crawl, (t - 0.2) / 0.4)
		elseif attack == "Suction" then
			out = blend(P.Suction, P.Crawl, t / 0.6)
		else
			out = blend(P.Crawl, P.Crawl, 1)
		end
	elseif state == "GASSED" then
		out = blend(P.Crawl, P.Gassed, t / 0.3)
		add(out, "Hip", V(0.4 * math.sin(TAU * 1.2 * t)))
	elseif state == "KO" then
		out = blend(P.Crawl, P.Ko, t / Config.Boss.KoFlop)
	elseif state == "FLEX" then
		out = blend(P.Crawl, P.Flex, t / 0.5)
	elseif state == "ROAM" or state == "IDLE" then
		out = blend(P.Crawl, P.Crawl, 1)
		breathe(out, t)
		walk(out, t)
	else
		out = blend(P.Crawl, P.Crawl, 1)
		breathe(out, t)
	end
	return out
end

local function rot(v: Vector3): CFrame
	return CFrame.Angles(math.rad(v.X), math.rad(v.Y), math.rad(v.Z))
end

function BossRig.transforms(pose: Pose): { [string]: CFrame }
	local out = {}
	for _, j in JOINT_NAMES do
		out[j] = rot(get(pose, j))
	end
	return out
end

function BossRig.solve(pose: Pose): { [string]: CFrame }
	local s: { [string]: CFrame } = { Root = CFrame.identity }
	for _, j in BossRig.Joints do
		local parent = s[j.part0] or CFrame.identity
		s[j.part1] = parent * CFrame.new(j.pivot) * rot(get(pose, j.name)) * CFrame.new(-j.pivot)
	end
	for node, parent in BossRig.Welds do
		s[node] = s[parent] or CFrame.identity
	end
	return s
end

function BossRig.glovesOn(state: string, attack: string?): boolean
	if state == "FLEX" then
		return true
	end
	if (state == "TELL" or state == "RECOVER") and (attack == "Haymaker" or attack == "Slam") then
		return true
	end
	return false
end

function BossRig.nodeCFrame(pivot: CFrame, solved: { [string]: CFrame }, node: string, localCF: CFrame): CFrame
	return pivot * (solved[node] or CFrame.identity) * localCF
end

function BossRig.hitboxes(pivot: CFrame, solved: { [string]: CFrame }, glovesOn: boolean): { Box }
	local out: { Box } = {}
	for _, b in Config.BossBoxes do
		local bb = b :: any
		if not bb.gloves or glovesOn then
			table.insert(out, {
				name = bb.name,
				kind = bb.kind,
				shape = bb.shape,
				cf = pivot * (solved[bb.node] or CFrame.identity) * CFrame.new(bb.pos),
				size = bb.size,
			})
		end
	end
	return out
end

local function inside(b: Box, p: Vector3, inflate: number): boolean
	local l = b.cf:PointToObjectSpace(p)
	local hx, hy, hz = b.size.X / 2 + inflate, b.size.Y / 2 + inflate, b.size.Z / 2 + inflate
	if b.shape == "ball" then
		return (l.X / hx) ^ 2 + (l.Y / hy) ^ 2 + (l.Z / hz) ^ 2 <= 1
	end
	return math.abs(l.X) <= hx and math.abs(l.Y) <= hy and math.abs(l.Z) <= hz
end
BossRig.inside = inside

function BossRig.hitTest(boxes: { Box }, p: Vector3, inflate: number?, toothInflate: number?): Box?
	local inf = inflate or 0
	for _, b in boxes do
		local i = if b.name == "Tooth" then (toothInflate or inf) else inf
		if inside(b, p, i) then
			return b
		end
	end
	return nil
end

function BossRig.box(boxes: { Box }, name: string): Box?
	for _, b in boxes do
		if b.name == name then
			return b
		end
	end
	return nil
end

return BossRig
