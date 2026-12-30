--!strict
-- Main (server): thin bootstrap. M0 runs only the fork-sim verifier; the game modules join it in M1.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Requiring Models on the server loads the mesh packs in the background (the client shows the part fallback until then).
task.spawn(function()
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Models"))
end)

local Game = script.Parent:WaitForChild("Game")
local Verify = require(Game:WaitForChild("Verify"))
Verify.CourseName = "preview"
Verify.Start()
