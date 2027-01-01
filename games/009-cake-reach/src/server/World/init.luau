--!strict
--[[
	World: the scenery around the play area (world-builder). The props and Mortimer are built on the player's client
	(Shared.Sim.Session); the room's look is static, so the server builds it once and it replicates.

	World.Build(): Model   idempotent: workspace.World (with the room scenery, Shared.Models.Room, inside)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Room = require(ReplicatedStorage.Shared.Models.Room)

local World = {}

function World.Build(): Model
	local have = workspace:FindFirstChild("World")
	if have and have:IsA("Model") then
		return have
	end
	local w = Instance.new("Model")
	w.Name = "World"
	w.Parent = workspace
	Room.Build(w)
	return w
end

return World
