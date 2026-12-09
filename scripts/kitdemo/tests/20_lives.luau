--!strict
-- QA: server-authoritative lives 3 -> 2 -> 1 -> 0 -> OUT, driven through the demo's target expire hook.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")

local Demo = require(SSS.Server.Demo) :: any
Demo.Start({ manual = true })
local Kit = require(RS.Lib.Kit.Server) :: any
local T = Kit.Test

local function fresh()
	T.reset()
	Demo.Test.clear()
end

local function expireOne(h: any): boolean
	local id = Demo.Test.spawn(h)
	if not id then
		return false
	end
	return Demo.Test.expire(id)
end

test("lives 3 -> 2 -> 1 -> 0 then OUT: attributes, leaderstat and events", function()
	fresh()
	local a = T.addFake("Ann")
	local b = T.addFake("Ben")
	expect(T.toPhase("Playing", 30), "not playing")
	expect(a.attrs.KitLives == 3 and a.attrs.KitOut == false and a.stats.Lives == 3, "start lives")
	T.clearOutbox(a)
	for want = 2, 0, -1 do
		expect(expireOne(a), "expire failed at " .. want)
		expect(a.attrs.KitLives == want, "KitLives " .. tostring(a.attrs.KitLives) .. " want " .. want)
		expect(a.stats.Lives == want, "leaderstat Lives " .. tostring(a.stats.Lives))
		expect(Kit.Lives.get(a) == want, "Lives.get")
		expect((a.attrs.KitOut == true) == (want == 0), "KitOut at " .. want)
	end
	local lost = T.outbox(a, "LifeLost")
	expect(#lost == 3 and lost[1].lives == 2 and lost[2].lives == 1 and lost[3].lives == 0, "LifeLost payloads")
	expect(#T.outbox(a, "Out") == 1, "Out events " .. #T.outbox(a, "Out"))
	expect(#T.outbox(a, "TargetMiss") == 3, "TargetMiss remote not fired per miss")
	expect(Kit.Rounds.isPlaying(), "round ended while Ben is alive")
	expect(b.attrs.KitLives == 3, "Ben's lives changed")
end)

test("a duplicate lose event never double-counts", function()
	fresh()
	local a = T.addFake("Dup")
	expect(T.toPhase("Playing", 30), "not playing")
	local id = Demo.Test.spawn(a)
	expect(Demo.Test.expire(id), "first expire")
	expect(not Demo.Test.expire(id), "second expire of the same target counted")
	expect(a.attrs.KitLives == 2, "lives " .. tostring(a.attrs.KitLives))
	local ok1 = Kit.Lives.lose(a, "same-event")
	local ok2 = Kit.Lives.lose(a, "same-event")
	expect(ok1 == true and ok2 == false, "Lives.lose eventId dedupe")
	expect(a.attrs.KitLives == 1, "lives after dup " .. tostring(a.attrs.KitLives))
	expect(Kit.Lives.lose(a, "nan", 0 / 0) == false and a.attrs.KitLives == 1, "NaN amount accepted")
	expect(Kit.Lives.lose(a, "neg", -2) == false and a.attrs.KitLives == 1, "negative amount accepted")
	expect(Kit.Lives.add(a, 100) == 6, "Lives.add should cap at perRound * 2")
end)

test("a rejected lose (bad amount) doesn't burn its event id", function()
	fresh()
	local a = T.addFake("Burn")
	expect(T.toPhase("Playing", 30), "not playing")
	expect(Kit.Lives.lose(a, "hit:1", 0 / 0) == false, "NaN amount accepted")
	local ok = Kit.Lives.lose(a, "hit:1")
	expect(ok == true and a.attrs.KitLives == 2, "the valid retry of event hit:1 was swallowed (lives " .. tostring(a.attrs.KitLives) .. ")")
end)

test("targets fading on their own (round tick) cost lives", function()
	fresh()
	local a = T.addFake("Tick")
	expect(T.toPhase("Playing", 30), "not playing")
	local guard = 0
	while #Demo.Test.targets(a) == 0 and guard < 50 do
		guard += 1
		T.step(0.1)
	end
	local ids = Demo.Test.targets(a)
	expect(#ids >= 1, "no target spawned")
	local part = workspace.KitDemoTargets:FindFirstChild(ids[1])
	expect(part and part:GetAttribute("OwnerId") == a.id, "target part / owner attribute")
	local expiresAt = part:GetAttribute("ExpiresAt")
	expect(type(expiresAt) == "number" and expiresAt > Kit.Clock.now(), "ExpiresAt in the future")
	local before = a.attrs.KitLives
	T.run(expiresAt - Kit.Clock.now() + 0.2)
	expect(a.attrs.KitLives < before, "a faded target did not cost a life")
	expect(workspace.KitDemoTargets:FindFirstChild(ids[1]) == nil, "faded target part not removed")
end)

test("an OUT player can't score, gets no targets, and can't lose more lives", function()
	fresh()
	local a = T.addFake("Out")
	local b = T.addFake("Alive")
	expect(T.toPhase("Playing", 30), "not playing")
	for _ = 1, 3 do
		expireOne(a)
	end
	expect(Kit.Lives.isOut(a), "not out")
	Demo.Test.clear()
	T.run(3)
	expect(#Demo.Test.targets(a) == 0, "OUT player still gets targets")
	expect(Kit.Lives.lose(a, "late") == false and a.attrs.KitLives == 0, "lost a life while OUT")
	local sc = Kit.Score.get(a)
	local tb = Demo.Test.targets(b)
	if #tb > 0 then
		expect(not Demo.Test.hit(a, tb[1]), "OUT player hit someone else's target")
	end
	expect(Kit.Score.get(a) == sc, "OUT player's score changed")
	expect(Kit.Rounds.isPlaying(), "round ended while one player is alive")
end)

test("the round ends early (allOut) only when the last player goes out", function()
	fresh()
	local list = {}
	for i = 1, 4 do
		table.insert(list, T.addFake("P" .. i))
	end
	expect(T.toPhase("Playing", 30), "not playing")
	for i = 1, 3 do
		while not Kit.Lives.isOut(list[i]) do
			expireOne(list[i])
		end
		T.step(0.1)
		expect(Kit.Rounds.isPlaying(), "ended after " .. i .. " of 4 out")
	end
	local last = list[4]
	expireOne(last)
	expireOne(last)
	T.step(0.1)
	expect(Kit.Rounds.isPlaying(), "ended with the last player on 1 life")
	expireOne(last)
	T.step(0.1)
	expect(Kit.Rounds.phase() == "Results" and T.lastReason() == "allOut", "phase " .. Kit.Rounds.phase() .. " reason " .. tostring(T.lastReason()))
end)

test("leave + rejoin keeps lives; an OUT player who rejoins stays OUT", function()
	fresh()
	local a = T.addFake("Back", -7101)
	local b = T.addFake("Stay", -7102)
	local c = T.addFake("Quit", -7103)
	expect(T.toPhase("Playing", 30), "not playing")
	expireOne(a)
	T.removeFake(a)
	local a2 = T.addFake("Back", -7101)
	expect(a2.attrs.KitInRound == true and a2.attrs.KitLives == 2, "rejoin lives " .. tostring(a2.attrs.KitLives))
	for _ = 1, 3 do
		expireOne(c)
	end
	T.removeFake(c)
	local c2 = T.addFake("Quit", -7103)
	expect(c2.attrs.KitOut == true and c2.attrs.KitLives == 0, "OUT player came back alive")
	expect(Kit.Rounds.isPlaying(), "round ended")
	expect(b.attrs.KitLives == 3, "b changed")
end)

test("lives reset to 3 for the next round", function()
	fresh()
	local a = T.addFake("Next")
	expect(T.toPhase("Playing", 30), "not playing")
	for _ = 1, 3 do
		expireOne(a)
	end
	T.step(0.1)
	expect(Kit.Rounds.phase() == "Results", "not results")
	expect(T.toPhase("Playing", 40), "next round not started")
	expect(a.attrs.KitLives == 3 and a.attrs.KitOut == false and a.stats.Lives == 3, "lives not reset: " .. tostring(a.attrs.KitLives))
	T.reset()
end)
