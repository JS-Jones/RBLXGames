--!strict
-- Main (server): thin bootstrap (contract 2). The game is data-driven (the fork sim); the world is built on the client.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Requiring Models on the server loads the mesh packs in the background (the client shows the part fallback until then).
task.spawn(function()
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Models"))
end)

require(script.Parent:WaitForChild("Game")).Start()
