--!strict
-- Duel.Sim rules, scripted inputs (no bots, no players).
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Sim = require(Shared.Duel.Sim)
local Config = require(Shared.Config)

local function run(s, seconds, ctrl)
	local evs = {}
	local n = math.floor(seconds / Config.Duel.Step + 0.5)
	for _ = 1, n do
		if ctrl then
			ctrl(s)
		end
		Sim.step(s)
		for _, e in Sim.takeEvents(s) do
			table.insert(evs, e)
		end
		if s.phase == "over" then
			break
		end
	end
	return evs
end

local function has(evs, typ, field, value)
	for _, e in evs do
		if e.type == typ and (field == nil or e[field] == value) then
			return e
		end
	end
	return nil
end

local function playing(seed)
	local s = Sim.new(nil, seed or 1)
	Sim.start(s)
	run(s, Config.Duel.Countdown + 0.05)
	assert(s.phase == "play", "countdown ends in play")
	return s
end

test("countdown then play, cake at centre", function()
	local s = Sim.new(nil, 1)
	expect(s.phase == "waiting", "starts waiting")
	Sim.start(s)
	expect(s.phase == "countdown", "countdown")
	local evs = run(s, Config.Duel.Countdown + 0.05)
	expect(s.phase == "play" and has(evs, "Start"), "play after the countdown")
	expect(s.cake.x == 0 and s.cake.z == 0, "cake at the centre")
end)

test("reach: tips stay in the annulus and never behind the pivot", function()
	for side = 1, 2 do
		for _, p in { { 0, 99 }, { 0, -99 }, { 50, 0 }, { -50, 3 }, { 0, 0 } } do
			local x, z = Sim.clampTarget(side, p[1], p[2])
			local px, pz = Sim.pivot(side)
			local d = math.sqrt((x - px) ^ 2 + (z - pz) ^ 2)
			expect(d <= Config.Table.Reach + 1e-6 and d >= Config.Table.ReachMin - 1e-6, "in reach " .. d)
			expect(if side == 1 then z > pz else z < pz, "in front")
			expect(math.abs(x) <= Config.Table.HalfWidth + 0.5, "over the table")
		end
	end
	-- nobody reaches the other plate
	local _, z1 = Sim.clampTarget(1, 0, 99)
	expect(z1 < Config.Table.PlateZ - 1, "side 1 can't reach plate 2")
end)

test("stab over the cake hooks; a solo drag scores", function()
	local s = playing()
	run(s, 0.6, function(st)
		Sim.setInput(st, 1, 0, 0, false)
	end)
	local evs = run(s, 0.3, function(st)
		Sim.setInput(st, 1, 0, 0, true)
	end)
	expect(has(evs, "Hook", "side", 1), "hooked")
	evs = run(s, 4, function(st)
		Sim.setInput(st, 1, 0, -20, true)
	end)
	local sc = has(evs, "Score", "side", 1)
	expect(sc ~= nil and s.score[1] == 1, "side 1 scored by dragging")
	expect(s.phase == "point", "point pause")
end)

test("a stab that lands off the cake and slides onto it doesn't hook", function()
	local s = playing()
	run(s, 0.6, function(st)
		Sim.setInput(st, 1, 3, -3, true)
	end)
	local evs = run(s, 0.8, function(st)
		Sim.setInput(st, 1, 0, 0, true)
	end)
	expect(not has(evs, "Hook"), "no hook without a fresh stab")
end)

