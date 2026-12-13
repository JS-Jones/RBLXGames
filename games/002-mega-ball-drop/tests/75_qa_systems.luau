--!strict
-- 75_qa_systems (qa-playtester, round 4, rev 8): upgrades and abilities, the server-wide Ring Slow, ring speeds,
-- the AFK stations (Run / Lift; Jacks refused), the slide and SKIP, the send-down timing, events, Supersize resets /
-- keeps (floors kept), Daily (scaled streak), the GOALS milestones (claim once), the Supersize entry point.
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

local function vet(name: string, speed: number?, strength: number?, id: number?, floors: number?): any
	local h = T.addFake(name, id)
	T.setTutorial(h, Config.Tutorial.Done)
	T.setFloors(h, floors or 10)
	if speed then
		T.setLevel(h, "speed", speed)
	end
	if strength then
		T.setLevel(h, "strength", strength)
	end
	return h
end

test("qa3 upgrades: buy one, BUY MAX, reject when short, costs rise, levels persist", function()
	T.start()
	local h = vet("Upg", 1, 1, -7101)
	for _, id in Config.Upgrades.Order do
		local r = T.upgrade(h, id)
		expect(not r.ok and r.reason == "funds", id .. " bought with 0 Tickets")
	end
	local c1 = Formula.cost("ballValue", 1) :: number
	T.grant(h, c1)
	local r1 = T.upgrade(h, "ballValue")
	expect(r1.ok and r1.level == 2 and Kit.Currency.balance(h) == 0, "Ball Value 2 for its price " .. c1)
	expect(Game.state(h).costs.ballValue == Formula.cost("ballValue", 2), "next cost")
	local _, three = Formula.buyMax("ballValue", 2, math.huge, 3)
	T.grant(h, three + 399)
	local r2 = T.upgrade(h, "ballValue", 1000)
	expect(r2.ok and r2.bought == 3 and r2.level == 5 and Kit.Currency.balance(h) == 399, "BUY MAX 3 levels, 399 left")
	local pv = Game.state(h).maxBuy.pegBonus
	expect(pv.levels == 0 or pv.cost == Formula.cost("pegBonus", 1), "BUY MAX preview for Peg Bonus")
	T.leave(h)
	local h2 = T.addFake("Upg", -7101)
	expect(T.data(h2).upgrades.ballValue == 5 and Kit.Currency.balance(h2) == 399, "persisted")
	noErrors()
end)

test("qa3 abilities: KitAction Buy charges the price, rejects when short, persists, equip + use, cooldown", function()
	T.start()
	local h = vet("Shopper", 9, 10, -7102)
	local rShort = Kit.Test.action(h, "Buy", "ability_ringslow")
	expect(not rShort.ok and rShort.reason == "funds", "bought with 0: " .. tostring(rShort.reason))
	local price = (Kit.Shop.item("ability_ringslow") :: any).price
	T.grant(h, price)
	local rBuy = Kit.Test.action(h, "Buy", "ability_ringslow")
	expect(rBuy.ok and Kit.Currency.balance(h) == 0, "Ring Slow costs its price " .. price)
	expect(not Kit.Test.action(h, "Buy", "ability_ringslow").ok, "can't buy twice")
	expect(Kit.Test.action(h, "Equip", "ability_ringslow").ok, "equip")
	local use1 = Kit.Test.action(h, "UseAbility")
	expect(use1.ok, "use " .. tostring(use1.reason))
	T.run(Config.Warp.Lead + Config.Warp.Duration + 1)
	local use2 = Kit.Test.action(h, "UseAbility")
	expect(not use2.ok and use2.reason == "cooldown", "cooldown 120 s: " .. tostring(use2.reason))
	local prices = {}
	for _, id in { "ability_hypespark", "ability_luckycup", "ability_ballburst", "ability_megasplit" } do
		local item = Kit.Shop.item(id)
		table.insert(prices, id .. "=" .. tostring(item and item.price))
		local short = Kit.Test.action(h, "Buy", id)
		expect(not short.ok, id .. " bought while short")
	end
	print("qa3 ability prices: " .. table.concat(prices, ", "))
	T.leave(h)
	local h2 = T.addFake("Shopper", -7102)
	expect(Kit.Shop.owns(h2, "ability_ringslow"), "ownership persists")
	local after = Kit.Test.action(h2, "UseAbility")
	print("qa3 ability cooldown after rejoin: " .. tostring(after.ok) .. " " .. tostring(after.reason))
	noErrors()
end)

