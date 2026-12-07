--!strict
-- Self-test world: a small scene that exercises lib/Build and gives render_map something to draw.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Build = require(ReplicatedStorage:WaitForChild("Lib"):WaitForChild("Build"))

local World = {}

function World.Build(): Model
	local existing = workspace:FindFirstChild("World")
	if existing then
		return existing :: Model
	end
	local root = Instance.new("Model")
	root.Name = "World"

	Build.part({ Name = "Ground", Size = Vector3.new(120, 2, 120), Position = Vector3.new(0, -1, 0), Color = Color3.fromRGB(70, 90, 70), Material = Enum.Material.Grass, Parent = root })
	local spawn = Instance.new("SpawnLocation")
	spawn.Anchored = true
	spawn.Size = Vector3.new(10, 1, 10)
	spawn.Position = Vector3.new(0, 0.5, -40)
	spawn.Parent = root

	-- A ring of pillars and a glowing centrepiece.
	Build.ring(Vector3.new(0, 0, 0), 30, 12, function(i, cf)
		local h = 6 + (i % 3) * 4
		Build.part({ Size = Vector3.new(4, h, 4), CFrame = cf + Vector3.new(0, h / 2, 0), Color = Color3.fromHSV(i / 12, 0.6, 0.9), Parent = root })
	end)
	local core = Build.part({ Name = "Core", Shape = "Ball", Size = Vector3.new(10, 10, 10), Position = Vector3.new(0, 8, 0), Color = Color3.fromRGB(255, 200, 60), Material = Enum.Material.Neon, Parent = root })
	Build.light(core, core.Color, 30, 2)
	Build.wedge({ Size = Vector3.new(10, 6, 14), CFrame = CFrame.new(0, 3, 22) * CFrame.Angles(0, math.pi, 0), Color = Color3.fromRGB(120, 110, 150), Parent = root })
	local sign = Build.part({ Name = "Sign", Size = Vector3.new(16, 6, 1), Position = Vector3.new(0, 4, -50), Color = Color3.fromRGB(30, 30, 40), Parent = root })
	Build.label(sign, "STUDIO SELF-TEST", { Face = Enum.NormalId.Back })

	root.Parent = workspace
	return root
end

return World
