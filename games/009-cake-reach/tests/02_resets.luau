--!strict
-- 02_resets: 50 resets (with smashing in between) leave nothing behind.
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.Shared.Config)
local Props = require(RS.Shared.Sim.Props)
local Session = require(RS.Shared.Sim.Session)

local function count(): number
	return #workspace:GetDescendants()
end

test("50 resets leave no leftovers", function()
	local s = Session.new(workspace, Config)
	local base = count()
	local folderCount = #s.folder:GetDescendants()
	for i = 1, 50 do
		-- smash something and hold something before each reset
		s.now += 5
		local cup = s:Find("Teacup")
		if cup then
			s.smash:Break(cup)
		end
		if i % 3 == 0 then
			s.rig.hand.CFrame = CFrame.new((((s:Find("Book") or Props.Build("Book", CFrame.new(4.5, 0.02, Config.PlaneZ), s.folder)) :: Model).PrimaryPart :: BasePart).Position + Vector3.new(0, 0.5, 0))
			s.rig:Grab()
		end
		s:Reset()
	end
	local plays = 0
	for _, c in workspace:GetChildren() do
		if c.Name == "Play" then
			plays += 1
		end
	end
	print(string.format("descendants before %d after %d; play folder %d -> %d; resets %d", base, count(), folderCount, #s.folder:GetDescendants(), s.resets))
	expect(plays == 1, "one Play folder, found " .. plays)
	expect(count() == base, "leftovers: " .. (count() - base))
	expect(#s.folder:GetDescendants() == folderCount, "folder grew")
	expect(#s.smash.shards == 0, "shards survived a reset")
	expect(s.resets == 50, "reset count")
	s:Destroy()
end)