test("qa3 ring slow: server-wide (rings + cup at 40% for everyone, 20 s), broadcast, in-flight balls re-scored", function()
	T.start()
	local a = vet("Slow", 9, 20)
	local b = vet("Bystander", 9, 20)
	Kit.Test.clearOutbox(b)
	T.pickUp(b)
	T.climb(b, Config.Floors[3].Y + 1)
	T.enterDeck(b, 3, -1)
	Kit.Test.remote(b, "Pour", true)
	T.run(0.5)
	local ok = T.useAbility(a, "ability_ringslow")
	expect(ok, "used")
	local fxA, fxB = T.fx(a, "RingSlow"), T.fx(b, "RingSlow")
	expect(#fxA == 1 and #fxB == 1 and fxB[1].name == "Slow", "broadcast to every player with the user's name")
	local attrs = M.attrs
	expect(workspace:GetAttribute("SlowFrom") == attrs.SlowFrom and workspace:GetAttribute("SlowFactor") == Config.Warp.Factor,
		"replicated on workspace")
	local t1 = attrs.SlowFrom + 2
	local dTau = Motion.tau(attrs, t1 + 1) - Motion.tau(attrs, t1)
	local dTauAfter = Motion.tau(attrs, attrs.SlowUntil + 2) - Motion.tau(attrs, attrs.SlowUntil + 1)
	expect(math.abs(dTau - Config.Warp.Factor) < 1e-6 and math.abs(dTauAfter - 1) < 1e-6, ("tau rate %.2f then %.2f"):format(dTau, dTauAfter))
	expect(math.abs((attrs.SlowUntil - attrs.SlowFrom) - Config.Warp.Duration) < 1e-6, "20 s")
	local rx = Motion.ringX(3, Motion.tau(attrs, t1 + 1)) - Motion.ringX(3, Motion.tau(attrs, t1))
	print(("qa3 ring slow: tau rate %.2f in the window, %.2f after; ring 3 moves %.2f studs/s (base %.2f); a second slow while active: %s")
		:format(dTau, dTauAfter, math.abs(rx), Config.Rings.List[3].Speed, tostring(T.useAbility(b, "ability_ringslow"))))
	expect(#T.outbox(b, "Ability") >= 1, "the refused user is told")
	T.run(30)
	expect(#T.outbox(b, "Slam") == 1, "the bystander's drop slams normally")
	noErrors()
end)

test("qa4 rings: ten DISTINCT speeds (owner), each ring really moves at its speed, never leaves -45..45", function()
	local speeds, seen = {}, {}
	for k = 1, 10 do
		local s = Config.Rings.List[k].Speed
		expect(not seen[s], "two rings share speed " .. s)
		seen[s] = true
		-- measure ringX over 0.5 s away from the ends
		local best = 0
		for tau = 0, 60, 0.5 do
			local x0, x1 = Motion.ringX(k, tau), Motion.ringX(k, tau + 0.25)
			best = math.max(best, math.abs(x1 - x0) / 0.25)
			expect(x0 >= -45 - 1e-6 and x0 <= 45 + 1e-6, "ring " .. k .. " out of range " .. x0)
		end
		expect(math.abs(best - s) < 0.05, ("ring %d moves %.2f, config %.2f"):format(k, best, s))
		table.insert(speeds, ("%s %.1f"):format(Config.Rings.List[k].Name, best))
	end
	print("qa4 ring speeds (studs/s): " .. table.concat(speeds, ", "))
end)

test("qa4 send-down: after the pour you go down at the slam or 8 s after the last ball, whichever first; rail moves until then", function()
	T.start()
	local lines = {}
	for _, f in { 1, 5, 10 } do
		local h = vet("Down" .. f, 40, 20)
		T.pickUp(h)
		T.climb(h, Config.Floors[f].Y + 1)
		expect(T.enterDeck(h, f, -1), "deck " .. f)
		local p = T.P(h)
		Kit.Test.remote(h, "Pour", true)
		local t0 = T.Ctx.now()
		local lastRel, slamAt, downAt = nil, nil, nil
		local xs = {}
		while T.Ctx.now() - t0 < 30 and not downAt do
			T.step(0.1)
			if p.carry <= 0 and not lastRel then
				lastRel = p.lastRelease
			end
			if p.deck > 0 then
				table.insert(xs, T.Ctx.sys.Trips.railX(p))
			end
			if not slamAt and #T.outbox(h, "Slam") > 0 then
				slamAt = T.Ctx.now()
			end
			if p.deck == 0 then
				downAt = T.Ctx.now()
			end
		end
		expect(downAt ~= nil and lastRel ~= nil, "never sent down from " .. f)
		local wait = (downAt :: number) - (lastRel :: number)
		table.insert(lines, ("F%d: pour %.1f s, down %.1f s after the last ball (slam %s)"):format(f, (lastRel :: number) - t0, wait,
			if slamAt then ("%.1f s"):format(slamAt - (lastRel :: number)) else "later"))
		expect(wait <= Config.Trip.HomeMax + 0.25, ("F%d waited %.1f s after the pour"):format(f, wait))
		-- the server rail x never stood still while on the deck
		local still = 0
		for i = 2, #xs do
			if math.abs(xs[i] - xs[i - 1]) < 0.5 then
				still += 1
			end
		end
		expect(still <= 2, ("F%d: rail x stood still %d times (it never stops)"):format(f, still))
		T.run(30)
		T.leave(h)
	end
	print("qa4 send-down: " .. table.concat(lines, " | "))
	noErrors()
end)

test("qa4 stations: Run / Lift XP/s from the top OWNED floor, Jacks refused, Train(0), real-player move check", function()
	T.start()
	local h = vet("Afk", 9, 1, nil, 3)
	local d = T.data(h)
	local per = Formula.afkXp(Config.Floors[3].Y, 0)
	local lines = {}
	for _, kind in { "Run", "Lift" } do
		local id = 0
		for _, s in Layout.Stations do
			if s.kind == kind and id == 0 then
				id = s.id
			end
		end
		local stat = if kind == "Run" then "speed" else "strength"
		local lvl0 = d[stat].level
		local r = T.train(h, id, 30)
		expect(not r.stopped, kind .. " stopped")
		expect(math.abs(r.xp - 30 * per) <= per + 1e-6, ("%s XP %.1f vs %.1f"):format(kind, r.xp, 30 * per))
		table.insert(lines, ("%s +%.0f XP (L%d -> L%d)"):format(kind, r.xp, lvl0, d[stat].level))
		expect(Kit.Handles.getAttr(h, "Station") == kind, "Station attribute")
		Kit.Test.remote(h, "Train", 0)
		expect(T.P(h).station == 0 and Kit.Handles.getAttr(h, "Station") == "", "Train(0) stops")
	end
	local jacks = 0
	for _, s in Layout.Stations do
		if s.kind == "Jacks" then
			jacks = s.id
		end
	end
	if jacks > 0 then
		Kit.Test.remote(h, "Train", jacks)
		expect(T.P(h).station == 0, "a leftover Jacks station started training")
	end
	print(("qa4 stations (top floor Rooftop Rush, %.2f XP/s): %s; afk seconds %d"):format(per, table.concat(lines, ", "), T.P(h).afkSeconds or 0))
	-- the server's 1 Hz move check (real players): a stand-in character 5 studs off the Stand
	local p = T.P(h)
	local st2 = 0
	for _, s in Layout.Stations do
		if s.kind == "Lift" and st2 == 0 then
			st2 = s.id
		end
	end
	T.run(1)
	Kit.Test.remote(h, "Train", st2)
	expect(T.P(h).station == st2, "training on " .. st2)
	local m = Instance.new("Model")
	local hrp = Instance.new("Part")
	hrp.Name = "HumanoidRootPart"
	hrp.Anchored = true
	hrp.Position = Layout.Stations[st2].pos + Vector3.new(5, 3, 0)
	hrp.Parent = m
	m.Parent = workspace
	p.char = m
	h.fake = false
	local okStep = pcall(T.run, 1.2)
	h.fake = true
	p.char = nil
	m:Destroy()
	print("qa3 stations: walking 5 studs away stops training (1 Hz check): " .. tostring(p.station == 0) .. " (step ok " .. tostring(okStep) .. ")")
	expect(p.station == 0, "moving away did not stop training")
	noErrors()
end)

test("qa4 slide: ride from every deck ends by the Pile; SKIP mid-ride = Home; SKIP when not riding does nothing", function()
	T.start()
	local h = vet("Rider", 65, 3)
	local times = {}
	for f = 1, 10 do
		local t = Motion.slideTime(f)
		local pts = Layout.slide(f)
		expect(t ~= nil and pts ~= nil, "no slide for floor " .. f)
		local exit = (pts :: any)[#(pts :: any)]
		expect((exit - Layout.Pile.Center).Magnitude <= 14, ("floor %d exit %.1f from the Pile"):format(f, (exit - Layout.Pile.Center).Magnitude))
		expect(((pts :: any)[1] - Layout.railPos(f, 50)).Magnitude < 60, "floor " .. f .. " entry near its deck")
		table.insert(times, ("F%d %.1fs"):format(f, t :: number))
	end
	print("qa3 slide times: " .. table.concat(times, ", "))
	-- a full ride from floor 5
	local r = T.runTrip(h, 5, { ride = true })
	expect(r.error == nil, "ride " .. tostring(r.error))
	local homes = T.outbox(h, "Home")
	expect(#homes == 1 and homes[1].slide == true, "Home { slide = true } at the bottom")
	expect((r.home.Position - Layout.Pile.Center).Magnitude <= 14, "landed by the Pile")
	local n = T.pickUp(h)
	expect(n > 0, "can pick up right after the slide")
	T.Ctx.sys.Trips.returnStack(T.P(h), "test")
	-- SKIP mid-ride from the top
	T.pickUp(h)
	T.climb(h, Config.Floors[10].Y + 1)
	T.enterDeck(h, 10, 1)
	Kit.Test.remote(h, "Pour", true)
	local t = 0
	while T.P(h).slideDeck == 0 and t < 30 do
		T.step(0.1)
		t += 0.1
	end
	expect(T.P(h).slideDeck == 10, "riding from the top")
	T.run(2)
	Kit.Test.remote(h, "SkipSlide")
	expect(T.P(h).slideDeck == 0 and (T.P(h).lastPivot.Position - Layout.Pile.Home).Magnitude < 0.01, "SKIP = Home")
	local before = T.P(h).lastPivot
	Kit.Test.remote(h, "SkipSlide")
	T.step(0.1)
	expect(T.P(h).lastPivot == before, "SKIP on the ground does nothing")
	noErrors()
end)

test("qa4 events: rotation Golden Hour -> Ball Rain -> Ring Rush (EventKind), each effect, next window published, no payout", function()
	T.start()
	local h = vet("Eventer", 9, 10)
	local Content = require(RS.Shared.Content) :: any
	local t0 = T.Ctx.now()
	local bal0 = Kit.Currency.balance(h)
	local lines, starts, kinds = {}, {}, {}
	for i = 1, 4 do
		-- the NEXT window is published ahead (the client's "RING RUSH IN 3:42")
		T.step(0.25)
		local nk, nf = workspace:GetAttribute("EventKind"), workspace:GetAttribute("EventFrom")
		expect(type(nk) == "string" and type(nf) == "number" and nf > T.Ctx.now(), ("round %d: next window not published (%s, %s)"):format(i, tostring(nk), tostring(nf)))
		expect(workspace:GetAttribute("EventActive") ~= true, "inactive between windows")
		expect(Content.Events[nk] and type(Content.Events[nk].Name) == "string", "Content.Events." .. tostring(nk))
		local t = 0
		while workspace:GetAttribute("KitPhase") ~= "Playing" and t < 400 do
			T.step(0.25)
			t += 0.25
		end
		local now = T.Ctx.now()
		local kind = workspace:GetAttribute("EventKind")
		table.insert(kinds, kind)
		table.insert(starts, now - t0)
		expect(kind == nk, ("round %d: published %s but ran %s"):format(i, tostring(nk), tostring(kind)))
		expect(workspace:GetAttribute("EventActive") == true and Motion.event(M.attrs, now) == kind, "active window")
		expect(workspace:GetAttribute("EventUntil") - now > Config.Golden.Round - 1, "until")
		local fx = T.fx(h, "EventStart")
		expect(#fx >= 1 and fx[#fx].kind == kind, "Fx EventStart")
		local r = Motion.ringRadius(M.attrs, now, 0) / Config.Rings.Radius
		local note = ("ring x%.2f"):format(r)
		if kind == "GoldenHour" then
			expect(math.abs(r - Config.Rings.GoldenScale) < 1e-9, "Golden x1.5")
			expect(workspace:GetAttribute("GoldenHour") == true, "legacy GoldenHour mirrored")
		elseif kind == "BallRain" then
			local n = T.pickUp(h)
			note ..= (", carry %d (base %d)"):format(n, Formula.balls(10))
			expect(n == Config.Events.RainBalls * Formula.balls(10), "Ball Rain x2 carry")
			T.Ctx.sys.Trips.returnStack(T.P(h), "test")
		elseif kind == "RingRush" then
			local rate = Motion.tau(M.attrs, now + 2) - Motion.tau(M.attrs, now + 1)
			note ..= (", tau rate %.2f"):format(rate)
			expect(math.abs(r - Config.Events.RushScale) < 1e-9 and math.abs(rate - Config.Events.RushSpeed) < 1e-6, "Rush x1.25, rate 0.5")
			expect(workspace:GetAttribute("GoldenHour") ~= true, "GoldenHour not mirrored for Rush")
		end
		table.insert(lines, kind .. " " .. note)
		while workspace:GetAttribute("KitPhase") == "Playing" do
			T.step(0.25)
		end
		local ends = T.fx(h, "EventEnd")
		expect(#ends >= 1 and ends[#ends].kind == kind and type(ends[#ends].count) == "number", "Fx EventEnd")
		expect(workspace:GetAttribute("EventActive") ~= true, "ended")
	end
	print(("qa4 events: %s | starts %s s | balance change %d"):format(table.concat(lines, " | "),
		table.concat((function()
			local o = {}
			for _, s in starts do
				table.insert(o, ("%.0f"):format(s))
			end
			return o
		end)(), ","), Kit.Currency.balance(h) - bal0))
	expect(kinds[1] == "GoldenHour" and kinds[2] == "BallRain" and kinds[3] == "RingRush" and kinds[4] == "GoldenHour", "order")
	expect(math.abs((starts[2] - starts[1]) - (Config.Golden.Lobby + Config.Golden.Round + Config.Golden.Results)) <= 1, "305 s cycle")
	expect(Kit.Currency.balance(h) == bal0, "an event paid Tickets")
	noErrors()
end)

test("qa4 supersize: refusals (funds, carrying, deck, station), resets exactly, keeps exactly, x1.5, state + panel data", function()
	T.start()
	local h = vet("Big", 30, 40, -7103, 6)
	local d = T.data(h)
	expect(T.supersize(h, true).reason == "funds", "funds")
	T.run(2)
	T.grant(h, Config.Supersize.Base + 777)
	T.upgrade(h, "ballValue", 10)
	T.upgrade(h, "ringReach", 2)
	expect(T.useAbility(h, "ability_luckycup"), "lucky cup owned + charged")
	T.runTrip(h, 5)
	local claim = Kit.Test.action(h, "ClaimDaily")
	T.run(1)
	expect(claim.ok, "daily claimed")
	Kit.Test.remote(h, "Train", 1)
	expect(T.supersize(h, true).reason == "busy", "on a station")
	T.run(2)
	Kit.Test.remote(h, "Train", 0)
	T.pickUp(h) -- (owner 2026-12-13: carrying no longer refuses a Supersize, the stack drops; tests/17 covers it)
	T.run(2)
	T.climb(h, Config.Floors[2].Y + 1)
	T.enterDeck(h, 2, -1)
	local onDeck = T.supersize(h, true)
	expect(not onDeck.ok and onDeck.reason ~= "limited", "on a deck: " .. tostring(onDeck.reason))
	T.Ctx.sys.Trips.returnStack(T.P(h), "test")
	T.run(2)
	local keep = {
		speed = d.speed.level, owned = d.floorsOwned, visited = d.visited, best = Kit.Score.best(h),
		streak = Kit.Daily.view(h).streakDay, lucky = T.P(h).lucky, owns = Kit.Shop.owns(h, "ability_luckycup"),
		top = Kit.Handles.getAttr(h, "TopFloor"), drops = d.stats.drops,
	}
	local pre = T.supersize(h, false)
	T.run(2)
	expect(pre.ok and pre.cost == Config.Supersize.Base and math.abs(pre.bonus - 1.5) < 1e-9, "preview")
	local r = T.supersize(h, true)
	expect(r.ok and r.level == 1, "supersized " .. tostring(r.reason))
	expect(Kit.Currency.balance(h) == 0, "Tickets reset")
	for _, id in Config.Upgrades.Order do
		expect(d.upgrades[id] == 1, id .. " reset")
	end
	expect(d.strength.level == 1 and d.strength.xp == 0 and Game.state(h).balls == 1, "Strength reset")
	expect(d.speed.level == keep.speed and d.floorsOwned == keep.owned and keep.owned == 6 and d.visited == keep.visited, "Speed/floors kept")
	expect(Kit.Score.best(h) == keep.best and Kit.Daily.view(h).streakDay == keep.streak, "Best + streak kept")
	expect(T.P(h).lucky == keep.lucky and Kit.Shop.owns(h, "ability_luckycup"), "abilities + charges kept")
	expect(Kit.Handles.getAttr(h, "TopFloor") == keep.top and d.stats.drops == keep.drops, "top floor + stats kept")
	local st = Game.state(h)
	expect(st.supersize == 1 and st.bonus.tickets == 1.5 and st.supersizeCost == Config.Supersize.Base * 5, "GameState")
	-- XP bonus applies to climbing and stations
	local x0 = d.speed.xp + 0
	local lvl0 = d.speed.level
	T.runTrip(h, 1)
	local gained = d.speed.xp - x0
	print(("qa3 supersize: speed XP from a Low trip after S1: %.1f (level %d -> %d)"):format(gained, lvl0, d.speed.level))
	T.leave(h)
	local h2 = T.addFake("Big", -7103)
	expect(T.data(h2).supersize == 1 and Kit.Handles.getAttr(h2, "Supersize") == 1 and Kit.Handles.getAttr(h2, "BallTier") == 1, "persists")
	noErrors()
end)

test("qa4 supersize entry point (QA-15 regression): world prompt + next goal reach the panel", function()
	T.start()
	local goals = {}
	for _, sp in { 20, 35, 65 } do
		local h = vet("Goal" .. sp, sp, 30)
		T.grant(h, Config.Supersize.Base + 1)
		local g = Game.state(h).goal
		table.insert(goals, ("Speed %d -> %s %s"):format(sp, g.kind, tostring(g.id)))
	end
	local world = require(SSS.Server.World).Build()
	local pad = false
	if world then
		for _, dsc in world:GetDescendants() do
			if dsc:IsA("ProximityPrompt") and dsc:GetAttribute("KitAction") == "Supersize" then
				pad = true
			end
		end
	end
	print("qa3 supersize entry: next goal with 50M Tickets: " .. table.concat(goals, " | ") .. " | world Supersize prompt: " .. tostring(pad))
	expect(pad, "no KitAction=Supersize prompt in the world (QA-15)")
	expect(string.find(table.concat(goals, " "), "Supersize") ~= nil, "the next goal never points at an affordable Supersize (QA-15)")
	noErrors()
end)

test("qa4 daily: streak claim once, challenges count from real play and pay their reward once", function()
	T.start()
	local h = vet("Daily", 30, 20)
	local bal0 = Kit.Currency.balance(h)
	local avg = T.Ctx.sys.Milestones.avg(h)
	local c = Kit.Test.action(h, "ClaimDaily")
	T.step(0.1)
	local want = math.max(Config.Daily.Streak[1], math.floor(Config.Goals.Streak[1] * avg))
	expect(c.ok and Kit.Currency.balance(h) == bal0 + want, ("day-1 streak paid %d, GDD %d"):format(Kit.Currency.balance(h) - bal0, want))
	expect(not Kit.Test.action(h, "ClaimDaily").ok, "only once")
	local view = Kit.Daily.view(h)
	local ids = {}
	for _, ch in view.challenges do
		table.insert(ids, ch.id)
	end
	-- play: top-floor trips with line timing, a FEVER, and 130 s of AFK
	T.setHype(Config.Hype.PerPlayer - 1)
	local rewards = 0
	local function countRewards()
		for _, m in h.outbox do
			if m.name == "Challenge" then
				rewards += 1
			end
		end
	end
	for _ = 1, 22 do
		T.runTrip(h, 5, { policy = "line" })
		countRewards()
	end
	Kit.Test.clearOutbox(h)
	T.train(h, 1, 130)
	Kit.Test.remote(h, "Train", 0)
	countRewards()
	view = Kit.Daily.view(h)
	local lines, done = {}, 0
	for _, ch in view.challenges do
		table.insert(lines, ("%s %d/%d%s"):format(ch.id, ch.progress, ch.target, if ch.done then " DONE" else ""))
		if ch.done then
			done += 1
		end
	end
	print(("qa3 daily: picks %s -> %s; Challenge events %d"):format(table.concat(ids, ","), table.concat(lines, ", "), rewards))
	expect(done >= 2, "fewer than 2 challenges completed by 22 trips + FEVER + 130 s AFK")
	noErrors()
end)

test("qa4 GOALS milestones (rev 9: every 3 levels, Best Drop track): rows, claim once per step, reward = Mult x avg, badge count, spam safe", function()
	T.start()
	local h = vet("Goals", 1, 1, nil, 1)
	T.data(h).last10 = { 4000 }
	local st = Game.state(h)
	local tracks = {}
	for _, r in st.goals.milestones do
		tracks[r.track or r.id or "?"] = true
	end
	local names = {}
	for k in tracks do
		table.insert(names, k)
	end
	table.sort(names)
	print("qa4 goals rows: " .. table.concat(names, ", ") .. " | claimable " .. tostring(st.goals.claimable))
	expect(#st.goals.milestones >= 6, "milestone rows " .. #st.goals.milestones)
	expect(st.goals.claimable == 0, "nothing claimable on a fresh account")
	expect(not T.claim(h, "strength").ok, "claim with nothing reached")
	T.run(0.5)
	-- reach Strength 10 and 10 drops: two strength steps (5, 10) and one drops step
	T.setLevel(h, "strength", 10)
	T.data(h).stats.drops = 10
	T.Ctx.dirty(T.P(h))
	st = Game.state(h)
	print("qa4 goals claimable after Strength 10 + 10 drops: " .. tostring(st.goals.claimable))
	expect(st.goals.claimable >= 2, "claimable count")
	local avg = T.Ctx.sys.Milestones.avg(h)
	local paid = {}
	for _ = 1, 5 do
		local b0 = Kit.Currency.balance(h)
		local r = T.claim(h, "strength")
		table.insert(paid, if r.ok then tostring(r.reward) else tostring(r.reason))
		if r.ok then
			expect(Kit.Currency.balance(h) - b0 == r.reward, "credited = reward")
			expect(r.reward == math.floor(Config.Goals.Strength.Mult * avg), ("reward %d vs %d x avg"):format(r.reward, Config.Goals.Strength.Mult))
		end
		T.run(0.5)
	end
	print("qa4 goals strength claims x5: " .. table.concat(paid, ","))
	expect(paid[1] ~= "false" and paid[3] ~= nil, "claims")
	local okCount = 0
	for _, v in paid do
		if tonumber(v) then
			okCount += 1
		end
	end
	-- rev 9: every 3 levels -> Strength 10 has steps 3, 6, 9 (one claim each, then notyet)
	expect(okCount == 3, "Strength 10 pays steps 3, 6 and 9 exactly once each, got " .. okCount)
	local d1 = T.claim(h, "drops")
	expect(d1.ok and d1.reward == math.floor(Config.Goals.Drops.Mults[1] * avg), "drops step 10")
	T.run(0.5)
	expect(not T.claim(h, "drops").ok, "drops twice")
	-- spam in one frame
	T.setLevel(h, "speed", 3)
	local n = 0
	for _ = 1, 10 do
		local ok, r = Kit.Test.remote(h, "ClaimMilestone", "speed")
		if ok and r.ok then
			n += 1
		end
	end
	expect(n == 1, "speed step paid " .. n .. " times in one frame")
	-- rev 9 Best Drop x10 track: a row exists and pays once a step is reached
	local hasBest = false
	for _, r in Game.state(h).goals.milestones do
		if r.track == "bestdrop" then
			hasBest = true
		end
	end
	expect(hasBest, "no bestdrop row")
	noErrors()
end)
