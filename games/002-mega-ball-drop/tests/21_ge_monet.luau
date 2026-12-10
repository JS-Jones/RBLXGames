--!strict
-- 21_ge_monet (gameplay-engineer): rev 7 Robux store, tools, server events and invites (contract-monetization §7,
-- advisor plan check #5). Real purchases can't run headless: the hooks drive the real ProcessReceipt core.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local Config = require(RS.Shared.Config)
local Formula = require(RS.Shared.Formula)
local Motion = require(RS.Shared.Motion)
local Game = require(SSS.Server.Game)
local T = Game.Test
local Kit = T.Ctx.Kit
local M = T.Machine

local G, N = "PurchaseGranted", "NotProcessedYet"

local function noErrors()
	expect(#T.Ctx.errors == 0, "server errors: " .. table.concat(T.Ctx.errors, " | "))
end

local function vet(name: string, speed: number?, strength: number?, id: number?): any
	local h = T.addFake(name, id)
	T.setTutorial(h, Config.Tutorial.Done)
	if speed then
		T.setLevel(h, "speed", speed)
	end
	if strength then
		T.setLevel(h, "strength", strength)
	end
	return h
end

local function bal(h: any): number
	return Kit.Currency.balance(h)
end

local function xp(d: any, stat: string): number
	local s = d[stat]
	local sum = s.xp
	for l = 1, s.level - 1 do
		sum += Formula.xpNeed(l)
	end
	return sum
end

test("receipts: same PurchaseId twice and after a rejoin grants once; packs are raw and skip last10", function()
	T.start()
	local h = vet("Buyer", 1, 1, -4100)
	T.setPass(h, "DoubleTickets", true)
	T.setPass(h, "Vip", true)
	local d = T.data(h)
	d.last10 = { 1000, 1000 }
	local want = math.max(2e3, 10 * 1000)
	local b0 = bal(h)
	expect(T.receipt(h, "TicketHandful", "p1") == G, "first grant")
	expect(bal(h) == b0 + want, ("raw pack: %d vs %d"):format(bal(h) - b0, want))
	expect(#d.last10 == 2, "packs never feed last10")
	expect(T.receipt(h, "TicketHandful", "p1") == G and bal(h) == b0 + want, "same id: no second grant")
	T.leave(h)
	local h2 = T.addFake("Buyer", -4100)
	expect(bal(h2) == b0 + want, "saved")
	expect(T.receipt(h2, "TicketHandful", "p1") == G and bal(h2) == b0 + want, "after rejoin: no second grant")
	-- the receipt store alone (ledger lost): still no grant
	T.data(h2).receipts = {}
	expect(T.receipt(h2, "TicketHandful", "p1") == G and bal(h2) == b0 + want, "store says done")
	noErrors()
end)

test("receipts: failed save -> NotProcessedYet, grant kept, retry grants once; store failure; in-flight lock", function()
	T.start()
	local h = vet("Saver")
	local b0 = bal(h)
	local amt = Config.Monetization.Products.TicketBucket.base
	T.failSaves(1)
	expect(T.receipt(h, "TicketBucket", "s1") == N, "save failed")
	expect(bal(h) == b0 + amt, "grant kept in memory (no revert)")
	expect(table.find(T.data(h).receipts, "s1") ~= nil, "ledger entry kept")
	expect(T.receipt(h, "TicketBucket", "s1") == G and bal(h) == b0 + amt, "retry: one grant")
	T.failReceiptStore(1)
	expect(T.receipt(h, "TicketBucket", "s2") == N and bal(h) == b0 + amt, "claim failed: nothing granted")
	expect(T.receipt(h, "TicketBucket", "s2") == G and bal(h) == b0 + 2 * amt, "retry grants")
	T.lockReceipt("s3", true)
	expect(T.receipt(h, "TicketBucket", "s3") == N and bal(h) == b0 + 2 * amt, "in flight")
	T.lockReceipt("s3", false)
	expect(T.receipt(h, "TicketBucket", "s3") == G, "after the lock")
	expect(T.receipt(h, "NoSuchThing", "s4") == N, "unknown product")
	noErrors()
end)

test("quote snapshot vs fallback; Server FEVER extends", function()
	T.start()
	local h = vet("Quoter")
	local d = T.data(h)
	d.last10 = { 10000 }
	local q = T.quote(h, "TicketCrate")
	expect(q and q.amount == 2e6, "quote = 200 x avg: " .. tostring(q and q.amount))
	d.last10 = { 1 }
	local b0 = bal(h)
	expect(T.receipt(h, "TicketCrate", "q1") == G and bal(h) == b0 + 2e6, "snapshot honoured")
	expect(T.receipt(h, "TicketCrate", "q2") == G and bal(h) == b0 + 2e6 + 50e3, "fallback from last10")
	local now = T.Ctx.now()
	expect(T.receipt(h, "ServerFever", "f1") == G, "fever 1")
	local e1 = workspace:GetAttribute("FeverEndsAt")
	expect(math.abs(e1 - (now + Config.Hype.Fever)) < 1e-6, "fever now")
	T.run(5)
	expect(T.receipt(h, "ServerFever", "f2") == G, "fever 2")
	expect(math.abs(workspace:GetAttribute("FeverEndsAt") - (e1 + Config.Hype.Fever)) < 1e-6, "extends the current one")
	expect(#T.fx(h, "ServerFever") == 2, "announced")
	noErrors()
end)

test("stacking: boost in pay and pegPts; x2 Balls carry and baseCarry XP; cap x8", function()
	T.start()
	local a = vet("Plain", 1, 4)
	local b = vet("Payer", 1, 4)
	T.setPass(b, "DoubleTickets", true)
	T.setPass(b, "Vip", true)
	expect(math.abs(T.boost(b) - 2 * (1 + Config.Monetization.VipBonus)) < 1e-9, "boost 2.2")
	local c: any = { ballValue = 1, pegValue = 1, hits = 3, bin = 6, binPower = 1, floor = 1 }
	local base, peg = Formula.ballPay(c), Formula.pegPts(c)
	c.boost = 2
	expect(Formula.ballPay(c) == math.floor(2 * base) and Formula.pegPts(c) == 2 * peg, "Formula boost")
	local ra = T.runTrip(a, 1)
	local rb = T.runTrip(b, 1)
	expect(ra.error == nil and rb.error == nil, "trips")
	local function own(h: any): { any }
		local out = {}
		for _, m in T.balls(h) do
			if m.owner == h.id then
				table.insert(out, m)
			end
		end
		return out
	end
	local pa, pb = own(a), own(b)
	expect(#pa > 0 and #pb > 0 and math.abs(pb[1].pegPts - pa[1].pegPts * T.boost(b)) < 1e-3, "pegPts boosted")
	-- x2 Balls
	local h1 = vet("One", 1, 4)
	local h2 = vet("Two", 1, 4)
	T.setPass(h2, "DoubleBalls", true)
	local n1, n2 = T.pickUp(h1), T.pickUp(h2)
	expect(n2 == 2 * n1 and T.P(h2).baseCarry == n1, "x2 balls, baseCarry")
	local s1, s2 = xp(T.data(h1), "strength"), xp(T.data(h2), "strength")
	T.climb(h1, 30)
	T.climb(h2, 30)
	expect(math.abs((xp(T.data(h1), "strength") - s1) - (xp(T.data(h2), "strength") - s2)) < 1e-6, "same Strength XP")
	-- Ball Rain x Ball Burst x x2 Balls = x8 (cap)
	local h3 = vet("Rain", 1, 4)
	T.setPass(h3, "DoubleBalls", true)
	T.forceEvent("BallRain", 60)
	T.P(h3).burst = true
	expect(T.pickUp(h3) == 8 * Formula.balls(4), "x8")
	T.forceEvent(nil)
	noErrors()
end)

test("coils: effective WalkSpeed + climb cap, toggle; Super Jump +1 clamped to topFloor", function()
	T.start()
	local h = vet("Coil", 60, 3)
	local p = T.P(h)
	local Pl = T.Ctx.sys.Players
	local w = Formula.walkSpeed(60)
	expect(Pl.walkSpeed(p) == w, "no pass")
	T.setPass(h, "SpeedCoil", true)
	expect(Pl.walkSpeed(p) == math.min(Config.Tools.SpeedCap, w * Config.Tools.SpeedMult), "coil")
	T.tool(h, "SpeedCoil", false)
	expect(Pl.walkSpeed(p) == w, "toggle off")
	T.tool(h, "SpeedCoil", true)
	T.pickUp(h)
	local y0 = p.tripMaxY
	T.sample(h, y0 + 500)
	local cap = Config.Training.SampleEvery * Pl.walkSpeed(p) + Config.Training.SampleCapBase
	expect(math.abs(p.climbed - cap) < 1e-6, "climb cap uses the effective speed")
	T.Ctx.sys.Trips.returnStack(p, "test")
	-- Jump Coil
	local j = vet("Jumper", Config.Jump.UnlockSpeed, 3)
	local top = Formula.topFloor(Config.Jump.UnlockSpeed)
	T.setPass(j, "JumpCoil", true)
	local r = T.jump(j, 1, -1)
	expect(r.ok and r.to == math.min(1 + Formula.jumpFloors(1) + 1, top), "+1 floor, clamped: " .. tostring(r.to))
	local k = vet("Jumper2", 60, 3)
	T.setPass(k, "JumpCoil", true)
	local r2 = T.jump(k, 1, 1)
	expect(r2.ok and r2.to == 1 + Formula.jumpFloors(1) + 1, "+1 floor")
	local q = vet("NoCoil", 60, 3)
	local r3 = T.jump(q, 1, 1)
	expect(r3.ok and r3.to == 1 + Formula.jumpFloors(1), "no coil")
	noErrors()
end)

test("carpet: validation, flight blocks sampling, landing on the deck with Strength XP once", function()
	T.start()
	local h = vet("Flyer", 9, 3)
	local p = T.P(h)
	local top = Formula.topFloor(9)
	expect(T.carpet(h, 2, "pile").reason == "pass", "pass")
	T.setPass(h, "FlyingCarpet", true)
	expect(T.carpet(h, top + 1, "pile").reason == (if top < Config.FloorCount then "locked" else "bad"), "locked")
	expect(T.carpet(h, top).reason == "where", "where")
	expect(T.carpet(h, top, "pad").reason == "empty", "empty at a pad")
	local d = T.data(h)
	local s0, sp0 = xp(d, "strength"), xp(d, "speed")
	local r = T.carpet(h, top, "pile")
	expect(r.ok and p.carry > 0 and Kit.Handles.getAttr(h, "CarpetT0") > 0, "flying with a stack")
	expect(T.carpet(h, top, "pile").reason == "busy", "busy while flying")
	local before = p.climbed
	T.sample(h, 200)
	expect(p.climbed == before, "no sampling in flight")
	T.run(Config.Tools.CarpetTime + 0.2)
	expect(p.deck == top and p.climbed >= Config.Floors[top].Y, "on the deck")
	local s1 = xp(d, "strength")
	expect(s1 > s0 and xp(d, "speed") == sp0, "Strength XP, no Speed XP")
	T.run(1)
	expect(xp(d, "strength") == s1, "once")
	expect(T.carpet(h, 1, "pile").reason == "busy", "busy on a deck")
	noErrors()
end)

test("auto-pour: pours after 4 s on the rail with the pass, not without", function()
	T.start()
	local a = vet("Auto", 1, 4)
	local b = vet("Manual", 1, 4)
	T.setPass(a, "AutoPour", true)
	for _, h in { a, b } do
		T.pickUp(h)
		T.climb(h, Config.Floors[1].Y + 1)
		local ok = T.enterDeck(h, 1)
		expect(ok, "deck")
	end
	T.run(Config.Tools.AutoPourAfter + 0.5)
	expect(T.P(a).pouring or T.P(a).carry < T.P(b).carry, "auto-pour poured")
	expect(not T.P(b).pouring and T.P(b).carry > 0, "manual waits")
	noErrors()
end)

test("events: rotation Golden -> Rain -> Rush -> Golden; EventEnd counts", function()
	T.start()
	local h = vet("Watcher", 1, 1)
	local seen = {}
	for _ = 1, 4 do
		local t = 0
		while workspace:GetAttribute("KitPhase") ~= "Playing" and t < 400 do
			T.step(1)
			t += 1
		end
		table.insert(seen, M.attrs.EventKind)
		expect(workspace:GetAttribute("EventActive") == true, "active")
		while workspace:GetAttribute("KitPhase") == "Playing" do
			T.step(1)
		end
	end
	expect(seen[1] == "GoldenHour" and seen[2] == "BallRain" and seen[3] == "RingRush" and seen[4] == "GoldenHour",
		"order " .. table.concat(seen, ","))
	local ends = T.fx(h, "EventEnd")
	expect(#ends == 4 and ends[2].kind == "BallRain", "EventEnd")
	noErrors()
end)

test("ring rush: rate 0.5, x0.2 with Ring Slow, radius x1.25, tau continuous across folds", function()
	T.start()
	local a = M.attrs
	local now = T.Ctx.now()
	T.forceEvent("RingRush", 30)
	expect(math.abs(Motion.ringRadius(a, now + 1, 0) - Config.Rings.Radius * Config.Events.RushScale) < 1e-9, "x1.25")
	local function rate(t: number): number
		return Motion.tau(a, t + 0.5) - Motion.tau(a, t)
	end
	expect(math.abs(rate(now + 1) - 0.25) < 1e-6, "0.5 rate")
	T.warp(0, 10, Config.Warp.Factor)
	expect(math.abs(rate(now + 2) - 0.5 * 0.5 * Config.Warp.Factor) < 1e-6, "0.2 rate")
	T.run(12)
	local t = T.Ctx.now()
	local before = Motion.tau(a, t)
	T.warp(0, 5, Config.Warp.Factor) -- folds the finished slow (its Rush overlap)
	expect(math.abs(Motion.tau(a, t) - before) < 1e-6, "slow fold continuous")
	T.run(8)
	t = T.Ctx.now()
	before = Motion.tau(a, t)
	T.forceEvent(nil) -- cuts + folds the Rush window
	expect(math.abs(Motion.tau(a, t) - before) < 1e-6, "rush fold continuous")
	expect(math.abs(rate(t + 20) - 0.5) < 1e-6, "back to 1x")
	noErrors()
end)

test("invites: once, 3 min first-day stay, gift + reward, friends-only LaunchData, cap, offline pending", function()
	T.start()
	local inviter = vet("Inviter", 1, 1, -4200)
	local b0 = bal(inviter)
	local new = T.addFake("Newbie", -4201)
	expect(T.P(new).wasNew, "wasNew")
	expect(T.invite(inviter, new, { secs = Config.Invite.Stay - 5 }), "registered")
	expect(bal(new) == 0 and bal(inviter) == b0, "nothing before 3 min")
	T.run(10, 1)
	expect(bal(new) == Config.Invite.Gift, "gift")
	expect(bal(inviter) == b0 + Config.Invite.Base and T.Invites.percent(T.P(inviter)) == Config.Invite.PerFriend, "reward + 5%")
	expect(not T.invite(inviter, new, {}), "an invitee counts once")
	-- old players and self-invites don't count; LaunchData needs a friend
	local old = vet("Old", 1, 1, -4202)
	T.leave(old)
	old = T.addFake("Old", -4202)
	expect(not T.P(old).wasNew and not T.invite(inviter, old, {}), "not a first visit")
	local selfie = T.addFake("Selfie", -4203)
	expect(not T.invite(selfie, selfie, {}), "self")
	local stranger = T.addFake("Stranger", -4204)
	expect(not T.invite(inviter, stranger, { launch = true, friend = false }), "LaunchData stranger")
	local friend = T.addFake("Friend", -4205)
	expect(T.invite(inviter, friend, { launch = true, friend = true }), "LaunchData friend")
	-- offline inviter: pending waits, paid on the next join
	local away = vet("Away", 1, 1, -4206)
	T.leave(away)
	local n2 = T.addFake("Newbie2", -4207)
	T.invite(nil, n2, { inviter = -4206, secs = Config.Invite.Stay + 1 })
	local rec = T.inviteStore()[tostring(-4206)]
	expect(rec and rec.pending == 1, "pending stored")
	away = T.addFake("Away", -4206)
	expect(bal(away) == Config.Invite.Base and T.inviteStore()[tostring(-4206)].pending == 0, "claimed on join")
	-- daily cap
	local capped = vet("Capped", 1, 1, -4208)
	T.data(capped).inviteDay = { day = math.floor(T.Ctx.now() / 86400), n = Config.Invite.DailyCap }
	local n3 = T.addFake("Newbie3", -4209)
	local c0 = bal(capped)
	T.invite(capped, n3, { secs = Config.Invite.Stay + 1 })
	expect(bal(capped) == c0 and T.inviteStore()[tostring(-4208)].pending == 1, "daily cap keeps it pending")
	-- the stay only counts within the first day
	local late = T.addFake("Late", -4210)
	T.invite(inviter, late, {})
	T.data(late).invite.t0 -= Config.Invite.Window + 1
	T.run(Config.Invite.Stay + 5, 1)
	expect(bal(late) == 0, "no gift after the first day")
	noErrors()
end)
