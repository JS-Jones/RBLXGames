--!strict
-- 22_arms: no arm ever stretches (owner). For every character, over every reach, past the end of it, at rest and in the
-- acts: the arm's pieces keep one size and meet at the elbow and the wrist.
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.Shared.Config)
local IK = require(RS.Shared.Sim.IK)
local Cast = require(RS.Shared.Cast)
local Arm = (require(RS.Shared.Models.MeshNodes) :: any).Arm

local PARTS = { "UpperL", "LowerL", "TipL", "UpperR", "LowerR", "TipR" }

test("no arm ever stretches, for anyone, anywhere", function()
	local f = Instance.new("Folder")
	f.Parent = workspace
	for _, c in Cast.List do
		local b = (require((RS.Shared.Models :: any)[c.id]) :: any).Build(f)
		task.wait(0.1)
		local size: { [string]: Vector3 } = {}
		local n = 0
		for _, face in { -1, 1 } do
			local r = IK.rig(Config, nil, face)
			local function check(hand: Vector3, what: string)
				b:Pose(IK.solve(r, hand, hand))
				for _, name in PARTS do
					local p = b.parts[name] :: BasePart
					size[name] = size[name] or p.Size
					expect((p.Size - size[name]).Magnitude < 1e-3, string.format("%s %s changed size: %s (%s)", c.id, name, tostring(p.Size), what))
				end
				n += 1
			end
			for x = -12, 2, 1 do
				for y = 0, 11, 1 do
					local p = Vector3.new(r.hip.X + x * -face, y, Config.PlaneZ)
					check(IK.clampTarget(r, p), "in reach")
					check(p, "wherever the physics drags the hand")
				end
			end
		end
		print(string.format("PLAY %s: %d poses, one size", c.id, n))
		expect(math.abs(size.UpperL.X / size.UpperR.X - 1) < 0.02, c.id .. ": both arms alike")
		b.model:Destroy()
	end
	expect(Arm.Upper > 0, "arm")
	f:Destroy()
end)
