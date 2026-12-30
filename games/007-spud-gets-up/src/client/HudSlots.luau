--!strict
--[[
	HudSlots: every always-on HUD element, as Kit.UI.HudLayout slots (ui-engineer). PURE DATA.
	The bottom-left is the touch HOLD button (it replaces Roblox's thumbstick, which is hidden, so it lives in the
	kit's reserved thumb zone on purpose and is not a slot); the bottom-right is where the aiming thumb rests. So
	everything else sits at the top and on the left edge (style.md "UI look": height bar left, menu top-right).
	  Cakes     prologue cake counter (group "counter": never on screen with Height, so Height overlays it)
	  Height    the height number, top-left in the cake counter's place           group counter
	  Map       the height bar on the left edge (Kit ProgressMap, zone ticks, YOU and BEST), centred in the band
	            between the top-left chip and the touch HOLD button's thumb zone (short on phones). It has no
	            group on purpose: it shows WITH the height number, so every overlap with it is checked.
	  Try       what to try now (Content.Hints)
	  Controls  the controls for the device in use (Content.Hints)
	  Settings  the menu button (opens Settings)
	  Status    "not verified" / casual tag (hidden otherwise)
	  Wiggle    WIGGLE, only when stuck
	  Tune      Studio only: the TunePanel
]]

return {
	{ name = "Cakes", anchor = "TL", w = 150, h = 44, order = 1, group = "counter", phone = { w = 120, h = 44 } },
	{ name = "Height", anchor = "TL", w = 150, h = 44, order = 2, group = "counter", phone = { w = 120, h = 44 } },
	{ name = "Map", anchor = "L", w = 110, h = 300, order = 1, phone = { w = 80, h = 88 } },
	{ name = "Try", anchor = "TC", w = 420, h = 40, order = 1, phone = { w = 280, h = 34 } },
	{ name = "Controls", anchor = "TC", w = 420, h = 44, order = 2, phone = { w = 280, h = 44 } },
	{ name = "Settings", anchor = "TR", w = 56, h = 56, order = 1, phone = { w = 48, h = 48 } },
	{ name = "Tune", anchor = "TR", w = 96, h = 56, order = 2, row = true, phone = { w = 80, h = 48 } },
	{ name = "Status", anchor = "TR", w = 220, h = 32, order = 3, phone = { w = 150, h = 44 } },
	{ name = "Wiggle", anchor = "TR", w = 140, h = 56, order = 4, phone = { w = 120, h = 48 } },
}
