--!strict
--[[
	HudSlots: the ONE slot table of every always-on HUD element (Lib.Kit.UI.HudLayout). PURE data: QA runs
	HudLayout.check(HudSlots.slots, HudSlots.opts) on every device (phone 844x390, small phone 667x375, tablet,
	1366x768, 1920x1080). Looks live in each module; only sizes and anchors live here.

	money      TC  the Cash pill
	pack       TC  backpack slot row (x/N)
	objective  TC  the guide step / next goal line
	stats      TL  tank x/N, platform x/N, carried balls
	map        R   the area progress map (6 areas)
	drop       BR  DROP (only on the ledge)                 group "ctx"
	mine       BR  MINE (only near a vein, touch/gamepad)  group "ctx" (never with drop)
	skip       BC  SKIP CAM (only during your fall)
]]

local HudSlots = {}

HudSlots.slots = {
	{ name = "money", anchor = "TC", order = 1, w = 280, h = 60, phone = { w = 180, h = 42 } },
	{ name = "pack", anchor = "TC", order = 2, w = 340, h = 50, phone = { w = 230, h = 34 } },
	{ name = "objective", anchor = "TC", order = 3, w = 560, h = 44, phone = { w = 290, h = 30 } },
	{ name = "stats", anchor = "TL", order = 1, w = 210, h = 104, phone = { w = 150, h = 78 } },
	{ name = "map", anchor = "R", order = 1, w = 180, h = 320, phone = { w = 118, h = 110 } },
	{ name = "drop", anchor = "BR", order = 1, w = 132, h = 132, group = "ctx", phone = { w = 88, h = 88 } },
	{ name = "mine", anchor = "BR", order = 2, w = 132, h = 132, group = "ctx", phone = { w = 88, h = 88 } },
	{ name = "skip", anchor = "BC", order = 1, w = 200, h = 52, phone = { w = 120, h = 44 } },
}

HudSlots.opts = {}

return HudSlots
