--!strict
-- Client bootstrap (design/contract.md 4.6): Bus, then Table, then Hunt, then UI. Each Start returns quickly.
-- Each module is started in a pcall so one failing layer never stops the ones after it.

local Client = script.Parent

for _, name in { "Bus", "Table", "Hunt", "UI" } do
	local mod = Client:WaitForChild(name, 10)
	if mod then
		local ok, err = pcall(function()
			(require(mod) :: any).Start()
		end)
		if not ok then
			warn("[Client] " .. name .. ".Start failed: " .. tostring(err))
		end
	else
		warn("[Client] missing module " .. name)
	end
end
