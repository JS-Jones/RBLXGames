--!strict
--[[
	HudSlots: every always-on HUD element, as Kit.UI.HudLayout slots (ui-engineer). PURE DATA.
	Groups: "lobby" (walking around) never shows with "duel" or "duelline" (seated); HudSlots.Opts says so.
	The touch STAB button replaces the jump button in the duel (controls are off while seated), so it sits in the
	kit's reserved jump zone on purpose and is not a slot.
	  Objective  lobby: what to do                                  TC, group lobby
	  Score      duel: you vs them, dots out of 3, the cake timer   TC, overlays Objective
	  Status     duel: waiting / bot countdown / the one-line hint  TC
	  Wins       lobby: your win counter                            TC, overlays Status
	  Leave      duel: stand up                                     L
	  Grip       duel: your fork's grip while hooked                R
]]

local HudSlots = {
	{ name = "Objective", anchor = "TC", w = 520, h = 48, order = 1, group = "lobby", phone = { w = 330, h = 44 } },
	{ name = "Score", anchor = "TC", w = 620, h = 76, order = 2, group = "duel", phone = { w = 350, h = 58 } },
	{ name = "Status", anchor = "TC", w = 520, h = 44, order = 3, group = "duelline", phone = { w = 340, h = 38 } },
	{ name = "Wins", anchor = "TC", w = 200, h = 40, order = 4, group = "lobby", phone = { w = 150, h = 34 } },
	{ name = "Leave", anchor = "L", w = 120, h = 52, order = 1, group = "duel", phone = { w = 92, h = 44 } },
	{ name = "Grip", anchor = "R", w = 56, h = 220, order = 1, group = "duel", phone = { w = 44, h = 120 } },
}

return {
	slots = HudSlots,
	Opts = { exclusive = { { "lobby", "duel" }, { "lobby", "duelline" } } },
}
