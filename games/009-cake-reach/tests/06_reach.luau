--!strict
-- 06_reach: the shared rig's reach. The cake is far outside it; the rug's near end and a stretch of the fork are
-- inside it; the hand never goes into the belly or under the floor; the body leans further for lower and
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

test("reach: cake far out, the fork and the rug's near end in", function()
	local s = Session.new(workspace, Config)
	local cake = (s:Cake() :: BasePart).Position
	local rug = (s:Find("Rug") :: Model).PrimaryPart :: BasePart
	local edge = rug.CFrame:PointToWorldSpace(Vector3.new(rug.Size.X / 2 - 0.15, 0, 0)) + Vector3.new(0, Config.HandRadius + 0.02, 0)
	-- the fork stands by his knees: most of its handle must be within easy reach
	local fork = s:Find("Fork") :: Model
	local grip = fork:FindFirstChild("Grip") :: BasePart
	local reachable = 0
	for k = 0, math.floor(Config.ForkLen / 0.2) do
		local p = grip.CFrame:PointToWorldSpace(Vector3.new(-grip.Size.X / 2 + 0.2 * k, 0, 0)) + Vector3.new(0.5, 0, 0)
		if reach(p) < 0.1 then
			reachable += 0.2
		end
	end
	print(string.format("short of: cake %.2f, rug end %.2f; fork reachable along %.1f studs", reach(cake), reach(edge), reachable))
	expect(reach(cake) > 4, "the cake must be far out of reach")
	expect(reach(edge) < 0.12, "the rug's near end must be (only just) reachable")
	expect(reach(edge - Vector3.new(3, 0, 0)) > 0.1, "only the rug's near end is reachable")
	expect(reachable >= 2.5, "a good stretch of the fork is reachable")
	s:Destroy()
end)

test("hand never in the belly, under the floor, or behind the chair", function()
	for _, p in { Vector3.new(Config.HipX - Config.BellyForward, Config.HipY + Config.BellyUp, Config.HipZ), Vector3.new(4, -3, 0), Vector3.new(14, 3, 0) } do
		local t = IK.clampTarget(r, p)
		local pose = IK.solve(r, t, Vector3.zero)
		expect((t - pose.belly).Magnitude >= r.bellyR + r.handR - 0.05, "in the belly: " .. tostring(t))
		expect(t.Y >= r.handR, "under the floor: " .. tostring(t))
		expect(t.X <= r.hip.X + 0.01, "behind the chair: " .. tostring(t))
	end
end)

