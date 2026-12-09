--!strict
-- Mega Ball Drop server bootstrap: build the world, then start the game (contract §7).
local World = require(script.Parent.World)
local Game = require(script.Parent.Game)

World.Build()
Game.Start()
