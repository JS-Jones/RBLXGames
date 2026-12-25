--!strict
--[[
	HudSlots: the ONE slot table for every always-on HUD element of Coo & Carry (contract §2, style.md "UI look"),
	placed with Lib.Kit.UI.HudLayout.bind. PURE (no services, no Instances): QA test 110 runs
	HudLayout.check(HudSlots.slots, HudSlots.opts) on all five devices and expects an empty list.

	TL  Coins (coin glyph + number), Tubes (leg-tube letter slots), Load (mini tower + "12/22" + fill bar).
	    The load chip sits under the coins (not top-right) so the right edge keeps room for the altimeter on phones.
	TC  Compass (heading strip: towns, the red letter diamond, the gold buyer coin), then ONE spot shared by two modes:
	    Status while flying (the chips row: SAFE / HIGH SKY / LOW SKY, FLEDGLING, RUFFLED, DIZZY, PUFFED!, ON THE WAY +;
	    under it one line: the objective, or the Market Flash countdown) and Perch while perched (the stall's FILL / +1,
	    the chute's running SOLD total, Gus's counter). Status and Perch never show together (opts.exclusive), so the
	    perch panel never covers the flight buttons or the thumbstick on any phone.
	BC  Order (the Big Order pill: progress, countdown, your place; tablet / desktop add the top 3). Only while an
	    order runs; it sits between the thumbstick zone and the flight buttons on every phone.
	    Mute (music / effects toggles) sits just above it.
	R   Altimeter (thin bar: ground, the Cloud Line tick, the ribbon band, your bird dot)
	BR  Stamina (bar over the flight buttons), then one button row: HomeBtn, DashBtn (SnatchBtn overlays it: the
	    same spot, never shown together), FlapBtn at the far right under the thumb.
	    The buttons are Control/Buttons' (gameplay-engineer); keep this ORDER, the overlay rule depends on it.
	Stamps, banners, hints and the letter card are transient centre overlays, not slots. The Kit toasts dock top right
	in the free space beside the TC slots and left of the altimeter (HudMath.toastRect; test 120 checks all 5 devices).

	HudSlots.slots: { Slot }   HudSlots.opts   HudSlots.names: { string }
	HudSlots.ui: { string }   slots bound by UI/*       HudSlots.control: { string }   slots bound by Control/*
	Control/Buttons binds: HudLayout.bind(button, "FlapBtn" | "DashBtn" | "SnatchBtn" | "HomeBtn", slots, opts)
]]

local HudSlots = {}

HudSlots.slots = {
	-- top left
	{ name = "Coins", anchor = "TL", w = 200, h = 56, phone = { w = 150, h = 44 } },
	{ name = "Tubes", anchor = "TL", w = 200, h = 40, phone = { w = 150, h = 32 } },
	{ name = "Load", anchor = "TL", w = 200, h = 56, phone = { w = 150, h = 44 } },
	-- top centre
	{ name = "Compass", anchor = "TC", w = 360, h = 56, phone = { w = 300, h = 52 } },
	{ name = "Status", anchor = "TC", w = 420, h = 72, group = "status", phone = { w = 276, h = 60 } },
	{ name = "Perch", anchor = "TC", w = 440, h = 180, group = "perch", phone = { w = 276, h = 94 } },
	-- bottom centre: the Big Order pill (only while an order runs; between the thumbstick zone and the flight
	-- buttons on every phone, so it never covers a control). Phone: progress + timer + your place; bigger: + top 3
	{ name = "Order", anchor = "BC", w = 300, h = 112, phone = { w = 130, h = 56 } },
	-- just above it: the two small sound toggles (music, effects); 46 / 44 px squares, so they stay tappable
	{ name = "Mute", anchor = "BC", w = 100, h = 46, phone = { w = 94, h = 44 } },
	-- right edge (middle band between the top-right corner and the flight buttons)
	{ name = "Altimeter", anchor = "R", w = 34, h = 300, phone = { w = 28, h = 84 } },
	-- bottom right: stamina on top, then HOME, DASH (SNATCH overlays it), FLAP
	{ name = "Stamina", anchor = "BR", w = 220, h = 18, phone = { w = 180, h = 14 } },
	{ name = "HomeBtn", anchor = "BR", w = 64, h = 64, phone = { w = 52, h = 52 } },
	{ name = "DashBtn", anchor = "BR", w = 96, h = 96, row = true, group = "dash", phone = { w = 80, h = 80 } },
	{ name = "SnatchBtn", anchor = "BR", w = 96, h = 96, row = true, group = "snatch", phone = { w = 80, h = 80 } },
	{ name = "FlapBtn", anchor = "BR", w = 120, h = 120, row = true, phone = { w = 100, h = 100 } },
}

HudSlots.opts = { exclusive = { { "dash", "snatch" }, { "status", "perch" } } }

HudSlots.ui = { "Coins", "Tubes", "Load", "Compass", "Status", "Perch", "Order", "Mute", "Altimeter", "Stamina" }
HudSlots.control = { "HomeBtn", "DashBtn", "SnatchBtn", "FlapBtn" }

HudSlots.names = {}
for _, s in HudSlots.slots do
	table.insert(HudSlots.names, s.name)
end

return HudSlots
