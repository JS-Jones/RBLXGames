--!strict
-- 06_reach: the shared rig's reach. The cake is far outside it; the rug's near edge, the fork's grip and the crate
-- are inside it; the hand never goes into the belly or under the floor; the body leans further for lower and
-- farther targets; and the geometry of each way to win adds up (fork from full reach passes the trolley handle and
-- the cake; a few rug strokes bring the cake in).
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.Shared.Config)
local IK = require(RS.Shared.Sim.IK)
local Session = require(RS.Shared.Sim.Session)

local r = IK.rig(Config)

local function reach(p: Vector3): number
	return (IK.clampTarget(r, p) - p).Magnitude
end

test("reach: cake far out, tools and rug in", function()
	local s = Session.new(workspace, Config)
	local cake = (s:Cake() :: BasePart).Position
	local rug = (s:Find("Rug") :: Model).PrimaryPart :: BasePart
	local edge = rug.CFrame:PointToWorldSpace(Vector3.new(rug.Size.X / 2 - 0.3, 0, 0)) + Vector3.new(0, Config.HandRadius + 0.1, 0)
	local grip = ((s:Find("Fork") :: Model):FindFirstChild("Grip") :: BasePart).CFrame:PointToWorldSpace(Vector3.new(0.4, 0, 0)) + Vector3.new(0, 0.5, 0)
	local crate = ((s:Find("Crate") :: Model).PrimaryPart :: BasePart).Position + Vector3.new(0, 1.3, -0.6)
	print(string.format("short of: cake %.2f, rug edge %.2f, fork grip %.2f, crate top %.2f", reach(cake), reach(edge), reach(grip), reach(crate)))
	expect(reach(cake) > 4, "the cake must be far out of reach")
	expect(reach(edge) < 0.15, "the rug edge must be reachable")
	expect(reach(grip) < 0.15, "the fork grip must be reachable")
	expect(reach(crate) < 0.15, "the crate top must be reachable")
	s:Destroy()
end)

test("hand never in the belly, under the floor, or behind the chair", function()
	for _, p in { Vector3.new(Config.HipX - Config.BellyForward, Config.HipY + Config.BellyUp, Config.HipZ), Vector3.new(4, -3, 0), Vector3.new(14, 3, 0) } do
		local t = IK.clampTarget(r, p)
		local pose = IK.solve(r, t, Vector3.zero)
		expect((t - pose.belly).Magnitude >= r.bellyR + r.handR - 0.05, "in the belly: " .. tostring(t))
		expect(t.Y >= r.handR, "under the floor: " .. tostring(t))
		expect(t.X <= r.hip.X + 0.61, "behind the chair: " .. tostring(t))
	end
end)

test("the body leans more for low and far targets; pose is continuous", function()
	local near = IK.solve(r, IK.clampTarget(r, Vector3.new(6, 4.5, 0.8)), Vector3.zero)
	local far = IK.solve(r, IK.clampTarget(r, Vector3.new(2, 4, 0.8)), Vector3.zero)
	local floor = IK.solve(r, IK.clampTarget(r, Vector3.new(3, 0.5, 0.8)), Vector3.zero)
	print(string.format("lean near %.0f far %.0f floor %.0f; stretch far %.2f", near.lean, far.lean, floor.lean, far.stretch))
	expect(near.lean < far.lean and far.lean <= floor.lean + 1, "lean order")
	expect(floor.lean > 45, "bends down to the floor")
	-- small hand moves give small pose changes
	local last = IK.solve(r, IK.clampTarget(r, Vector3.new(5, 3, 0.5)), Vector3.zero)
	for i = 1, 60 do
		local p = Vector3.new(5 - i * 0.05, 3 - i * 0.04, 0.5)
		local cur = IK.solve(r, IK.clampTarget(r, p), Vector3.zero)
		expect((cur.shoulder - last.shoulder).Magnitude < 0.3, "shoulder jump at step " .. i)
		expect((cur.elbow - last.elbow).Magnitude < 0.5, "elbow jump at step " .. i)
		last = cur
	end
	-- the arm is never longer than the bones
	expect((last.elbow - last.shoulder).Magnitude <= r.upper + 0.01, "upper arm length")
end)

test("the ways to win add up geometrically", function()
	local s = Session.new(workspace, Config)
	local rail = ((s:Find("Table") :: Model):FindFirstChild("RailNear") :: BasePart).Position
	local cake = (s:Cake() :: BasePart).Position
	-- hook: the fork held 3.5 from its end; the hand that puts the tip just inside the near low rail is reachable
	local L = Config.ForkLen - 3.5
	local tip = Vector3.new(rail.X - 0.7, 0.3, rail.Z)
	local pivot = Vector3.new(r.hip.X, r.hip.Y + r.torsoLen + 0.4, tip.Z)
	local hand = pivot + (tip - pivot).Unit * ((tip - pivot).Magnitude - L)
	print(string.format("hook: hand needed %s, short of it by %.2f", tostring(hand), (IK.clampTarget(r, hand) - hand).Magnitude))
	expect((IK.clampTarget(r, hand) - hand).Magnitude < 0.3, "the hook hand must be reachable")
	-- rug strokes: grab at the farthest reachable point of the rug, pull to just in front of the chair
	local rug = (s:Find("Rug") :: Model).PrimaryPart :: BasePart
	local edgeX = rug.Position.X + rug.Size.X / 2 - 0.4
	local stroke = 7.0 - edgeX
	local reachX = IK.clampTarget(r, Vector3.new(-20, cake.Y, cake.Z)).X
	local strokes = math.ceil((reachX - cake.X) / stroke)
	print(string.format("rug stroke %.2f studs, cake must travel %.2f: %d strokes", stroke, reachX - cake.X, strokes))
	expect(strokes >= 2 and strokes <= 3, "rug strokes " .. strokes)
	s:Destroy()
end)
