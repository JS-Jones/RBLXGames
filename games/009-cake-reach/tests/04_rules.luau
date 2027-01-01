--!strict
-- 04_rules: the cake on the floor (or rug) loses and the room resets after the beat; the cake at the mouth wins;
-- the cake on its plate on the rug is not "on the floor".
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.Shared.Config)
local Session = require(RS.Shared.Sim.Session)

local function moveCake(s: any, cf: CFrame)
	local m = s:Find("Cake") :: Model
	m:PivotTo(cf)
end

test("cake on the floor loses, then resets within the reset time", function()
	local s = Session.new(workspace, Config)
	local events = {}
	s.onEvent = function(k: string)
		table.insert(events, k)
	end
	s.touched = true -- (an untouched fall is put back quietly: 08_safety)
	moveCake(s, CFrame.new(2, 0.0, 3.5))
	expect(s:CakeOnFloor(), "on the bare floor")
	s:Step(1 / 60)
	expect(s.state == "lost" and s.drops == 1, "lost")
	local t = 0
	while s.state == "lost" and t < 5 do
		s:Step(1 / 60)
		t += 1 / 60
	end
	print(string.format("reset after %.2f s; events %s", t, table.concat(events, ",")))
	expect(s.state == "play" and s.resets == 1, "reset")
	expect(t <= Config.ResetTime, "reset took " .. t)
	expect(not s:CakeOnFloor(), "cake back on the trolley")
	s:Destroy()
end)

test("cake on the rug loses; cake on its plate on the rug doesn't", function()
	local s = Session.new(workspace, Config)
	local rug = (s:Find("Rug") :: Model).PrimaryPart :: BasePart
	local rugTop = rug.Position.Y + rug.Size.Y / 2
	moveCake(s, CFrame.new(0, rugTop, 0.2))
	expect(s:CakeOnFloor(), "cake on the rug")
	moveCake(s, CFrame.new(0, rugTop + 0.22, 0.2))
	expect(not s:CakeOnFloor(), "cake on a plate on the rug")
	moveCake(s, CFrame.new(0, -10, 0))
	expect(s:CakeOnFloor(), "fell out of the room")
	s:Destroy()
end)

test("cake at the mouth wins", function()
	local s = Session.new(workspace, Config)
	s:Step(1 / 60)
	local mouth = s:PlaneMouth()
	moveCake(s, CFrame.new(mouth + Vector3.new(-0.3, -0.5, 0)))
	s:Step(1 / 60)
	expect(s.state == "won" and s.wins == 1, "won: " .. s.state)
	s:Destroy()
end)
