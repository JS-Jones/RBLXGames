--!strict
-- Kit v2 pure helpers and world builders: HudLayout (phone / tablet / desktop), ProgressMap.place, Booth.
local RS = game:GetService("ReplicatedStorage")
local HudLayout = require(RS.Lib.Kit.UI.HudLayout) :: any
local ProgressMap = require(RS.Lib.Kit.UI.ProgressMap) :: any
local Booth = require(RS.Lib.Kit.World.Booth) :: any
local Content = require(RS.Lib.Kit.Shared.Content) :: any
local Protocol = require(RS.Lib.Kit.Shared.Protocol) :: any

local SLOTS = {
	{ name = "stats", anchor = "TL", w = 210, h = 110, phone = { w = 180, h = 90 } },
	{ name = "store", anchor = "TL", w = 70, h = 56, phone = { w = 56, h = 44 } },
	{ name = "invite", anchor = "TL", w = 70, h = 56, row = true, phone = { w = 56, h = 44 } },
	{ name = "goals", anchor = "TL", w = 90, h = 56, row = true, phone = { w = 70, h = 44 } },
	{ name = "coins", anchor = "TC", w = 200, h = 54, phone = { w = 170, h = 48 } },
	{ name = "hype", anchor = "TC", w = 200, h = 14, phone = { w = 170, h = 12 } },
	{ name = "objective", anchor = "TC", w = 360, h = 36, phone = { w = 260, h = 30 } },
	{ name = "shop", anchor = "TR", w = 160, h = 56, phone = { w = 110, h = 44 } },
	{ name = "upgrades", anchor = "TR", w = 160, h = 56, row = true, phone = { w = 110, h = 44 } },
	{ name = "map", anchor = "R", w = 72, h = 300, phone = { w = 60, h = 100 } },
	{ name = "ability", anchor = "BR", w = 72, h = 72, group = "round", phone = { w = 56, h = 56 } },
	{ name = "train", anchor = "BR", w = 200, h = 60, group = "station", phone = { w = 150, h = 48 } },
	{ name = "board", anchor = "L", w = 200, h = 180, hideOnPhone = true },
}

test("HudLayout: the sample HUD is clean on phone, tablet and desktop", function()
	local problems = HudLayout.check(SLOTS, { exclusive = { { "round", "station" } } })
	expect(#problems == 0, table.concat(problems, "; "))
end)

test("HudLayout: overlaps are caught (forced overlap, touch zones, offscreen)", function()
	local bad = table.clone(SLOTS)
	table.insert(bad, { name = "huge", anchor = "TL", w = 2000, h = 50 })
	local p = HudLayout.check(bad)
	expect(#p > 0, "a 2000 px slot must be reported")
	local L = HudLayout.compute({ { name = "x", anchor = "BL", w = 100, h = 100 } }, 844, 332, { touch = true, small = true })
	expect(#HudLayout.overlaps(L) == 0, "bottom-left must sit above the thumbstick: " .. table.concat(HudLayout.overlaps(L), ","))
	expect(L.rects.x.y + 100 <= L.zones.thumb.y, "not above the thumb zone")
	local Lr = HudLayout.compute({ { name = "a", anchor = "TL", w = 50, h = 40 }, { name = "b", anchor = "TL", w = 50, h = 40, row = true } }, 1000, 700)
	expect(Lr.rects.b.x > Lr.rects.a.x and Lr.rects.b.y == Lr.rects.a.y, "row")
	local Lp = HudLayout.compute(SLOTS, 844, 332, { small = true, touch = true })
	expect(table.find(Lp.hidden, "board") ~= nil and Lp.rects.stats.w == 180, "phone sizes / hideOnPhone")
end)

test("ProgressMap.place: highest value at the top, clamped", function()
	local ticks = { { value = 0 }, { value = 50 }, { value = 100 } }
	local ys, y = ProgressMap.place(ticks, 75, 200)
	expect(ys[1] == 200 and ys[2] == 100 and ys[3] == 0, "ticks")
	expect(y == 50, "value y " .. y)
	local _, y2 = ProgressMap.place(ticks, 500, 200)
	expect(y2 == 0, "clamp")
end)

test("Booth: sign, stand and station attributes for the server wiring", function()
	local folder = Instance.new("Folder")
	folder.Parent = workspace
	local sign = Booth.sign(folder, CFrame.new(0, 0, 300), { title = "x2", pass = "DoubleCoins" })
	local p = sign:FindFirstChild("KitPrompt", true)
	expect(p and p:GetAttribute("KitPass") == "DoubleCoins", "sign prompt")
	local stand = Booth.stand(folder, CFrame.new(40, 0, 300), { title = "STORE", items = { { key = "CoinPouch", product = true }, { key = "Vip", pass = true } } })
	expect(stand:FindFirstChild("Tile_CoinPouch") and stand.Tile_CoinPouch.KitPrompt:GetAttribute("KitProduct") == "CoinPouch", "tile product")
	expect(stand.Counter.KitPrompt:GetAttribute("KitAction") == "Passes", "counter opens the store")
	local st = Booth.station(folder, CFrame.new(80, 0, 300), "t1", "Run")
	expect(st:GetAttribute("KitStation") == "t1" and st:GetAttribute("KitStationKind") == "Run" and st:FindFirstChild("Stand"), "station")
	expect(#Booth.ring(Vector3.zero, 20, 6) == 6 and #Booth.grid(CFrame.new(), 3, 2, 10, 10) == 6, "layout helpers")
	for _, part in folder:GetDescendants() do
		if part:IsA("BasePart") then
			expect(part.Anchored, part:GetFullName() .. " not anchored")
		end
	end
	folder:Destroy()
end)

test("Content has words for every Kit v2 reason and the v2 panels", function()
	for _, r in Protocol.Reasons do
		expect(type(Content.Reasons[r]) == "string", "Content.Reasons." .. r)
	end
	for _, k in { "Robux", "Milestones", "Prestige", "Events", "Invite", "Stations", "Feed" } do
		expect(type(Content[k]) == "table", "Content." .. k)
	end
end)