test("the body leans more for low and far targets; pose is continuous", function()
	local near = IK.solve(r, IK.clampTarget(r, Vector3.new(6, 4.5, Config.PlaneZ)), Vector3.zero)
	local far = IK.solve(r, IK.clampTarget(r, Vector3.new(2, 4, Config.PlaneZ)), Vector3.zero)
	local floor = IK.solve(r, IK.clampTarget(r, Vector3.new(3, 0.5, Config.PlaneZ)), Vector3.zero)
	print(string.format("lean near %.0f far %.0f floor %.0f; stretch far %.2f", near.lean, far.lean, floor.lean, far.stretch))
	expect(near.lean < far.lean and far.lean <= floor.lean + 1, "lean order")
	expect(far.lean <= Config.MaxLean + 0.01 and floor.lean <= Config.MaxLean + 0.01, "never tips out of the chair")
	-- his bottom stays on the cushion at the longest reach
	for _, p in { Vector3.new(-20, 0.5, Config.PlaneZ), Vector3.new(-20, 6, Config.PlaneZ), Vector3.new(4, 20, Config.PlaneZ) } do
		local pose = IK.solve(r, IK.clampTarget(r, p), Vector3.zero)
		expect((pose.hip - r.hip).Magnitude < 0.35, "the hips stay put: " .. tostring(pose.hip - r.hip))
	end
	-- small hand moves give small pose changes
	local last = IK.solve(r, IK.clampTarget(r, Vector3.new(5, 3, 0.5)), Vector3.zero)
	for i = 1, 60 do
		local p = Vector3.new(5 - i * 0.05, 3 - i * 0.04, 0.5)
		local cur = IK.solve(r, IK.clampTarget(r, p), Vector3.zero)
		expect((cur.shoulder - last.shoulder).Magnitude < 0.3, "shoulder jump at step " .. i)
		expect((cur.elbow - last.elbow).Magnitude < 0.5, "elbow jump at step " .. i)
		last = cur
	end
	expect(IK.clampTarget(r, Vector3.new(9, 0.6, Config.PlaneZ)).X < r.hip.X - 2, "no reaching down behind his knees")
	-- one length everywhere: full only near the end of his reach, and never more than the give
	local worst = 0
	for x = 1, 8 do
		for y = 1, 9, 2 do
			local h = IK.clampTarget(r, Vector3.new(x, y, Config.PlaneZ))
			local p = IK.solve(r, h, Vector3.zero)
			local total = (p.elbow - p.shoulder).Magnitude + (p.hand - p.elbow).Magnitude
			expect(total <= (r.upper + r.fore) * r.give + 0.05 and total >= (r.upper + r.fore) * r.tuck - 0.05, string.format("arm length %.2f at %d,%d", total, x, y))
			if (p.hand - p.shoulder).Magnitude > 2 then
				local bend = math.deg(math.acos(math.clamp((p.elbow - p.shoulder).Unit:Dot((p.hand - p.elbow).Unit), -1, 1)))
				worst = math.max(worst, bend)
			end
			expect(y > 7 or (p.hand - p.shoulder).Magnitude < 1.5 or p.elbow.Y < p.mouth.Y + 0.6, string.format("the elbow never crosses his face at %d,%d", x, y))
			-- (with the hand on his own shoulder there is no "side" to bend to)
			expect((p.hand - p.shoulder).Magnitude < 1.5 or p.elbow.Z >= p.shoulder.Z - 0.4, string.format("the elbow bends out to his side at %d,%d", x, y))
		end
	end
	print(string.format("sharpest elbow bend %.0f degrees", worst))
	expect(worst < 125, "no sharp folds: " .. worst)
	expect((last.elbow - last.shoulder).Magnitude <= r.upper * r.give + 0.01, "upper arm length")
end)

test("the ways to win add up geometrically (decision 10)", function()
	local s = Session.new(workspace, Config)
	local rail = ((s:Find("Table") :: Model):FindFirstChild("RailNear") :: BasePart).Position
	local cake = (s:Cake() :: BasePart).Position
	local pivot = Vector3.new(r.hip.X, r.hip.Y + r.torsoLen + 0.4, Config.PlaneZ)
	-- the tip's farthest reach toward a point: the hand as far as it goes that way, plus the fork held at its end
	local function tipShort(p: Vector3): number
		local d = p - pivot
		local far = IK.clampTarget(r, pivot + d.Unit * 30)
		far = Vector3.new(far.X, far.Y, Config.PlaneZ)
		return d.Magnitude - ((far - pivot).Magnitude - 0.3 + Config.ForkLen - 0.2)
	end
	local inner = rail.X - Config.RailThick / 2
	local railShort = tipShort(Vector3.new(inner - 0.3, 0.25, Config.PlaneZ))
	local cakeShort = math.huge
	for _, o in { Vector3.new(0.5, 0, 0), Vector3.new(0.5, 0.5, 0), Vector3.new(0, 0.7, 0), Vector3.new(0.45, -0.3, 0) } do
		cakeShort = math.min(cakeShort, tipShort(cake + o))
	end
	print(string.format("tines past the rail's inner face by %.2f; short of the cake by %.2f (ideal arm, no sag)", -railShort, cakeShort))
	expect(railShort < 0 and railShort > -1.2, "at full stretch the tines only just get inside the near rail")
	expect(cakeShort > 0.2, "the fork can't touch the cake before the table is dragged")
	-- rug strokes: grab at the farthest reachable point of the rug, pull to just in front of the chair
	local rug = (s:Find("Rug") :: Model).PrimaryPart :: BasePart
	local edgeX = rug.Position.X + rug.Size.X / 2 - 0.2
	local stroke = 5.2 - edgeX
	local reachX = IK.clampTarget(r, Vector3.new(-20, cake.Y, Config.PlaneZ)).X
	local strokes = math.ceil((reachX - cake.X) / stroke)
	print(string.format("rug stroke %.2f studs, cake must travel %.2f: %d strokes", stroke, reachX - cake.X, strokes))
	expect(strokes >= 2 and strokes <= 4, "rug strokes " .. strokes)
	s:Destroy()
end)
