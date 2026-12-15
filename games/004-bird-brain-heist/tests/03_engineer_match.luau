--!strict
-- Gameplay-engineer tests, M1 match loop (contract §3, §6, §7, §9, §10): phases, seat, shells, hits, draft, end
-- reasons + payouts, small flock, late join, and bot matches. Headless; fakes only.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")

local Config = require(RS.Shared.Config) :: any
local Game = require(SSS.Server.Game) :: any
local Kit = require(RS.Lib.Kit.Server) :: any
local T = Game.Test

local MC = Config.Match

local function phase(): string
	return T.match().phase
end

local function runUntil(p: string, max: number?): boolean
	local t = 0
	while phase() ~= p and t < (max or 60) do
		T.run(0.25, 0.25)
		t += 0.25
	end
	return phase() == p
end

local function two(seed: number): (any, any)
	T.boot(seed)
	local a = T.add("Gunner")
	local b = T.add("Bird")
	expect(T.startMatch(a), "match did not start")
	return a, b
end

test("seat: fewest turns, never the same player twice in a row", function()
	T.boot(11)
	local a = T.add("A")
	local b = T.add("B")
	local c = T.add("C")
	local seen = {}
	for _ = 1, 3 do
		expect(T.startMatch(), "start")
		local tp = T.turret().player
		expect(tp ~= nil and not seen[tp], "repeat turret " .. tostring(tp))
		seen[tp] = true
		Kit.Test.endRound("forced")
		T.run(Config.Rounds.results + 1, 0.25)
	end
	expect(seen[a.id] and seen[b.id] and seen[c.id], "everyone had a turn")
end)

