--!strict
--[[
	Server: the single-player prototype's server side (gameplay engineer). The whole room is built and simulated on
	the player's own client (Shared.Sim.Session), so every body is owned by the player: full 3D tumbling with no
	network lag. The server only sets the world: gravity, no avatar, and the collision groups (shards bounce off the
	room only; groups can only be registered here).

	Server.Start()
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Plane = require(ReplicatedStorage.Shared.Sim.Plane)
local Progress = require(script.Parent.Progress)

local Server = {}

function Server.Start()
	workspace.Gravity = Config.Gravity
	Plane.Groups()
	Players.CharacterAutoLoads = false
	Progress.Start() -- levels opened and medals, saved with the kit's Store (remotes LevelResult, Progress)
end

return Server
