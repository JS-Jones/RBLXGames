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
	for _, p in { Vector3.new(Config.BellyX, Config.BellyY, Config.HipZ), Vector3.new(4, -3, 0), Vector3.new(14, 3, 0) } do
		local t = IK.clampTarget(r, p)
		expect((t - r.belly).Magnitude >= r.bellyR + r.handR, "in the belly: " .. tostring(t))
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
	local trolley = s:Find("Trolley") :: Model
	local handle = (trolley:FindFirstChild("Handle") :: BasePart).Position
	local cake = (s:Cake() :: BasePart).Position
	local forkLen = 10 - 0.4 -- held 0.4 from the handle end
	-- the farthest the hand gets at handle height, then the fork along the arm from there
	local h = IK.clampTarget(r, Vector3.new(-20, 4.6, 0.3))
	local pivot = r.hip + Vector3.new(0, r.torsoLen + 0.4, r.side)
	local dir = (h - pivot).Unit
	local tip = h + dir * forkLen
	print(string.format("hand max %.2f at y %.2f; fork tip x %.2f; handle x %.2f; cake x %.2f", h.X, h.Y, tip.X, handle.X, cake.X))
	expect(tip.X < handle.X - 0.5, "the fork can get past the trolley handle")
	expect(tip.X < cake.X - 0.5, "the fork can reach past the cake")
	-- rug strokes: grab at the near edge, pull to just in front of the chair
	local rug = (s:Find("Rug") :: Model).PrimaryPart :: BasePart
	local edgeX = rug.Position.X + rug.Size.X / 2 - 0.4
	local stroke = 7.0 - edgeX
	local need = (cake.X + 0.0) -- the cake must come to where the hand reaches at its height
	local reachX = IK.clampTarget(r, Vector3.new(-20, cake.Y, cake.Z)).X
	local strokes = math.ceil((reachX - need) / stroke)
	print(string.format("rug stroke %.2f studs, cake must travel %.2f: %d strokes", stroke, reachX - need, strokes))
	expect(strokes >= 2 and strokes <= 3, "rug strokes " .. strokes)
	s:Destroy()
end)
