--!strict
-- 020 market (contract §5.2-5.3; gdd §5-6): price formulas, far premium, BUY / FILL and every refusal, the shared
-- cap, regrowth, the chute (order, unwanted goods stay, leaving stops it, NPC 70 %), Market Flash, the price attrs,
-- and the done-criterion: a Crumbsby -> Millwhistle Crusts trip pays the gdd §6 table (Satchel I-V exact).
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")

local Game = require(SSS.Server.Game) :: any
local Config = require(RS.Shared.Config) :: any
local M = require(RS.Shared.Market) :: any
local Cargo = require(RS.Shared.Cargo) :: any
local T = Game.Test

local function fresh(name: string, opts: any?, coins: number?): any
	T.boot(31)
	local h = T.add(name, opts)
	if coins then
		T.credit(h, coins)
	end
	return h
end

local function coins(h: any): number
	return T.state(h).coins
end

test("formulas: full pile x0.8, empty x1.5; full bubble x1.2, empty x0.5; far buyer x1.35", function()
	expect(M.buyPrice("Crusts", 120) == 4 and M.buyPrice("Crusts", 0) == 8, "crust pile prices")
	expect(M.buyPrice("Cheese", 60) == math.round(12 * 0.8), "cheese full pile")
	expect(M.sellPrice("Millwhistle", "Crusts", 90) == 11 and M.sellPrice("Millwhistle", "Crusts", 0) == 5, "bubble ends")
	expect(math.abs(M.sellBase("Rindleford", "Crusts") - 9 * 1.35) < 1e-6, "far premium Rindleford")
	expect(M.sellBase("Millwhistle", "Crusts") == 9, "adjacent buyer pays V")
	expect(math.abs(M.sellBase("Crumbsby", "Cheese") - 27) < 1e-6, "cheese far = 27")
	expect(M.sellBase("Crumbsby", "Crusts") == nil, "Crumbsby doesn't want its own Crusts")
	expect(#M.pairs() == 10, "10 wanted pairs")
	expect(M.makes("Gullhaven") == "Fish", "Gullhaven makes Fish")
end)

test("done: a Crumbsby -> Millwhistle trip pays the gdd 6 table (Satchel I-V exact, VI without personal impact)", function()
	local want = {
		{ cost = 24, pay = 65 },
		{ cost = 40, pay = 105 },
		{ cost = 60, pay = 155 },
		{ cost = 92, pay = 222 },
		{ cost = 142, pay = 312 },
		{ cost = 207, pay = 429 }, -- table: 417 with 4B personal impact; M1 has only the shared cap (decision 19)
	}
	for tier, w in want do
		local h = fresh("Trader" .. tier, { satchel = tier }, 1000)
		local r = T.trip(h, "Crumbsby", "Millwhistle")
		print(string.format("Satchel %d: bought %d for %d, chute %d, profit %d", tier, r.bought, r.cost, r.pay, r.pay - r.cost))
		expect(r.bought == Config.Satchel[tier].cap, "filled the satchel " .. tier)
		expect(math.abs(r.cost - w.cost) <= 1, string.format("tier %d cost %d want %d", tier, r.cost, w.cost))
		expect(math.abs(r.pay - w.pay) <= 1, string.format("tier %d pay %d want %d", tier, r.pay, w.pay))
		expect(r.sold == r.bought, "everything sold")
	end
end)

test("BUY refusals: not perched, at a chute, full satchel, sold out, no coins; FILL is capped by coins", function()
	local h = fresh("Buyer")
	T.setCoins(h, 100)
	local _, r = T.buy(h, 0)
	expect(r == "perch", "not perched: " .. tostring(r))
	expect(T.perch(h, "Crumbsby.Chute"), "chute pad")
	_, r = T.buy(h, 0)
	expect(r == "perch", "a chute isn't a stall: " .. tostring(r))
	expect(T.perch(h, "Crumbsby.Stall"), "stall pad")
	T.setPile("Crusts", 0.6)
	_, r = T.buy(h, 0)
	expect(r == "soldout", "sold out: " .. tostring(r))
	T.setPile("Crusts", 120)
	_, r = T.buy(h, 2)
	expect(r == "ok" and T.state(h).load == 2 and coins(h) == 92, "buy 2 for 8: " .. tostring(r) .. " " .. coins(h))
	_, r = T.buy(h, 0)
	expect(r == "ok" and T.state(h).load == 6 and coins(h) == 76, "FILL tops up to 6")
	_, r = T.buy(h, 1)
	expect(r == "full", "full: " .. tostring(r))
	local poor = T.add("Poor")
	T.setCoins(poor, 10)
	T.perch(poor, "Crumbsby.Stall")
	_, r = T.buy(poor, 0)
	expect(r == "ok" and T.state(poor).load == 2 and coins(poor) == 2, "FILL with 10 coins buys 2")
	_, r = T.buy(poor, 0)
	expect(r == "funds", "funds: " .. tostring(r))
	local ok = T.buy(poor, 99)
	expect(ok == false, "n out of range is rejected by Net")
end)

test("price attrs replicate the integer levels", function()
	local h = fresh("Attrs", nil, 100)
	expect(workspace:GetAttribute("Pile_Crusts") == 120, "pile attr full")
	expect(workspace:GetAttribute("Bubble_Millwhistle_Crusts") == 90, "bubble attr full")
	T.perch(h, "Crumbsby.Stall")
	T.buy(h, 0)
	expect(workspace:GetAttribute("Pile_Crusts") == 114, "pile attr after FILL: " .. tostring(workspace:GetAttribute("Pile_Crusts")))
	local n = 0
	for k, v in workspace:GetAttributes() do
		if (string.sub(k, 1, 5) == "Pile_" or string.sub(k, 1, 7) == "Bubble_") and type(v) == "number" then
			n += 1
		end
	end
	expect(n == 15, "15 price attrs, got " .. n)
end)

test("shared cap: 30 units per player per 60 s move a pile; more trade at the level reached", function()
	local h = fresh("Whale", { satchel = 6 }, 5000)
	T.perch(h, "Crumbsby.Stall")
	T.buy(h, 0)
	expect(T.state(h).load == 45, "bought 45")
	local p = T.market().piles.Crusts
	expect(math.abs(p - 90) < 0.5, "the pile moved only 30: " .. p)
	T.seedCargo(h, {})
	T.run(61, 0.5)
	T.setPile("Crusts", 120)
	T.perch(h, "Crumbsby.Stall")
	T.buy(h, 10)
	expect(math.abs(T.market().piles.Crusts - 110) < 0.5, "the room is back after 60 s")
	-- another player is not capped by the whale
	local o = T.add("Other")
	T.credit(o, 100)
	T.perch(o, "Crumbsby.Stall")
	T.buy(o, 5)
	expect(math.abs(T.market().piles.Crusts - 105) < 0.6, "a second bird moves the pile")
end)

test("regrowth: an empty pile refills in 180 s, an empty bubble in 150 s", function()
	fresh("Grow")
	T.setPile("Seeds", 0)
	T.setBubble("Gullhaven", "Seeds", 0)
	T.run(90, 0.5)
	local m = T.market()
	expect(math.abs(m.piles.Seeds - 60) < 1, "half the pile at 90 s: " .. m.piles.Seeds)
	expect(math.abs(m.bubbles.Gullhaven.Seeds - 54) < 1, "bubble at 90 s: " .. m.bubbles.Gullhaven.Seeds)
	T.run(95, 0.5)
	m = T.market()
	expect(m.piles.Seeds == 120 and m.bubbles.Gullhaven.Seeds == 90, "full again")
end)

test("chute: one unit per 0.12 s, wanted goods only (top first), leaving stops it, NPC crates 70 %", function()
	local h = fresh("Seller", { satchel = 3, cargo = { { g = "Seeds", n = 3 }, { g = "Crusts", n = 6 } } })
	local c0 = coins(h)
	expect(T.perch(h, "Millwhistle.Chute"), "chute pad")
	T.run(0.36, 0.04)
	local left = Cargo.units(T.state(h).cargo, "Crusts")
	expect(left >= 2 and left <= 4, "about 3 sold in 0.36 s, left " .. left)
	-- fly off: the rest stays
	T.place(h, T.pos(h) + Vector3.new(0, 40, 0), Vector3.new(30, 0, 0))
	T.run(0.5, 0.05)
	expect(Cargo.units(T.state(h).cargo, "Crusts") == left, "leaving stops the chute")
	expect(#T.events(h, "soldDone") >= 1, "soldDone sent")
	T.perch(h, "Millwhistle.Chute")
	T.run(1.5, 0.04)
	local st = T.state(h)
	expect(Cargo.units(st.cargo, "Crusts") == 0 and Cargo.units(st.cargo, "Seeds") == 3, "all crusts sold, seeds stay")
	expect(coins(h) - c0 == 65, "6 crusts paid 65 total, got " .. (coins(h) - c0))
	-- NPC-tagged units pay 70 %
	local n = fresh("Fence", { cargo = { { g = "Crusts", n = 1, npc = true } } })
	local n0 = coins(n)
	T.perch(n, "Millwhistle.Chute")
	T.run(0.3, 0.04)
	expect(coins(n) - n0 == math.round(11 * Config.Loose.NpcSellMult), "NPC crust pays 70 %: " .. (coins(n) - n0))
	-- an empty bubble is skipped
	local z = fresh("Full", { cargo = { { g = "Crusts", n = 2 } } })
	T.setBubble("Millwhistle", "Crusts", 0.5)
	T.perch(z, "Millwhistle.Chute")
	T.run(0.5, 0.05)
	expect(Cargo.units(T.state(z).cargo, "Crusts") == 2, "FULL UP: nothing sold into an empty bubble")
end)

test("Market Flash: refills the bubble, x2 on the first 20 weight, 60 s, attrs, never the same pair twice", function()
	local h = fresh("Flash", { satchel = 5, cargo = { { g = "Crusts", n = 25 } } })
	T.setBubble("Millwhistle", "Crusts", 10)
	expect(T.forceFlash("Millwhistle", "Crusts"), "forced")
	expect(T.market().bubbles.Millwhistle.Crusts == 90, "bubble refilled")
	expect(workspace:GetAttribute("FlashTown") == "Millwhistle" and workspace:GetAttribute("FlashGood") == "Crusts", "attrs")
	local c0 = coins(h)
	T.perch(h, "Millwhistle.Chute")
	T.run(4, 0.04)
	local paid = coins(h) - c0
	local expectPay = 0
	for i = 0, 24 do
		expectPay += M.unitPay("Millwhistle", "Crusts", 90 - i, i < 20, false)
	end
	-- the bubble regrows a little while 25 units slide down (3 s), so allow a coin or two
	expect(math.abs(paid - expectPay) <= 2, string.format("flash pay %d want %d", paid, expectPay))
	T.run(57, 0.5)
	expect(T.flash() == nil and workspace:GetAttribute("FlashTown") == "", "the flash ends after 60 s")
	-- the schedule: 30 flashes in a row, never the same pair twice, 90-120 s apart
	fresh("Sched")
	local lastKey, lastStart, count, bad = "", nil, 0, 0
	for _ = 1, 30 * 120 do
		T.run(1, 1)
		local f = T.flash()
		if f and f.id ~= count then
			count = f.id
			local key = f.town .. f.good
			if key == lastKey then
				bad += 1
			end
			local start = f.untilT - Config.Flash.Length
			if lastStart then
				local gap = start - lastStart
				if gap < Config.Flash.Gap[1] - 1.5 or gap > Config.Flash.Gap[2] + 1.5 then
					bad += 1
				end
			end
			lastKey, lastStart = key, start
		end
		if count >= 30 then
			break
		end
	end
	expect(count >= 25 and bad == 0, string.format("flashes %d, bad %d", count, bad))
end)
