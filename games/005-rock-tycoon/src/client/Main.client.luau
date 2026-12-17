--!strict
-- Rock Tycoon client bootstrap (owner: ui-engineer): App wires every client module, each Start under pcall.
local app = script.Parent:WaitForChild("App", 30)
if app then
	local ok, err = pcall(function()
		(require(app :: ModuleScript) :: any).Start()
	end)
	if not ok then
		warn("[RT] client App failed: " .. tostring(err))
	end
end
