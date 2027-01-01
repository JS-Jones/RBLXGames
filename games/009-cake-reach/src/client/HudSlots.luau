--!strict
--[[
	HudSlots: every always-on HUD element of Cake Too Far as Kit.UI.HudLayout slots (ui-engineer). PURE DATA:
	QA runs HudLayout.check(HudSlots.slots, HudSlots.Opts) on every device.
	The action fills the middle band of the screen (the table, the fork and Mortimer), so the HUD keeps to the
	corners and the wall at the top. The touch GRAB button (App) sits in the kit's reserved jump zone on purpose
	(there is no jump button: App turns the default touch controls off), so it is not a slot.
	  Log          the logbook tag: "Log 3" and tally marks                 TL
	  Level        the level's hanging luggage tag                          TL
	  Reset        round brass button                                       TR
	  Sound        sound on / off                                           TR
	  Hint         the first-minute hint chip (a few words, rarely shown)   TC
	  SubtitleTop  the subtitle strip on touch screens (clear of the thumb) TC
	  Subtitle     the subtitle strip with a mouse: bottom-left (style.md)  BL, not on phones
	The win card is a modal (the level is over), so it is not a slot.
]]

local slots = {
	{ name = "Log", anchor = "TL", w = 210, h = 52, order = 1, phone = { w = 150, h = 44 } },
	{ name = "Level", anchor = "TL", w = 230, h = 38, order = 2, phone = { w = 150, h = 32 } },
	{ name = "Reset", anchor = "TR", w = 64, h = 64, order = 1, phone = { w = 52, h = 52 } },
	{ name = "Sound", anchor = "TR", w = 52, h = 52, order = 2, phone = { w = 44, h = 44 } },
	{ name = "Hint", anchor = "TC", w = 440, h = 46, order = 1, phone = { w = 300, h = 38 } },
	{ name = "SubtitleTop", anchor = "TC", w = 560, h = 76, order = 2, phone = { w = 320, h = 60 } },
	{ name = "Subtitle", anchor = "BL", w = 620, h = 80, order = 1, hideOnPhone = true },
}

return {
	slots = slots,
	Opts = {},
}
