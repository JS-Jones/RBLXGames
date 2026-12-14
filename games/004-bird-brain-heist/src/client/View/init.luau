--!strict
--[[
	View: the client world visuals (ui-engineer; contract §2): Fx (poof, feathers, DASH streaks + speed lines, gate),
	SnowballView (paint shells), TurretView (sentry aim + recoil), PigeonView (poses, scale, invisibility, shields),
	PoopView (Poop Bomb lob + dome splat), Mood (lighting layers). Main.client.luau calls View.Start() after Control.
	Every module loads and starts under pcall.
	View.Start()
]]

local View = {}

local started = false

function View.Start()
	if started then
		return
	end
	started = true
	for _, name in { "Fx", "Mood", "SnowballView", "TurretView", "PigeonView", "PoopView" } do
		local m = script:FindFirstChild(name)
		if m and m:IsA("ModuleScript") then
			local ok, err = pcall(function()
				(require(m) :: any).Start()
			end)
			if not ok then
				warn("[DSP] View." .. name .. ": " .. tostring(err))
			end
		end
	end
end

return View
