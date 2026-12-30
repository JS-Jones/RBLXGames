--!strict
--[[
	HudSlots: every always-on HUD element of the M0 build, as Kit.UI.HudLayout slots (ui-engineer). PURE DATA.
	Everything sits at the top: the bottom-left is the touch HOLD button (it replaces Roblox's thumbstick, which is
	hidden, so it lives in the kit's reserved thumb zone on purpose and is not a slot), and the bottom-right is
	where the aiming thumb rests.
	  Try       what to try at the nearest obstacle (Content.Hints)
	  Controls  the controls for the device in use (Content.Hints)
	  Status    "Run not verified" when the run is local only (Content.Hud.Unverified); hidden otherwise
	  Settings  the sensitivity button (Content.Settings)
	  Tune      Studio only: opens the TunePanel
]]

return {
	{ name = "Settings", anchor = "TL", w = 56, h = 56, order = 1, phone = { w = 48, h = 48 } },
	{ name = "Tune", anchor = "TL", w = 96, h = 56, order = 2, row = true, phone = { w = 80, h = 48 } },
	{ name = "Try", anchor = "TC", w = 480, h = 40, order = 1, phone = { w = 300, h = 34 } },
	{ name = "Controls", anchor = "TC", w = 480, h = 44, order = 2, phone = { w = 300, h = 44 } },
	{ name = "Status", anchor = "TR", w = 220, h = 32, order = 1, phone = { w = 150, h = 44 } },
}
