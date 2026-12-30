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
