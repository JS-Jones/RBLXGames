--!strict
-- 23_ge_trails (gameplay-engineer, 4B; M1 gate must-fix 3): a physical trail check on the REAL world. Every area gate
-- is opened (World.applyPad), then PathfindingService walks from the tank pad to each area's first vein (or the end of
-- its Anchors route) and back: the path must succeed with NO Jump waypoints (owner: never make players jump), and its
-- length must be within 15% of Anchors.Areas[area].walk. Prints "TRAIL {json}" per area (the world-builder fixes trails).
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local HttpService = game:GetService("HttpService")
local PathfindingService = game:GetService("PathfindingService")
local Anchors = require(RS.Shared.Anchors) :: any

local World = require(SSS.Server.World) :: any
World.Build()
for _, id in { "area1", "area2", "area3", "area4", "area5" } do
	pcall(World.applyPad, id, false)
end
task.wait(1) -- let the gate tumbles settle (no physics wait in game logic; this is a test)

local function walk(a: Vector3, b: Vector3): (boolean, number, number, string)
	local path = PathfindingService:CreatePath({ AgentRadius = 2, AgentHeight = 5, AgentCanJump = false, WaypointSpacing = 4 })
	local ok, err = pcall(function()
		path:ComputeAsync(a, b)
	end)
	if not ok then
		return false, 0, 0, tostring(err)
	end
	if path.Status ~= Enum.PathStatus.Success then
		return false, 0, 0, path.Status.Name
	end
	local pts = path:GetWaypoints()
	local len, jumps = 0, 0
	for i, w in pts do
		if w.Action == Enum.PathWaypointAction.Jump then
			jumps += 1
		end
		if i > 1 then
			len += (Vector3.new(w.Position.X, 0, w.Position.Z) - Vector3.new(pts[i - 1].Position.X, 0, pts[i - 1].Position.Z)).Magnitude
		end
	end
	return true, len, jumps, "ok"
end

local tank = Anchors.TankPad.center + Vector3.new(0, 3, 0)

test("pathfinding sanity: spawn -> platform on the core plot", function()
	local ok, len, jumps, status = walk(Anchors.Spawn.Position + Vector3.new(0, 3, 0), Anchors.Platform.center + Vector3.new(12, 3, 0))
	print("TRAIL " .. HttpService:JSONEncode({ area = "core", out = status, len = len, jumps = jumps }))
	expect(ok, "core path: " .. status)
end)
for _, area in { "edge", "quarry", "cave", "magma", "diamond" } do
	local A = Anchors.Areas[area]
	if not A then
		continue
	end
	test("trail " .. area .. ": tank -> first vein and back, no jumps, length ~ walk", function()
		local list = Anchors.Veins[area]
		-- stand beside the vein (as Test.spot does), never inside its rock
		local target = if list and list[1] then list[1].pos + Vector3.new(0, 3, if list[1].big then 7 else 5.5) else A.route[#A.route] + Vector3.new(0, 3, 0)
		local ok, len, jumps, status = walk(tank, target)
		local ok2, len2, jumps2, status2 = walk(target, tank)
		print("TRAIL " .. HttpService:JSONEncode({ area = area, out = status, back = status2, len = len, lenBack = len2,
			jumps = jumps + jumps2, walk = A.walk }))
		expect(ok, area .. ": no path out (" .. status .. ")")
		expect(ok2, area .. ": no path back (" .. status2 .. ")")
		expect(jumps + jumps2 == 0, area .. ": jump waypoints " .. (jumps + jumps2))
		if ok then
			expect(math.abs(len - A.walk) <= 0.15 * A.walk, ("%s: path %.0f vs walk %.0f"):format(area, len, A.walk))
		end
	end)
end
