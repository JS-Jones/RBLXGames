local SP = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local HudLayout = require(game:GetService("ReplicatedStorage").Lib.Kit.UI.HudLayout)
local HudSlots = require(SP.UI.HudSlots)
local HudMath = require(SP.UI.HudMath)
local TM = require(SP.View.TowerMath)

test("110 HudLayout.check clean on 5 devices", function()
	local probs = HudLayout.check(HudSlots.slots, HudSlots.opts)
	expect(#probs == 0, table.concat(probs, "; "))
end)
test("phone: buttons in one row above the jump zone, altimeter tall enough", function()
	local L = HudLayout.compute(HudSlots.slots, 844, 332, { touch = true, small = true, exclusive = HudSlots.opts.exclusive })
	local f, d, s, a = L.rects.FlapBtn, L.rects.DashBtn, L.rects.SnatchBtn, L.rects.Altimeter
	expect(f.y + f.h == d.y + d.h, "flap/dash bottom aligned")
	expect(d.x < f.x, "dash left of flap")
	expect(s.x == d.x and s.y == d.y, "snatch overlays dash")
	expect(a.h >= 80, "altimeter " .. a.h)
	for _, n in { "FlapBtn", "DashBtn", "HomeBtn" } do
		expect(L.rects[n].w >= 44, n .. " >= 44 px")
	end
end)
test("HudMath", function()
	expect(HudMath.coins(980) == "980", HudMath.coins(980))
	expect(HudMath.coins(12400) == "12,400", HudMath.coins(12400))
	expect(HudMath.coins(125400) == "125K", HudMath.coins(125400))
	expect(HudMath.coins(1250000) == "1.2M", HudMath.coins(1250000))
	local n = Vector3.new(0, 0, -1)
	expect(math.abs(HudMath.bearing(n, Vector3.zero, Vector3.new(100, 0, 0)) - 90) < 1e-6, "east = +90")
	expect(math.abs(HudMath.bearing(n, Vector3.zero, Vector3.new(-100, 0, 0)) + 90) < 1e-6, "west = -90")
	expect(math.abs(math.abs(HudMath.bearing(n, Vector3.zero, Vector3.new(0, 0, 100))) - 180) < 1e-6, "behind")
	local x, on = HudMath.strip(100, 75)
	expect(x == 1 and not on, "pinned right")
	expect(HudMath.onTheWay(10, 30, 25) and not HudMath.onTheWay(10, 40, 25) and HudMath.onTheWay(175, -175, 25), "on the way")
	expect(HudMath.zone("high") == "HighSky" and HudMath.zone("safe") == "Safe" and HudMath.zone("") == "LowSky", "zones")
	expect(HudMath.objective({ tubes = "01", load = 0 }) == "Deliver", "letter first")
	expect(HudMath.objective({ tubes = "0", load = 3 }) == "Chute", "sell")
	local Content = require(game:GetService("ReplicatedStorage").Shared.Content)
	for _, k in { "Deliver", "Chute", "Buy" } do
		expect(Content.Hints[k] ~= nil, "hint " .. k)
	end
	for _, k in HudMath.chips({ zone = "high", puffed = true, dizzy = true, ruffled = true, fledgling = true, onTheWay = true }) do
		expect(Content.Hud[k] ~= nil, "Content.Hud." .. k)
	end
end)
test("TowerMath diff + parse", function()
	expect(#TM.parse("CCfT") == 4 and TM.parse("CCfT")[3] == "Fish", "parse")
	local k, n = TM.diff("CCF", "CC")
	expect(k == "pop" and n == 1, "pop " .. k)
	k, n = TM.diff("CC", "CCTT")
	expect(k == "add" and n == 2, "add")
	local full = string.rep("C", 14) .. "F"
	k, n = TM.diff(full, "S" .. string.rep("C", 14))
	expect(k == "pop" and n == 1, "window pop " .. k)
	k, n = TM.diff(full, string.rep("C", 13) .. "FT")
	expect(k == "add" and n == 1, "window add " .. k)
	expect(TM.diff("CF", "FC") == "rebuild", "rebuild")
	expect(TM.lod(10, false, 150, 500) == "full" and TM.lod(300, false, 150, 500) == "static" and TM.lod(900, true, 150, 500) == "full" and TM.lod(900, false, 150, 500) == "hidden", "lod")
end)
test("TowerMath springs: turns lean out, settles, bounded", function()
	local st = TM.newState()
	local pos, look = Vector3.zero, Vector3.new(0, 0, -1)
	local dt = 1 / 60
	-- circle right at 55 studs/s, 2 rad/s
	local ang = 0
	local maxTop = 0
	for _ = 1, 180 do
		ang += 2 * dt
		look = Vector3.new(math.sin(ang), 0, -math.cos(ang))
		pos += look * 55 * dt
		local right = look:Cross(Vector3.yAxis)
		TM.step(st, dt, pos, look, right)
		local offs = TM.offsets(15, st, st.t)
		maxTop = math.max(maxTop, Vector2.new(offs[15].X, offs[15].Z).Magnitude)
	end
	expect(st.lean.X < -0.2, "right turn leans the top LEFT (outward): " .. st.lean.X)
	expect(maxTop < 7, "top stays on the bird: " .. maxTop)
	expect(st.turn > 1.5, "turn rate " .. st.turn)
	-- fly straight: settles
	for _ = 1, 240 do
		pos += look * 55 * dt
		TM.step(st, dt, pos, look, look:Cross(Vector3.yAxis))
	end
	expect(st.lean.Magnitude < 0.1, "settles " .. st.lean.Magnitude)
	-- landing: falling then stop -> squash compresses then bounces
	for _ = 1, 30 do
		pos += Vector3.new(0, -25 * dt, 0)
		TM.step(st, dt, pos, look, look:Cross(Vector3.yAxis))
	end
	local minS = 0
	for _ = 1, 30 do
		TM.step(st, dt, pos, look, look:Cross(Vector3.yAxis))
		minS = math.min(minS, st.squash)
	end
	expect(minS < -0.1, "landing squash " .. minS)
	-- a teleport is not a kick
	TM.step(st, dt, pos + Vector3.new(2000, 0, 0), look, look:Cross(Vector3.yAxis))
	expect(st.lean.Magnitude < 1, "teleport no kick")
	local rigid = TM.offsets(3, st, 0, { rigid = true })
	expect(math.abs(rigid[3].Y - 2.5 * 1.2) < 1e-6, "rigid stack")
end)
test("every UI / View module loads", function()
	for _, folder in { SP.UI, SP.View } do
		local ok, err = pcall(require, folder)
		expect(ok, folder.Name .. ": " .. tostring(err))
		for _, m in folder:GetChildren() do
			if m:IsA("ModuleScript") then
				local ok2, err2 = pcall(require, m)
				expect(ok2, m.Name .. ": " .. tostring(err2))
			end
		end
	end
end)

-- U2 trading ---------------------------------------------------------------------------------------------------------
local TradeMath = require(SP.UI.TradeMath)
local Market = require(game:GetService("ReplicatedStorage").Shared.Market)
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)

test("U2 slots: Status and Perch share one spot, the Perch panel never touches the flight buttons or thumbstick", function()
	for _, n in { "Status", "Perch" } do
		expect(table.find(HudSlots.names, n) ~= nil, "slot " .. n)
	end
	for _, d in HudLayout.Devices do
		local o = { touch = d.touch, small = d.small, exclusive = HudSlots.opts.exclusive }
		local L = HudLayout.compute(HudSlots.slots, d.w, d.h, o)
		local p = L.rects.Perch
		expect(p ~= nil, d.name .. " Perch placed")
		expect(p.x == L.rects.Status.x and p.y == L.rects.Status.y, d.name .. " Perch overlays Status")
		for _, b in { "FlapBtn", "DashBtn", "HomeBtn", "SnatchBtn", "Stamina", "Altimeter", "Compass" } do
			expect(not HudLayout.hits(p, L.rects[b]), d.name .. ": Perch x " .. b)
		end
		for z, r in L.zones do
			expect(not HudLayout.hits(p, r), d.name .. ": Perch x " .. z)
		end
		expect(p.h >= 90, d.name .. " Perch tall enough for a 44 px button row: " .. p.h)
	end
end)

local function attrs(t: { [string]: any }): (string) -> any
	return function(k: string): any
		return t[k]
	end
end

test("TradeMath.cargo rebuilds the satchel from Tower + Load", function()
	local c = TradeMath.cargo("CCF", 7) -- 2 Crusts crates (6) + 1 Fish crate (1..3); load 7 -> 6 Crusts + 1 Fish
	expect(#c == 2 and c[1].g == "Crusts" and c[1].n == 6 and c[2].g == "Fish" and c[2].n == 1, "CCF/7")
	local h = TradeMath.cargo("Hh", 4) -- Cheese weight 2: one own crate + one NPC crate
	expect(#h == 2 and h[1].npc == false and h[2].npc == true and h[1].n + h[2].n == 2, "cheese npc split")
	expect(#TradeMath.cargo("", 0) == 0 and #TradeMath.cargo(nil, 3) == 0, "empty")
	local full = TradeMath.cargo(string.rep("S", Config.Tower.MaxCrates), 50) -- crates above MaxCrates hide at the bottom
	expect(full[1].n == 50, "hidden bottom crates counted: " .. full[1].n)
end)

test("TradeMath.stall quotes exactly what Shared/Market charges", function()
	local get = attrs({ Pile_Crusts = 100 })
	local q = TradeMath.stall("Crumbsby", get, 1000, 0, 6)
	local k, cost = Market.quoteBuy("Crusts", 100, 6, Config.Goods.ImpactCap, 1000)
	expect(q.good == "Crusts" and q.fillN == k and q.fillCost == cost and q.reason == nil, "fill quote")
	expect(q.each == Market.buyPrice("Crusts", 100), "each")
	expect(TradeMath.stall("Crumbsby", get, 1000, 6, 6).reason == "full", "full")
	expect(TradeMath.stall("Crumbsby", attrs({ Pile_Crusts = 0 }), 1000, 0, 6).reason == "soldout", "sold out")
	expect(TradeMath.stall("Crumbsby", get, 0, 0, 6).reason == "funds", "funds")
	local q2 = TradeMath.stall("Rindleford", attrs({ Pile_Cheese = 60 }), 1000, 0, 6)
	expect(q2.good == "Cheese" and q2.fillN == 3, "cheese weighs 2: " .. tostring(q2.fillN))
end)

test("TradeMath best buyer and chute match Shared/Market; flash; clock; upgrades; pads", function()
	local get = attrs({})
	local cargo = { { g = "Crusts", n = 6, npc = false } }
	local lv = TradeMath.levels(get)
	local t1, p1 = TradeMath.best(get, cargo, 0)
	local t2, p2 = Market.bestBuyer(cargo, lv.bubbles, nil)
	expect(t1 == t2 and p1 == p2 and t1 ~= nil, "best buyer " .. tostring(t1))
	local units, pay = TradeMath.chute(t1 :: string, get, cargo, 0)
	expect(units == 6 and pay == p1, "chute quote")
	local u0 = TradeMath.chute("Crumbsby", get, cargo, 0)
	expect(u0 == 0, "Crumbsby doesn't buy Crusts")
	local fget = attrs({ FlashTown = "Millwhistle", FlashGood = "Crusts", FlashUntil = 100, FlashId = 3 })
	local f = TradeMath.flash(fget, 58)
	expect(f and f.town == "Millwhistle" and math.abs(f.left - 42) < 1e-6 and f.id == 3, "flash")
	expect(TradeMath.flash(fget, 101) == nil and TradeMath.flash(attrs({ FlashTown = "" }), 0) == nil, "no flash")
	local tf, pf = TradeMath.best(fget, cargo, 58)
	expect(tf == "Millwhistle" and pf > (select(2, TradeMath.chute("Millwhistle", get, cargo, 0))), "flash pays more")
	expect(TradeMath.clock(42) == "0:42" and TradeMath.clock(125) == "2:05" and TradeMath.clock(-3) == "0:00", "clock")
	local ups = TradeMath.upgrades({ satchel = 1, wings = 5, roost = 2 }, 500)
	expect(ups[1].id == "satchel2" and ups[1].price == Config.Satchel[2].cost and ups[1].afford, "satchel next")
	expect(ups[2].maxed and ups[2].id == "", "wings maxed")
	expect(ups[3].id == "roost3" and not ups[3].afford, "roost next")
	local a, b = TradeMath.town("Crumbsby.Stall")
	local c2, d2 = TradeMath.town("Roost.Counter")
	expect(a == "Crumbsby" and b == "Stall" and c2 == "Roost" and d2 == "Counter" and TradeMath.town("") == nil, "pads")
	local Content = require(game:GetService("ReplicatedStorage").Shared.Content)
	for _, k in { "BagFull", "SoldOut", "Funds", "Bought", "Sold", "NotHere", "FlashStart", "FlashEnd", "Upgraded" } do
		expect(type(Content.Toasts[k]) == "string", "Content.Toasts." .. k)
	end
	for _, k in { "Fill", "BuyOne", "Buy", "Close", "Max" } do
		expect(type(Content.Buttons[k]) == "string", "Content.Buttons." .. k)
	end
end)
