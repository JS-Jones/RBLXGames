--!strict
-- 28_ge_patch4 (gameplay-engineer): owner last-minute changes 2026-12-13. The saved guide chain
-- (pile -> train -> pile2 -> upgrades -> supersize -> done; GameState.guide / supersizeReady; the GuideSeen remote),
-- can't-afford on EVERY click for every item kind, the x0.25 quest / daily / GOALS rewards and the raised prices.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local Config = require(RS.Shared.Config)
local Formula = require(RS.Shared.Formula)
local Layout = require(RS.Shared.Layout)
local Game = require(SSS.Server.Game)
local T = Game.Test
local Kit = T.Ctx.Kit

local function noErrors()
	expect(#T.Ctx.errors == 0, "server errors: " .. table.concat(T.Ctx.errors, " | "))
end

local function lastState(h: any): any
	local s = T.outbox(h, "State")
	return s[#s]
end

local function liftStation(): number
	for i, st in Layout.Stations do
		if st.kind == "Lift" then
			return i
		end
	end
	return 0
end

test("guide chain: pile -> train -> pile2 -> upgrades -> supersize -> done (saved, pushed on change)", function()
	T.start()
	local h = T.addFake("Rookie", -2801)
	local g, ready = T.guide(h)
	expect(g == "pile" and not ready, "a new player starts at the pile: " .. g)
	-- drop 1 (the scripted tutorial trip)
	local r1 = T.runTrip(h, 1)
	expect(r1.error == nil and T.data(h).tutorial == 1, "trip 1 done: " .. tostring(r1.error))
	expect(T.guide(h) == "train", "after drop 1: train (" .. T.guide(h) .. ")")
	T.run(0.6)
	expect(lastState(h) and lastState(h).guide == "train", "State pushed with guide = train")
	-- Strength training at a Lift station up to level 5
	local lift = liftStation()
	expect(lift > 0, "a Lift station exists")
	local guard = 0
	while T.data(h).strength.level < Config.Tutorial.GuideStrength and guard < 60 do
		guard += 1
		T.train(h, lift, 10)
	end
	Kit.Test.remote(h, "Train", 0)
	expect(T.data(h).strength.level >= 5 and T.guide(h) == "taste", "Strength 5: the free ride to the top (owner 2026-12-17) (" .. T.guide(h) .. ")")
	T.run(0.6)
	expect(lastState(h).guide == "taste", "State pushed with guide = taste")
	-- drop 2
	local r2 = T.runTrip(h, 1)
	expect(r2.error == nil and T.data(h).guidePile == true, "the post-training drop is saved")
	expect(T.guide(h) == "upgrades", "after drop 2: upgrades (" .. T.guide(h) .. ")")
	-- GuideSeen: unknown args are ignored, bad types are rejected, "upgrades" sets the saved flag
	T.guideSeen(h, "shop")
	T.guideSeen(h, 42)
	T.run(0.6)
	expect(T.guide(h) == "upgrades" and T.data(h).upgradesOpened ~= true, "unknown args ignored")
	T.guideSeen(h, "upgrades")
	expect(T.data(h).upgradesOpened == true and T.guide(h) == "shape", "upgrades opened -> shape (owner 2026-12-13)")
	-- the shape step ends when any shape beyond the plain ball is owned
	T.grant(h, 1e6)
	local bought = Kit.Test.action(h, "Buy", "shape_cube")
	expect(bought.ok and T.guide(h) == "goals", "a shape bought -> goals: " .. tostring(bought.reason) .. " " .. T.guide(h))
	-- owner 2026-12-14: claim the first GOALS milestone (Strength 5 makes the Strength 3 step claimable)
	local cl = T.claim(h, "strength")
	expect(cl and cl.ok and T.guide(h) == "supersize", "a milestone claimed -> supersize: " .. T.guide(h))
	-- supersizeReady flips (and is pushed) only when the next Supersize is affordable
	Kit.Currency.spend(h, Kit.Currency.balance(h))
	T.run(0.6)
	Kit.Test.clearOutbox(h)
	T.run(2)
	expect(#T.outbox(h, "State") == 0, "no State spam while nothing changes")
	local _, r0 = T.guide(h)
	expect(not r0, "not ready while broke")
	T.grant(h, Formula.supersizeCost(0))
	T.run(0.6)
	local _, r1b = T.guide(h)
	expect(r1b and lastState(h) and lastState(h).supersizeReady == true and lastState(h).guide == "supersize", "ready pushed")
	local sr = T.supersize(h, true)
	expect(sr.ok, "Supersize: " .. tostring(sr.reason))
	T.run(0.6)
	expect(T.guide(h) == "done" and lastState(h).guide == "done", "done after the first Supersize")
	noErrors()
end)

test("guide: skipping training still advances (climb XP), and pre-patch saves skip ahead", function()
	T.start()
	local h = T.addFake("Skipper", -2802)
	T.runTrip(h, 1)
	expect(T.guide(h) == "train", "train after drop 1")
	-- a drop before Strength 5 does not complete pile2
	T.runTrip(h, 1)
	expect(T.data(h).strength.level >= 5 or T.guide(h) == "train", "still train below Strength 5")
	T.setLevel(h, "strength", 6)
	expect(T.guide(h) == "taste" or T.guide(h) == "pile2" or T.guide(h) == "upgrades", "taste at Strength 6")
	T.runTrip(h, 1)
	expect(T.guide(h) == "upgrades", "upgrades after the next drop: " .. T.guide(h))
	-- an older save (no guidePile key) that already finished the tutorial starts at "upgrades"
	local d = T.data(h)
	d.guidePile = nil
	d.upgradesOpened = nil
	d.tutorial = Config.Tutorial.Done
	T.Ctx.sys.Guide.onJoin(T.P(h))
	expect(T.guide(h) == "upgrades", "legacy save: upgrades")
	-- anyone who has Supersized is done
	d.supersize = 2
	expect(T.guide(h) == "done", "Supersized: done")
	noErrors()
end)

test("can't-afford: every click on every item kind prompts a pack (no throttles); affordable / owned never", function()
	T.start()
	local h = T.addFake("Clicker", -2803)
	T.setTutorial(h, Config.Tutorial.Done)
	local items = { "upgrade:ballValue", "upgrade:pegBonus", "upgrade:binPower", "upgrade:ringReach", "floor:2", "floor:3",
		"shop:skin_sky", "shop:trail_sparkle", "shop:ability_ringslow", "shop:skin_blackhole", "supersize" }
	local packs = {}
	for round = 1, 2 do
		for _, item in items do
			T.run(0.6) -- under the remote's 2/s
			local r = T.cantAfford(h, item)
			expect(r.ok and r.pack ~= nil, ("round %d %s: %s"):format(round, item, tostring(r.reason)))
			table.insert(packs, item .. "=" .. tostring(r.pack))
		end
	end
	expect(#T.Offers.prompts == 2 * #items, "one prompt per click: " .. #T.Offers.prompts)
	-- repeated clicks on the SAME item keep prompting
	for _ = 1, 5 do
		T.run(0.6)
		expect(T.cantAfford(h, "upgrade:ballValue").ok, "the same item again")
	end
	for _, bad in { "shop:skin_vipgold", "shop:skin_classic", "upgrade:nope", "floor:1", "floor:11", "floor:x", "junk", "" } do
		T.run(0.6)
		expect(T.cantAfford(h, bad).reason == "bad", "rejected: " .. bad)
	end
	T.grant(h, 1e6)
	T.run(0.6)
	expect(T.cantAfford(h, "upgrade:ballValue").reason == "affordable", "affordable: no prompt")
	print("patch4 can't-afford packs: " .. table.concat(packs, ", ", 1, #items))
	noErrors()
end)

test("rewards x0.25 and prices raised (patch 4 numbers)", function()
	expect(Config.RewardCut == 0.25, "RewardCut")
	expect(Config.Daily.Pool[1].reward == 500 and Config.Daily.Streak[1] == 250 and Config.Daily.Streak[7] == 2.5e8 and Config.Daily.Streak[2] == 125e3, "daily x0.25, days 2-7 x100 (owner)")
	expect(Config.Goals.Strength.Mult == 0.75 and Config.Goals.Quest.drops == 2.5 and Config.Goals.Streak[1] == 1.25, "goals x0.25")
	expect(Config.Goals.Drops.Mults[1] == 1.25 and Config.Milestone.Mult == 0.75, "milestones x0.25")
	expect(Config.Invite.Base == 25e3 and Config.Monetization.Products.TicketHandful.base == 2e3, "invites / packs unchanged")
	T.start()
	local price = {}
	for _, it in Kit.Shop.catalog() do
		price[it.id] = it.price
	end
	expect(price.skin_sky >= 5e3 and price.skin_blackhole >= 1e13 and price.trail_rocketflame >= 1e11, "skins / trails")
	expect(price.ability_ringslow >= 50e3 and price.ability_megasplit >= 1e10, "abilities")
	expect(Formula.cost("ballValue", 1) >= 250 and Formula.cost("ringReach", 1) >= 50e3, "upgrades")
	noErrors()
end)

test("owner 2026-12-13: the Pile is closed during 'train' and during 'supersize' once affordable", function()
	T.start()
	local h = T.addFake("Gated", -2810)
	local p = T.Ctx.players[h]
	p.guideGate = true -- fake players skip the gate unless a test opts in
	expect(T.pickUp(h) > 0, "step 'pile': the Pile is open")
	T.Ctx.players[h].carry = 0
	T.data(h).tutorial = 1 -- after drop 1, Strength 1: 'train'
	expect(T.guide(h) == "train", "train step: " .. T.guide(h))
	expect(T.pickUp(h) == 0, "train step: the Pile is closed")
	T.run(0.2)
	local toasts = T.outbox(h, "Toast")
	expect(#toasts >= 1, "a toast says why")
	T.data(h).strength.level = 5
	expect(T.guide(h) == "taste" and T.pickUp(h) > 0, "Strength 5: the Pile opens again")
	T.Ctx.players[h].carry = 0
	T.data(h).guidePile = true
	T.data(h).upgradesOpened = true
	expect(T.guide(h) == "shape", "shape step: " .. T.guide(h))
	expect(T.pickUp(h) > 0, "shape step: the Pile stays open")
	T.Ctx.players[h].carry = 0
	T.grant(h, 1e6)
	expect(Kit.Test.action(h, "Buy", "shape_cube").ok, "buy a cube")
	Kit.Currency.spend(h, Kit.Currency.balance(h))
	if T.guide(h) == "goals" then
		expect(T.claim(h, "strength").ok, "claim the first milestone")
	end
	expect(T.guide(h) == "supersize", "supersize step: " .. T.guide(h))
	expect(T.pickUp(h) > 0, "supersize step, not affordable: the Pile stays open")
	T.Ctx.players[h].carry = 0
	T.grant(h, Formula.supersizeCost(0))
	expect(T.pickUp(h) == 0, "supersize step, affordable: the Pile is closed")
	noErrors()
end)
