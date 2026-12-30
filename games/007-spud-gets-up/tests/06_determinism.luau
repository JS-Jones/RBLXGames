--!strict
-- 06_determinism: energy stays bounded, same input = same result, checkpoint/restore and replay are exact (step 6).
local RS = game:GetService("ReplicatedStorage")
local Fork = RS.Shared.Fork
local Sim = require(Fork.Sim)
local Course = require(Fork.Course)
local Collide = require(Fork.Collide)
local Tuning = require(Fork.Tuning)

local function lcg(seed: number): () -> number
	local s = seed
	return function()
		s = (s * 1103515245 + 12345) % 2147483648
		return s / 2147483648
	end
end

-- a random but player-like input stream: the aim drifts toward random targets, HOLD toggles now and then
local function randomRun(s: any, rnd: () -> number, blocks: number, onBlock: ((number) -> ())?)
	local ax, ay = s.dx, s.dy
	local tx, ty, hold = ax, ay, false
	for b = 1, blocks do
		if rnd() < 0.05 then
			tx, ty = (rnd() * 2 - 1) * 9, (rnd() * 2 - 1) * 9
		end
		if rnd() < 0.04 then
			hold = not hold
		end
		ax += (tx - ax) * 0.2
		ay += (ty - ay) * 0.2
		Sim.setInput(s, ax, ay, hold)
		for _ = 1, Tuning.InputEvery do
			Sim.step(s)
		end
		if onBlock then
			onBlock(b)
		end
	end
end

local function isNan(x: number): boolean
	return x ~= x
end

