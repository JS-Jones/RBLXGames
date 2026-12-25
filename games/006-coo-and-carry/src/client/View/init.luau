--!strict
--[[
	View: the client world visuals (ui-engineer; contract §2). U1: Fx (feathers, puffs, rings, stamps, DASH streaks +
	speed lines), Mood (HighSky / LowSky lighting), AirFx (Cloud Line wisps, high-sky streaks, ribbon rush),
	PigeonView (poses for every bird), TowerView (every bird's crate tower). U2: MarketView (piles, bubbles, chute). U3: DeliveryView (window, bubble, reaction, coins). Later: ActorView, LooseView, MarkerView,
	DeliveryView, MarketView, TelegraphView. Main.client.luau calls View.Start() after Control; every module loads and
	starts under its own pcall.
	View.Start()
]]

local View = {}

local started = false

function View.Start()
	if started then
		return
	end
	started = true
	for _, name in { "Fx", "Mood", "AirFx", "PigeonView", "TowerView", "MarketView", "DeliveryView" } do
		local m = script:FindFirstChild(name)
		if m and m:IsA("ModuleScript") then
			local ok, err = pcall(function()
				(require(m) :: any).Start()
			end)
			if not ok then
				warn("[CooCarry] View." .. name .. ": " .. tostring(err))
			end
		end
	end
end

return View
