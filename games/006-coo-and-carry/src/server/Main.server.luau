--!strict
-- Server bootstrap (contract §2, §3): starts the Game module. All logic lives in ServerScriptService.Server.Game.
local game_ = script.Parent:FindFirstChild("Game")
if game_ and game_:IsA("ModuleScript") then
	(require(game_) :: any).Start()
end
