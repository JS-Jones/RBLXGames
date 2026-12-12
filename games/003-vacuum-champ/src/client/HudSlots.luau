--!strict
--[[
	HudSlots: the ONE slot table for every always-on HUD element (contract §1.1 UI, GDD §12.4), placed with
	Kit.UI.HudLayout.bind. PURE (no services, no Instances): QA requires it headlessly and runs
	HudLayout.check(HudSlots.slots, HudSlots.opts) on every device.

	TC  BossBar (K.O. NOZZLE + HP bar + %), Clock (kit RoundHud "Top": phase, fight clock, objective line)
	TL  Cash (kit RoundHud coin chip), NextGoal (the next gun: "Jab Revolver $1,240/$2,000", tap = GUNS)
	TR  DamageBoard (kit Leaderboard live board: this fight's damage)
	BL  GunsBtn (GUNS panel; key G)            BR  FireBtn (touch only: hold to fire; sits above the jump button)
	Centre overlays (crosshair, stamps, KO'd card, tips, banners) are transient and never part of the layout.

	HudSlots.slots: { Slot }      HudSlots.opts = {}      HudSlots.names: { string }  (QA: each one is bound by Hud)
]]

local HudSlots = {}

HudSlots.slots = {
	{ name = "BossBar", anchor = "TC", w = 480, h = 62, phone = { w = 300, h = 46 } },
	{ name = "Clock", anchor = "TC", w = 240, h = 128, phone = { w = 180, h = 92 } },
	{ name = "Cash", anchor = "TL", w = 190, h = 44, phone = { w = 140, h = 34 } },
	{ name = "NextGoal", anchor = "TL", w = 250, h = 46, phone = { w = 170, h = 38 } },
	{ name = "DamageBoard", anchor = "TR", w = 190, h = 186, phone = { w = 150, h = 110 } },
	{ name = "GunsBtn", anchor = "BL", w = 104, h = 56, phone = { w = 80, h = 48 } },
	{ name = "FireBtn", anchor = "BR", w = 120, h = 120, phone = { w = 96, h = 96 } },
}

HudSlots.opts = {}

HudSlots.names = {}
for _, s in HudSlots.slots do
	table.insert(HudSlots.names, s.name)
end

return HudSlots
