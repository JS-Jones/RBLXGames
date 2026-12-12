--!strict
-- QA round 1: player-visible state and the full M1 flow (checklist items 4, 7, 9). Headless: fakes + Game.Test hooks.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")

local Game = require(SSS.Server.Game) :: any
local Kit = require(RS.Lib.Kit.Server) :: any
local Config = require(RS.Shared.Config) :: any
local T = Game.Test
local S = T.systems()

local function shield(h: any)
	-- keeps a fake out of his targeting (protected) so a test controls the round clock
	local a = T.actor(h)
	a.protectedUntil = math.huge
end

local function attr(name: string): any
	return workspace:GetAttribute(name)
end

test("lobby -> countdown -> Playing: phase and timer attributes count down, Bell 0 -> 1", function()
	T.boot(21)
	local a = T.add("Ann")
	expect(Kit.Rounds.phase() ~= "Playing", "playing before the lobby")
	local t0 = attr("KitTimeLeft")
	Kit.Test.run(2, 0.25)
	local t1 = attr("KitTimeLeft")
	expect(type(t0) == "number" and type(t1) == "number" and t1 < t0, "lobby timer not counting: " .. tostring(t0) .. " -> " .. tostring(t1))
	expect(T.toRound(), "never reached Playing")
	expect(attr("KitPhase") == "Playing", "KitPhase " .. tostring(attr("KitPhase")))
	expect(attr("Bell") == 1, "Bell " .. tostring(attr("Bell")))
	expect(attr("Knockdowns") == 0 and attr("KnockdownsToWin") == Config.KnockdownsToWin, "knockdown attrs")
	expect(a.attrs.KitLives == Config.Lives.perRound, "lives attr " .. tostring(a.attrs.KitLives))
	expect(a.attrs.Size == "Normal" and a.attrs.Binned == false and a.attrs.Out == false, "player attrs")
	local g = workspace.World.Den.Gloves.Glove1
	expect(g:GetAttribute("State") == "idle" and g:GetAttribute("Progress") == 0, "glove attrs")
end)

test("a full timed round: bells 1 -> 2 -> 3, shrink, bell and final-bell points, results, payout, Popcorn saved", function()
	T.boot(22)
	local a = T.add("Ann", nil)
	local uid = a.id
	local bal0 = Kit.Currency.balance(a)
	T.toRound()
	shield(a)
	local s0 = Kit.Score.get(a)
	local left0 = attr("KitTimeLeft")
	T.run(30)
	expect(attr("KitTimeLeft") < left0, "round timer frozen")
	T.run(31)
	expect(attr("Bell") == 2, "bell 2 at 61 s: " .. tostring(attr("Bell")))
	expect(a.attrs.Size == "Small", "not Small after bell 2: " .. tostring(a.attrs.Size))
	expect(Kit.Score.get(a) - s0 == Config.Score.BellFree, "bell 2 survive points " .. (Kit.Score.get(a) - s0))
	T.run(60)
	expect(attr("Bell") == 3, "bell 3 at 121 s")
	expect(a.attrs.Size == "Small", "M1 must not shrink at bell 3: " .. tostring(a.attrs.Size))
	T.run(60.5)
	expect(Kit.Test.lastReason() == "timeout", "reason " .. tostring(Kit.Test.lastReason()))
	local lr = T.lastRound()
	local sc = lr.players.Ann.score
	expect(sc == 2 * Config.Score.BellFree + Config.Score.FinalBell, "round score " .. sc)
	local res = Kit.Test.results(a)
	expect(res ~= nil, "no results for Ann")
	expect(Kit.Rounds.phase() == "Results", "phase " .. Kit.Rounds.phase())
	local bal1 = Kit.Currency.balance(a)
	local expected = math.max(Config.Payout.Minimum, math.floor(sc * Config.Currency.perPoint))
	expect(bal1 - bal0 == expected, string.format("payout %d, expected %d", bal1 - bal0, expected))
	expect(lr.players.Ann.payout == bal1 - bal0, "lastRound payout " .. tostring(lr.players.Ann.payout))
	expect(a.attrs.Size == nil or a.attrs.Size == "Normal", "size not restored after the round: " .. tostring(a.attrs.Size))
	-- saved: leave and rejoin with the same id
	Kit.Test.flush()
	T.remove(a)
	local b = Kit.Test.addFake("Ann", uid)
	expect(Kit.Currency.balance(b) == bal1, "Popcorn not saved: " .. Kit.Currency.balance(b) .. " vs " .. bal1)
	T.remove(b)
end)

