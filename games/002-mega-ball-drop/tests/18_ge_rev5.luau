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
		T.setFloors(h, Formula.legacyTopFloor(speed)) -- rev 8: floors are bought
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

test("rev 9 numbers: floor costs, Supersize base, jackpot Per/Cap, home ring", function()
	expect(Config.Floors[2].Cost == 3e3 and Config.Floors[5].Cost == 15e6 and Config.Floors[10].Cost == 100e12, "floor costs")
	expect(Config.LegacyFloorSpeed[4] == 12 and Config.LegacyFloorSpeed[6] == 25, "legacy speeds (migration)")
	expect(Config.Supersize.Base == 1e6 and Formula.supersizeCost(0) == 1e6, "supersize base (patch 5, owner: 1M)")
	expect(Config.Jackpot.Per == 0.005 and Config.Jackpot.Cap == 0.06 and Config.Jackpot.CapBoosted == 0.12, "jackpot")
	expect(math.abs(Formula.jackpotP(6) - 0.03) < 1e-12 and Formula.jackpotP(20) == 0.06 and Formula.jackpotP(20, 2) == 0.12, "jackpotP")
	expect(Formula.ringCount(0, false) == 0 and Formula.ringCount(2, false) == 2 and Formula.ringCount(2, true) == 4, "ringCount (home = 3)")
	expect(Config.HomeRing.Mult == 4 and Config.HomeRing.Catch == 2.5, "home ring x4, +2.5 studs (solid-peg retune)")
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

test("milestones rev 9: claimed on the GOALS board (levels every 3, counts), once per step, x avg (min 1K), boosted", function()
	T.start()
	local h = vet("Mile", 1, 1)
	local d = T.data(h)
	d.last10 = { 1000, 2000, 3000 }
	local P = T.P(h)
	local Training = require(SSS.Server.Game.Training)
	local bal = Kit.Currency.balance(h)
	T.setLevel(h, "strength", 2)
	Training.addXp(P, "strength", Formula.xpNeed(2))
	local ups = T.outbox(h, "LevelUp")
	expect(ups[#ups].level == 3 and ups[#ups].milestoneReady, "LevelUp says a milestone is ready")
	expect(Kit.Currency.balance(h) == bal, "not auto-paid")
	expect(Game.state(h).goals.claimable >= 1, "badge")
	local r = T.claim(h, "strength")
	local want = math.floor(Config.Goals.Strength.Mult * 2000) -- patch 4: Mult 3 x 0.25
	expect(r.ok and r.reward == want and Kit.Currency.balance(h) == bal + want, "claim Mult x avg: " .. tostring(r.reward))
	expect(T.claim(h, "strength").reason == "notyet", "once per step")
	expect(T.claim(h, "floors").reason == "info", "info row")
	d.last10 = {}
	d.stats.drops = 12
	local r2 = T.claim(h, "drops")
	expect(r2.ok and r2.reward == math.floor(Config.Goals.Drops.Mults[1] * Config.Goals.AvgMin), "drops 10: Mults[1] x 1K (avg min)")
	expect(T.claim(h, "drops").reason == "notyet", "next step 25")
	local rows = Game.state(h).goals.milestones
	local dr = nil
	for _, row in rows do
		if row.track == "drops" then
			dr = row
		end
	end
	expect(#rows == #Config.Goals.Order and dr and dr.step == 25, "rows")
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
		expect(pre.ok and pre.cost == Config.Supersize.Base, "preview")
	end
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
