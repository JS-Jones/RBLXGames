--!strict
-- 18_ge_rev5 (gameplay-engineer): GDD rev 5 + QA round 3 fixes. Slide XP (SKIP pays none), MILESTONE bonuses,
-- the Supersize goal once affordable (QA-15), the pad jump exploit (QA-19), the balance clamp (QA-21), ability
-- refusal reasons, the rev 5 numbers.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local Config = require(RS.Shared.Config)
local Formula = require(RS.Shared.Formula)
local Motion = require(RS.Shared.Motion)
local Game = require(SSS.Server.Game)
local T = Game.Test
local Kit = T.Ctx.Kit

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

local function xpTotal(d: any, stat: string): number
	local s = d[stat]
	local sum = s.xp
	for l = 1, s.level - 1 do
		sum += Formula.xpNeed(l)
	end
	return sum
end

test("rev 5 numbers: floor Speeds, Supersize base, jackpot Per/Cap", function()
	expect(Config.Floors[4].Speed == 12 and Config.Floors[5].Speed == 17 and Config.Floors[6].Speed == 25, "floor speeds")
	expect(Config.Supersize.Base == 250e6 and Formula.supersizeCost(0) == 250e6, "supersize base")
	expect(Config.Jackpot.Per == 0.02 and Config.Jackpot.Cap == 0.08 and Config.Jackpot.CapBoosted == 0.16, "jackpot")
	expect(Formula.jackpotP(3) == 0.06 and Formula.jackpotP(5) == 0.08 and Formula.jackpotP(5, 2) == 0.16, "jackpotP")
end)

