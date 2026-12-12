--!strict
-- Escape the Vacuum Champ client bootstrap: everything lives in modules (App wires them, each Start under pcall).
local ok, err = pcall(function()
	require(script.Parent:WaitForChild("App", 30) :: ModuleScript).Start()
end)
if not ok then
	warn("[VC] client App failed: " .. tostring(err))
end
