--!strict
-- QA (round 1): player-visible state. Everything the HUD shows comes from server state that really changes:
-- round counter, phase timer, alive / crossed counts, recap numbers, Crumbs (score live, leaderstat after Results),
-- Wins, results payload, the reset back to the lobby, ability buttons from attrs, the Crumbs cap.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local SP = game:GetService("StarterPlayer")

local Config = require(RS.Shared.Config) :: any
local Content = require(RS.Shared.Content) :: any
local Game = require(SSS.Server.Game) :: any
local Kit = require(RS.Lib.Kit.Server) :: any
local HudMath = require(SP.StarterPlayerScripts.Client.UI.HudMath) :: any
local T = Game.Test

local function W(k: string): any
	return workspace:GetAttribute(k)
end

local function now(): number
	return Kit.Clock.now()
end

local turretH: any = nil
local function tick(n: number?)
	for _ = 1, n or 1 do
		if turretH then
			local t = now()
			T.aim(turretH, Vector3.new(math.sin(t), -0.1, math.cos(t)).Unit) -- a live turret (no AFK end)
		end
		T.run(0.25, 0.25)
	end
end

local function runUntil(p: string, max: number?): boolean
	local t = 0
	while T.match().phase ~= p and t < (max or 60) do
		tick()
		t += 0.25
	end
	return T.match().phase == p
end

local function goal(h: any)
	T.place(h, T.anchors().goalCenter + Vector3.new(0, 5, 0))
end

