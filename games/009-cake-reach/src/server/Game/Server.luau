--!strict
--[[
	Server: the single-player prototype's server side (gameplay engineer). The whole room is built and simulated on
	the player's own client (Shared.Sim.Session), so every body is owned by the player: full 3D tumbling with no
	network lag. The server only sets the world: gravity, no avatar.

	Server.Start()
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local Server = {}

function Server.Start()
	workspace.Gravity = Config.Gravity
	Players.CharacterAutoLoads = false
end

return Server
