--!strict
-- Rock Tycoon server bootstrap (contract §12): build the world when it exists, then start the game.
local World = script.Parent:FindFirstChild("World")
if World then
	(require(World :: ModuleScript) :: any).Build()
end
require(script.Parent:WaitForChild("Game") :: ModuleScript).Start()
