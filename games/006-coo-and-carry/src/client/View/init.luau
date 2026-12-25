--!strict
--[[
	View: the client world visuals (ui-engineer; contract §2). U1: Fx (feathers, puffs, rings, stamps, DASH streaks +
	speed lines), Mood (HighSky / LowSky lighting), AirFx (Cloud Line wisps, high-sky streaks, ribbon rush),
	PigeonView (poses for every bird), TowerView (every bird's crate tower). U2: MarketView (piles, bubbles, chute). U3: DeliveryView (window, bubble, reaction, coins).
	U4 (danger): ActorView (hawks + NPC Postbirds from the Actors stream), LooseView (loose crates), TelegraphView
	(hawk ring / shadow / edge arrow, snatch glint, DODGE! / DODGED!), SnatchView (SNATCH button + lock-on, shifty
	eye), TagView (names + FLEDGLING / RUFFLED / DIZZY / Postbird tags); pure helpers DangerMath and Who.
	U5: BeaconView (the Big Order's gold beacon), RoostView (Roost Row name labels). Main.client.luau calls View.Start() after Control; every module loads and
	starts under its own pcall.
	TargetView (the letter / buyer beams, pills, rings and window glow in the world), Preload (meshes during the intro).
	SkyView (crumb trails, thermal spirals, the Big Order approach lane).
	View.Start()
]]

local View = {}

local started = false

function View.Start()
	if started then
		return
	end
	started = true
	local Ctx = require(script.Parent.UI.Ctx) :: any
	pcall(function()
		(require(script.Parent.UI.Beacon) :: any).Start()
	end)
	for _, name in { "Fx", "Mood", "AirFx", "PigeonView", "TowerView", "MarketView", "DeliveryView", "ActorView", "LooseView", "TelegraphView", "SnatchView", "TagView", "BeaconView", "RoostView", "DiveView", "TargetView", "SkyView", "Preload", "AudioView" } do
		local m = script:FindFirstChild(name)
		if m and m:IsA("ModuleScript") then
			local ok, err = pcall(function()
				(require(m) :: any).Start()
			end)
			if not ok then
				Ctx.warnOnce("View." .. name, err)
			end
		end
	end
end

return View
