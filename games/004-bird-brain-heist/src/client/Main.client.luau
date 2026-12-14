--!strict
-- Don't Shoot the Pigeons! client bootstrap (contract §2): Control first (flight must never wait on the HUD),
-- then the ui-engineer's View and UI when they exist. Each Start is pcall-guarded.
local function start(name: string)
	local mod = script.Parent:FindFirstChild(name)
	if mod and mod:IsA("ModuleScript") then
		local ok, err = pcall(function()
			(require(mod) :: any).Start()
		end)
		if not ok then
			warn("[Client] " .. name .. ": " .. tostring(err))
		end
	end
end

start("Control")
start("View")
start("UI")
