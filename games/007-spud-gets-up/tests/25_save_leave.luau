--!strict
-- 25_save_leave (S2): the rest pose and its cadence, the leave rule (decision 10), saves relative to a rest (decision
-- 11), rejoin bit for bit, mid-turn, and casual trust across sessions (decision 8). Pure: Profile + Verify.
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

local function climbing(): any
	return host({ free = true, turnSeen = true, turnDone = true, cakesEaten = { 1, 2, 3, 4, 5 } })
end

test("25 the rest pose: saved by rest id and offset, at most every 5 s", function()
	local H = climbing()
	local x0, _, rc = placeOn(H, "prologue.counter")
	play(H, 60)
	local S = H.S
	expect(S.lastRest.restId == "prologue.counter" and math.abs(S.lastRest.dx - (x0 - rc.x0)) < 0.2, string.format("rest %s dx %.3f at (%.2f, %.2f)", tostring(S.lastRest.restId), S.lastRest.dx, S.run.sim.cx, S.run.sim.cy))
	play(H, 60 * 6)
	expect(H.g.pose and H.g.pose.restId == "prologue.counter" and H.g.pose.trusted, "pose not written")
end)

test("25 leaving mid-fling lands where the chair would; withheld input counts as a fall", function()
	local H = climbing()
	placeOn(H, "prologue.counter")
	play(H, 60)
	poke(H, function(s)
		s.cy += 14
		s.cvx, s.cvy = 6, 20
	end)
	play(H, 6)
	local S = H.S
	local yAir = S.run.sim.cy
	Profile.leave(S, H.now)
	local r = Course.rest(S.course, H.g.pose.restId)
	expect(r and r.y + Tuning.RestHeight <= yAir and H.g.pose.restId ~= nil, "saved in the air")
	print(string.format("[25] quit at y %.1f, saved on %s (top %.1f)", yAir, H.g.pose.restId, r.y))
	-- withheld: a non-catcher rest with a catcher below; the leave comes 3 s after the last segment
	local W = climbing()
	local pick, catcher
	for _, rest in W.S.course.rests do
		local c = Course.catcherBelow(W.S.course, (rest.x0 + rest.x1) / 2, rest.y + Tuning.RestHeight)
		if not rest.catcher and rest.x1 - rest.x0 >= 5 and c and c ~= rest then
			pick, catcher = rest, c
			break
		end
	end
	expect(pick ~= nil, "no rest with a catcher below")
	local mid = (pick.x0 + pick.x1) / 2
	W.S.lastRest = { restId = pick.id, dx = mid - pick.x0, x = mid, y = pick.y + Tuning.RestHeight, c = 1, s = 0 }
	place(W, mid, pick.y + Tuning.RestHeight)
	Profile.leave(W.S, W.now + 3)
	expect(W.g.pose.restId == catcher.id, "withheld input kept " .. tostring(W.g.pose.restId))
end)

test("25 rejoin: the same blob builds the same sim, the client restores it bit for bit", function()
	local H = climbing()
	local px, py = placeOn(H, "prologue.counter")
	play(H, 60)
	Profile.leave(H.S, H.now)
	local R = host(H.g)
	local sync = Profile.sync(R.S)
	local client = Sim.new(House.course(sync.gen), House.simOpts(sync))
	Sim.restore(client, sync.cp)
	expect(Sim.digest(client) == Sim.digest(R.S.run.sim), "the client's sim differs")
	expect(math.abs(R.S.run.sim.cx - px) < 0.3 and R.S.run.sim.cy == py, "not back on the counter")
	expect(sync.block == R.S.run.block and sync.epoch == 1 and sync.phase == "Climb", "sync shape")
end)

test("25 a moved or deleted rest: the pose lands on the rest below, never higher", function()
	local H = climbing()
	local sx, sy = spot(H, "prologue.counter")
	H.g.pose = { restId = "prologue.gone", dx = 3, x = sx, y = sy + 20, c = 1, s = 0, trusted = true, trustY = 6 }
	local R = host(H.g)
	local r = Course.rest(R.S.course, R.S.lastRest.restId)
	expect(r and r.y + Tuning.RestHeight <= sy + 20 + 0.6 and R.S.run.sim.cy == r.y + Tuning.RestHeight, "not on a rest below")
end)

test("25 mid-turn rejoin: the turn plays again", function()
	local R = host({ free = true, cakesEaten = { 1, 2, 3, 4, 5 } })
	expect(R.S.phase == "Turn" and R.S.run.sim.frozen == 1, "the turn doesn't replay")
end)

test("25 casual: progress saves untrusted; a later verified session only counts again from where trust ended", function()
	local H = climbing()
	local _, _, counter = placeOn(H, "prologue.counter")
	play(H, 60)
	local vb = H.g.verifiedBest
	Verify.fixture(H.S.run, 1) -- a device that computes differently
	local _, _, high = placeOn(H, "zone2.Jam3") -- (a casual run's claim, adopted)
	play(H, 60)
	expect(H.S.run.casual and not H.S.trusted and H.g.verifiedBest == vb, "casual raised the verified best")
	expect(H.g.bestHeight >= high.y, "casual progress didn't count for the player")
	Profile.leave(H.S, H.now)
	expect(H.g.pose.trusted == false and H.g.pose.trustY == counter.y, "pose trust not saved")
	local R = host(H.g)
	expect(not R.S.trusted and R.S.run.verified, "session 2 trust")
	play(R, 120, function(i)
		return 3, 1.5 + (i % 2) * 0.1, false
	end)
	expect(R.g.verifiedBest == vb, "an untrusted pose raised the verified best")
	placeOn(R, "prologue.counter")
	play(R, 60)
	expect(R.S.trusted, "back at trustY didn't restore trust")
end)