test("HUD state: round counter, phase timer, alive / crossed counts and the recap really change", function()
	T.boot(101)
	local tur = T.add("Gunner")
	local p1, p2, p3 = T.add("P1"), T.add("P2"), T.add("P3")
	turretH = tur
	expect(T.startMatch(tur), "start")
	expect(W("MatchPhase") == "Draft" and W("MatchRound") == 1, "draft r1")
	expect(W("FlockStart") == 3 and W("FlockAlive") == 3 and W("FlockCrossed") == 0, "counts at start")
	expect(W("TurretPlayer") == tur.id and W("KitPhase") == "Playing", "turret / kit phase")
	-- the timer counts down in the Draft, never jumps up, and the Draft ends when it hits 0
	local last = W("PhaseEndsAt") - now()
	expect(math.abs(last - Config.Match.Draft) < 0.3, "draft timer starts at 10: " .. last)
	local clocks = {}
	while W("MatchPhase") == "Draft" do
		tick()
		local left = W("PhaseEndsAt") - now()
		if W("MatchPhase") == "Draft" then
			expect(left < last + 1e-6, "timer went up " .. last .. " -> " .. left)
			last = left
			clocks[HudMath.clock(left)] = true
		end
	end
	expect(clocks["0:01"] and clocks["0:05"], "the HUD clock string shows 0:05 ... 0:01")
	expect(runUntil("Crossing"), "crossing")
	expect(W("GateOpen") == true, "gate open")
	expect(math.abs(W("CrossEndsAt") - now() - Config.Match.Crossing) < 0.3, "30 s crossing timer")
	expect(W("SweepAt") == W("CrossEndsAt") - Config.Match.SweepWarn, "sweep at 10 s left")
	T.run(1.25, 0.25)
	T.place(p3, Vector3.new(90, 60, 120))
	T.poof(p1, "shot")
	expect(W("FlockAlive") == 2, "alive 3 -> 2: " .. tostring(W("FlockAlive")))
	expect(HudMath.leftLine(Content, W("FlockAlive")) == string.format(Content.Recap.Left, 2), "LEFT line")
	goal(p2)
	tick()
	expect(p2.attrs.PigeonState == "crossed" and p2.attrs.CrossedRound == 1, "p2 crossed")
	expect(W("FlockCrossed") == 1 and W("FlockAlive") == 2, "crossed 1 / alive 2")
	-- p3 dawdles until the Sweep
	local t = 0
	while W("MatchPhase") == "Crossing" and t < 40 do
		T.place(p3, Vector3.new(90, 60, 120))
		tick()
		t += 0.25
	end
	expect(p3.attrs.PigeonState == "out", "p3 swept")
	expect(W("FlockAlive") == 1, "alive 1 after the sweep: " .. tostring(W("FlockAlive")))
	local rc = T.events(p2, "recap")
	expect(#rc == 1 and rc[1][2].crossed == 1 and rc[1][2].poofed == 2 and rc[1][2].round == 1, "recap payload")
	expect(HudMath.recapLine(Content, rc[1][2].crossed, rc[1][2].poofed) == string.format(Content.Recap.Line, 1, 2), "recap line")
	expect(runUntil("Draft", 8), "round 2 draft")
	expect(W("MatchRound") == 2 and W("FlockAlive") == 1 and W("FlockCrossed") == 0, "round 2 counts")
	expect(p2.attrs.PigeonState == "nest" and W("GateOpen") == false, "survivor back in the nest, gate shut")
	expect(p1.attrs.PigeonState == "out" and p3.attrs.PigeonState == "out", "the poofed stay out")
	turretH = nil
end)

test("Crumbs: score rises live, Crumbs + Wins leaderstats move at Results and persist into the next match", function()
	T.boot(102)
	local a = T.add("Gunner")
	local b = T.add("Bird")
	turretH = a
	expect(Kit.Handles.statName("Coins") == "Crumbs", "the Coins stat is labelled Crumbs")
	expect((b.stats.Coins or 0) == 0 and (a.stats.Wins or 0) == 0, "start at 0")
	expect(T.startMatch(a), "start")
	expect(runUntil("Crossing"), "crossing")
	goal(b)
	tick()
	local s1 = Kit.Score.get(b)
	expect(s1 == Config.Points.crossPerRound + Config.Points.first, "live score " .. s1)
	local pts = T.events(b, "points")
	expect(#pts >= 2 and pts[1][2].key == "cross", "own points pops")
	expect(runUntil("Recap", 4), "recap r1")
	expect(runUntil("Crossing", 30), "round 2 crossing")
	T.run(1.25, 0.25)
	T.place(b, Vector3.new(0, 40, 60))
	b.attrs.Shields = 0
	require(SSS.Server.Game.Pigeons).rec(b).shields = 0
	local hr = T.hit(b)
	expect(hr == "poof", "poofed in round 2: " .. tostring(hr) .. " state " .. tostring(b.attrs.PigeonState) .. " phase " .. T.match().phase .. " r" .. T.match().round)
	T.run(Config.Match.Recap + 1, 0.25)
	expect(T.phase() == "Results", "results: " .. T.phase())
	local rb, ra = T.results(b), T.results(a)
	expect(rb.reason == "wipe" and ra.you.won == true and rb.you.won == false, "wipe, turret wins")
	expect(rb.you.score == s1 + Config.Points.finish, "pigeon score " .. rb.you.score)
	expect(rb.coins.total == rb.you.score, "1 Crumb per point: " .. rb.coins.total)
	expect(b.stats.Coins == rb.coins.total, "Crumbs leaderstat " .. tostring(b.stats.Coins))
	local turretPay = Config.Points.poof + Config.Points.wipe + Config.Points.finish
	expect(ra.you.score == turretPay and a.stats.Coins == turretPay, "turret pay " .. ra.you.score)
	expect(a.stats.Wins == 1 and (b.stats.Wins or 0) == 0, "Wins leaderstat")
	local me = T.events(b, "matchEnd")
	expect(#me == 1 and me[1][2].side == "turret" and me[1][2].turret.poofs == 1, "matchEnd payload")
	-- back to the lobby: everything the HUD reads is reset
	T.run(Config.Rounds.results + 0.5, 0.25)
	expect(T.phase() == "Lobby" or T.phase() == "Countdown", "lobby: " .. T.phase())
	expect(W("MatchPhase") == "" and W("MatchRound") == 0 and W("FlockAlive") == 0, "match attrs cleared")
	expect(a.attrs.PigeonState == "free" and b.attrs.PigeonState == "free" and a.attrs.Role == "pigeon", "everyone a free pigeon")
	expect(W("TurretNext") == b.id, "next turret announced = the other player: " .. tostring(W("TurretNext")))
	-- match 2: Crumbs keep adding up
	turretH = b
	expect(T.startMatch(), "match 2")
	expect(T.turret().player == b.id, "rotation: b is the turret now")
	Kit.Test.endRound("forced")
	T.run(0.5, 0.25)
	expect(Kit.Store.get(b).coins >= rb.coins.total, "persisted Crumbs " .. Kit.Store.get(b).coins)
	turretH = nil
end)

test("Crumbs cap: a match pays at most maxPerRound (1000) with a Cap line", function()
	T.boot(103)
	local a = T.add("Gunner")
	local b = T.add("Bird")
	expect(T.startMatch(a), "start")
	Kit.Score.add(a, 4000, "test")
	T.remove(b)
	T.run(0.5, 0.25)
	local r = T.results(a)
	expect(r and r.reason == "flockLeft", "flockLeft")
	expect(r.coins.total == Config.Currency.maxPerRound, "capped " .. r.coins.total)
end)

test("ability buttons come from attrs: Poop + Invisibility show after the Countdown refill and count down", function()
	T.boot(104)
	local a = T.add("Gunner")
	local b = T.add("Bird")
	turretH = a
	expect(T.startMatch(a), "start")
	T.give(b, "PoopBomb", 1)
	T.give(b, "Invisibility", 1)
	expect(runUntil("Crossing"), "crossing")
	local btn = HudMath.abilities(b.attrs)
	print("QA btn", #btn, btn[1] and btn[1].id, btn[1] and btn[1].left, b.attrs.PoopMax, b.attrs.PoopLeft, b.attrs.InvisSecs, b.attrs.InvisLeft)
	expect(#btn == 2 and btn[1].id == "PoopBomb" and btn[1].left == btn[1].max and btn[1].max >= 1 and btn[2].id == "Invisibility" and btn[2].left == 1, "2 buttons ready")
	T.run(1.25, 0.25)
	T.place(b, Vector3.new(0, 45, 80))
	local ok, why = T.ability(b, "Invisibility")
	expect(ok, "invis " .. tostring(why))
	btn = HudMath.abilities(b.attrs)
	expect(btn[2].left == 0 and b.attrs.InvisUntil > now(), "invis used, InvisUntil set")
	turretH = nil
end)
