--!strict
-- Rock Tycoon client bootstrap (owner: ui-engineer): the error beacon first, then App wires every client module
-- (each Start under pcall; failures go through the beacon).
local beacon = script.Parent:WaitForChild("Beacon", 30)
local Beacon: any = nil
if beacon then
	local okB, b = pcall(require, beacon :: ModuleScript)
	if okB and type(b) == "table" then
		Beacon = b
		pcall(b.Start)
	end
end
local app = script.Parent:WaitForChild("App", 30)
if app then
	local ok, err = pcall(function()
		(require(app :: ModuleScript) :: any).Start()
	end)
	if not ok then
		warn("[RT] client App failed: " .. tostring(err))
		if Beacon then
			Beacon.report("App", err)
		end
	end
end