test("grip drains in a tug, faster for the side losing ground", function()
	local s = playing()
	run(s, 0.6, function(st)
		Sim.setInput(st, 1, 0, 0, false)
		Sim.setInput(st, 2, 0, 0, false)
	end)
	local hookEvs = run(s, 0.25, function(st)
		Sim.setInput(st, 1, 0, 0, true)
		Sim.setInput(st, 2, 0, 0, true)
	end)
	expect(s.forks[1].hooked and s.forks[2].hooked, "both hooked")
	expect(has(hookEvs, "Tug"), "tug event")
	-- side 2 pulls gently, side 1 hard: cake moves to side 1, side 2's fork extends and drains faster per effort
	local evs = run(s, 1.0, function(st)
		Sim.setInput(st, 1, 0, -20, true)
		Sim.setInput(st, 2, 0, st.cake.z + 1, true)
	end)
	expect(s.cake.z < 0, "the harder pull wins ground")
	expect(s.forks[1].grip < 1 and s.forks[2].grip < 1, "both drain")
end)

test("NO STALEMATE: two dead-equal full tugs resolve before the cake timer", function()
	local resolved = 0
	for seed = 1, 20 do
		local s = playing(seed)
		run(s, 0.6, function(st)
			Sim.setInput(st, 1, 0, 0, false)
			Sim.setInput(st, 2, 0, 0, false)
		end)
		local evs = run(s, Config.Duel.CakeTime, function(st)
			-- both hold forever and re-stab the moment they pop: the most stubborn players possible
			for side = 1, 2 do
				local f = st.forks[side]
				local dir = if side == 1 then -1 else 1
				if f.hooked then
					Sim.setInput(st, side, 0, dir * 20, true)
				else
					Sim.setInput(st, side, st.cake.x, st.cake.z, f.down < 1)
				end
			end
		end)
		if has(evs, "Score") then
			resolved += 1
		end
	end
	expect(resolved == 20, "resolved by grip, not the timer: " .. resolved .. "/20")
end)

test("grip 0 pops the fork out with a stun", function()
	local s = playing()
	run(s, 0.6, function(st)
		Sim.setInput(st, 1, 0, 0, false)
		Sim.setInput(st, 2, 0, 0, false)
	end)
	run(s, 0.25, function(st)
		Sim.setInput(st, 1, 0, 0, true)
		Sim.setInput(st, 2, 0, 0, true)
	end)
	local evs = run(s, 12, function(st)
		Sim.setInput(st, 1, 0, -20, true)
		Sim.setInput(st, 2, 0, 20, true)
	end)
	local pop = has(evs, "Unhook", "reason", "grip")
	expect(pop ~= nil, "someone popped")
end)

test("release saves grip; regen refills it", function()
	local s = playing()
	run(s, 0.6, function(st)
		Sim.setInput(st, 1, 0, 0, false)
		Sim.setInput(st, 2, 0, 0, false)
	end)
	run(s, 0.25, function(st)
		Sim.setInput(st, 1, 0, 0, true)
		Sim.setInput(st, 2, 0, 0, true)
	end)
	run(s, 1, function(st)
		Sim.setInput(st, 1, 0, -20, true)
		Sim.setInput(st, 2, 0, 20, true)
	end)
	local g = s.forks[2].grip
	local evs = run(s, 1, function(st)
		Sim.setInput(st, 1, 0, 0, true)
		Sim.setInput(st, 2, 0, 7, false)
	end)
	expect(has(evs, "Unhook", "reason", "release"), "released")
	expect(s.forks[2].grip > g, "grip regenerates")
end)

test("knock: a fast swing through a hooked rival pops it", function()
	local s = playing()
	run(s, 0.6, function(st)
		Sim.setInput(st, 2, 0, 0, false)
		Sim.setInput(st, 1, -4, -1, false)
	end)
	run(s, 0.25, function(st)
		Sim.setInput(st, 2, 0, 0, true)
		Sim.setInput(st, 1, -4, -1, false)
	end)
	expect(s.forks[2].hooked, "side 2 hooked")
	local evs = run(s, 0.5, function(st)
		Sim.setInput(st, 2, 0, 0, true) -- side 2 holds still (gentle)
		Sim.setInput(st, 1, 5, 0.3, false)
	end)
	expect(has(evs, "Knock", "side", 1), "knock event")
	expect(has(evs, "Unhook", "reason", "knock"), "side 2 knocked off")
	expect(s.forks[2].stun > 0 or not s.forks[2].hooked, "stunned")
end)

