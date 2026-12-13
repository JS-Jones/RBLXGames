--!strict
-- 17_ge_4b3 (gameplay-engineer): 4B-3 server. Golden Hour (Kit Rounds, co-op), Supersize, Daily, NextGoal, boards,
-- first-visit rewards, the friend bonus, and the first-run pacing session against GDD rev 4 §2.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local HttpService = game:GetService("HttpService")
local Config = require(RS.Shared.Config)
local Formula = require(RS.Shared.Formula)
local Motion = require(RS.Shared.Motion)
local Game = require(SSS.Server.Game)
local T = Game.Test
local Kit = T.Ctx.Kit
local M = T.Machine

local function noErrors()
	expect(#T.Ctx.errors == 0, "server errors: " .. table.concat(T.Ctx.errors, " | "))
end

local function toPhase(phase: string, maxSeconds: number): boolean
	local t = 0
	while workspace:GetAttribute("KitPhase") ~= phase and t < maxSeconds do
		T.step(0.25)
		t += 0.25
	end
	return workspace:GetAttribute("KitPhase") == phase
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

test("golden hour: window known ahead, rings x1.5 + jackpot x2 in the round, GoldenEnd with the count, no payout", function()
	T.start()
	local h = vet("Gold", 9, 20)
	T.step(0.1)
	local now = T.Ctx.now()
	local from = M.attrs.EventFrom
	expect(M.attrs.EventKind == "GoldenHour" and M.attrs.GoldenFrom == from, "Golden Hour first (legacy mirror)")
	expect(type(from) == "number" and from > now + 200 and from <= now + Config.Golden.Lobby + 1, "window ahead " .. tostring(from))
	expect(math.abs(M.attrs.EventUntil - from - Config.Golden.Round) < 0.01, "60 s round")
	expect(toPhase("Playing", 400), "round started")
	now = T.Ctx.now()
	expect(workspace:GetAttribute("GoldenHour") == true and Motion.golden(M.attrs, now), "golden on")
	expect(math.abs(Motion.ringRadius(M.attrs, now, 0) - Config.Rings.Radius * Config.Rings.GoldenScale) < 1e-6, "rings x1.5")
	local bal = Kit.Currency.balance(h)
	T.P(h).pendingJackpot = 1
	local r = T.runTrip(h, 3, { policy = "line" })
	expect(r.error == nil, "trip")
	expect(toPhase("Lobby", 120), "back to the lobby")
	local ends = T.fx(h, "GoldenEnd")
	expect(#ends == 1 and ends[1].jackpots == workspace:GetAttribute("ServerJackpots"), "GoldenEnd")
	print(("golden: jackpot %s, server jackpots %d"):format(tostring(r.jackpot), ends[1].jackpots))
	expect(workspace:GetAttribute("GoldenHour") == false and not Motion.golden(M.attrs, T.Ctx.now()), "golden off")
	local extra = 0
	for _, q in T.outbox(h, "QuestTopUp") do
		extra += q.amount
	end
	for _, c in h.outbox do
		if c.name == "Challenge" and type(c.payload) == "table" then
			extra += tonumber(c.payload.reward) or 0
		end
	end
	expect(Kit.Currency.balance(h) == bal + r.total + extra, ("no round payout (only the drop + quests): %d vs %d + %d"):format(
		Kit.Currency.balance(h) - bal, r.total, extra))
	T.step(0.1)
	local nextFrom = M.attrs.EventFrom
	expect(nextFrom > T.Ctx.now() + 200 and M.attrs.EventKind == "BallRain", "the next window (Ball Rain) is scheduled")
	noErrors()
end)

test("supersize: preview, refusals, resets/keeps exactly, x1.5 Tickets, attributes and Fx", function()
	T.start()
	local h = vet("Prestige", 20, 30)
	local d = T.data(h)
	local pre = T.supersize(h, false)
	expect(pre.ok and pre.cost == Config.Supersize.Base and pre.level == 0, "preview")
	expect(T.supersize(h, true).reason == "funds", "funds")
	T.runTrip(h, 3)
	local before = T.balls(h)[1].pegPts
	T.grant(h, Config.Supersize.Base * 2)
	T.upgrade(h, "ballValue", 3)
	T.pickUp(h)
	expect(T.P(h).carry > 0, "carrying before the Supersize")
	local visited, speed, best, owned = d.visited, d.speed.level, Kit.Score.best(h), d.floorsOwned
	local r = T.supersize(h, true)
	expect(r.ok and r.level == 1, "supersized " .. tostring(r.reason))
	expect(T.P(h).carry == 0, "Supersizing while carrying drops the stack (owner 2026-12-13)")
	expect(Kit.Currency.balance(h) == 0, "whole balance spent")
	expect(d.upgrades.ballValue == 1 and d.strength.level == 1, "resets")
	expect(d.speed.level == speed and d.floorsOwned == owned and owned >= 3 and d.visited == visited and Kit.Score.best(h) == best, "keeps")
	expect(Kit.Handles.getAttr(h, "Supersize") == 1 and Kit.Handles.getAttr(h, "BallTier") == 1, "attributes")
	expect(#T.fx(h, "Supersize") == 1, "Fx")
	T.runTrip(h, 3)
	local after = T.balls(h)[1].pegPts
	expect(math.abs(after / before - 1.5) < 1e-6, ("bonus %.3f"):format(after / before))
	expect(T.supersize(h, false).cost == Config.Supersize.Base * Config.Supersize.Growth, "next cost x5")
	noErrors()
end)

test("daily: streak claim once, challenges count from drops / rings / afk / fever", function()
	T.start()
	local h = vet("Daily", 9, 20)
	local bal = Kit.Currency.balance(h)
	local c1 = Kit.Test.action(h, "ClaimDaily")
	-- rev 8 (gdd §13.4): the kit pays the fixed reward, the game tops it up to max(fixed, 5 x max(1K, avg))
	local want = math.max(Config.Daily.Streak[1], Config.Goals.Streak[1] * Config.Goals.AvgMin)
	expect(c1.ok and Kit.Currency.balance(h) == bal + want, ("day 1 streak %d vs %d"):format(Kit.Currency.balance(h) - bal, want))
	expect(#T.outbox(h, "StreakTopUp") == 1, "one top-up")
	expect(not Kit.Test.action(h, "ClaimDaily").ok, "claimed once")
	T.train(h, 1, 3)
	Kit.Test.remote(h, "Train", 0)
	T.setHype(Config.Hype.PerPlayer - 1)
	for _ = 1, 3 do
		T.runTrip(h, 3, { policy = "line" })
	end
	local view = Kit.Daily.view(h)
	local moved, list = 0, {}
	for _, c in view.challenges do
		table.insert(list, ("%s %d/%d"):format(c.id, c.progress, c.target))
		if c.progress > 0 then
			moved += 1
		end
	end
	print("daily: " .. table.concat(list, ", "))
	expect(#view.challenges == Config.Daily.PerDay and moved >= 2, "challenges counted")
	noErrors()
end)

test("next goal: upgrade -> floor -> ability, in the GDD order", function()
	T.start()
	local h = T.addFake("Goal")
	local function goal()
		return Game.state(h).goal
	end
	expect(goal().kind == "Floor" and goal().target == Config.Floors[2].Cost, "fresh: the next floor (its cost)")
	T.grant(h, Formula.cost("ballValue", 1) :: number)
	expect(goal().kind == "Upgrade" and goal().id == "ballValue", "affordable upgrade first")
	T.setFloors(h, Config.FloorCount)
	T.upgrade(h, "ballValue", 1)
	local g = goal()
	expect(g.kind == "Ability" and g.id == "ability_ringslow", "then the next ability: " .. tostring(g.kind))
	noErrors()
end)

test("boards: Tickets (current balance) and Supersize top lists (GameBoards)", function()
	T.start()
	local a = vet("Low", 1)
	local b = vet("High", 30)
	T.step(0.1)
	local f = RS:FindFirstChild("GameBoards")
	expect(f ~= nil and f:FindFirstChild("Tickets") ~= nil and f:FindFirstChild("Supersize") ~= nil and f:FindFirstChild("Floor") == nil, "GameBoards")
	T.grant(b, 5000)
	T.grant(a, 100)
	T.Ctx.sys.Boards.update(T.P(a))
	T.Ctx.sys.Boards.update(T.P(b))
	T.step(0.1)
	local top = HttpService:JSONDecode((f :: any).Tickets.Value)
	expect(#top >= 2 and top[1].id == b.id and top[1].score == Kit.Currency.balance(b), "tickets board order")
	Kit.Currency.spend(b, 4950) -- the balance can fall: the board follows it
	T.Ctx.sys.Boards.update(T.P(b))
	T.step(0.1)
	top = HttpService:JSONDecode((f :: any).Tickets.Value)
	expect(top[1].id == a.id, "a spend drops you down the Tickets board")
	T.grant(b, Config.Supersize.Base)
	expect(T.supersize(b, true).ok, "supersize")
	T.step(0.1)
	local ss = HttpService:JSONDecode((f :: any).Supersize.Value)
	expect(#ss >= 1 and ss[1].id == b.id and ss[1].score == 1, "supersize board")
	expect(a ~= nil, "a")
	noErrors()
end)

test("first visit: a new floor's first drop pays 25% of its cost once; the friend bonus adds 10%", function()
	T.start()
	local h = vet("Visit", 9, 5)
	local r1 = T.runTrip(h, 2)
	local fv = nil
	for _, l in r1.lines do
		if l.key == "FirstVisit" then
			fv = l.amount
		end
	end
	expect(fv == Formula.floorReward(2), "first visit " .. tostring(fv))
	local r2 = T.runTrip(h, 2)
	expect(#r2.lines == 1, "only once")
	local solo = T.balls(h)[1].pegPts
	Kit.Social.setFriendCheck(function()
		return true
	end)
	local f = vet("Friend", 1)
	Kit.Social.onJoin(f)
	Kit.Social.onJoin(h)
	expect(Kit.Social.bonusPercent(h) == Config.Social.PerFriend, "friend bonus " .. Kit.Social.bonusPercent(h))
	T.runTrip(h, 2)
	expect(math.abs(T.balls(h)[1].pegPts / solo - 1.1) < 1e-6, "x1.1")
	Kit.Social.setFriendCheck(nil)
	noErrors()
end)

test("pacing: a 60-minute first run (walking, no AFK, no Jump) against GDD §2", function()
	local r = T.session({ minutes = 60, seed = 5, walk = "anchors", afkShare = 0 })
	local misses = {}
	local function band(name: string, v: number?, lo: number, hi: number)
		local ok = v ~= nil and v >= lo and v <= hi
		print(("  %-16s %s  (GDD %g-%g)%s"):format(name, if v then ("%.1f"):format(v) else "never", lo, hi, if ok then "" else "  MISS"))
		if not ok then
			table.insert(misses, name)
		end
	end
	print(("pacing: %.1f min in %.1f s wall, %d upgrades, %d level-ups, %d jackpots, max gap %.0f s"):format(
		r.minutes, r.wall, #r.upgradeAt, #r.levelUps, r.jackpots, r.newEvery))
	band("F2 bought", r.unlockAt[2], 1, 2)
	band("F3 bought", r.unlockAt[3], 2, 4)
	band("F4 bought", r.unlockAt[4], 4, 7)
	band("F5 bought", r.unlockAt[5], 8, 12)
	band("F6 bought", r.unlockAt[6], 16, 24)
	band("F7 bought", r.unlockAt[7], 35, 50)
	band("10th upgrade", r.upgradeAt[10], 0, 3)
	band("20th upgrade", r.upgradeAt[20], 0, 8)
	band("1st Supersize", r.supersizeAt, 35, 50)
	band("max gap (s)", r.newEvery, 0, 75)
	local trips = {}
	for f, n in r.trips do
		table.insert(trips, ("F%d x%d %.1fs"):format(f, n, r.tripSec[f]))
	end
	print("  trips: " .. table.concat(trips, ", "))
	print("pacing misses: " .. (if #misses == 0 then "none" else table.concat(misses, ", ")))
	expect(r.wall < 60 and not r.truncated, "wall " .. r.wall)
	expect(r.upgradeAt[1] ~= nil and r.upgradeAt[1] <= 1, "first upgrade on trip 1")
	noErrors()
end)