test("energy never explodes: 40 random 20 s runs on the test course stay within the caps, finite, outside terrain", function()
	local c = Course.get("test")
	local maxChair, maxRel, nans, inside, steps = 0, 0, 0, 0, 0
	local passiveRise = 0
	local restless = 0
	for run = 1, 40 do
		local o = c.obstacles[(run - 1) % #c.obstacles + 1]
		local start = table.clone(c)
		start.chair, start.aim = o.chair, o.aim
		local s = Sim.new(start, { mode = o.mode })
		local rnd = lcg(run * 7919)
		randomRun(s, rnd, 60 * 20, function()
			steps += Tuning.InputEvery
			maxChair = math.max(maxChair, math.sqrt(s.cvx * s.cvx + s.cvy * s.cvy))
			maxRel = math.max(maxRel, math.sqrt((s.tvx - s.cvx) ^ 2 + (s.tvy - s.cvy) ^ 2))
			if isNan(s.cx) or isNan(s.cy) or isNan(s.tx) or isNan(s.ty) or isNan(s.cc) then
				nans += 1
			end
			for _, ci in s.t.ChairCircles do
				local x = s.cx + ci.x * s.cc - ci.y * s.cs
				local y = s.cy + ci.x * s.cs + ci.y * s.cc
				if Collide.inside(s.world, x, y, 0.05) then
					inside += 1
				end
			end
		end)
		-- passive phase: let go and put the aim where the fork really is, then hold it still: with no input (no aim
		-- held away from the fork), energy can only drain
		local ax, ay = s.tx - s.cx, s.ty - s.cy
		for _ = 1, 60 do
			Sim.setInput(s, ax, ay, false)
			for _ = 1, 4 do
				Sim.step(s)
			end
		end
		local e0 = Sim.energy(s)
		for _ = 1, 60 * 5 do
			Sim.setInput(s, ax, ay, false)
			for _ = 1, 4 do
				Sim.step(s)
			end
			local e = Sim.energy(s)
			passiveRise = math.max(passiveRise, e - e0)
			e0 = math.min(e0, e)
		end
		local ke = 0.5 * (s.cvx * s.cvx + s.cvy * s.cvy) + 0.5 * (s.tvx * s.tvx + s.tvy * s.tvy) * Tuning.TipMass
		if s.chairTouch == 1 and ke > 0.5 then
			restless += 1
		end
	end
	print(string.format("[energy] %d steps: max chair speed %.1f (cap %d), max tip speed rel. chair %.1f (cap %d), NaN %d, chair circles inside terrain %d, largest energy rise with no input %.2f (1 stud of chair height = %d), touching chairs still moving after 5 s %d", steps, maxChair, Tuning.ChairSpeedCap, maxRel, Tuning.TipSpeedCap, nans, inside, passiveRise, Tuning.ChairMass * Tuning.Gravity, restless))
	expect(nans == 0, "NaN state")
	expect(maxChair <= Tuning.ChairSpeedCap + 1e-6 and maxRel <= Tuning.TipSpeedCap + 1e-6, "speed caps broken")
	expect(inside == 0, "the chair sank into terrain")
	-- the servo settling onto a held aim (a chair landing on its own fork bounces a little) stays under two studs of
	-- chair height; nothing gains energy on its own beyond that
	expect(passiveRise < 2 * Tuning.ChairMass * Tuning.Gravity, "energy rose with no input: " .. passiveRise)
	expect(restless == 0, restless .. " resting chairs never came to rest")
end)

test("same input, same result: two sims fed the same stream hash identically", function()
	local c = Course.get("test")
	local a, b = Sim.new(c), Sim.new(c)
	randomRun(a, lcg(42), 60 * 30)
	randomRun(b, lcg(42), 60 * 30)
	print(string.format("[det] hash after 30 s: %s vs %s", tostring(Sim.hash(a)), tostring(Sim.hash(b))))
	expect(Sim.hash(a) == Sim.hash(b), "different results for the same input")
	local ca, cb = Sim.checkpoint(a), Sim.checkpoint(b)
	for i = 1, #ca do
		expect(ca[i] == cb[i], "checkpoint field " .. i .. " differs")
	end
end)

test("checkpoint and restore are exact: a restored sim continues bit for bit", function()
	local c = Course.get("test")
	local a = Sim.new(c)
	randomRun(a, lcg(7), 60 * 10)
	local cp = Sim.checkpoint(a)
	expect(#cp == Sim.checkpointSize(a), "checkpoint size mismatch")
	local b = Sim.new(c)
	Sim.restore(b, cp)
	local r1, r2 = lcg(99), lcg(99)
	randomRun(a, r1, 60 * 10)
	randomRun(b, r2, 60 * 10)
	expect(Sim.hash(a) == Sim.hash(b), "restore diverged")
end)

test("replay: the input log from a checkpoint reproduces the end state exactly", function()
	local c = Course.get("test")
	local a = Sim.new(c)
	randomRun(a, lcg(3), 60 * 5)
	local cp = Sim.checkpoint(a)
	Sim.takeInputLog(a)
	randomRun(a, lcg(4), 60 * 20)
	local log = Sim.takeInputLog(a)
	local b = Sim.new(c)
	Sim.restore(b, cp)
	expect(log.start == cp[5] // Tuning.InputEvery, "log start block mismatch")
	Sim.replay(b, log, #log.x)
	print(string.format("[det] replayed %d blocks: hash %s vs %s", #log.x, tostring(Sim.hash(a)), tostring(Sim.hash(b))))
	expect(Sim.hash(a) == Sim.hash(b), "replay diverged")
end)

test("frame drops: advance() caps the steps per frame and keeps the render state interpolated", function()
	local c = Course.get("test")
	local s = Sim.new(c)
	local n = Sim.advance(s, 1.0) -- a one-second hitch
	expect(n == Tuning.MaxStepsPerFrame, "steps per frame not capped: " .. n)
	local total = 0
	for _ = 1, 120 do
		total += Sim.advance(s, 1 / 60)
	end
	local r = Sim.render(s)
	expect(math.abs(total - 480) <= 1, "60 fps should give 4 steps per frame: " .. total)
	expect(r.chairX == r.chairX and r.tipY == r.tipY, "render state not finite")
	-- interpolation: half a step of leftover time puts the render pose between the last two steps
	Sim.advance(s, Tuning.Step * 0.5)
	r = Sim.render(s)
	local px = s.prev.cx
	expect((r.chairX - px) * (r.chairX - s.cx) <= 1e-12, "render pose not between the last two steps")
end)

test("a tuned sim is flagged in its checkpoint", function()
	local c = Course.get("test")
	local s = Sim.new(c)
	expect(Sim.checkpoint(s)[2] == 0, "fresh sim flagged")
	Sim.setTuning(s, { DriveOmega = 25 })
	expect(Sim.checkpoint(s)[2] == 1, "tuned sim not flagged")
end)

---------------------------------------------------------------- S1: the Tuning.Id 3 layout and the sim rules
local function box(id: string, x0: number, y0: number, x1: number, y1: number, class: string?, surface: string?): any
	return { id = id, class = class or "grip", surface = surface or "wood", points = { { x0, y0 }, { x1, y0 }, { x1, y1 }, { x0, y1 } } }
end

local function blocks(s: any, n: number, ax: number, ay: number, hold: boolean, evs: { any }?)
	for _ = 1, n do
		Sim.setInput(s, ax, ay, hold)
		for _ = 1, Tuning.InputEvery do
			Sim.step(s)
		end
		for _, e in Sim.takeEvents(s) do
			if evs then
				table.insert(evs, e)
			end
		end
	end
end

local function kinds(evs: { any }): string
	local k = {}
	for _, e in evs do
		table.insert(k, e.kind)
	end
	return table.concat(k, ",")
end

test("S1 layout: Id 3 header, static polygons carry nothing, 4 numbers per dynamic polygon", function()
	local polys = { box("floor", -20, -2, 400, 0) }
	for i = 1, 200 do
		table.insert(polys, box("p" .. i, 30 + i * 2, 10, 31 + i * 2, 12))
	end
	local small = Course.load({ name = "s", polys = { box("floor", -20, -2, 400, 0) }, cakes = { { 6, 0.5 } } })
	local big = Course.load({ name = "b", polys = polys, cakes = { { 6, 0.5 } } })
	table.insert(polys, box("rot1", 10, 6, 12, 8, "rot", "rot"))
	table.insert(polys, box("spring1", 14, 6, 16, 8, "spring", "spring"))
	local dyn = Course.load({ name = "d", polys = polys, cakes = { { 6, 0.5 } } })
	local a, b, d = Sim.new(small), Sim.new(big), Sim.new(dyn)
	expect(Sim.checkpointSize(a) == Sim.checkpointSize(b), "static polygons grew the checkpoint")
	expect(Sim.checkpointSize(d) == Sim.checkpointSize(a) + 8, "dynamic records are not 4 numbers each")
	local cp = Sim.checkpoint(d)
	expect(cp[1] == 3 and Tuning.Id == 3 and cp[4] == 2 and #cp == Sim.checkpointSize(d), "header wrong")
	expect(Sim.index.stepN == 5 and cp[Sim.index.cy] == d.cy, "Sim.index wrong")
	print(string.format("[S1] checkpoint: %d numbers with 1 or 201 static polygons, %d with 2 dynamic", #Sim.checkpoint(a), #cp))
end)

test("S1 rot record: a rot dig times out from its record, and restore continues bit for bit", function()
	local c = Course.load({ name = "rot", polys = { box("floor", -20, -2, 60, 0), box("rot", 4, 0, 12, 1, "rot", "rot") } })
	local s = Sim.new(c)
	local evs = {}
	blocks(s, 30, 5, -1.5, false, evs)
	blocks(s, 6, 5, -1.5, true, evs)
	expect(s.dug == 1 and s.world.kind[s.digPoly] == "rot", "no rot dig: " .. kinds(evs))
	local k = s.dynIx[s.digPoly]
	local cp = Sim.checkpoint(s)
	local t = Sim.new(c)
	Sim.restore(t, cp)
	blocks(s, 120, 5, -1.5, true, evs)
	blocks(t, 120, 5, -1.5, true)
	expect(Sim.digest(s) == Sim.digest(t), "restore diverged")
	expect(string.find(kinds(evs), "Crumble") ~= nil and string.find(kinds(evs), "Unplant") ~= nil, "rot never let go: " .. kinds(evs))
	expect(k ~= nil and s.dynS[(k - 1) * 4 + 1] == 0 or s.dynS[(k - 1) * 4 + 2] > 0, "the rot record isn't counting")
end)

test("S1 place: chair at rest on the floor, fork at its rest offset, nothing moving; stepN kept", function()
	local c = Course.get("test")
	local s = Sim.new(c)
	blocks(s, 200, 6, 3, true)
	local n = s.stepN
	Sim.place(s, 20, Tuning.RestHeight, 1, 0)
	expect(s.stepN == n and s.dug == 0 and s.cvx == 0 and s.cvy == 0 and s.cw == 0, "place left motion or a dig")
	expect(s.tx == 20 + Tuning.RestAimX and s.ty == Tuning.RestHeight + Tuning.RestAimY, "fork not at rest offset")
	blocks(s, 60, Tuning.RestAimX, Tuning.RestAimY, false)
	expect(math.abs(s.cx - 20) < 0.05 and math.abs(s.cy - Tuning.RestHeight) < 0.05, string.format("placed chair moved to (%.3f, %.3f)", s.cx, s.cy))
end)

-- one cake right at Spud's mouth: eaten on the first step
local function mouthCourse(): any
	return Course.load({ name = "mouth", chair = { 0, 2.9 }, polys = { box("floor", -30, -2, 30, 0) }, cakes = { { 1.6, 3.4 } } })
end

test("S1 rules: the first cake frees the pinned chair and the last starts the turn; the turn thaws by the rules", function()
	local s = Sim.new(mouthCourse(), { mode = "pinned", rules = 1 })
	local evs = {}
	blocks(s, 1, 3, 1.5, false, evs)
	expect(s.pinned == 0 and s.frozen == 1 and kinds(evs) == "CakeEaten,RootsOut,Freeze", "events: " .. kinds(evs))
	local cx, cy, n = s.cx, s.cy, s.stepN
	-- a press before TurnMinFirst does nothing
	blocks(s, 60, 3, 1.5, true, evs)
	blocks(s, 60, -6, 4, false, evs)
	expect(s.frozen == 1 and s.cx == cx and s.cy == cy and s.stepN == n + 480, "the frozen sim moved or thawed early")
	local wn = s.worldN
	-- a press after 10 s thaws it
	blocks(s, 60 * 8 + 5, 3, 1.5, false, evs)
	expect(s.frozen == 1, "the turn ended before 11 s")
	blocks(s, 1, 3, 1.5, true, evs)
	expect(s.frozen == 0 and s.turnSeen == 1 and s.worldN == wn + Tuning.InputEvery - 1, "the turn didn't thaw on a press after 10 s")
	expect(s.needPress == 1, "HOLD after a thaw must be pressed again")
	-- unseen turn ends by itself at 11 s; a seen one skips after 0.5 s
	local a = Sim.new(mouthCourse(), { mode = "pinned", rules = 1 })
	blocks(a, 60 * 11 + 2, 3, 1.5, false)
	expect(a.frozen == 0 and a.turnSeen == 1, "the turn didn't end at 11 s")
	local b = Sim.new(mouthCourse(), { mode = "pinned", rules = 1, turnSeen = true })
	blocks(b, 31, 3, 1.5, false)
	blocks(b, 1, 3, 1.5, true)
	expect(b.frozen == 0, "a seen turn didn't skip after 0.5 s")
	-- no rule bit: eating frees the chair, nothing freezes
	local f = Sim.new(mouthCourse(), { mode = "pinned" })
	blocks(f, 1, 3, 1.5, false)
	expect(f.pinned == 0 and f.frozen == 0, "rules 0 froze")
end)

test("S1 rules: the summit box freezes a touching chair; STAY thaws it after 12 s, once", function()
	local c = Course.load({ name = "top", chair = { 0, 2.9 }, polys = { box("floor", -30, -2, 30, 0) } })
	local s = Sim.new(c, { rules = 2, summit = { x0 = -5, x1 = 5, y = 0 } })
	local evs = {}
	blocks(s, 5, 3, 1.5, false, evs)
	expect(s.frozen == 2 and kinds(evs) == "Freeze", "no summit freeze: " .. kinds(evs))
	blocks(s, 60 * 12, 3, 1.5, false)
	blocks(s, 1, 3, 1.5, true, evs)
	expect(s.frozen == 0 and s.rules == 0, "STAY didn't thaw")
	blocks(s, 30, 3, 1.5, false)
	expect(s.frozen == 0, "the summit froze again after STAY")
	local cp = Sim.checkpoint(s)
	expect(cp[Sim.index.rules] == 0 and cp[Sim.index.frozen] == 0, "rule state not in the checkpoint")
end)

test("S1 fixture: the loading digest is exact, repeatable and sensitive", function()
	local c = Course.get("test")
	local t0 = os.clock()
	local d1 = Sim.fixtureDigest(c, 600)
	local ms = (os.clock() - t0) * 1000
	local d2 = Sim.fixtureDigest(c, 600)
	expect(d1 == d2 and d1 % 1 == 0 and d1 >= 0 and d1 < 2 ^ 32, "digest not a repeatable 32-bit integer")
	local s = Sim.new(c)
	local e1 = Sim.digest(s)
	s.cx += 2 ^ -40 -- one bit, far below the old float hash
	expect(Sim.digest(s) ~= e1, "the digest missed a one-bit change")
	print(string.format("[S1] fixture digest %d in %.1f ms (600 blocks)", d1, ms))
end)
