--!strict
-- Thin bootstrap (owner: gameplay-engineer WP-Server). The world first, then every game system.
-- Headless tests don't run this script: they call World.Build() and Game.Test.* themselves (design/contract.md).
local Server = script.Parent
local World = require(Server:WaitForChild("World"))
local Game = require(Server:WaitForChild("Game"))

World.Build()
Game.Start()
