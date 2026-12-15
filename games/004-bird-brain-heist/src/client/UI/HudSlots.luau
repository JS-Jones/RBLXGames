--!strict
--[[
	HudSlots: the ONE slot table for every always-on HUD element of Don't Shoot the Pigeons! (contract §1.1 UI,
	GDD §12), placed with Kit.UI.HudLayout.bind. PURE (no services, no Instances): QA requires it headlessly and runs
	HudLayout.check(HudSlots.slots, HudSlots.opts) on every device.

	TC  Clock (kit RoundHud "Top": lobby / countdown / results timer) and MatchBar (ROUND 3/10, crossing timer, LEFT,
	    objective) share one spot (group "top": never shown together); Status under it (NEXT TURRET / spectate bar)
	TL  Crumbs (kit RoundHud "Right": match score + Crumbs), Build (shield bubbles + owned card chips)
	TR  Board (kit Leaderboard live board; hidden on phones, the player list has the same numbers), then the SHOP and
	    STORE (Robux) buttons in one row under it (on phones the Board is hidden, so they sit at the very top right)
	BC  Ready (lobby only: READY button + "2/4 READY"; between the thumbstick and jump zones on phones)
	BR  pigeon mode: Abilities (up to 3 ability buttons, ui-engineer) over DashBtn + FlapBtn (Control, gameplay-engineer)
	    turret mode: StormBtn (BARRAGE, ui-engineer) over ZoomBtn + FireBtn (Control, gameplay-engineer)
	    Abilities / StormBtn share a group; pigeon and turret buttons are exclusive groups (HudSlots.opts.exclusive),
	    so each mode's buttons overlay the other's spots. Keep this ORDER: the overlay rule depends on it.
	Centre overlays (draft screen, reveal / recap banners, crosshair, stamps, edge glow) are transient, not slots.

	HudSlots.slots: { Slot }   HudSlots.opts   HudSlots.names: { string }
	HudSlots.ui: { string }        the slots bound by UI/*          HudSlots.control: { string }  bound by Control/*
	Control/Buttons binds its buttons with:
		HudLayout.bind(button, "FlapBtn" | "DashBtn" | "FireBtn" | "ZoomBtn", HudSlots.slots, HudSlots.opts)
]]

local HudSlots = {}

HudSlots.slots = {
	-- top centre
	{ name = "Clock", anchor = "TC", w = 300, h = 128, group = "top", phone = { w = 220, h = 96 } },
	{ name = "MatchBar", anchor = "TC", w = 440, h = 104, group = "top", phone = { w = 236, h = 74 } },
	{ name = "Status", anchor = "TC", w = 380, h = 48, phone = { w = 216, h = 40 } },
	-- top left
	{ name = "Crumbs", anchor = "TL", w = 170, h = 106 },
	{ name = "Build", anchor = "TL", w = 300, h = 44, phone = { w = 200, h = 36 } },
	-- top right
	{ name = "Board", anchor = "TR", w = 210, h = 196, hideOnPhone = true },
	{ name = "ShopBtn", anchor = "TR", w = 76, h = 76, phone = { w = 48, h = 48 } },
	{ name = "StoreBtn", anchor = "TR", w = 76, h = 76, row = true, phone = { w = 48, h = 48 } },
	-- bottom centre: the lobby READY button (between the thumbstick and the jump button on phones)
	{ name = "Ready", anchor = "BC", w = 260, h = 76, phone = { w = 128, h = 56 } },
	-- bottom right: the ability row on top (BARRAGE overlays it for the turret), then DASH + FLAP (turret: ZOOM + FIRE)
	{ name = "Abilities", anchor = "BR", w = 256, h = 80, group = "abil", phone = { w = 192, h = 60 } },
	{ name = "StormBtn", anchor = "BR", w = 80, h = 80, group = "abil", phone = { w = 60, h = 60 } }, -- unused (BARRAGE is in the Abilities row); kept no bigger than Abilities
	{ name = "DashBtn", anchor = "BR", w = 104, h = 104, group = "pDash", phone = { w = 80, h = 80 } },
	{ name = "ZoomBtn", anchor = "BR", w = 88, h = 88, group = "tZoom", phone = { w = 68, h = 68 } },
	{ name = "FireBtn", anchor = "BR", w = 128, h = 128, row = true, group = "tFire", phone = { w = 96, h = 96 } },
	{ name = "FlapBtn", anchor = "BR", w = 128, h = 128, group = "pFlap", phone = { w = 96, h = 96 } },
}

local pigeonGroups = { "pDash", "pFlap" }
local turretGroups = { "tZoom", "tFire" }
local exclusive = {}
for _, p in pigeonGroups do
	for _, t in turretGroups do
		table.insert(exclusive, { p, t })
	end
end

HudSlots.opts = { exclusive = exclusive }

HudSlots.ui = { "Clock", "MatchBar", "Status", "Crumbs", "Build", "Board", "ShopBtn", "StoreBtn", "Ready", "Abilities", "StormBtn" }
HudSlots.control = { "DashBtn", "FlapBtn", "ZoomBtn", "FireBtn" }

HudSlots.names = {}
for _, s in HudSlots.slots do
	table.insert(HudSlots.names, s.name)
end

return HudSlots
