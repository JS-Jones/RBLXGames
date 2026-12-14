--!strict
-- Don't Shoot the Pigeons! server bootstrap (contract v3 §2): all game logic lives in ServerScriptService.Server.Game.
require(script.Parent:WaitForChild("Game") :: ModuleScript).Start()
