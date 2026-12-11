--!strict
-- 26_ge_monet10 (gameplay-engineer): rev 10 monetization end to end with STUBBED ownership and FAKE receipts (no live
-- purchases). Every pass: owned at join (with a failed lookup retried), bought mid-session (granted at once), and its
-- perk in play. Every product: granted exactly once. Flying Carpet end to end, All Floors, the Supersize leaderstat,
-- the Starter Bundle early-bird window / boost / skin, the Daily Deal and the can't-afford guardrails.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local Config = require(RS.Shared.Config)
local Formula = require(RS.Shared.Formula)
local Game = require(SSS.Server.Game)
local T = Game.Test
local Kit = T.Ctx.Kit
local R = T.Robux
local Offers = T.Offers
local Players = require(SSS.Server.Game.Players)
local M = Config.Monetization

local results: { string } = {}
local function item(name: string, ok: boolean)
	table.insert(results, ("%s %s"):format(name, if ok then "PASS" else "FAIL"))
	expect(ok, name)
end

local function noErrors()
	expect(#T.Ctx.errors == 0, "server errors: " .. table.concat(T.Ctx.errors, " | "))
end

local function vet(name: string, id: number, floors: number?): any
	local h = T.addFake(name, id)
	T.setTutorial(h, Config.Tutorial.Done)
	T.setLevel(h, "speed", 20)
	T.setLevel(h, "strength", 5)
	if floors ~= 0 then
		T.setFloors(h, floors or 3)
	end
	return h
end

local function dummy(p: any, pos: Vector3): Model
	local m = Instance.new("Model")
	m.Name = "Dummy26"
	local hrp = Instance.new("Part")
	hrp.Name = "HumanoidRootPart"
	hrp.Anchored = true
	hrp.CanCollide = false
	hrp.Transparency = 1
	hrp.Position = pos
	hrp.Parent = m
	Instance.new("Humanoid").Parent = m
	m.PrimaryPart = hrp
	m.Parent = workspace
	p.char = m
	return m
end

-- a real-ish pass id for passes not created yet (id 0): tests give them a temporary id
local function withIds(fn: () -> ())
	local saved = {}
	for key, def in M.Passes do
		saved[key] = def.id
		if def.id <= 0 then
			def.id = 900000 + #key
		end
	end
	local sp = M.Products.StarterBundle.id
	if sp <= 0 then
		M.Products.StarterBundle.id = 900100
	end
	local ok, err = pcall(fn)
	for key, id in saved do
		M.Passes[key].id = id
	end
	M.Products.StarterBundle.id = sp
	R.setOwnership(nil)
	if not ok then
		error(err, 0)
	end
end

-- the perk of each pass, checked in play
local PERK: { [string]: (any, any) -> boolean } = {
	DoubleTickets = function(_h, p)
		return math.abs(R.boost(p) - 2) < 1e-9
	end,
	DoubleBalls = function(_h, p)
		return R.carry(p, 10, 10) == 20
	end,
	SpeedCoil = function(_h, p)
		return Players.walkSpeed(p) > Formula.walkSpeed(20)
	end,
	JumpCoil = function(_h, p)
		local char = dummy(p, Vector3.new(0, 3, 70))
		Players.applyWalk(p)
		local hum = char:FindFirstChildOfClass("Humanoid") :: Humanoid
		local ok = math.abs(hum.JumpHeight - Config.Tools.BaseJumpHeight * Config.Tools.JumpMult) < 1e-6
		char:Destroy()
		p.char = nil
		return ok
	end,
	FlyingCarpet = function(h, _p)
		return T.carpet(h, 2, "pile").ok == true
	end,
	Vip = function(h, p)
		return math.abs(R.boost(p) - (1 + M.VipBonus)) < 1e-9 and Kit.Handles.getAttr(h, "VIP") == true
			and Kit.Shop.owns(h, "skin_vipgold") and Kit.Shop.owns(h, "trail_golddust")
	end,
	AllFloors = function(h, _p)
		return T.data(h).floorsOwned == Config.FloorCount
	end,
}

test("every pass: owned at join (stub), a failed lookup retried, bought mid-session at once, perk works", function()
	withIds(function()
		local n = 0
		for key, def in M.Passes do
			n += 1
			expect(PERK[key] ~= nil, "a perk check for " .. key)
			-- owned at join
			T.start()
			R.setOwnership(function(_uid: number, pid: number): boolean
				return pid == def.id
			end)
			local h = vet("Join" .. key, -26000 - n, if key == "AllFloors" then 0 else 3)
			local p = T.P(h)
			item(key .. " at join", R.owns(p, key) and Kit.Handles.getAttr(h, "Pass_" .. key) == true and PERK[key](h, p))
			-- a failed lookup at join is retried after PassRetry
			T.start()
			local calls = 0
			R.setOwnership(function(_uid: number, pid: number): boolean
				calls += 1
				if calls == 1 then
					error("MarketplaceService down")
				end
				return pid == def.id
			end)
			local h2 = vet("Retry" .. key, -26100 - n)
			local p2 = T.P(h2)
			T.run(M.PassRetry + 1, 1)
			item(key .. " join retry", R.owns(p2, key) and calls > 1)
			-- bought mid-session: PromptGamePassPurchaseFinished grants at once
			T.start()
			R.setOwnership(function(): boolean
				return false
			end)
			local h3 = vet("Mid" .. key, -26200 - n)
			local p3 = T.P(h3)
			expect(not R.owns(p3, key), key .. " not owned before")
			expect(not R.onPassPurchased(h3, def.id, false), "a cancelled purchase grants nothing")
			local got = R.onPassPurchased(h3, def.id, true)
			item(key .. " mid-session", got and R.owns(p3, key) and #T.outbox(h3, "Purchase") >= 1 and PERK[key](h3, p3))
		end
		expect(n == 7, "7 passes: " .. n)
	end)
	print("passes: " .. table.concat(results, ", "))
	table.clear(results)
	noErrors()
end)

test("every product: a fake receipt grants exactly once (replays, two servers, a failed save)", function()
	withIds(function()
		T.start()
		local h = vet("Shopper", -26301)
		local d = T.data(h)
		d.last10 = { 5000, 5000 }
		local i = 0
		for key in M.Products do
			i += 1
			local b0 = Kit.Currency.balance(h)
			local pid = "fake-" .. key
			local r1 = T.receipt(h, key, pid)
			local gained = Kit.Currency.balance(h) - b0
			local r2 = T.receipt(h, key, pid)
			local again = Kit.Currency.balance(h) - b0
			local ok = r1 == "PurchaseGranted" and r2 == "PurchaseGranted" and again == gained
			if key == "ServerFever" then
				ok = ok and gained == 0
			elseif key == "StarterBundle" then
				ok = ok and gained == math.max(M.Products.StarterBundle.base, M.Products.StarterBundle.avg * 5000)
					and Kit.Shop.owns(h, Config.Offers.Skin) and (d.boostLeft or 0) >= Config.Offers.BoostSecs - 1
			else
				local def = M.Products[key]
				ok = ok and gained == math.floor(math.max(def.base, def.avg * 5000) * Offers.dealMult(key))
			end
			-- a failed durable save -> NotProcessedYet; the retry is granted once
			local b1 = Kit.Currency.balance(h)
			T.failSaves(1)
			local r3 = T.receipt(h, key, pid .. "-2")
			local r4 = T.receipt(h, key, pid .. "-2")
			local twice = Kit.Currency.balance(h) - b1
			ok = ok and r3 == "NotProcessedYet" and r4 == "PurchaseGranted" and (key == "ServerFever" or twice > 0)
			item(key, ok)
		end
		expect(i == 6, "6 products: " .. i)
		expect(T.receipt(h, "NoSuchThing", "x1") == "NotProcessedYet", "unknown product")
	end)
	print("products: " .. table.concat(results, ", "))
	table.clear(results)
	noErrors()
end)

test("Flying Carpet end to end: owned at join, lift, land on the deck, ride and pour; cooldown and refusals", function()
	withIds(function()
		T.start()
		R.setOwnership(function(_uid: number, pid: number): boolean
			return pid == M.Passes.FlyingCarpet.id
		end)
		local h = vet("Flyer26", -26401, 5)
		local p = T.P(h)
		expect(R.owns(p, "FlyingCarpet"), "owned at join")
		expect(T.carpet(h, 6, "pile").reason == "locked", "a floor you don't own")
		expect(T.carpet(h, 0, "pile").reason == "bad" and T.carpet(h, 3).reason == "where", "bad floor / not at the Pile")
		local r = T.carpet(h, 5, "pile")
		expect(r.ok and p.carry > 0 and T.Ctx.sys.Tools.flying(p), "lift off with a stack")
		expect(T.carpet(h, 5, "pile").reason == "busy", "busy while flying")
		T.run(Config.Tools.CarpetTime + 0.2, 0.1)
		expect(not T.Ctx.sys.Tools.flying(p) and p.deck == 5, "landed on floor 5's deck: " .. tostring(p.deck))
		expect(#T.outbox(h, "CarpetLanded") == 1, "CarpetLanded")
		local balls = T.pour(h, 4)
		expect(#balls > 0, "poured from the carpet landing")
		T.run(30, 0.25)
		expect(#T.outbox(h, "Slam") >= 1, "the drop slammed")
		-- cooldown (after landing it's usually over; force the window)
		p.carpetLast = T.Ctx.now()
		T.run(1)
		if p.deck <= 0 and (p.slideDeck or 0) == 0 and not T.Ctx.sys.Trips.openDrops(p) then
			expect(T.carpet(h, 2, "pile").reason == "cooldown", "cooldown")
		end
		-- bought mid-session also works
		T.start()
		R.setOwnership(function(): boolean
			return false
		end)
		local h2 = vet("Flyer26b", -26402, 3)
		expect(T.carpet(h2, 2, "pile").reason == "pass", "no pass")
		R.onPassPurchased(h2, M.Passes.FlyingCarpet.id, true)
		local r2 = T.carpet(h2, 3, "pile")
		T.run(Config.Tools.CarpetTime + 0.2, 0.1)
		item("FlyingCarpet e2e", r2.ok and T.P(h2).deck == 3)
	end)
	table.clear(results)
	noErrors()
end)

test("All Floors: 10 floors at once and on every join, Supersize keeps them, no first-visit windfall", function()
	withIds(function()
		T.start()
		R.setOwnership(function(): boolean
			return false
		end)
		local h = vet("AllF", -26501, 3)
		local d = T.data(h)
		d.visited = 1 -- floors 2-3 bought with Tickets, not visited yet
		R.onPassPurchased(h, M.Passes.AllFloors.id, true)
		expect(d.floorsOwned == 10 and Kit.Handles.getAttr(h, "OwnedFloor") == 10, "all 10 floors")
		expect(not bit32.btest(d.visited, 2) and not bit32.btest(d.visited, 4), "floors 2-3 (bought) keep their first-visit")
		expect(bit32.btest(d.visited, bit32.lshift(1, 9)), "floor 10 (granted) marked visited")
		local r = T.runTrip(h, 10)
		local fv = 0
		for _, l in r.lines or {} do
			if l.key == "FirstVisit" then
				fv += l.amount
			end
		end
		expect(r.error == nil and fv == 0, "no windfall on floor 10: " .. fv)
		local r3 = T.runTrip(h, 3)
		local fv3 = 0
		for _, l in r3.lines or {} do
			if l.key == "FirstVisit" then
				fv3 += l.amount
			end
		end
		expect(fv3 > 0, "a bought floor still pays its first visit")
		T.run(15, 0.5)
		T.grant(h, Formula.supersizeCost(0))
		expect(T.supersize(h, true).ok and d.floorsOwned == 10, "Supersize keeps them")
		-- every join re-applies it
		T.leave(h)
		R.setOwnership(function(_uid: number, pid: number): boolean
			return pid == M.Passes.AllFloors.id
		end)
		local h2 = T.addFake("AllF", -26501)
		T.data(h2).floorsOwned = 2
		R.onJoin(T.P(h2))
		item("AllFloors", T.data(h2).floorsOwned == 10)
	end)
	table.clear(results)
	noErrors()
end)

test("Supersize leaderstat + public attribute", function()
	T.start()
	local h = vet("Lead", -26601, 3)
	T.grant(h, Formula.supersizeCost(0))
	expect(T.supersize(h, true).ok, "supersized")
	expect(h.stats.Supersize == 1 and Kit.Handles.getAttr(h, "Supersize") == 1, "leaderstat + attribute")
	noErrors()
end)

test("offers: early-bird window from firstJoin, boost counts down only in game, Sunburst, Daily Deal expiry", function()
	withIds(function()
		T.start()
		local h = T.addFake("Bird", -26701)
		local d = T.data(h)
		local p = T.P(h)
		expect(type(d.firstJoin) == "number" and math.abs(d.firstJoin - T.Ctx.now()) < 1, "firstJoin saved")
		local s = Offers.starter(p)
		expect(s.available and math.abs(s.endsAt - (d.firstJoin + Config.Offers.EarlyBird)) < 1e-6, "window open, ends 24 h later")
		expect(Kit.Handles.getAttr(h, "StarterEnds") == s.endsAt, "StarterEnds attribute")
		d.firstJoin -= Config.Offers.EarlyBird + 1
		T.run(1.5)
		expect(not Offers.starter(p).available and Kit.Handles.getAttr(h, "StarterEnds") == 0, "expired: gone for good")
		-- the boost
		T.receipt(h, "StarterBundle", "sb-1")
		expect(not Offers.starter(p).available and d.starterBought, "bought: gone")
		local left = d.boostLeft
		expect(math.abs(Offers.boostMult(p) - 2) < 1e-9 and math.abs(R.boost(p) - 2) < 1e-9, "x2 boost")
		T.run(10, 1)
		expect(math.abs((left - d.boostLeft) - 10) < 1.01, "counts down in game")
		T.leave(h)
		local h2 = T.addFake("Bird", -26701)
		expect(math.abs(T.data(h2).boostLeft - (left - 10)) < 1.5, "saved, paused while away")
		T.data(h2).boostLeft = 0.5
		T.run(1, 0.5)
		expect(Offers.boostMult(T.P(h2)) == 1, "boost over")
		expect(Kit.Shop.owns(h2, Config.Offers.Skin), "Sunburst owned")
		local qs = T.quote(h2, "StarterBundle")
		expect(qs and qs.amount == math.max(M.Products.StarterBundle.base, 0) and Offers.starter(T.P(h2)).amount == qs.amount, "StoreQuote StarterBundle amount")
		-- the Daily Deal: rotates by UTC day, +50%, ends at the next midnight
		local day = 86400 * 20000
		local a, b = Offers.deal(day + 10), Offers.deal(day + 86400 + 10)
		expect(a.key ~= b.key and a.endsAt == day + 86400 and Offers.dealMult(a.key, day + 10) == 1.5
			and Offers.dealMult(a.key, day + 86400 + 10) == 1, "deal rotates, expires at midnight")
		local now = Offers.deal()
		local q = T.quote(h2, now.key)
		local def = M.Products[now.key]
		expect(q and q.amount == math.floor(math.max(def.base, def.avg * 0) * 1.5), "deal quote +50%")
	end)
	noErrors()
end)

test("can't-afford: smallest covering pack after 0.5 s, guardrails server-enforced", function()
	withIds(function()
		T.start()
		local h = T.addFake("Poor", -26801)
		local p = T.P(h)
		T.setTutorial(h, Config.Tutorial.Done)
		expect(p.wasNew, "a first session")
		expect(T.cantAfford(h, "floor:2").reason == "new", "never in the first 2 min of a first session")
		T.run(Config.Offers.Afford.FirstSession + 1, 1)
		expect(T.cantAfford(h, "supersize").reason == "bad" and T.cantAfford(h, "floor:5").reason == "bad", "never Supersize / skips")
		T.grant(h, 10e6)
		expect(T.cantAfford(h, "floor:2").reason == "affordable", "affordable")
		Kit.Currency.spend(h, Kit.Currency.balance(h))
		T.run(3, 0.5) -- the CantAfford remote's own rate limit (2/s, burst 3)
		local r = T.cantAfford(h, "floor:2")
		-- a new account (avg 0): Handful = 2K < 3K, so the Bucket (10K) is the smallest that covers it
		expect(r.ok and r.pack == "TicketBucket" and r.delay == 0.5 and r.amount >= r.need, "smallest pack covering 3K: " .. tostring(r.pack) .. " / " .. tostring(r.reason))
		expect(#Offers.prompts == 1 and Offers.prompts[1].key == "TicketBucket", "server prompt scheduled")
		T.run(1)
		expect(T.cantAfford(h, "upgrade:ballValue").reason == "limited", "once per 60 s")
		T.run(61, 1)
		-- a bigger shortfall picks a bigger pack
		T.data(h).floorsOwned = 4
		T.data(h).last10 = { 1e5 }
		local r5 = T.cantAfford(h, "floor:5")
		expect(r5.ok and r5.pack ~= "TicketHandful", "a bigger pack for 15M: " .. tostring(r5.pack))
		-- a decline blocks the same item for 5 min, not others
		Offers.finished(h, M.Products[r5.pack].id, false)
		T.run(61, 1)
		expect(T.cantAfford(h, "floor:5").reason == "declined", "declined item: 5 min")
		local ru = T.cantAfford(h, "upgrade:binPower")
		expect(ru.ok or ru.reason == "nopack", "another item is fine")
		T.run(301, 1)
		-- never while pouring or falling
		local hb = T.addFake("Pourer", -26802)
		T.setTutorial(hb, Config.Tutorial.Done)
		T.setFloors(hb, 1)
		T.P(hb).wasNew = false
		T.pickUp(hb)
		T.climb(hb, Config.Floors[1].Y + 1)
		T.enterDeck(hb, 1)
		Kit.Test.remote(hb, "Pour", true)
		T.run(0.5)
		expect(T.cantAfford(hb, "floor:2").reason == "busy", "busy while pouring")
		Kit.Test.remote(hb, "Pour", false)
		-- a huge shortfall: no pack covers it -> toast only
		T.data(hb).floorsOwned = 9
		T.run(30, 0.5)
		local big = T.cantAfford(hb, "floor:10")
		expect(big.reason == "nopack" or big.reason == "busy", "no pack covers 100T: " .. tostring(big.reason))
	end)
	noErrors()
end)
