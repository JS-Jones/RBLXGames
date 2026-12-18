--!strict
--[[
	HudSlots: the ONE slot table of every always-on HUD element (Lib.Kit.UI.HudLayout). PURE data: QA runs
	HudLayout.check(HudSlots.slots, HudSlots.opts) on every device (phone 844x390, small phone 667x375, tablet,
	1366x768, 1920x1080). Looks live in each module; only sizes and anchors live here.

	money      TC  the Cash pill
	rebirth    TC  the Rebirth bar "$X / $1T" (from the Elemental Altar on)
	pack       TC  backpack slot row (x/N)
	objective  TC  the guide step / next goal line
	stats      TL  tank x/N, platform x/N, carried balls, rocks left in the current area (M1 gate #2)
	event      TR  the solo event chip ("GOLD HOUR IN 3:12")
	fever      TR  the FEVER / hype bar
	boost      TR  "x2 CASH 12:34" (Starter Bundle boost; only while it runs; phones show it in the STORE)
	map        R   the area progress map (6 areas, rocks left per area)
	menu       L   GOALS / SHOP / STORE / DAILY buttons (a column; a row on phones)
	drop       BR  DROP (only on the ledge)                 group "ctx"
	mine       BR  MINE (only near a vein, touch/gamepad)  group "ctx" (never with drop)
	ability    BR  the equipped ability (Rock Magnet / Sprint), with its cooldown (beside DROP / MINE)
	auto       BC  AUTO ON / OFF (Cliff Belt owners only)
	skip       BC  SKIP CAM (only during your fall)          group "fall" (never with auto: AUTO hides in a fall)
]]

local HudSlots = {}

HudSlots.slots = {
	{ name = "money", anchor = "TC", order = 1, w = 280, h = 60, phone = { w = 180, h = 40 } },
	{ name = "rebirth", anchor = "TC", order = 2, w = 280, h = 16, phone = { w = 180, h = 12 } },
	{ name = "pack", anchor = "TC", order = 3, w = 340, h = 50, phone = { w = 230, h = 32 } },
	{ name = "objective", anchor = "TC", order = 4, w = 560, h = 44, phone = { w = 250, h = 28 } },
	{ name = "stats", anchor = "TL", order = 1, w = 230, h = 136, phone = { w = 160, h = 96 } },
	{ name = "event", anchor = "TR", order = 1, w = 250, h = 40, phone = { w = 170, h = 26 } },
	{ name = "fever", anchor = "TR", order = 2, w = 250, h = 24, phone = { w = 170, h = 14 } },
	{ name = "boost", anchor = "TR", order = 3, w = 250, h = 30, hideOnPhone = true },
	{ name = "map", anchor = "R", order = 1, w = 200, h = 280, phone = { w = 110, h = 70 } },
	{ name = "menu", anchor = "L", order = 1, w = 120, h = 236, phone = { w = 190, h = 44 } },
	{ name = "drop", anchor = "BR", order = 1, w = 132, h = 132, group = "ctx", phone = { w = 88, h = 88 } },
	{ name = "mine", anchor = "BR", order = 2, w = 132, h = 132, group = "ctx", phone = { w = 88, h = 88 } },
	{ name = "ability", anchor = "BR", order = 3, row = true, w = 132, h = 60, phone = { w = 96, h = 44 } },
	{ name = "auto", anchor = "BC", order = 1, w = 170, h = 50, group = "auto", phone = { w = 120, h = 44 } },
	{ name = "skip", anchor = "BC", order = 2, w = 200, h = 52, group = "fall", phone = { w = 120, h = 44 } },
}

HudSlots.opts = { exclusive = { { "auto", "fall" } } }

return HudSlots
