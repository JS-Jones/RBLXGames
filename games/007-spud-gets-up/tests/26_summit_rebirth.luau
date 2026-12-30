--!strict
-- 26_summit_rebirth (S2): the test summit freezes the sim, Fastest Climb counts one clean session only (decision 12),
-- STAY thaws it, PLANT ME starts the next generation (pinned, one grey cake); ResetClimb and WIGGLE. Climbs are
-- scripted with pokes until the zone routes are recorded.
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

local function toClimb(): any
	local H = host()
	for i = 1, 5 do
		feedCake(H, i)
	end
	play(H, 60 * 12)
	return H
end

local function toSummit(H: any)
	placeOn(H, "prologue.counter", 4) -- over the start line
	play(H, 30)
	local sm = House.summit()
	local r = Course.restAt(H.S.course, (sm.x0 + sm.x1) / 2, sm.y + Tuning.RestHeight)
	assert(r, "no rest under the summit box")
	placeOn(H, r.id) -- (a scripted climb) onto the summit floor
	play(H, 10)
end

test("26 the summit freezes the sim and counts a clean one-session climb", function()
	local H = toClimb()
	toSummit(H)
	local S, g = H.S, H.g
	local sm = kinds(H, "Summit")
	expect(S.phase == "Summit" and S.run.sim.frozen == 2 and #sm == 1, "no summit")
	expect(sm[1].counted and sm[1].steps and sm[1].steps > 0 and g.bestSteps == sm[1].steps, "a clean climb didn't count")
	expect(g.summitThisGen and S.summitTrusted, "summit flags")
	print(string.format("[26] summit after %d steps", sm[1].steps))
	-- STAY A WHILE: a HOLD press after 12 s thaws the sim; the phase stays Summit
	play(H, 60 * 12)
	play(H, 2, function()
		return 3, 1.5, true
	end)
	expect(S.run.sim.frozen == 0 and S.phase == "Summit", "STAY")
end)

test("26 PLANT ME: Planting, then gen 1 pinned at the hearth with one grey cake; the keeps are kept", function()
	local H = toClimb()
	toSummit(H)
	local S, g = H.S, H.g
	local best, steps = g.bestHeight, g.bestSteps
	expect(Rebirth.allowed(S) == nil, "PLANT ME refused at the summit")
	Rebirth.reset(S, g)
	Flow.plant(S, H.now)
	expect(S.phase == "Planting", "no Planting")
	play(H, 60 * 4)
	expect(S.phase == "Prologue" and g.gen == 1 and S.run.sim.pinned == 1 and S.run.sim.nCakes == 1, "gen 1 start")
	expect(g.verifiedRebirths == 1 and g.bestHeight == best and g.bestSteps == steps and g.turnSeen and #g.gardenPlants == 1, "keeps")
	local rs = kinds(H, "Restart")
	expect(#rs >= 1 and rs[#rs].why == "rebirth" and rs[#rs].gen == 1 and rs[#rs].epoch > 1, "no rebirth Restart")
	expect(Sim.digest(H.client) == Sim.digest(S.run.sim), "the client didn't follow the rebirth")
	expect(Rebirth.allowed(S) == "busy", "PLANT ME allowed outside the summit")
end)

test("26 a reset or a WIGGLE voids the Fastest Climb; a reset starts a new one", function()
	local H = toClimb()
	placeOn(H, "prologue.counter", 4)
	play(H, 30)
	local S = H.S
	expect(S.climb and S.climb.clean, "no climb")
	-- WIGGLE needs 90 s of trying without moving
	local ok, why = Flow.wiggle(S)
	expect(not ok and why == "moving", "wiggle allowed at once: " .. tostring(why))
	placeOn(H, "prologue.counter")
	play(H, 60 * 95, function(i)
		return 3 + (i % 7) * 0.05, 1.5, false
	end)
	ok, why = Flow.wiggle(S)
	expect(ok, "wiggle refused: " .. tostring(why))
	expect(S.climb and not S.climb.clean, "wiggle didn't void the climb")
	toSummit(H)
	local sm = kinds(H, "Summit")
	expect(#sm == 1 and not sm[1].counted and H.g.bestSteps == 0, "a wiggled climb counted")
	-- reset: back to the hearth, a new climb may start
	H.now += 10
	local ok2 = Flow.reset(S, H.now)
	expect(ok2 and S.phase == "Climb" and S.climbAllowed and S.run.sim.cx == S.course.chair.x, "reset")
	expect(kinds(H, "Restart")[#kinds(H, "Restart")].why == "reset", "reset Restart")
	expect(not Flow.reset(S, H.now + 1), "reset not rate limited")
end)
