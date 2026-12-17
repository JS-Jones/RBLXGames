--!strict
-- 24_ge_rev9 (gameplay-engineer): rev 9 fix round (QA round 4). Invite anti-alt rule (QA-33: 10 min + 10 drops, reward
-- min(max(25K, 10 x avg), 1M)), the gap-filler milestones (QA-25: stats every 3, Best Drop x10 track), the jackpot SUM
-- roll (QA-26), the home ring (QA-22: x3, +2 studs catch) and Rooftop Rush's Bumpers (QA-28).
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local Config = require(RS.Shared.Config)
local Formula = require(RS.Shared.Formula)
local Layout = require(RS.Shared.Layout)
local Game = require(SSS.Server.Game)
local Balls = require(SSS.Server.Game.Balls)
local T = Game.Test
local Kit = T.Ctx.Kit

local function noErrors()
	expect(#T.Ctx.errors == 0, "server errors: " .. table.concat(T.Ctx.errors, " | "))
end

local function vet(name: string, floors: number, strength: number, id: number?): any
	local h = T.addFake(name, id)
	T.setTutorial(h, Config.Tutorial.Done)
	T.setLevel(h, "speed", 40)
	T.setLevel(h, "strength", strength)
	T.setFloors(h, floors)
	return h
end

test("invites rev 9: 10 min AND 10 drops; reward min(max(25K, 10 x avg), 1M)", function()
	T.start()
	local I = Config.Invite
	expect(I.Stay == 600 and I.MinDrops == 10 and I.AvgMult == 10 and I.RewardCap == 1e6 and I.DailyCap == 10, "numbers")
	local rich = vet("Rich9", 1, 1, -9101)
	T.data(rich).last10 = { 1e6, 1e6, 1e6 }
	local b0 = Kit.Currency.balance(rich)
	local alt = T.addFake("Alt9", -9102)
	expect(T.invite(rich, alt, { secs = I.Stay + 5, drops = 0 }), "registered")
	expect(Kit.Currency.balance(alt) == 0 and Kit.Currency.balance(rich) == b0, "no drops: nothing paid after 10 min")
	T.data(alt).stats.drops += I.MinDrops - 1
	T.run(2, 1)
	expect(Kit.Currency.balance(rich) == b0, "9 drops: still nothing")
	T.data(alt).stats.drops += 1
	T.run(2, 1)
	local got = Kit.Currency.balance(rich) - b0
	expect(Kit.Currency.balance(alt) == I.Gift, "gift")
	expect(got == I.RewardCap, ("a 1M-average inviter gets the 1M cap, got %d"):format(got))
	-- a small inviter: the 25K floor
	local small = vet("Small9", 1, 1, -9103)
	local s0 = Kit.Currency.balance(small)
	local n2 = T.addFake("New9", -9104)
	T.invite(small, n2, { secs = I.Stay + 1 })
	expect(Kit.Currency.balance(small) - s0 == I.Base, "25K floor")
	noErrors()
end)

test("milestones rev 9: Strength / Speed every 3 levels, Best Drop x10 track, denser drops", function()
	T.start()
	local G = Config.Goals
	expect(G.Strength.Every == 3 and G.Speed.Every == 3, "every 3")
	expect(G.Drops.Steps[2] == 25 and #G.Drops.Steps == #G.Drops.Mults and #G.Rings.Steps == #G.Rings.Mults, "steps")
	expect(G.Bestdrop.Steps[1] == 1e3 and G.Bestdrop.Steps[2] == 1e4 and G.Bestdrop.Mults[1] == 5 * Config.RewardCut, "best drop steps")
	local h = vet("Goals9", 1, 3)
	local function rowOf(track: string): any
		for _, r in Game.state(h).goals.milestones do
			if r.track == track then
				return r
			end
		end
		return nil
	end
	local s = rowOf("strength")
	expect(s and s.step == 3 and s.claimable, "strength 3 claimable")
	expect(T.claim(h, "strength").ok and rowOf("strength").step == 6, "next strength step 6")
	local b = rowOf("bestdrop")
	expect(b and b.step == 1e3 and not b.claimable, "best drop 1K not yet")
	Kit.Store.get(h).best = 15e3
	local avg = T.Ctx.sys.Milestones.avg(h)
	local c1 = T.claim(h, "bestdrop")
	expect(c1.ok and c1.reward == math.floor(G.Bestdrop.Mults[1] * avg), "1K claimed at Mults[1] x avg")
	expect(T.claim(h, "bestdrop").ok, "10K claimed")
	local c3 = T.claim(h, "bestdrop")
	expect(not c3.ok and c3.reason == "notyet" and rowOf("bestdrop").step == 1e5, "100K not yet")
	noErrors()
end)

test("jackpot rev 9: one roll per drop against the running SUM of rings (home ring counts 3)", function()
	local d = { won = false, u = 0.029, pMult = 1 }
	expect(not Balls.rollWins(d, 5), "S 5: p 0.025")
	expect(Balls.rollWins(d, 6), "S 6: p 0.030")
	d.u = 0.0599
	expect(Balls.rollWins(d, 100), "capped at 0.06")
	d.u = 0.061
	expect(not Balls.rollWins(d, 100), "above the cap")
	d.pMult = 2
	expect(Balls.rollWins(d, 100), "boosted cap 0.12")
	d.won = true
	expect(not Balls.rollWins(d, 100), "once per drop")
	expect(Formula.ringCount(1, true) == Config.HomeRing.Count, "home ring = 3 in S")
end)

test("Rooftop Rush (QA-28): Bumpers take every free slot of the short shaft", function()
	local n, slots = 0, 0
	for _, p in Layout.Pegs :: { any } do
		if p.shaft == 3 then
			slots += 1
			if p.el == "Bumper" then
				n += 1
			end
		end
	end
	print(("rooftop: %d slots, %d bumpers"):format(slots, n))
	expect(n >= 4, "at least 4 Bumpers, got " .. n)
end)

test("Supersize UNLIMITED: cost x5 in doubles, cost/bonus never decreases, MAX past BalanceCap; tier 6+ works; public Supersize attribute", function()
	-- every reachable tier: cost x5, cost / bonus never decreases, nothing inf / NaN; then MAX for good
	local prevC, prevR, S = 0, 0, 0
	while not Formula.supersizeMaxed(S) do
		local c, b = Formula.supersizeCost(S), Formula.bonus(S + 1)
		expect(c == c and c < math.huge and b == b and b < math.huge, "finite at S " .. S)
		expect(c > prevC and c / b >= prevR, ("cost / bonus decreased at S %d"):format(S))
		prevC, prevR = c, c / b
		S += 1
	end
	print(("supersize: %d reachable tiers, last cost %.3g"):format(S, prevC))
	expect(S > 400 and prevC <= Config.Pay.BalanceCap, "hundreds of tiers before MAX")
	expect(Formula.supersizeMaxed(S + 1) and Formula.supersizeMaxed(1e9), "MAX stays MAX")
	expect(Formula.supersizeCost(0) == Config.Supersize.Base and Formula.supersizeCost(1) == 5 * Config.Supersize.Base and Formula.supersizeCost(20) > 2 ^ 53, "x5 past 2^53 (tier 20: Base is 200K since 2026-12-14)")
	expect(Formula.supersizeCost(0 / 0) == Config.Supersize.Base, "NaN tier safe")
	expect(Formula.bonus(10) == 6 and Formula.bonus(100) > Formula.bonus(99), "bonus keeps growing")
	T.start()
	local h = vet("Prestige9", 10, 1)
	T.data(h).supersize = Config.Supersize.MaxTier + 2
	T.grant(h, Formula.supersizeCost(T.data(h).supersize))
	local r = T.supersize(h, true)
	expect(r.ok and r.level == Config.Supersize.MaxTier + 3, "past MaxTier: " .. tostring(r.reason))
	expect(Kit.Handles.getAttr(h, "Supersize") == r.level, "Supersize attribute = tier")
	expect(Kit.Handles.getAttr(h, "BallTier") == Config.Supersize.MaxTier, "BallTier colour capped")
	expect(Kit.Handles.getAttr(h, "OwnedFloor") == 10, "OwnedFloor")
	T.data(h).supersize = S
	local m = T.supersize(h, true)
	expect(not m.ok and m.reason == "max" and m.max and Game.state(h).supersizeMax == true and Game.state(h).supersizeCost == 0, "MAX tier")
	noErrors()
end)

test("firstPickup: false for a fresh save, true after the first pickup (saved), true for old saves with drops", function()
	T.start()
	local h = T.addFake("Arrow", -9301)
	expect(Game.state(h).firstPickup == false, "fresh: false")
	T.pickUp(h)
	expect(Game.state(h).firstPickup == true and T.data(h).firstPickup == true, "after the pickup")
	local old = T.addFake("OldSave", -9302)
	T.data(old).stats.drops = 3
	expect(Game.state(old).firstPickup == true, "an old save that has dropped")
	noErrors()
end)
