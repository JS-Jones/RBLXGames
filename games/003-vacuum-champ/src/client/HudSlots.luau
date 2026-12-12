--!strict
--[[
	HudSlots: the ONE slot table for every always-on HUD element (contract §1.3), placed with Kit.UI.HudLayout.bind.
	PURE (no services, no Instances): QA requires it headlessly and runs HudLayout.check(HudSlots.slots, HudSlots.opts).

	Groups are modes that never show together. The free-play controls (act, shove, ability, nose) and the binned
	controls (binned) are exclusive pairs, so the BinPad (< > + EJECT) overlays the free buttons' spot and the
	BinTimer overlays the NoseMeter.
	Notes vs contract §1.3: Score (+ coins) is a TR slot under Knockdowns (the kit RoundHud score column); the steer
	buttons and EJECT are ONE slot, BinPad (three buttons in a row), so the overlay stays exact on every device; the
	NoseMeter sits bottom centre (the right edge is full on phones). Lobby-only StoreBtn / ModifierCard / StarterCard are M2.

	HudSlots.slots: { Slot }      HudSlots.opts = { exclusive = { { groupA, groupB } } }
	HudSlots.names: { string }    every slot name (QA: each must be bound by Hud)
]]

local HudSlots = {}

HudSlots.slots = {
	-- top centre: the ring card (bell + timer + objective; the kit RoundHud column)
	{ name = "RoundCard", anchor = "TC", w = 280, h = 150, phone = { w = 210, h = 118 } },
	-- top left: lives (kit hearts) + the size badge
	{ name = "Lives", anchor = "TL", w = 200, h = 44, phone = { w = 120, h = 36 } },
	{ name = "SizeBadge", anchor = "TL", w = 120, h = 44, row = true, phone = { w = 90, h = 36 } },
	-- top right: knockdowns ring card, then score + coins (kit RoundHud)
	{ name = "Knockdowns", anchor = "TR", w = 220, h = 70, phone = { w = 160, h = 46 } },
	{ name = "Score", anchor = "TR", w = 170, h = 108, phone = { w = 150, h = 60 } },
	-- left middle: the team strip (free / binned + timer / out)
	{ name = "TeamStrip", anchor = "L", w = 200, h = 200, phone = { w = 136, h = 92 } },
	-- bottom centre: bin timer while binned, else the nose meter
	{ name = "BinTimer", anchor = "BC", w = 296, h = 72, group = "binned", phone = { w = 128, h = 52 } },
	{ name = "NoseMeter", anchor = "BC", w = 260, h = 56, group = "nose", phone = { w = 128, h = 44 } },
	-- bottom right: ACTION + SHOVE (+ ABILITY, M2) while free; < > EJECT while binned
	{ name = "ActionBtn", anchor = "BR", w = 112, h = 112, group = "act", phone = { w = 84, h = 84 } },
	{ name = "ShoveBtn", anchor = "BR", w = 84, h = 84, row = true, group = "shove", phone = { w = 68, h = 68 } },
	{ name = "AbilityBtn", anchor = "BR", w = 84, h = 84, row = true, group = "ability", phone = { w = 64, h = 64 } },
	{ name = "BinPad", anchor = "BR", w = 292, h = 96, group = "binned", phone = { w = 228, h = 76 } },
}

HudSlots.opts = {
	exclusive = {
		{ "act", "binned" },
		{ "shove", "binned" },
		{ "ability", "binned" },
		{ "nose", "binned" },
	},
}

HudSlots.names = {}
for _, s in HudSlots.slots do
	table.insert(HudSlots.names, s.name)
end

return HudSlots
