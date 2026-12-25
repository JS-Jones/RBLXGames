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

test("TradeMath.cargo sanitises the server's exact stacks", function()
	local c = TradeMath.cargo({ { g = "Crusts", n = 6, npc = false }, { g = "Fish", n = 1.7, npc = true }, { g = "Nope", n = 3 }, { g = "Seeds", n = 0 }, "x" })
	expect(#c == 2 and c[1].g == "Crusts" and c[1].n == 6 and c[2].n == 1 and c[2].npc == true, "clean stacks")
	expect(#TradeMath.cargo(nil) == 0, "nil")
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

-- U3 mail ------------------------------------------------------------------------------------------------------------
local MailMath = require(SP.UI.MailMath)
local Content = require(game:GetService("ReplicatedStorage").Shared.Content)
local Theme = require(game:GetService("ReplicatedStorage").Shared.Theme)
local Fmt = require(game:GetService("ReplicatedStorage").Lib.Kit.Shared.Content)

local NAMES = {
	recipient = function(id: string): string
		return Content.Recipients[id] and Content.Recipients[id].Name or id
	end,
	town = function(id: string): string
		return Content.Towns[id] and Content.Towns[id].Name or id
	end,
	good = function(id: string): string
		return Content.Goods[id] and Content.Goods[id].Name or id
	end,
	spot = function(id: string): string
		return Content.Recipients[id] and Content.Recipients[id].Spot or ""
	end,
	fmt = Fmt.format,
	Board = Content.Board,
}

test("MailMath: red target, par, card, stripes, script, hints, wrap (local fake letters)", function()
	local sills = { GrannyPip = Vector3.new(0, 60, 800), Barnaby = Vector3.new(-1000, 40, 250) }
	local function sill(to: string): Vector3?
		return sills[to]
	end
	local tube = { { uid = 1, to = "Barnaby", town = "Millwhistle" }, false, { uid = 2, to = "GrannyPip", town = "Crumbsby" } }
	local i, l = MailMath.target(tube, Vector3.new(0, 100, 900), sill)
	expect(i == 3 and l.to == "GrannyPip", "nearest window")
	expect(MailMath.target({}, Vector3.zero, sill) == nil, "no letters, no target")
	local k, s = MailMath.par({ deadline = 130 }, 100)
	expect(k == "Par" and s == 30, "par left")
	expect((MailMath.par({ deadline = 90 }, 100)) == "ParMissed" and (MailMath.par({}, 0)) == "", "late / none")
	local c = MailMath.card({ to = "GrannyPip", from = "Barnaby", town = "Crumbsby", postage = 8, story = true, parcel = { good = "Fish", qty = 4, price = 15 } }, NAMES)
	expect(c.to == "To: Granny Pip, Crumbsby" and c.from == "From: Barnaby" and c.tag == Content.Board.Story, "card " .. c.to)
	expect(c.pay == "Pays 8 + tip" and c.parcel == "PARCEL: bring 4 Fish (15 each)", "pay/parcel " .. tostring(c.parcel))
	local st = MailMath.stripes(tube)
	expect(st[1] == "Millwhistle" and st[2] == nil and st[3] == "Crumbsby", "stripes")
	local sc = MailMath.script("Deadpan", 60, 40, 4)
	expect(sc.open < sc.lean and sc.lean < sc.bubble and sc.bubble < sc.readEnd and sc.readEnd < sc.react, "order")
	expect(sc.readEnd - sc.bubble >= 4 - 1e-6, "kids get >= ReadSeconds to read")
	expect(sc.react - sc.readEnd >= 0.99, "Deadpan holds a full beat before the reaction")
	expect(sc.close - sc.open < 15, "the whole scene is short: " .. sc.close)
	local sc2 = MailMath.script("Cheer", 60, 40, 4)
	expect(sc2.react - sc2.readEnd < 0.5, "other reactions land fast")
	expect(MailMath.hint("Flap", true) == "FlapKeyboard" and MailMath.hint("Flap", false) == "Flap" and MailMath.hint("Rings", true) == "Rings", "hint keys")
	for _, id in { "Flap", "Dash" } do
		expect(Content.Hints[id .. "Keyboard"] ~= nil, "Content.Hints." .. id .. "Keyboard")
	end
	local pages = MailMath.wrap("I have learned to WHISTLE! Come and hear it, it is the loudest whistle in all of Millwhistle.", 28)
	expect(#pages >= 2, "pages " .. #pages)
	for _, p in pages do
		local lines = string.split(p, "\n")
		expect(#lines <= 2, "<= 2 lines a page")
		for _, ln in lines do
			expect(#ln <= 28, "line too long: " .. ln)
		end
	end
	for _, key in { "Title", "Lines", "Skip", "FirstLetter" } do
		expect(Content.Intro[key] ~= nil, "Content.Intro." .. key)
	end
end)

test("U3 contract: the server's letter views and delivered events fit the client (real Game)", function()
	local SSS = game:GetService("ServerScriptService")
	local Game = require(SSS.Server.Game) :: any
	local GMail = require(SSS.Server.Game.Mail) :: any
	local T = Game.Test
	T.boot(7)
	local h = T.add("U3Bird", { pos = Vector3.new(0, 120, 600) })
	T.intro(h) -- Gus's intro letter (Whistle1, to Granny Pip) clicks into tube 1
	local l = GMail.tube(h)[1]
	expect(l ~= nil, "a letter in the tube")
	local v = GMail.publicView(l)
	local intro = T.events(h, "intro")
	expect(#intro > 0 and type(intro[#intro][2].lines) == "table", "intro event lines")
	for _, f in { "uid", "to", "from", "town", "postage" } do
		expect(v[f] ~= nil, "publicView." .. f)
	end
	local c = MailMath.card(v, NAMES)
	expect(type(c.to) == "string" and c.to ~= "" and type(c.pay) == "string", "card from a real view")
	local sync = GMail.sync(h)
	expect(type(sync.tube) == "table" and type(sync.tube[1]) == "table", "GameSync tube")
	local d = T.deliver(h, 1)
	expect(type(d) == "table", "delivered")
	for _, f in { "to", "text", "say", "react", "coins" } do
		expect(d[f] ~= nil, "delivered." .. f)
	end
	expect(Theme.Reactions[d.react] ~= nil, "react is a Theme.Reactions key: " .. tostring(d.react))
	local Layout = require(game:GetService("ReplicatedStorage").Shared.Layout) :: any
	for id in Content.Recipients do
		local r = Layout.Recipients[id]
		expect(r and typeof(r.spot) == "CFrame" and typeof(r.sill) == "Vector3", "Layout.Recipients." .. id)
	end
end)

test("U2 contract: real cargo and buyFail events fit the client", function()
	local SSS = game:GetService("ServerScriptService")
	local Game = require(SSS.Server.Game) :: any
	local T = Game.Test
	T.boot(11)
	local h = T.add("U2Bird", { pos = Vector3.new(0, 120, 600), cargo = { { g = "Crusts", n = 4, npc = false } } })
	T.run(0.2, 0.05)
	T.buy(h, 0) -- not perched at a stall
	T.run(0.1, 0.05)
	local fails = T.events(h, "buyFail")
	expect(#fails > 0 and fails[#fails][2].reason == "perch", "buyFail perch")
	T.seedCargo(h, { { g = "Fish", n = 2, npc = true } })
	T.run(0.1, 0.05)
	local cg = T.events(h, "cargo")
	expect(#cg > 0, "cargo event")
	local c = TradeMath.cargo(cg[#cg][2].cargo)
	expect(#c == 1 and c[1].g == "Fish" and c[1].n == 2 and c[1].npc, "exact cargo reaches the client")
end)

-- U4 danger + U5 Big Order / HOME / roost ---------------------------------------------------------------------------
local DM = require(SP.View.DangerMath)
local OrderMath = require(SP.UI.OrderMath)

test("U5 Order slot: bottom centre, clear of the thumbstick, the jump button and every button, on all 5 devices", function()
	expect(table.find(HudSlots.names, "Order") ~= nil and table.find(HudSlots.ui, "Order") ~= nil, "Order slot")
	for _, d in HudLayout.Devices do
		local L = HudLayout.compute(HudSlots.slots, d.w, d.h, { touch = d.touch, small = d.small, exclusive = HudSlots.opts.exclusive })
		local o = L.rects.Order
		expect(o ~= nil, d.name .. " Order placed")
		for n, r in L.rects do
			if n ~= "Order" then
				expect(not HudLayout.hits(o, r), d.name .. ": Order x " .. n)
			end
		end
		for z, r in L.zones do
			expect(not HudLayout.hits(o, r), d.name .. ": Order x " .. z)
		end
		expect(o.w >= 130 and o.h >= 56, d.name .. " Order big enough " .. o.w .. "x" .. o.h)
	end
end)

test("U4 DangerMath: 10 Hz stream interpolates 100 ms behind, extrapolates briefly, wraps yaw", function()
	local tr = DM.track()
	DM.push(tr, 0, Vector3.new(0, 200, 0), 170, 0)
	DM.push(tr, 0.1, Vector3.new(10, 200, 0), -170, 1)
	local p, yaw, st, vel = DM.sample(tr, 0.15)
	expect(p and (p - Vector3.new(5, 200, 0)).Magnitude < 1e-3, "mid lerp " .. tostring(p))
	expect(math.abs(math.abs(yaw) - 180) < 1e-3, "yaw goes the short way through 180: " .. yaw)
	expect(vel.X > 99 and vel.X < 101, "velocity " .. tostring(vel))
	expect(st == 1 or st == 0, "state")
	local p2 = DM.sample(tr, 0.2 + 0.1)
	expect(p2 and math.abs(p2.X - 20) < 1e-3, "extrapolated 0.1 s " .. tostring(p2))
	local p3 = DM.sample(tr, 5)
	expect(p3 and math.abs(p3.X - 35) < 1e-3, "extrapolation capped at 0.25 s " .. tostring(p3))
	for i = 1, 20 do
		DM.push(tr, 0.1 + i * 0.1, Vector3.new(i, 0, 0), 0, 0)
	end
	expect(#tr.snaps <= 8, "buffer bounded")
	expect(DM.key(1, 3) == "h3" and DM.key(2, 2) == "n2", "keys")
	local lv = DM.yawLook(90)
	expect(math.abs(lv.X + 1) < 1e-6, "yaw 90 looks -X like CFrame.Angles(0, rad 90, 0)")
end)

test("U4 Rules.packActors round trip reaches the client decoder", function()
	local Rules = require(game:GetService("ReplicatedStorage").Shared.Rules) :: any
	if type(Rules.packActors) ~= "function" then
		return
	end
	local b = Rules.packActors({ { id = 2, kind = 2, state = 1, pos = Vector3.new(10, 240, -5), yaw = 45, vy = -3 }, { id = 1, kind = 1, state = 1, pos = Vector3.new(0, 300, 0), yaw = -90, vy = 0 } })
	local list = Rules.unpackActors(b)
	expect(#list == 2 and list[1].kind == 2 and list[1].state == 1 and math.abs(list[1].yaw - 45) < 0.01, "unpack")
	expect(DM.key(list[1].kind, list[1].id) == "n2" and DM.key(list[2].kind, list[2].id) == "h1", "stream keys match Postbird n<k> / hawk h<k>")
end)

test("U4 hawk dive curve, shrinking ring, DASH cue", function()
	local p0, tgt = Vector3.new(0, 260, 140), Vector3.new(0, 200, 0)
	local a = DM.dive(p0, tgt, 0, 1.5, 0)
	local b = DM.dive(p0, tgt, 0, 1.5, 1.5)
	expect((a - p0).Magnitude < 1e-3 and (b - tgt).Magnitude < 1e-3, "curve ends on the live target")
	local last = math.huge
	for i = 1, 15 do
		local p = DM.dive(p0, tgt, 0, 1.5, i * 0.1)
		local d = (p - tgt).Magnitude
		expect(d <= last + 1e-3, "always closing in at " .. i)
		last = d
	end
	local TG = require(game:GetService("ReplicatedStorage").Shared.Theme).Hawk.Telegraph
	local d0 = DM.ring(0, 1.5, 1.5, TG)
	local d1 = DM.ring(1.5, 1.5, 1.5, TG)
	expect(math.abs(d0 - 14) < 1e-6 and math.abs(d1 - 5) < 1e-6, "ring 14 -> 5: " .. d0 .. " " .. d1)
	local function toggles(t0: number, t1: number): number
		local n, prev = 0, nil
		for t = t0, t1, 0.005 do
			local _, on = DM.ring(t, 1.5, 1.5, TG)
			if prev ~= nil and on ~= prev then
				n += 1
			end
			prev = on
		end
		return n
	end
	expect(toggles(1.0, 1.5) > toggles(0, 0.5) * 1.6, "blinks faster as it closes")
	expect(not DM.cue(0.8, 1.5) and DM.cue(0.95, 1.5) and DM.cue(1.59, 1.5) and not DM.cue(1.65, 1.5), "DASH cue = the last 0.6 s + 0.1")
	-- 1.5 s telegraph: a phone player gets >= 0.9 s of HAWK!/ring before the cue and 0.7 s of cue
	local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
	expect(Config.Hawks.Telegraph >= 1.5, "telegraph long enough for a phone")
end)

test("U4 edge arrow: on screen, clamped to the edge, behind the camera flips", function()
	local on = DM.edge(400, 300, true, 800, 600, 40)
	expect(on, "centre is on screen")
	local on2, ex, ey, ang = DM.edge(2000, 300, true, 800, 600, 40)
	expect(not on2 and math.abs(ex - 760) < 1e-6 and math.abs(ey - 300) < 1e-6 and math.abs(ang) < 1e-6, "right edge " .. ex .. "," .. ey)
	local on3, ex3 = DM.edge(500, 300, false, 800, 600, 40)
	expect(not on3 and ex3 < 400, "behind: mirrored to the left " .. ex3)
	local _, _, ey4 = DM.edge(400, -900, true, 800, 600, 40)
	expect(math.abs(ey4 - 40) < 1e-6, "top edge " .. ey4)
end)

test("U4 SNATCH lock from rendered positions: range, cone, best angle", function()
	local me, look = Vector3.new(0, 250, 0), Vector3.new(0, 0, -1)
	local cands = {
		{ id = "p1", pos = Vector3.new(0, 250, -20) }, -- dead ahead, 20
		{ id = "p2", pos = Vector3.new(14, 250, -16) }, -- 41 deg off: outside the cone
		{ id = "n1", pos = Vector3.new(0, 250, -45) }, -- too far
		{ id = "p3", pos = Vector3.new(0, 250, 20) }, -- behind
	}
	expect(DM.pick(me, look, cands, 30, 35) == "p1", "ahead wins")
	expect(DM.pick(me, look, { cands[2], cands[3], cands[4] }, 30, 35) == nil, "nothing eligible")
	expect(DM.pick(me, look, { { id = "a", pos = Vector3.new(8, 250, -12) }, { id = "b", pos = Vector3.new(0, 250, -24) } }, 30, 35) == "b", "straighter beats slightly nearer")
	expect(DM.pick(me, look, { { id = "up", pos = Vector3.new(0, 270, -10) } }, 30, 35) == "up", "the cone is flat (towers differ in height)")
	expect(DM.within(me, Vector3.new(0, 250, -40), 40) and not DM.within(me, Vector3.new(0, 250, -41), 40), "eye range")
end)

test("U4 loose item state + victim id forms", function()
	local it = { t0 = 10, expireAt = 14, headUntil = 11 }
	local a = DM.loose(it, 10.5)
	expect(a.head and not a.gone and math.abs(a.frac - 0.875) < 1e-6, "head start")
	local b = DM.loose(it, 12)
	expect(not b.head and math.abs(b.frac - 0.5) < 1e-6, "half window")
	expect(DM.loose(it, 14).gone, "gone at expireAt")
	expect(DM.isMine(123, 123) and DM.isMine("p123", 123) and DM.isMine("123", 123) and not DM.isMine("n1", 123) and not DM.isMine(nil, 123), "isMine")
	local Rules = require(game:GetService("ReplicatedStorage").Shared.Rules) :: any
	if type(Rules.loosePos) == "function" then
		local item = { kind = "crate", p0 = Vector3.new(0, 200, 0), v0 = Vector3.new(25, 3, 0), t0 = 0 }
		local p = Rules.loosePos(item, 1)
		expect(p.X > 0 and p.Y < 200, "the shared path falls and drifts " .. tostring(p))
	end
end)

test("U4 danger is white + Ink, never red; every danger string exists", function()
	local Theme = require(game:GetService("ReplicatedStorage").Shared.Theme)
	local Content = require(game:GetService("ReplicatedStorage").Shared.Content)
	local red = Theme.Colors.SealRed
	for _, c in { Theme.Hawk.Telegraph.Ring, Theme.Hawk.Telegraph.RingStroke, Theme.Hawk.Telegraph.EdgeArrow, Theme.Hawk.Telegraph.Shadow, Theme.Snatch.Glint.Color, Theme.Snatch.Glint.Stroke, Theme.Loose.Outline, Theme.Loose.TimerRing } do
		expect(c ~= red, "danger token is not SealRed")
	end
	expect(Theme.Hawk.Telegraph.Ring == Color3.fromRGB(255, 255, 255) and Theme.Hawk.Telegraph.RingStroke == Theme.Colors.Ink, "ring white with Ink")
	require(SP.UI.Ctx)
	expect(typeof(Theme.Colors.White) == "Color3", "Colors.White exists for the client (Ctx shim until Theme has it)")
	for _, k in { "Dodge", "HawkHit", "Snatch", "Snatched", "Dodged", "SnatchMissed", "YouDizzy", "Caught", "Missed", "Shattered", "Rest" } do
		expect(type(Content.Toasts[k]) == "string", "Content.Toasts." .. k)
	end
	expect(type(Content.Hawk.Warn) == "string" and type(Content.Snatch.Glint) == "string" and type(Content.Snatch.Ready) == "string", "Hawk / Snatch strings")
	expect(#Content.Npc.Hit > 0 and #Content.Npc.Snatched > 0 and type(Content.Npc.Tag) == "string", "Postbird lines")
	for _, k in { "Title", "Announce", "Timer", "Tally", "TallyYou", "Progress", "First", "Delivered", "Filled", "Fizzled", "FillBonus", "Winner" } do
		expect(Content.BigOrder[k] ~= nil, "Content.BigOrder." .. k)
	end
	for _, t in Theme.TownOrder do
		expect(type(Content.BigOrder.Events[t]) == "string", "event name " .. t)
	end
	expect(type(Content.Hud.Homing) == "string" and type(Content.Misc.HomeArrive) == "string" and type(Content.Misc.RoostPlot) == "string", "home strings")
	for _, k in HudMath.chips({ zone = "high", homing = true }) do
		expect(Content.Hud[k] ~= nil, "chip " .. k)
	end
end)

test("U5 OrderMath: state, tally, place, pay", function()
	local ow = { OrderTown = "Saucerton", OrderGood = "Fish", OrderNeed = 30, OrderGot = 12, OrderUntil = 1000 }
	local s = OrderMath.state(attrs(ow), 900)
	expect(s and s.town == "Saucerton" and s.need == 30 and math.abs(s.frac - 0.4) < 1e-6 and not s.filled and not s.last and s.left == 100, "state")
	expect(OrderMath.state(attrs(ow), 980).last, "last 30 s")
	expect(OrderMath.state(attrs(ow), 1000) == nil, "ended")
	expect(OrderMath.state(attrs({ OrderTown = "", OrderUntil = 2000 }), 900) == nil, "no town = no order")
	ow.OrderGot = 30
	expect(OrderMath.state(attrs(ow), 900).filled, "filled")
	local raw = { { id = "p1", name = "Ana", n = 7 }, { id = 5, name = "Me", n = 2 }, { id = "n1", name = "Pidge", n = 4 }, { id = "p9", name = "Bo", n = 3 }, { id = "p8", name = "Zed", n = 0 }, "junk" }
	local t = OrderMath.tally(raw, "p5")
	expect(#t.top == 3 and t.top[1].name == "Ana" and t.top[2].name == "Pidge", "sorted top 3")
	expect(t.mine and t.mine.rank == 4 and t.mine.n == 2, "my place outside the top 3")
	expect(OrderMath.tally(raw, 1).top[1].me, "id 1 = p1")
	expect(#OrderMath.tally(nil, "p1").top == 0, "nil tally")
	local Market = require(game:GetService("ReplicatedStorage").Shared.Market) :: any
	local pay = OrderMath.pay("Saucerton", "Fish", 4, Market.sellBase, 2)
	expect(pay == math.floor(4 * Market.sellBase("Saucerton", "Fish") * 2 + 0.5), "order pay " .. pay)
	expect(OrderMath.rank(2) == "#2", "rank")
end)

test("U5 HOME states", function()
	local function st(s: { [string]: any }): string
		return (HudMath.home(s))
	end
	expect(st({ load = 0, tubes = "000", now = 10, nextAt = 0, homingUntil = 0 }) == "ready", "ready")
	expect(st({ load = 3, tubes = "000", now = 10 }) == "locked", "bag not empty")
	expect(st({ load = 0, tubes = "010", now = 10 }) == "locked", "letter in the tube")
	local s, secs = HudMath.home({ load = 0, tubes = "0", now = 10, nextAt = 22 })
	expect(s == "cooldown" and math.abs(secs - 12) < 1e-6, "cooldown 12")
	expect(st({ load = 5, tubes = "1", now = 10, homingUntil = 12 }) == "homing", "homing wins")
	expect(st({ load = 0, tubes = "", now = 10, intro = true }) == "intro", "no HOME in the intro")
end)

test("U4/U5 pure helpers in views: tag chips, roost labels", function()
	local TagView = require(SP.View.TagView) :: any
	local c = TagView.chips({ npc = true, dizzy = true, ruffled = true, fledgling = false })
	expect(c[1] == "Postbird" and table.find(c, "Dizzy") and table.find(c, "Ruffled") and not table.find(c, "Fledgling"), "chips")
	local RoostView = require(SP.View.RoostView) :: any
	expect(RoostView.label("Ana", 3) == "Ana's Loft", RoostView.label("Ana", 3))
	expect(RoostView.label("Bo", nil) == "Bo's Twig" and RoostView.label("Bo", 99) == "Bo's Dovecote", "tier clamp")
	local TV = require(SP.View.TelegraphView) :: any
	expect(TV.result("Dodged") == "dodge" and TV.result("hit") == "hit" and TV.result("countered") == "counter" and TV.result("refused") == "refused" and TV.result(nil) == "", "server result words")
end)

test("U4 contract: real dive, diveEnd, loose and looseEnd events fit the client views", function()
	local SSS = game:GetService("ServerScriptService")
	local Game = require(SSS.Server.Game) :: any
	local T = Game.Test
	if type(T.forceDive) ~= "function" then
		return -- G4 not in this build
	end
	T.boot(12)
	local h = T.add("U4Bird", { pos = Vector3.new(0, 250, 0), satchel = 3, fledged = true, cargo = { { g = "Fish", n = 9, npc = false } } })
	T.run(0.3, 0.05)
	local key = T.key(h)
	expect(string.match(key, "^p") ~= nil, "player keys are p<id>: " .. key)
	local impactAt = T.forceDive(key, { hit = true })
	expect(type(impactAt) == "number", "forceDive")
	T.run(2.2, 0.05)
	local dv = T.events(h, "dive")
	expect(#dv > 0, "dive event")
	local d = dv[#dv][2]
	expect(type(d.key) == "string" and string.match(d.key, "^h%d+$") ~= nil, "hawk key h<n>: " .. tostring(d.key))
	expect(d.target == key and type(d.impactAt) == "number", "dive target + impactAt")
	expect(d.from == nil or typeof(d.from) == "Vector3", "dive from")
	local de = T.events(h, "diveEnd")
	expect(#de > 0, "diveEnd event")
	local TV = require(SP.View.TelegraphView) :: any
	expect(TV.result(de[#de][2].result) == "hit", "forced hit reads as hit: " .. tostring(de[#de][2].result))
	local lo = T.events(h, "loose")
	expect(#lo > 0, "loose event after a hit")
	local item = lo[#lo][2].item
	expect(typeof(item.p0) == "Vector3" and typeof(item.v0) == "Vector3" and type(item.t0) == "number", "item path fields")
	expect(item.victim == key and type(item.g) == "string" and type(item.n) == "number", "item victim/good")
	local st = DM.loose(item, item.t0 + 0.5)
	expect(st.frac > 0 and st.frac < 1 and st.head == (item.head ~= nil), "loose state from a real item")
	-- the stream carries the same hawk under the same key
	local snap = T.stream()
	local found = false
	for _, a in snap or {} do
		if a.kind == 1 and DM.key(a.kind, a.id) == d.key then
			found = true
		end
	end
	expect(found, "the diving hawk is in the Actors stream as " .. d.key)
	T.run(5, 0.1)
	local le = T.events(h, "looseEnd")
	expect(#le > 0 and le[#le][2].id ~= nil and type(le[#le][2].how) == "string", "looseEnd id + how")
end)

test("core gate: world targets (look), no ON THE WAY + chip, FPS beacon line, preload collect", function()
	local TargetView = require(SP.View.TargetView) :: any
	local Beacon = require(SP.UI.Beacon) :: any
	local Preload = require(SP.View.Preload) :: any
	local far = TargetView.look(800, true, false)
	local faint = TargetView.look(800, false, false)
	local near = TargetView.look(40, true, false)
	local danger = TargetView.look(800, true, true)
	expect(far.shell < faint.shell and far.pillT < faint.pillT and far.pill and not far.near, "strong beats faint")
	expect(near.near and TargetView.look(40, false, false).near == false, "the ring only for the strong one, within 60")
	expect(not TargetView.look(10, true, false).pill, "the pill goes when you're at the window")
	expect(danger.shell >= 0.9 and danger.pillT >= 0.8, "danger fades the targets")
	for _, k in HudMath.chips({ zone = "low", onTheWay = true }) do
		expect(k ~= "OnTheWay", "decision 49: no ON THE WAY + chip")
	end
	expect(table.find(HudMath.chips({ zone = "low", full = true }), "OnTheWayFull") ~= nil, "SAME TOWN: x2! stays")
	expect(Beacon.fpsLine(60 * 30, 60, 0.05, true, 5) == nil, "30 fps: nothing sent")
	local line = Beacon.fpsLine(60 * 18, 60, 0.21, true, 3)
	expect(type(line) == "string" and string.find(line, "18 avg", 1, true) and string.find(line, "touch", 1, true), "fps line: " .. tostring(line))
	local f = Instance.new("Folder")
	for i = 1, 3 do
		local m = Instance.new("MeshPart")
		m.Position = Vector3.new(i * 10, 0, 0)
		m.Parent = f
		local dcl = Instance.new("Decal")
		dcl.Texture = "rbxassetid://" .. (100 + (i % 2))
		dcl.Parent = m
	end
	local ids = Preload.collect({ f })
	expect(#ids == 2, "unique ids only: " .. #ids)
	expect(#Preload.collect({ f }, Vector3.new(10, 0, 0), 5) == 1, "radius filter")
	f:Destroy()
end)
test("110 SkyView pure: thermal helix, the approach lane band; Home's Unstuck lines", function()
	local SkyView = require(SP.View.SkyView) :: any
	local Home = require(SP.UI.Home) :: any
	local Config = require(game:GetService("ReplicatedStorage").Shared.Config) :: any
	local pts = SkyView.helix(Vector3.new(0, 20, 0), 280, 16, 3, 30, 0)
	expect(#pts == 31, "31 points: " .. #pts)
	expect(math.abs(pts[#pts].Y - 260) < 1e-6 and pts[1].Y == 0, "base to the thermal top")
	local r1 = Vector3.new(pts[1].X, 0, pts[1].Z).Magnitude
	local rN = Vector3.new(pts[#pts].X, 0, pts[#pts].Z).Magnitude
	expect(r1 < rN and rN <= 16 + 1e-6, "narrow at the bottom, radius at the top: " .. r1 .. " " .. rN)
	local c = Vector3.new(100, 0, 100)
	expect(not SkyView.inLane(c + Vector3.new(150, 300, 0), c), "inside the Safe Roof: not the lane")
	expect(SkyView.inLane(c + Vector3.new(0, 50, 300), c), "300 studs out: the lane, any height")
	expect(not SkyView.inLane(c + Vector3.new(500, 0, 0), c), "beyond the outer edge")
	expect(Config.Snatch.LaneInner == 220 and Config.Snatch.LaneOuter == 450, "lane numbers from Config")
	for _, r in { "ok", "hawk", "glint", "cooldown", "intro" } do
		local t = Home.unstuckText(r, 12)
		expect(type(t) == "string" and #t > 4 and #t <= 40 and not string.find(t, "{", 1, true), r .. ": " .. t)
	end
	expect(string.find(Home.unstuckText("cooldown", 12), "12", 1, true) ~= nil, "cooldown says the seconds")
end)