test("results -> next round: lives, bell, size, glove and Nozzle all reset", function()
	T.boot(23)
	local a = T.add("Ann")
	T.toRound()
	T.suck(a)
	T.run(Config.Scaling[1].binTime + 0.5)
	expect(a.attrs.KitLives == 1, "lives " .. tostring(a.attrs.KitLives))
	S.Nozzle.setState("BELL", 30)
	T.crank(a, 1, 1.0)
	expect(T.glove(1).progress > 0, "no crank progress")
	Kit.Rounds.endNow("forced")
	Kit.Test.step(0.25)
	expect(Kit.Rounds.phase() == "Results", "phase " .. Kit.Rounds.phase())
	expect(T.toRound(), "no next round")
	expect(a.attrs.KitLives == Config.Lives.perRound, "lives not reset: " .. tostring(a.attrs.KitLives))
	expect(attr("Bell") == 1 and T.actor(a).size == "Normal", "bell/size")
	expect(T.glove(1).state == "idle" and T.glove(1).progress == 0, "glove not reset")
	expect(T.nozzle().state ~= "FLEX", "Nozzle stuck in FLEX")
end)

test("lives HUD: 2 -> 1 -> 0 = OUT, Binned / BinEndsAt / Out attributes and events follow", function()
	T.boot(24)
	local a = T.add("Ann")
	local b = T.add("Ben")
	T.toRound()
	shield(b)
	T.suck(a)
	expect(a.attrs.Binned == true and type(a.attrs.BinEndsAt) == "number" and a.attrs.BinEndsAt > Kit.Clock.now(), "bin attrs")
	local secs = Config.Scaling[2].binTime
	expect(math.abs(a.attrs.BinEndsAt - Kit.Clock.now() - secs) < 0.01, "2-player bin timer " .. (a.attrs.BinEndsAt - Kit.Clock.now()))
	T.run(secs + 0.25)
	expect(a.attrs.KitLives == 1 and a.attrs.Binned == false, "after empty 1: " .. tostring(a.attrs.KitLives))
	local ev = T.events(a, "emptied")
	expect(#ev == 1 and ev[1].data.lives == 1, "emptied event lives")
	T.actor(a).protectedUntil = 0
	T.suck(a)
	T.run(secs + 0.25)
	expect(a.attrs.KitLives == 0, "lives " .. tostring(a.attrs.KitLives))
	expect(a.attrs.Out == true and T.actor(a).out, "not OUT")
	local kinds = {}
	for _, e in T.events(a) do
		table.insert(kinds, e.kind)
	end
	expect(#T.events(a, "out") >= 1, "no out event; got: " .. table.concat(kinds, ","))
	expect(#T.events(a, "out") == 1, "the out event fired " .. #T.events(a, "out") .. " times (markOut runs twice)")
	expect(Kit.Rounds.isPlaying(), "round ended while Ben is free")
	-- OUT players can't act
	local _, r = T.action(a, true)
	expect(r == "out", "OUT action " .. tostring(r))
	-- the OUT player can't be captured again
	expect(not T.suck(a), "captured an OUT player")
end)

test("slip: +5 per slip, capped at 20 per round", function()
	T.boot(25)
	local a = T.add("Ann")
	T.toRound()
	local ac = T.actor(a)
	for _ = 1, 4 do
		S.Scoring.slip(ac)
	end
	local s4 = Kit.Score.get(a)
	S.Scoring.slip(ac)
	expect(Kit.Score.get(a) == s4, "slip cap broken: " .. Kit.Score.get(a))
	expect(s4 == Config.Score.SlipCap, "4 slips = " .. s4)
	expect(ac.slips == 5, "slip count " .. ac.slips)
end)

test("haymaker: hit ragdolls 1.5 s, whiff ends the combo -> GASSED", function()
	T.boot(26)
	local a = T.add("Ann")
	T.toRound()
	T.setNozzle(T.den(28, 12), "HUNT", Vector3.new(1, 0, 0))
	T.place(a, T.den(80, 12)) -- far: a whiff
	T.actor(a).protectedUntil = 0
	local st = S.Nozzle.debugState()
	st.gauge, st.gaugeMax = 2, 2
	local res = T.attack("Haymaker", a)
	expect(#res.hit == 0, "hit from 52 studs")
	T.run(0.5)
	expect(T.nozzle().state == "GASSED", "whiff must end the combo: " .. T.nozzle().state)
	expect(#T.events(a, "gassed") >= 1, "no gassed event")
end)

test("latch rescue: denied far / while ragdolled / during a knockdown; works near the latch", function()
	T.boot(27)
	local a = T.add("Ann")
	local b = T.add("Ben")
	T.toRound()
	T.setNozzle(T.den(0, 0), "GASSED")
	S.Nozzle.setState("GASSED", 20)
	T.suck(a)
	local ok, why = S.Bin.tryRescue(b)
	expect(not ok and why == "far", "far: " .. tostring(why))
	T.place(b, S.Bin.latchPos())
	T.actor(b).ragdollUntil = Kit.Clock.now() + 1
	ok, why = S.Bin.tryRescue(b)
	expect(not ok and why == "notFree", "ragdolled: " .. tostring(why))
	T.actor(b).ragdollUntil = 0
	S.Nozzle.setState("KNOCKED_DOWN", 5)
	ok, why = S.Bin.tryRescue(b)
	expect(not ok and why == "down", "down: " .. tostring(why))
	S.Nozzle.setState("GASSED", 20)
	-- a tap shorter than 0.3 s does not open it; a 0.3 s hold does
	T.action(b, true)
	Kit.Test.run(0.2, 0.05)
	T.action(b, false)
	expect(T.actor(a).binned, "opened by a 0.2 s tap")
	T.action(b, true)
	Kit.Test.run(0.4, 0.05)
	T.action(b, false)
	expect(not T.actor(a).binned, "0.4 s hold did not open the latch")
	expect(T.actor(b).rescues == 1 and #T.events(a, "freed") == 1, "rescue credit / freed event")
	expect(a.attrs.KitLives == 2, "rescue cost a life")
end)

test("knockdown (KnockdownsToWin = 2 here): frees the bin with no clutch, flop 5 s, rage, glove dented", function()
	local saved = Config.KnockdownsToWin
	Config.KnockdownsToWin = 2
	local ok, err = pcall(function()
		T.boot(28)
		local a = T.add("Ann")
		local b = T.add("Ben")
		T.toRound()
		S.Nozzle.setState("BELL", 30)
		T.crank(b, 1, Config.Scaling[2].crank + 0.3)
		expect(T.glove(1).state == "armed", "not armed: " .. T.glove(1).state)
		T.suck(a)
		T.actor(a).binEndsAt = Kit.Clock.now() + 1
		local sb = Kit.Score.get(b)
		T.lure(1)
		expect(T.knockdowns() == 1 and attr("Knockdowns") == 1, "no knockdown")
		expect(T.nozzle().state == "KNOCKED_DOWN", "state " .. T.nozzle().state)
		expect(not T.actor(a).binned, "bin not opened by the knockdown")
		expect(Kit.Score.get(b) - sb == Config.Score.Knockdown, "rescuer got clutch/rescue on a knockdown: " .. (Kit.Score.get(b) - sb))
		expect(T.glove(1).state == "dented", "glove " .. T.glove(1).state)
		T.place(b, S.Gloves.crankPos(1))
		T.action(b, true)
		T.run(5.5)
		T.action(b, false)
		expect(T.glove(1).state == "dented", "a dented glove re-armed")
		expect(T.nozzle().state ~= "KNOCKED_DOWN", "never got up")
		expect(workspace.World.Den.NozzleRoot:GetAttribute("Rage") == true, "no rage after the get-up")
		expect(Kit.Rounds.isPlaying(), "round ended at 1 of 2")
	end)
	Config.KnockdownsToWin = saved
	expect(ok, tostring(err))
end)

test("team win: binned and OUT players get the NEW CHAMPION bonus and their payout", function()
	T.boot(29)
	local a = T.add("Ann")
	local b = T.add("Ben")
	local c = T.add("Cat")
	T.toRound()
	shield(c)
	-- Ann OUT
	for _ = 1, 2 do
		T.actor(a).protectedUntil = 0
		T.suck(a)
		T.actor(a).binEndsAt = Kit.Clock.now()
		T.run(0.25)
	end
	expect(T.actor(a).out, "Ann not out")
	T.suck(b)
	S.Nozzle.setState("BELL", 30)
	T.crank(c, 1, Config.Scaling[2].crank + 0.3)
	T.lure(1)
	Kit.Test.run(0.5, 0.1)
	expect(Kit.Test.lastReason() == "teamWin", "reason " .. tostring(Kit.Test.lastReason()))
	local lr = T.lastRound()
	for _, n in { "Ann", "Ben", "Cat" } do
		expect(lr.players[n].score >= Config.Score.NewChampion + Config.Score.Knockdown, n .. " score " .. lr.players[n].score)
		expect(lr.players[n].payout >= Config.Payout.Minimum, n .. " payout " .. lr.players[n].payout)
	end
end)

test("shrink: a binned player shrinks too; a late joiner after bell 2 starts Small with full lives", function()
	T.boot(30)
	local a = T.add("Ann")
	local b = T.add("Ben")
	T.toRound()
	T.suck(a)
	T.run(5)
	T.bell(2)
	expect(T.actor(a).size == "Small" and a.attrs.Size == "Small", "binned player size " .. tostring(a.attrs.Size))
	expect(T.actor(b).size == "Small", "free player size")
	local c = T.add("Cat")
	T.run(0.25)
	local ac = T.actor(c)
	expect(ac ~= nil and c.attrs.KitInRound == true, "late joiner not in the round")
	expect(ac.size == "Small" and c.attrs.Size == "Small", "late joiner size " .. tostring(c.attrs.Size))
	expect(c.attrs.KitLives == Config.Lives.perRound, "late joiner lives")
	expect(#T.events(c, "toast") >= 1, "no JoinedMid toast")
end)

test("SNIFF: 10 s camping in the sofa gap (Small) brings him to sniff; nose meter rises from 6 s", function()
	T.boot(31)
	local a = T.add("Ann")
	T.toRound()
	T.bell(2)
	T.run(3.5) -- the bell flex
	local gap = workspace.World.Den.Gaps.Sofa :: BasePart
	T.place(a, gap.Position)
	T.actor(a).protectedUntil = 0
	expect(S.Doors.inGap(T.pos(a)) ~= nil, "test spot is not in the gap")
	local sawNose, sniffed = false, false
	for _ = 1, 48 do
		T.place(a, gap.Position)
		T.run(0.25)
		if (a.attrs.Nose or 0) > 0 then
			sawNose = true
		end
		if T.nozzle().state == "SNIFF" then
			sniffed = true
			break
		end
	end
	expect(sawNose, "nose meter never rose")
	expect(sniffed, "no SNIFF after 12 s in the gap; state " .. T.nozzle().state)
end)

test("payout: an AFK player (score < 10) gets no minimum; a 10+ score gets at least 15", function()
	T.boot(32)
	local a = T.add("Ann")
	local b = T.add("Ben")
	T.toRound()
	shield(a)
	shield(b)
	S.Scoring.add(b, "Kernel", 10)
	local ba, bb = Kit.Currency.balance(a), Kit.Currency.balance(b)
	Kit.Rounds.endNow("forced")
	Kit.Test.step(0.25)
	expect(Kit.Currency.balance(a) - ba < Config.Payout.Minimum, "AFK got the minimum: " .. (Kit.Currency.balance(a) - ba))
	expect(Kit.Currency.balance(b) - bb == Config.Payout.Minimum, "score 10 payout " .. (Kit.Currency.balance(b) - bb))
end)

test("bell 2 applies the Bell2 lighting preset (World.Sky.Apply)", function()
	local Sky = require(SSS.Server.World.Sky) :: any
	local calls = {}
	local orig = Sky.Apply
	Sky.Apply = function(preset: string?)
		table.insert(calls, tostring(preset))
		return orig(preset)
	end
	local ok, err = pcall(function()
		T.boot(33)
		T.add("Ann")
		T.toRound()
		T.bell(2)
	end)
	Sky.Apply = orig
	expect(ok, tostring(err))
	expect(table.find(calls, "Bell2") ~= nil, "Sky.Apply('Bell2') never called; calls: " .. table.concat(calls, ","))
end)
