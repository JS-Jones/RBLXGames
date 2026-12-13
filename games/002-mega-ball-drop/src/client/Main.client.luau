--!strict
-- Mega Ball Drop client bootstrap: everything lives in modules (App wires them, each Start under pcall).
local ok, err = pcall(function()
	require(script.Parent:WaitForChild("App", 30) :: ModuleScript).Start()
end)
if not ok then
	warn("[MBD] client App failed: " .. tostring(err))
end

-- AFK (owner 2026-12-13): training stations and the AFK pour keep paying while idle, so stop Roblox's 20-minute idle
-- kick from ending an AFK session (a virtual click when the client reports idle).
local okIdle, errIdle = pcall(function()
	local VirtualUser = game:GetService("VirtualUser")
	game:GetService("Players").LocalPlayer.Idled:Connect(function()
		VirtualUser:CaptureController()
		VirtualUser:ClickButton2(Vector2.new())
	end)
end)
if not okIdle then
	warn("[MBD] anti-idle unavailable: " .. tostring(errIdle))
end
