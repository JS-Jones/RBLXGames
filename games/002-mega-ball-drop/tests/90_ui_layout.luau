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
	{ name = "phone 667x375", w = 667, h = 375, touch = true }, -- owner patch 4: small phones
	{ name = "phone 896x414", w = 896, h = 414, touch = true },
	{ name = "android 800x360", w = 800, h = 360, touch = true },
	{ name = "android 740x360", w = 740, h = 360, touch = true },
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

-- Owner patch 5: phones are scaled down again; touch targets stay >= 40 px there (>= 44 px on bigger screens)
test("touch targets >= 44 px (phones >= 40 px)", function()
	for _, s in SCREENS do
		local small = math.min(s.w, s.h) <= 500
		local min = if small then 40 else 44
		local r = HudLayout.compute(s.w, s.h - INSET, s.touch, small).rects
		for _, n in { "store", "invite", "daily", "goals", "upgrades", "shop", "ability", "drop", "carpet", "skip" } do
			expect(r[n].h >= min and r[n].w >= min, s.name .. ": " .. n .. " too small")
		end
		local t = r.toggles
		expect(t.h >= min and t.w >= 2 * min, s.name .. ": the coil toggles too small")
	end
end)

-- Owner patch 4: phones keep the screen centre clear (the middle 24% x 34%; the top-centre Tickets / Hype / objective
-- stack and the one-at-a-time bottom slot excepted), on every phone size here (667 px and up).
test("phones keep the centre clear", function()
	local EXEMPT = { tickets = true, hype = true, objective = true, thumb = true, jump = true, skip = true, skipTip = true, stations = true }
	for _, s in SCREENS do
		if math.min(s.w, s.h) <= 500 then
			local g = s.h - INSET
			local L = HudLayout.compute(s.w, g, s.touch, true)
			local zone = { x = s.w * 0.38, y = g * 0.33, w = s.w * 0.24, h = g * 0.34 }
			for n, r in L.rects do
				if not EXEMPT[n] then
					expect(not HudLayout.hits(r, zone), s.name .. ": " .. n .. " in the centre")
				end
			end
		end
	end
end)

test("daily, GOALS and STARTER sit in a row below STORE and INVITE", function()
	for _, s in SCREENS do
		local r = HudLayout.compute(s.w, s.h - INSET, s.touch, math.min(s.w, s.h) <= 500).rects
		local below = r.store.y + r.store.h
		for _, n in { "daily", "goals", "starter" } do
			expect(r[n].y >= below, s.name .. ": " .. n .. " not below STORE")
			expect(r[n].y == r.daily.y, s.name .. ": " .. n .. " not on the daily row")
		end
		expect(r.invite.y == r.store.y, s.name .. ": INVITE not beside STORE")
	end
end)

test("phone HUD is scaled down but readable", function()
	local big = HudLayout.compute(1366, 768 - INSET, true, false).rects
	for _, s in SCREENS do
		if math.min(s.w, s.h) <= 500 then
			local r = HudLayout.compute(s.w, s.h - INSET, s.touch, true).rects
			for _, n in { "stats", "tickets", "upgrades", "shop", "store", "drop", "eventPill" } do
				expect(r[n].w * r[n].h < big[n].w * big[n].h, s.name .. ": " .. n .. " not smaller than on a laptop")
			end
			expect(r.tickets.h >= 40 and r.stats.h >= 40 and r.objective.h >= 24, s.name .. ": too small to read")
		end
	end
end)

-- Owner patch 5: "phone layout can be scaled down some more": about 15-20% less area than v109 (patch 4) on phones
test("phone HUD is ~15-20% smaller than patch 4", function()
	local OLD = { stats = 172 * 52, tickets = 150 * 44, upgrades = 96 * 44, shop = 96 * 44, store = 54 * 44, drop = 84 * 84 }
	for _, s in SCREENS do
		if math.min(s.w, s.h) <= 500 then
			local r = HudLayout.compute(s.w, s.h - INSET, s.touch, true).rects
			for n, old in OLD do
				expect(r[n].w * r[n].h <= 0.85 * old, s.name .. ": " .. n .. " not scaled down")
			end
		end
	end
end)

-- Owner patch 5 (screenshot 8): during your own drop the combo ladder sat on STORE / INVITE / GOALS. On phones it
-- takes the left rows' place (they hide while your drop falls) and stays clear of the stats, Tickets and objective.
test("phones: the drop ladder replaces the left rows", function()
	for _, s in SCREENS do
		local small = math.min(s.w, s.h) <= 500
		local L = HudLayout.compute(s.w, s.h - INSET, s.touch, small)
		local r = L.rects
		if small then
			expect(r.ladder ~= nil, s.name .. ": no ladder slot")
			expect(L.group.ladder == "fall", s.name .. ": ladder not in the fall group")
			for _, n in HudLayout.FallHidden do
				expect(L.group[n] == "calm", s.name .. ": " .. n .. " not hidden during the fall")
			end
			for _, n in { "stats", "tickets", "hype", "objective", "upgrades", "shop", "drop" } do
				expect(not HudLayout.hits(r.ladder, r[n]), s.name .. ": ladder x " .. n)
			end
			expect(r.ladder.h >= 60 and r.ladder.w >= 160, s.name .. ": ladder too small to read")
		else
			expect(r.ladder == nil, s.name .. ": ladder slot on a big screen")
		end
	end
end)