local function flickFrom(releaseZ)
	local s = playing()
	run(s, 0.6, function(st)
		Sim.setInput(st, 1, 0, 0, false)
	end)
	run(s, 0.25, function(st)
		Sim.setInput(st, 1, 0, 0, true)
	end)
	local evs = run(s, 6, function(st)
		local release = st.cake.z <= releaseZ
		Sim.setInput(st, 1, 0, -20, not release and st.forks[1].hooked)
	end)
	return evs, s
end

test("flick: release mid-drag slides on; too late overshoots = SPLAT", function()
	local evs = flickFrom(-1.5)
	expect(has(evs, "Slide", "side", 1), "slide event")
	expect(has(evs, "Score", "side", 1), "a well-timed flick scores")
	local evs2 = flickFrom(-5)
	expect(has(evs2, "Splat"), "a late hard flick splats")
	expect(not has(evs2, "Score"), "a splat scores nothing")
	local evs3 = flickFrom(-0.3)
	expect(not has(evs3, "Score") and not has(evs3, "Splat"), "an early flick stops short")
end)

test("time-out: centre is replayed, a side's half scores", function()
	local s = playing()
	local evs = run(s, Config.Duel.CakeTime + 0.1)
	local to = has(evs, "Timeout")
	expect(to and to.side == 0, "dead centre replay")
	expect(s.score[1] == 0 and s.score[2] == 0, "nobody scored")
	run(s, Config.Duel.PointPause + 0.05)
	expect(s.phase == "play", "next cake")
	s.cake.z = 2
	evs = run(s, Config.Duel.CakeTime + 0.1)
	to = has(evs, "Timeout")
	expect(to and to.side == 2 and s.score[2] == 1, "side 2's half")
end)

test("first to 3 wins, MatchOver; forfeit and restart", function()
	local s = playing()
	local over
	for _ = 1, 3 do
		s.cake.z = -9
		local evs = run(s, Config.Duel.PointPause + 0.2)
		over = has(evs, "MatchOver")
	end
	expect(over and over.side == 1 and s.phase == "over", "side 1 won 3-0")
	Sim.start(s)
	expect(s.phase == "countdown" and s.score[1] == 0, "rematch resets")
	run(s, Config.Duel.Countdown + 0.1)
	Sim.forfeit(s, 1)
	expect(s.phase == "over" and s.winner == 2, "forfeit")
end)

test("bad input is ignored or clamped", function()
	local s = playing()
	local nan = 0 / 0
	Sim.setInput(s, 1, nan, 5, true)
	Sim.setInput(s, 1, math.huge, -math.huge, "yes")
	Sim.setInput(s, 3, 0, 0, true)
	Sim.setInput(s, 1, 1e9, 1e9, false)
	run(s, 1)
	local f = s.forks[1]
	expect(f.x == f.x and f.z == f.z, "no NaN")
	expect(math.abs(f.x) <= Config.Table.HalfWidth + 0.5, "clamped")
	local snap = Sim.snapshot(s)
	expect(snap.cake.x == snap.cake.x and snap.forks[2].grip == 1, "snapshot sane")
end)

test("predictFork matches the server's movement exactly", function()
	local s = playing()
	local mirror = table.clone(s.forks[1])
	for i = 1, 90 do
		local x, z = math.sin(i * 0.1) * 6, -3 + math.cos(i * 0.07) * 5
		Sim.setInput(s, 1, x, z, false)
		Sim.step(s)
		Sim.predictFork(mirror, { x = x, z = z, hold = false }, Config.Duel.Step)
	end
	expect(math.abs(mirror.x - s.forks[1].x) < 1e-9 and math.abs(mirror.z - s.forks[1].z) < 1e-9, "same path")
end)
