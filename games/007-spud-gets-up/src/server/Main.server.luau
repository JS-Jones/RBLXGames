--!strict
-- Main (server): thin bootstrap. M0 runs only the fork-sim verifier; the game modules join it in M1.
local Game = script.Parent:WaitForChild("Game")
require(Game:WaitForChild("Verify")).Start()
