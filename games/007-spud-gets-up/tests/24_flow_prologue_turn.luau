--!strict
-- 24_flow_prologue_turn (S2): pinned at the hearth, the first cake frees the chair (the sim rule), the last starts the
-- turn on the same step on both sides, the turn ends by the sim rule, then the climb. Cakes are "pushed" by a poke
-- on both sims (a scripted stand-in until the prologue route is recorded).
-- (shared S2 test helper, the same in tests 24-26) a session driven by a client sim that plays honestly; "poke"
-- changes both sims the same way (a scripted stand-in for routes that aren't recorded yet)
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local Fork = RS.Shared.Fork
local Sim = require(Fork.Sim) :: any
local Course = require(Fork.Course) :: any
local Tuning = require(Fork.Tuning) :: any
local House = require(Fork.House) :: any
local GameF = SSS.Server.Game
local Verify = require(GameF.Verify) :: any
local Profile = require(GameF.Profile) :: any
local Observe = require(GameF.Observe) :: any
local Flow = require(GameF.Flow) :: any
local Rebirth = require(GameF.Rebirth) :: any

local function host(blob: { [string]: any }?, now: number?): any
	local g = if blob and blob.v then blob else Profile.defaults()
	if blob and not blob.v then
		for k, v in blob do
			g[k] = v
		end
	end
	local H: any = { g = g, ev = {}, now = now or 0, saves = 0 }
	H.S = Profile.open(-1, g, H.now, function(p)
		table.insert(H.ev, p)
		if p.kind == "Restart" then
			if p.why == "rebirth" then
				H.client = Sim.new(House.course(p.gen))
			end
			Sim.restore(H.client, p.cp)
			Sim.takeInputLog(H.client)
		end
	end)
	H.client = Sim.new(H.S.course)
	Sim.restore(H.client, Sim.checkpoint(H.S.run.sim))
	return H
end

local function sendLog(H: any)
	local S, client = H.S, H.client
	local log = Sim.takeInputLog(client)
	if #log.x == 0 or S.phase == "Planting" then
		return
	end
	local claim = Sim.checkpoint(client)
	table.insert(claim, S.run.epoch)
	S.now = H.now
	local v = Verify.submit(S.run, log.start, log.x, log.y, log.h, claim, H.now)
	if v.correction then
		Sim.restore(client, v.correction)
	end
	Flow.afterSubmit(S)
	if Observe.tick(S, H.now) or S.saveNow then
		S.saveNow = false
		Profile.write(S)
		H.saves += 1
	end
	return v
end

-- play n blocks of input f(i) -> (ax, ay, hold), sending a segment every 60 blocks and at the end
local function play(H: any, n: number, f: ((number) -> (number, number, boolean))?)
	for i = 1, n do
		local ax, ay, hold = 3, 1.5, false
		if f then
			ax, ay, hold = f(i)
		end
		Sim.setInput(H.client, ax, ay, hold)
		for _ = 1, Tuning.InputEvery do
			Sim.step(H.client)
		end
		if i % 60 == 0 or i == n then
			sendLog(H)
			H.now += 1
			Flow.tick(H.S, H.now)
		end
	end
end

local function poke(H: any, fn: (any) -> ())
	fn(H.S.run.sim)
	fn(H.client)
end

local function feedCake(H: any, i: number)
	poke(H, function(s)
		local b = (i - 1) * 8
		local t = s.t
		s.cakes[b + 1] = s.cx + t.MouthX * s.cc - t.MouthY * s.cs
		s.cakes[b + 2] = s.cy + t.MouthX * s.cs + t.MouthY * s.cc
		s.cakes[b + 3], s.cakes[b + 4] = 0, 0
	end)
	play(H, 2)
end

local function kinds(H: any, kind: string): { any }
	local out = {}
	for _, e in H.ev do
		if e.kind == kind then
			table.insert(out, e)
		end
	end
	return out
end

local function place(H: any, x: number, y: number)
	poke(H, function(s)
		Sim.place(s, x, y, 1, 0)
	end)
end
-- a standing spot on a named rest: 2.5 inside its ends, as far from any cake as possible (layout edits can't break it)
local function spot(H: any, id: string): (number, number, any)
	local c = H.S.course
	local r = Course.rest(c, id)
	assert(r, "no rest " .. id)
	local lo, hi = r.x0 + 2.5, r.x1 - 2.5
	if lo > hi then
		lo, hi = (r.x0 + r.x1) / 2, (r.x0 + r.x1) / 2
	end
	local best, bestD = (lo + hi) / 2, -1
	local x = lo
	while x <= hi + 1e-9 do
		local d = math.huge
		for _, k in c.cakes do
			if math.abs(k.y - r.y) < 4 then
				d = math.min(d, math.abs(k.x - x))
			end
		end
		if d > bestD + 1e-9 then
			best, bestD = x, d
		end
		x += 0.5
	end
	if bestD == math.huge then
		best = (lo + hi) / 2
	end
	return best, r.y + Tuning.RestHeight, r
end

local function placeOn(H: any, id: string, lift: number?): (number, number, any)
	local x, y, r = spot(H, id)
	place(H, x, y + (lift or 0))
	return x, y, r
end
local _ = { Course, Rebirth, kinds, place, feedCake, placeOn }

test("24 a new player: Prologue, pinned at the hearth start, five cakes", function()
	local H = host()
	local S = H.S
	expect(S.phase == "Prologue" and S.run.sim.pinned == 1 and S.run.sim.nCakes == 5, "start state")
	expect(S.run.sim.cx == S.course.chair.x and S.run.sim.cy == S.course.chair.y, "not at the hearth start")
	play(H, 120)
	expect(S.run.sim.cx == S.course.chair.x and S.run.verified, "the pinned chair moved or lost verification")
end)

test("24 the first cake frees the chair; the last starts the turn; the turn ends by the rule; then the climb", function()
	local H = host()
	local S, g = H.S, H.g
	feedCake(H, 1)
	expect(g.free and S.run.sim.pinned == 0 and H.client.pinned == 0 and #g.cakesEaten == 1, "roots not out")
	expect(#kinds(H, "Cake") == 1 and S.phase == "Prologue", "cake event / phase")
	for i = 2, 5 do
		feedCake(H, i)
	end
	expect(S.phase == "Turn" and S.run.sim.frozen == 1 and H.client.frozen == 1, "no turn after the last cake")
	expect(S.run.sim.frozenAt == H.client.frozenAt, "the freeze step differs")
	play(H, 60 * 5)
	expect(S.phase == "Turn", "the first turn ended before 10 s")
	play(H, 60 * 7)
	expect(S.phase == "Climb" and g.turnDone and g.turnSeen and S.run.verified, "the turn didn't end at 11 s")
	local phases = {}
	for _, e in kinds(H, "Phase") do
		table.insert(phases, e.phase)
	end
	expect(table.concat(phases, ",") == "Turn,Climb", "phases: " .. table.concat(phases, ","))
	expect(Sim.digest(S.run.sim) == Sim.digest(H.client), "client and server differ")
end)

test("24 a seen turn skips with a HOLD press after 0.5 s; later generations have one grey cake", function()
	local H = host({ gen = 1, turnSeen = true })
	local S = H.S
	expect(S.run.sim.nCakes == 1 and S.course.cakes[1].kind == "grey", "gen 1 cakes")
	feedCake(H, 1)
	expect(S.phase == "Turn", "no turn")
	play(H, 40)
	play(H, 2, function()
		return 3, 1.5, true
	end)
	expect(S.phase == "Climb", "a seen turn didn't skip")
end)

test("24 the start line starts a Fastest Climb only in a session that saw the turn", function()
	local H = host()
	for i = 1, 5 do
		feedCake(H, i)
	end
	play(H, 60 * 12)
	expect(H.S.phase == "Climb" and H.S.climbAllowed, "climb not allowed after the turn")
	placeOn(H, "prologue.counter", 4) -- a hop over the counter (base above the start line)
	play(H, 2)
	expect(#kinds(H, "StartLine") == 1 and H.S.climb and H.S.climb.clean, "no start line")
	-- a rejoin in the climb: no timer for that climb
	local R = host({ gen = 0, free = true, turnSeen = true, turnDone = true, cakesEaten = { 1, 2, 3, 4, 5 } })
	expect(R.S.phase == "Climb" and not R.S.climbAllowed, "a rejoined climb may start a timer")
end)
