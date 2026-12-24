--!strict
-- Client bootstrap (contract §2): Control, then View, then UI, each started in its own pcall.
for _, name in { "Control", "View", "UI" } do
	local mod = script.Parent:FindFirstChild(name)
	if mod and mod:IsA("ModuleScript") then
		local ok, err = pcall(function()
			(require(mod) :: any).Start()
		end)
		if not ok then
			warn("[Client] " .. name .. ".Start failed: " .. tostring(err))
		end
	end
end