test("slide XP: a full ride pays 0.75 x deckY Strength + 0.5 x deckY Speed in chunks; SKIP pays none", function()
	T.start()
	local h = vet("Rider", 9, 3)
	local d = T.data(h)
	if not Motion.slideTime(3) then
		print("slide XP: no SlidePath in this build")
		return
	end
	-- ride: XP between the slam and the exit
	local r = T.runTrip(h, 3, { ride = true })
	expect(r.error == nil, "trip")
	local chunks = T.outbox(h, "SlideXp")
	local st, sp = 0, 0
	for _, c in chunks do
		st += c.strength
		sp += c.speed
	end
	local Y = Config.Floors[3].Y
	print(("slide XP: %d pushes, strength %.1f speed %.1f (deck Y %d)"):format(#chunks, st, sp, Y))
	expect(#chunks >= 5, "pushes while riding")
	expect(math.abs(st - Config.Slide.StrengthXp * Y) < 0.01 and math.abs(sp - Config.Slide.SpeedXp * Y) < 0.01, "full-ride XP")
	-- skip: none
	local s0, p0 = xpTotal(d, "strength"), xpTotal(d, "speed")
	T.pickUp(h)
	T.climb(h, Config.Floors[3].Y + 1)
	local s1, p1 = xpTotal(d, "strength"), xpTotal(d, "speed")
	local r2 = T.runTrip(h, 3)
	expect(r2.error == nil and #T.outbox(h, "SlideXp") == 0, "SKIP pays no slide XP")
	expect(s1 >= s0 and p1 >= p0, "climb XP")
	noErrors()
end)

test("milestone: every 5th level of any stat pays 3 x the last-10 average drop (min 100), on LevelUp", function()
	T.start()
	local h = vet("Mile", 1, 1)
	local d = T.data(h)
	d.last10 = { 1000, 2000, 3000 }
	local P = T.P(h)
	local Training = require(SSS.Server.Game.Training)
	local bal = Kit.Currency.balance(h)
	-- strength 4 -> 5
	T.setLevel(h, "strength", 4)
	Training.addXp(P, "strength", Formula.xpNeed(4))
	local ups = T.outbox(h, "LevelUp")
	local m = ups[#ups]
	expect(m.level == 5 and m.milestone == 6000, "milestone " .. tostring(m.milestone))
	expect(Kit.Currency.balance(h) == bal + 6000, "credited")
	-- level 6: none; jump 9 -> 10 with no drops yet: the minimum
	Training.addXp(P, "strength", Formula.xpNeed(5))
	ups = T.outbox(h, "LevelUp")
	expect(ups[#ups].level == 6 and ups[#ups].milestone == nil, "only every 5th")
	d.last10 = {}
	T.setLevel(h, "jump", 9)
	Training.addXp(P, "jump", Formula.xpNeed(9))
	ups = T.outbox(h, "LevelUp")
	expect(ups[#ups].stat == "jump" and ups[#ups].milestone == Config.Milestone.Min, "minimum 100")
	noErrors()
end)

test("QA-15: the goal points to Supersize as soon as it's affordable", function()
	T.start()
	for _, speed in { 20, 35, 65 } do
		local h = vet("Goal" .. speed, speed, 10)
		T.grant(h, Formula.supersizeCost(0))
		local g = Game.state(h).goal
		expect(g.kind == "Supersize" and g.target == Formula.supersizeCost(0), ("speed %d: goal %s"):format(speed, g.kind))
		local pre = T.supersize(h, false)
		expect(pre.ok and pre.cost == 250e6, "preview")
	end
	noErrors()
end)

test("QA-19: a jump from a pad the climb never reached credits nothing; deck stays locked to the climb", function()
	T.start()
	local h = vet("Hacker", 35, 10)
	T.setLevel(h, "jump", 5) -- 2 floors per jump
	local p = T.P(h)
	T.pickUp(h)
	-- 'teleported' onto pad W4 (tripMaxY still at the pile), then SuperJump 4 -> 6
	local r = T.jump(h, 4, -1)
	expect(r.ok and r.to == 6, "the jump itself is allowed")
	expect(p.climbed < Config.Floors[6].Y - Config.Training.DeckSlack, ("climbed %.1f credited"):format(p.climbed))
	local ok, why = T.enterDeck(h, 6, -1)
	expect(not ok and why == "climb", "deck 6 without climbing: " .. tostring(why))
	-- the honest path: pad 0 -> 2 -> 4 -> 6 enters
	Kit.Test.remote(h, "Pour", false)
	T.Ctx.sys.Trips.returnStack(p, "test")
	T.run(1)
	T.pickUp(h)
	local f = 0
	while f < 6 do
		local j = T.jump(h, f, -1)
		expect(j.ok, "chain " .. tostring(j.reason))
		f = j.to
		T.run(Config.Jump.Cooldown + 0.1)
	end
	local ok2, why2 = T.enterDeck(h, 6, -1)
	expect(ok2, "chained jumps enter deck 6: " .. tostring(why2))
	noErrors()
end)

test("QA-21: game credits keep the balance finite and capped", function()
	T.start()
	local h = vet("Rich")
	T.grant(h, 1e308)
	T.grant(h, 1e308)
	T.grant(h, math.huge)
	T.grant(h, 0 / 0)
	local b = Kit.Currency.balance(h)
	expect(b == b and b < math.huge and b <= Config.Pay.BalanceCap, "balance " .. tostring(b))
	noErrors()
end)

test("abilities: server refusal reasons active / fever / charged / pending", function()
	T.start()
	local a = vet("A", 9, 5)
	local b = vet("B", 9, 5)
	local c = vet("C", 9, 5)
	local d = vet("D", 9, 5)
	local function reason(h: any): string?
		local ev = T.outbox(h, "Ability")
		return if #ev > 0 then ev[#ev].reason else nil
	end
	expect(T.useAbility(a, "ability_ringslow"), "slow")
	T.useAbility(b, "ability_ringslow")
	expect(reason(b) == "active", "active")
	T.Ctx.sys.Events.setHype(Config.Hype.PerPlayer * 4 - 1)
	T.runTrip(c, 1)
	T.useAbility(c, "ability_hypespark")
	expect(reason(c) == "fever", "fever " .. tostring(reason(c)))
	T.P(d).lucky = 2
	T.useAbility(d, "ability_luckycup")
	expect(reason(d) == "charged", "charged")
	local e = vet("E", 9, 5)
	T.P(e).burst = true
	T.useAbility(e, "ability_ballburst")
	expect(reason(e) == "pending", "pending")
	noErrors()
end)
