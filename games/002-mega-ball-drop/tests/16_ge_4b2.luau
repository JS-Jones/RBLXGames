--!strict
-- 16_ge_4b2 (gameplay-engineer): 4B-2 server. Super Jump, AFK stations, the 5 abilities, Hype -> FEVER, the slide
-- (with SKIP), and Test.session (contract §1.6-§1.10, §11 tests 8-10, 12).
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local Config = require(RS.Shared.Config)
local Layout = require(RS.Shared.Layout)
local Formula = require(RS.Shared.Formula)
local Motion = require(RS.Shared.Motion)
local Game = require(SSS.Server.Game)
local T = Game.Test
local Kit = T.Ctx.Kit
local M = T.Machine

local function noErrors()
	expect(#T.Ctx.errors == 0, "server errors: " .. table.concat(T.Ctx.errors, " | "))
end

local function vet(name: string, speed: number?, strength: number?): any
	local h = T.addFake(name)
	T.setTutorial(h, Config.Tutorial.Done)
	if speed then
		T.setLevel(h, "speed", speed)
	end
	if strength then
		T.setLevel(h, "strength", strength)
	end
	return h
end

test("jump: locked below Speed 6, pad-only, capped at the top floor, cooldown, busy, XP and climb credit", function()
	T.start()
	local h = vet("Jumper")
	expect(T.jump(h, 0, -1).reason == "locked", "locked before Speed 6")
	T.setLevel(h, "speed", 20) -- top floor 5
	local ok, r = Kit.Test.remote(h, "SuperJump")
	expect(ok and r.ok == false and r.reason == "pad", "a fake has no HRP on a pad: " .. tostring(r and r.reason))
	expect(T.jump(h, 5, 1).reason == "top", "no jump past the top floor")
	local d = T.data(h)
	local jx = d.jump.xp
	T.pickUp(h)
	local j = T.jump(h, 0, -1)
	expect(j.ok and j.to == 1, "0 -> 1")
	expect(T.P(h).jumpT0 == nil, "landed")
	expect(d.jump.xp - jx >= Config.Jump.XpPerFloor - 1e-6 or d.jump.level > 1, "jump XP")
	expect(T.jump(h, 1, -1).reason == "cooldown", "cooldown")
	T.run(Config.Jump.Cooldown)
	local ok2, why = T.enterDeck(h, 1, -1)
	expect(ok2, "deck entry after a jump: " .. tostring(why))
	expect(T.jump(h, 1, -1).reason == "busy", "busy on the rail")
	T.setLevel(h, "jump", 10) -- 3 floors per jump
	expect(Formula.jumpFloors(10) == 3, "jumpFloors")
	noErrors()
end)

test("stations: start/stop, occupied, carrying, Jacks locked, XP/s = afkXp", function()
	T.start()
	local a = vet("Runner")
	local b = vet("Other")
	local run, jacks = 0, 0
	for _, s in Layout.Stations do
		if s.kind == "Run" and run == 0 then
			run = s.id
		elseif s.kind == "Jacks" and jacks == 0 then
			jacks = s.id
		end
	end
	expect(run > 0 and jacks > 0 and #Layout.Stations == 12, "12 stations")
	local r = T.train(a, run, 10)
	local per = Formula.afkXp(Config.Floors[1].Y, 0)
	print(("station: %.1f XP in 10 s (afkXp %.2f/s)"):format(r.xp, per))
	expect(math.abs(r.xp - 10 * per) <= per + 1e-6, "XP/s")
	expect(T.P(a).station == run, "still training")
	local occ = T.train(b, run, 1)
	expect(occ.stopped and T.P(b).station == 0, "occupied")
	expect(T.train(b, jacks, 1).stopped, "Jacks locked before Jump")
	Kit.Test.remote(a, "Train", 0)
	expect(T.P(a).station == 0, "Train(0) stops")
	T.pickUp(b)
	expect(T.train(b, run, 1).stopped, "carrying refused")
	-- a pick-up stops training
	T.train(a, run, 1)
	T.pickUp(a)
	expect(T.P(a).station == 0, "pick-up stops")
	noErrors()
end)

test("abilities: Ring Slow (server-wide, refused while active), Lucky Cup, Ball Burst, Mega Split", function()
	T.start()
	local a = vet("Slower", 9, 20)
	local b = vet("Second", 9, 20)
	local ok, why = T.useAbility(a, "ability_ringslow")
	expect(ok, "ring slow " .. tostring(why))
	local now = T.Ctx.now()
	expect(math.abs(M.attrs.SlowFrom - (now + Config.Warp.Lead)) < 0.2 and M.attrs.SlowFactor == Config.Warp.Factor, "warp set")
	expect(#T.fx(b, "RingSlow") == 1, "broadcast to everyone")
	local okB = T.useAbility(b, "ability_ringslow")
	expect(not okB, "a second slow is refused")
	expect(#T.outbox(b, "Ability") > 0 and T.outbox(b, "Ability")[1].state == "refused", "refused event")
	T.run(Config.Warp.Lead + Config.Warp.Duration + 0.5)
	expect(T.useAbility(b, "ability_ringslow"), "no cooldown spent on the refusal")
	-- the kit keeps ONE ability cooldown per player (the equipped ability's), so fresh players use the rest
	a = vet("Lucky", 9, 20)
	b = vet("Burst", 9, 20)
	local c = vet("Split", 9, 20)
	-- Lucky Cup: 3 drops
	expect(T.useAbility(a, "ability_luckycup"), "lucky")
	expect(T.P(a).lucky == 3 and Kit.Handles.getAttr(a, "Lucky") == true, "3 charges")
	expect(not T.useAbility(a, "ability_luckycup"), "refused while charged/cooldown")
	for _ = 1, 3 do
		T.runTrip(a, 1)
	end
	expect(T.P(a).lucky == 0 and Kit.Handles.getAttr(a, "Lucky") == false, "charges used")
	-- Ball Burst: the next pick-up x2
	expect(T.useAbility(b, "ability_ballburst"), "burst")
	local n = T.pickUp(b)
	expect(n == 2 * Formula.balls(20), "burst carry " .. n)
	-- Mega Split: the next drop's balls carry the split flag; the drop after doesn't
	expect(T.useAbility(c, "ability_megasplit"), "split")
	local r1 = T.runTrip(c, 1)
	local s1 = T.balls(c)
	expect(r1.error == nil and #s1 > 0 and s1[1].split, "split drop")
	for _, m in s1 do
		expect(m.pay <= m.weight * 64 * 1e9, "sane")
	end
	T.runTrip(c, 1)
	expect(not T.balls(c)[1].split, "split used once")
	noErrors()
end)

test("hype: solo target 12 -> FEVER, balls released in FEVER pay x2 (pegPts), Hype Spark refused in FEVER", function()
	T.start()
	local h = vet("Hyper", 1, 5)
	expect(workspace:GetAttribute("HypeTarget") == Config.Hype.PerPlayer, "solo target")
	local r0 = T.runTrip(h, 1)
	local normal = T.balls(h)[1].pegPts
	T.setHype(Config.Hype.PerPlayer - 1)
	T.runTrip(h, 1)
	expect(#T.fx(h, "Fever") == 1, "FEVER started")
	expect(workspace:GetAttribute("FeverEndsAt") > T.Ctx.now(), "FeverEndsAt")
	T.runTrip(h, 1)
	expect(math.abs(T.balls(h)[1].pegPts - 2 * normal) < 1e-6, "FEVER x2")
	expect(not T.useAbility(h, "ability_hypespark"), "spark refused in FEVER")
	T.run(Config.Hype.Fever)
	expect(T.useAbility(h, "ability_hypespark"), "spark after FEVER")
	expect(workspace:GetAttribute("Hype") >= Config.Hype.Spark * Config.Hype.PerPlayer - 1e-6, "spark adds 25%")
	expect(r0.error == nil, "trip")
	noErrors()
end)

test("slide: after the slam you ride from your deck (SlideDeck/SlideT0), end by the Pile; SkipSlide = Home", function()
	T.start()
	local h = vet("Slider", 9, 3)
	local p = T.P(h)
	local pts = Layout.slide(3)
	if not pts then
		print("slide: Models/SlidePath not built yet -> the Home teleport fallback")
		local r = T.runTrip(h, 3, { ride = true })
		expect(r.error == nil and r.home ~= nil and (r.home.Position - Layout.Pile.Home).Magnitude < 0.01, "fallback home")
		noErrors()
		return
	end
	local time = Motion.slideTime(3) :: number
	T.pickUp(h)
	T.climb(h, Config.Floors[3].Y + 1)
	expect(T.enterDeck(h, 3, 1), "deck")
	Kit.Test.remote(h, "Pour", true)
	local t = 0
	while p.slideDeck == 0 and t < 30 do
		T.step(0.1)
		t += 0.1
	end
	expect(p.slideDeck == 3 and Kit.Handles.getAttr(h, "SlideDeck") == 3, "riding deck 3's slide")
	expect(#T.outbox(h, "Slide") == 1, "Slide event")
	T.run(time + 0.3)
	expect(p.slideDeck == 0, "slide ended")
	local last = pts[#pts]
	expect((p.lastPivot.Position - last).Magnitude < 0.01, "at the exit")
	expect((last - Layout.Pile.Center).Magnitude <= 14, ("exit %.1f studs from the Pile"):format((last - Layout.Pile.Center).Magnitude))
	print(("slide: deck 3 %.1f s, deck 10 %.1f s"):format(time, Motion.slideTime(10) or -1))
	-- SKIP
	local r = T.runTrip(h, 3)
	expect(r.error == nil and (r.home.Position - Layout.Pile.Home).Magnitude < 0.01, "skip = Home")
	noErrors()
end)

test("session: a 30-minute first run in < 60 s wall", function()
	local r = T.session({ minutes = 30, seed = 3, jump = true, afkShare = 0.1 })
	local un = {}
	for f = 1, 10 do
		if r.unlockAt[f] then
			table.insert(un, ("F%d %.1f"):format(f, r.unlockAt[f]))
		end
	end
	local trips = {}
	for f, n in r.trips do
		table.insert(trips, ("F%d x%d %.0fs"):format(f, n, r.tripSec[f]))
	end
	print(("session: %.1f min in %.1f s wall%s | unlocks %s | trips %s | upgrades %d, level-ups %d, jackpots %d, jumpAt %s, max gap %.0f s")
		:format(r.minutes, r.wall, if r.truncated then " (TRUNCATED)" else "", table.concat(un, ", "), table.concat(trips, ", "),
			#r.upgradeAt, #r.levelUps, r.jackpots, tostring(r.jumpAt), r.newEvery))
	expect(r.wall < 60, "wall " .. r.wall)
	expect(r.unlockAt[2] ~= nil, "Mid never unlocked")
	noErrors()
end)