test("match: roles, small flock (1 pigeon: 2 free shields, 4-card offer), phase timings 10/3/3/30/4", function()
	local a, b = two(12)
	expect(a.attrs.Role == "turret" and a.attrs.PigeonState == "turret", "turret role")
	expect(b.attrs.PigeonState == "nest", "pigeon in nest")
	expect(b.attrs.CatchUp == Config.Cards.CatchUpShields[1] and b.attrs.ShieldsMax == b.attrs.CatchUp, "lone survivor catch-up " .. tostring(b.attrs.CatchUp))
	expect(#T.offer(b) == 4 and #T.offer(a) == 3, "offer sizes " .. #T.offer(b) .. "/" .. #T.offer(a))
	expect(phase() == "Draft", "starts in Draft")
	local marks = {}
	local last = phase()
	local t = 0
	local shieldsAtCross = -1
	while t < 60 and #marks < 4 do
		T.aim(a, Vector3.new(math.sin(t), 0, math.cos(t))) -- a live turret (no AFK end)
		T.run(0.25, 0.25)
		t += 0.25
		if phase() ~= last then
			table.insert(marks, { last, t })
			last = phase()
			if last == "Crossing" then
				shieldsAtCross = b.attrs.Shields
				T.place(b, Vector3.new(100, 30, 150))
			end
		end
	end
	expect(marks[1][1] == "Draft" and math.abs(marks[1][2] - MC.Draft) <= 0.5, "draft len " .. marks[1][2])
	expect(marks[2][1] == "Reveal" and math.abs(marks[2][2] - marks[1][2] - MC.Reveal) <= 0.5, "reveal len")
	expect(marks[3][1] == "Countdown" and math.abs(marks[3][2] - marks[2][2] - MC.Countdown) <= 0.5, "countdown len")
	expect(shieldsAtCross >= Config.Cards.CatchUpShields[1], "catch-up shields at the gate " .. shieldsAtCross)
	expect(#T.events(b, "sweep") == 1, "one sweep alarm")
	expect(marks[4][1] == "Crossing" and math.abs(marks[4][2] - marks[3][2] - MC.Crossing) <= 0.5, "crossing len " .. (marks[4][2] - marks[3][2]))
	expect(b.attrs.PigeonState == "out", "swept " .. tostring(b.attrs.PigeonState))
end)

test("draft: pick path, all picked ends the draft 1 s later, reveal payload", function()
	local a, b = two(13)
	local ok, why = T.pick(b, "NotACard")
	expect(not ok, "bad id refused " .. tostring(why))
	local id = T.offer(b)[1]
	expect(T.pick(b, id), "pick")
	expect(not T.pick(b, id), "second pick refused")
	expect(T.pick(a, T.offer(a)[1]), "turret pick")
	T.run(1.25, 0.25)
	expect(phase() == "Reveal", "draft ended early: " .. phase())
	local rv = T.events(b, "reveal")
	expect(#rv == 1 and rv[1][2].turret ~= nil and rv[1][2].flock[id] == 1, "reveal payload")
end)

test("turret fire: refusals (not turret, not Crossing, early, non-unit, NaN) and a hit poofs", function()
	local a, b = two(14)
	local fwd = Vector3.new(0, 0, 1)
	local ok, why = T.fire(b, fwd)
	expect(not ok and why == "role", "pigeon can't fire " .. tostring(why))
	ok, why = T.fire(a, fwd)
	expect(not ok and why == "phase", "draft locked " .. tostring(why))
	expect(runUntil("Crossing"), "crossing")
	ok, why = T.fire(a, Vector3.new(0, 0, 2))
	expect(not ok, "non-unit")
	ok = T.fire(a, Vector3.new(0 / 0, 0, 1))
	expect(not ok, "NaN")
	-- the bird straight in front of the muzzle, 80 studs out, no shields
	b.attrs.Shields = 0
	local P = require(SSS.Server.Game.Pigeons) :: any
	P.rec(b).shields = 0
	local pivot = T.anchors().pivot
	T.place(b, pivot + fwd * 80)
	T.run(1, 0.25) -- past the nest-safe second
	T.place(b, pivot + fwd * 80)
	ok, why = T.fire(a, fwd)
	expect(ok, "fire " .. tostring(why))
	ok, why = T.fire(a, fwd)
	expect(not ok and why == "cooldown", "cooldown " .. tostring(why))
	T.run(1, 0.25)
	expect(b.attrs.PigeonState == "out", "poofed: " .. tostring(b.attrs.PigeonState))
	expect(Kit.Score.get(a) >= Config.Points.poof, "turret paid " .. Kit.Score.get(a))
end)

test("shields pop with invuln; Second Chance respawns in the Start nest", function()
	local a, b = two(15)
	expect(runUntil("Crossing"), "crossing")
	T.run(1.25, 0.25)
	T.place(b, Vector3.new(0, 30, 120))
	expect((b.attrs.Shields or 0) >= 1, "catch-up shield at the gate")
	local Pig = require(SSS.Server.Game.Pigeons) :: any
	Pig.rec(b).shields = 2 -- a known start (auto-picks may add Feather Shields)
	expect(T.hit(b) == "shield" and b.attrs.Shields == 1, "pop 1")
	expect(T.hit(b) == nil, "invulnerable right after")
	T.run(0.5, 0.25)
	expect(T.hit(b) == "shield", "pop 2")
	T.run(0.5, 0.25)
	T.give(b, "SecondChance", 1)
	expect(T.hit(b) == "second" and b.attrs.PigeonState == "fly", "second chance")
	local p = T.pos(b)
	expect((p - T.anchors().startCenter).Magnitude < 30, "back at Start")
	T.run(2.25, 0.25)
	expect(T.hit(b) == "poof" and b.attrs.PigeonState == "out", "then poof")
	expect(Kit.Score.get(a) == Config.Points.pop * 2 + Config.Points.poof, "turret pay " .. Kit.Score.get(a))
end)

test("domes stop shells; walls stop shells; close calls pay (cap 5)", function()
	local _, b = two(16)
	expect(runUntil("Crossing"), "crossing")
	T.run(1.25, 0.25)
	local A = T.anchors()
	-- a shell aimed at the Goal dome from outside stops on it
	T.place(b, Vector3.new(120, 100, 0))
	T.shoot(A.goalCenter + Vector3.new(0, 10, 80), Vector3.new(0, 0, -1))
	T.run(1, 0.25)
	local domed = false
	for _, batch in Kit.Test.outbox(b, "Snowballs") do
		for _, e in batch[1].ends do
			domed = domed or e.kind == "dome"
		end
	end
	expect(domed, "the Goal dome stopped the shell")
	local P = require(SSS.Server.Game.Pigeons) :: any
	P.rec(b).shields = 0
	-- close call: a shell passes 4 studs above the bird
	local pos = Vector3.new(60, 40, 60)
	for k = 1, 7 do
		T.place(b, pos)
		T.shoot(pos + Vector3.new(-40, 5, 0), Vector3.new(1, 0, 0))
		T.run(0.5, 0.25)
		expect(b.attrs.PigeonState == "fly", "missed shot hit the bird " .. k)
	end
	T.run(2.5, 0.25)
	local cc = 0
	for _, e in T.events(b, "points") do
		if e[2].key == "closeCall" then
			cc += 1
		end
	end
	expect(cc == Config.Hit.CloseCallMax, "close calls " .. cc)
end)

test("crossing: Goal entry pays 5 x R + first across; Recap then round 2 back in the nest", function()
	local _, b = two(17)
	expect(runUntil("Crossing"), "crossing")
	T.place(b, T.anchors().goalCenter + Vector3.new(0, 5, 0))
	T.run(0.5, 0.25)
	expect(b.attrs.PigeonState == "crossed" and b.attrs.CrossedRound == 1, "crossed")
	expect(Kit.Score.get(b) == Config.Points.crossPerRound + Config.Points.first, "cross pay " .. Kit.Score.get(b))
	expect(phase() == "Recap", "all crossed ends Crossing early: " .. phase())
	expect(runUntil("Draft", 6), "next draft")
	expect(T.match().round == 2 and b.attrs.PigeonState == "nest", "round 2 in the nest")
end)

test("end: wipe pays the turret (+50, Win via K1); survived pays the full flight", function()
	local a, b = two(18)
	expect(runUntil("Crossing"), "crossing")
	T.poof(b, "shot")
	T.run(0.5, 0.25)
	expect(phase() == "Recap", "wipe -> recap")
	T.run(MC.Recap + 1, 0.25)
	expect(T.phase() == "Results", "kit results: " .. T.phase())
	local ra, rb = T.results(a), T.results(b)
	expect(ra and ra.reason == "wipe" and ra.you.won == true and rb.you.won == false, "K1 wins")
	expect(Kit.Store.get(a).wins == 1, "turret Win saved")
	expect(b.attrs.PigeonState == "free" and a.attrs.PigeonState == "free", "everyone free after")
	-- a full flight: cross 10 rounds
	local c, d = two(19)
	for r = 1, MC.Rounds do
		expect(runUntil("Crossing", 40), "crossing r" .. r)
		T.place(d, T.anchors().goalCenter + Vector3.new(0, 5, 0))
		T.run(0.5, 0.25)
		expect(d.attrs.CrossedRound == r, "crossed r" .. r)
	end
	T.run(MC.Recap + 1, 0.25)
	local rd = T.results(d)
	expect(rd and rd.reason == "survived" and rd.you.won == true and T.results(c).you.won == false, "pigeon win")
	local fullPay = 0
	for r = 1, 10 do
		fullPay += Config.Points.crossPerRound * r + Config.Points.first
	end
	fullPay += Config.Points.fullFlight + Config.Points.finish
	expect(rd.you.score == fullPay, "full flight score " .. rd.you.score .. " vs " .. fullPay)
end)

test("end: turret leaves -> turretLeft (+25 living pigeons), last pigeon leaves -> flockLeft, short", function()
	local a, b = two(20)
	T.remove(a)
	T.run(0.5, 0.25)
	local rb = T.results(b)
	expect(rb and rb.reason == "turretLeft" and rb.you.won == true, "turretLeft " .. tostring(rb and rb.reason))
	expect(rb.you.score == Config.Points.turretFled + Config.Points.finish, "fled pay " .. rb.you.score)
	local c, d = two(21)
	T.remove(d)
	T.run(0.5, 0.25)
	expect(T.results(c) and T.results(c).reason == "flockLeft" and T.results(c).you.won == false, "flockLeft")
end)

test("turret AFK (no aim change 15 s with a pigeon out) ends as turretLeft", function()
	local _, b = two(22)
	expect(runUntil("Crossing"), "crossing")
	T.place(b, Vector3.new(80, 30, 100))
	T.run(MC.TurretAfk + 1, 0.25)
	local r = T.results(b)
	expect(r and r.reason == "turretLeft", "afk end " .. tostring(r and r.reason))
end)

test("late join: before round 4 flies from the next Draft", function()
	local a, b = two(23)
	expect(runUntil("Crossing"), "crossing") -- a join in the Draft flies this round (QA-09: tests/13)
	local late = T.add("Late")
	Kit.Rounds.enter(late) -- what the kit does for a real late joiner
	expect(late.attrs.PigeonState == "spectate", "spectating " .. tostring(late.attrs.PigeonState))
	local t = 0
	while not (phase() == "Draft" and T.match().round == 2) and t < 80 do
		T.aim(a, Vector3.new(math.sin(t), 0, math.cos(t)))
		if phase() == "Crossing" and b.attrs.PigeonState == "fly" then
			T.place(b, T.anchors().goalCenter + Vector3.new(0, 5, 0))
		end
		T.run(0.25, 0.25)
		t += 0.25
	end
	expect(T.match().round == 2, "round 2 (or the match ended: " .. tostring(T.match().ended) .. ")")
	expect(late.attrs.PigeonState == "nest", "late joiner in the nest: " .. tostring(late.attrs.PigeonState))
end)

test("barrage: one use per round, auto-fires along the aim", function()
	local a, _ = two(24)
	T.give(a, "Barrage", 1)
	expect(runUntil("Crossing"), "crossing")
	local Shells = require(SSS.Server.Game.Shells) :: any
	expect(T.aim(a, Vector3.new(0, 0, 1)), "aim")
	expect(T.ability(a, "Barrage"), "barrage")
	expect(not T.ability(a, "Barrage"), "only once")
	local n = 0
	for _ = 1, 8 do
		T.aim(a, Vector3.new(0, 0, 1))
		T.run(0.25, 0.25)
		n = math.max(n, Shells.count())
	end
	expect(T.turret().stats.shots >= 8, "auto shots " .. T.turret().stats.shots)
end)

test("bots: a full 2-player match ends without a softlock", function()
	local r = T.simulateMatch({ "Turret", "Pigeon" }, 31, { policy = "route" })
	print("2p:", r.reason, "rounds", r.rounds, "secs", math.floor(r.seconds), "shots", r.turret.shots, "hits", r.turret.hits)
	expect(r.reason ~= "timeout" and r.reason ~= "error", "ended " .. r.reason)
	expect(T.stats().errors == 0, "errors " .. T.stats().errors)
	expect(r.rounds >= 1, "rounds")
end)

test("bots: a 4-player match ends without a softlock", function()
	local r = T.simulateMatch({ "Turret", "P1", "P2", "P3" }, 32, { policy = "even" })
	print("4p:", r.reason, "rounds", r.rounds, "secs", math.floor(r.seconds), "shots", r.turret.shots, "hits", r.turret.hits)
	expect(r.reason == "wipe" or r.reason == "survived", "ended " .. r.reason)
	expect(T.stats().errors == 0, "errors " .. T.stats().errors)
end)
