--!strict
-- UI layout check (owner 2026-12-11: no overlaps). Pure: Client.HudLayout computes every HUD rect per screen size.
local HudLayout = require(game:GetService("StarterPlayer").StarterPlayerScripts.Client.HudLayout) :: any

local INSET = HudLayout.Inset
local SCREENS = {
	{ name = "desktop 1920x1080", w = 1920, h = 1080, touch = false },
	{ name = "laptop 1366x768", w = 1366, h = 768, touch = false },
	{ name = "phone 844x390", w = 844, h = 390, touch = true },
	{ name = "tablet 1024x768", w = 1024, h = 768, touch = true },
	{ name = "touch laptop 1366x768", w = 1366, h = 768, touch = true },
	{ name = "phone 932x430", w = 932, h = 430, touch = true },
}

for _, s in SCREENS do
	test("no HUD overlaps: " .. s.name, function()
		local g = s.h - INSET
		local L = HudLayout.compute(s.w, g, s.touch, math.min(s.w, s.h) <= 500)
		local bad = HudLayout.overlaps(L)
		expect(#bad == 0, table.concat(bad, ", "))
	end)
end

test("height map flush right and centred", function()
	for _, s in SCREENS do
		local g = s.h - INSET
		local m = HudLayout.compute(s.w, g, s.touch, math.min(s.w, s.h) <= 500).rects.map
		expect(m.x + m.w == s.w, s.name .. ": map not flush right")
		expect(math.abs((m.y + m.h / 2) - g / 2) <= 1, s.name .. ": map not centred")
	end
end)

test("touch targets >= 44 px", function()
	for _, s in SCREENS do
		local r = HudLayout.compute(s.w, s.h - INSET, s.touch, math.min(s.w, s.h) <= 500).rects
		for _, n in { "store", "invite", "daily", "goals", "upgrades", "shop", "ability", "drop", "carpet", "skip" } do
			expect(r[n].h >= 44 and r[n].w >= 44, s.name .. ": " .. n .. " too small")
		end
	end
end)
