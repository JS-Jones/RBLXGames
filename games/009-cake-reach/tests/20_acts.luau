--!strict
-- 20_acts: every scene with a model of its own, played by a little bot with human-ish reactions: it can be won, in a
-- sensible time, and doing it badly goes wrong in the intended way. Prints the numbers for tuning.
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.Shared.Config)
local Session = require(RS.Shared.Sim.Session)
local Levels = require(RS.Shared.Sim.Levels)
local Kit = require(RS.Shared.Sim.Acts.Kit)
local Slingshot = require(RS.Shared.Sim.Acts.Slingshot)
local DT = 1 / 60

local function open(name: string): (any, { [string]: number })
	local s: any = Session.new(workspace, Config, "StandIn")
	s:LoadLevel(Levels.Find(name))
	local seen: { [string]: number } = {}
	s.onEvent = function(k: string, d: any)
		local key = if k == "act" then d.kind else k
		seen[key] = (seen[key] or 0) + 1
	end
	return s, seen
end

-- runs bot(act, t) -> (at, down, lean?) until won; returns the seconds it took
local function play(s: any, limit: number, bot: (any, number) -> (Vector3, boolean, number?)): number
	local t = 0
	while t < limit and not s.goalDone do
		local at, down, lean = bot(s.act, t)
		s:SetInput(at, down)
		s.leanInput = lean or 0
		s.now += DT
		s:StepAct(DT)
		s:PoseBody()
		t += DT
	end
	return t
end

local function note(name: string, t: number, s: any, seen: { [string]: number })
	local parts = {}
	for k, n in seen do
		table.insert(parts, k .. "=" .. n)
	end
	table.sort(parts)
	print(string.format("PLAY %s: %s in %.0f s, %d huffs, %d spills, lazy %s | %s", name, if s.goalDone then "won" else "NOT WON", t, s.attempt.pulls, s.attempt.spills, tostring(s.attempt.lazy), table.concat(parts, " ")))
end

-- the pull (studs back) whose shot passes nearest `target` from `from`, with the player's aim error
local function aim(from: Vector3, target: (number) -> Vector3, power: number, g: number, err: number, rng: Random): Vector3
	local best, bd = Vector3.new(-3, 1, 0), math.huge
	for a = 100, 178, 2 do
		for p = 1.6, 4, 0.2 do
			local pull = Vector3.new(math.cos(math.rad(a)), math.sin(math.rad(a)), 0) * p
			for t = 0.1, 1.6, 0.04 do
				local q = Slingshot.At(from, pull * power, g, t)
				local d = (q - target(t)).Magnitude
				if d < bd then
					bd, best = d, pull
				end
			end
		end
	end
	return best * (1 + rng:NextNumber(-err, err)) + Vector3.new(rng:NextNumber(-err, err), rng:NextNumber(-err, err), 0) * 2
end

local function lineBot(err: number, seed: number): (any, number) -> (Vector3, boolean)
	local rng = Random.new(seed)
	local base = Vector3.new(2, 4, Kit.Z)
	local pull: Vector3? = nil
	local clock, down = 0, false
	return function(a: any): (Vector3, boolean)
		clock += DT
		if a.mode == "aim" then
			if not pull then
				local from = Vector3.new(5.4, 4.4, Kit.Z)
				for _ = 1, 2 do
				pull = aim(from + (if pull then (pull :: Vector3).Unit * 3.4 - (pull :: Vector3) * 0.45 else Vector3.new(-2.9, 1.7, 0)), function(t: number)
					local now = a:Where(a.n)
					local tg = a.o.targets[a.n]
					if tg.kind == "hamper" then
						return Vector3.new(tg.x + math.sin((a.clock + 0.55 + t) * 2 * math.pi / tg.period) * tg.swing, now.Y, Kit.Z)
					end
					return now
				end, require(RS.Shared.Sim.Acts.Line).Power, require(RS.Shared.Sim.Acts.Line).Gravity, err, rng)
				end
				clock = 0
			end
			local p = pull :: Vector3
			if clock < 0.1 then
				return base, true
			elseif clock < 0.55 then
				return base - p, true
			end
			pull = nil
			return base - p, false
		elseif a.mode == "reel" then
			pull = nil
			if a.tension > 0.72 or a.gust == "blow" then
				down = false
			elseif a.tension < 0.25 then
				down = true
			end
			return base, down
		end
		pull = nil
		return base, false
	end
end

test("Line: curtains and baskets can be hooked and reeled; holding on snaps the line", function()
	for _, name in { "Let the Light In", "The Washing Line" } do
		for _, err in { 0.0, 0.07 } do
			local s, seen = open(name)
			local t = play(s, 240, lineBot(err, 5))
			note(name .. " err " .. err, t, s, seen)
			expect(s.goalDone, name .. " can be won")
			if err == 0 and name == "Let the Light In" then
				expect(s.attempt.lazy == (s.act.misses == 0), "lazy = no misses")
			end
			s:Destroy()
		end
	end
	local s, seen = open("Let the Light In")
	s.act.mode, s.act.progress = "reel", 0
	play(s, 4, function()
		return Vector3.new(0, 4, 0), true
	end)
	expect((seen.miss or 0) >= 1 and not s.goalDone, "holding on without a pause snaps it")
	s:Destroy()
end)

test("Laser: the cat can be steered behind each toy and back; resting puts him to sleep", function()
	for _, name in { "Biscuit Tidies Up", "Bartleby's Crown" } do
		local s, seen = open(name)
		local a = s.act
		local settle = 0
		local t = play(s, 200, function(act: any, now: number)
			local c = act.cat
			-- the nearest toy still out that counts
			local goal, best = nil, math.huge
			for i, u in act.toys do
				if not u.done and i ~= act.o.tempt and -u.x < best then
					goal, best = u, -u.x
				end
			end
			if not goal then
				return Vector3.zero, false
			end
			local jig = math.sin(now * 9) * 0.25
			local behind = goal.x - goal.half - 1.3
			local blocked = false
			for _, u in act.toys do
				blocked = blocked or u ~= goal and not u.done and u.x > c.x and u.x < goal.x
			end
			if blocked then
				behind = goal.x - 0.5
			end
			if c.x < goal.x - 0.3 and not blocked then
				settle += 1
				return Vector3.new(math.min(c.x + 3.5, 5), 0.8 + jig, 0), false -- shove it home
			end
			if act:UnderSofa(c.x) or act:UnderSofa(behind) then
				-- no leaping under there: come out to the right, then jump right over the sofa
				if c.x > -7.4 and c.x < -1.8 then
					return Vector3.new(c.x + 3, 0.8 + jig, 0), false
				end
				return Vector3.new(-8, 5.5 + jig, 0), false
			end
			return Vector3.new(behind, 5.5 + jig, 0), false
		end)
		note(name, t, s, seen)
		expect(s.goalDone, name .. " can be won")
		s:Destroy()
		expect(a ~= nil, "act")
	end
	local s, seen = open("Biscuit Tidies Up")
	play(s, 6, function()
		return Vector3.new(0, 0.6, 0), false
	end)
	expect((seen.nap or 0) >= 1, "a resting dot: he naps")
	s.act.cat.state = "sit"
	s.act.still = 0
	s.act.stared = false
	play(s, 1, function(act: any, t: number)
		return act.photoAt + Vector3.new(0, math.sin(t * 20) * 0.2, 0), false
	end)
	expect((seen.stare or 0) == 1, "he stops and looks at the photograph")
	s:Destroy()
end)

test("Ride: puffs bring him to a stop in each circle; one long blast tips him over", function()
	for _, react in { 0.05, 0.2 } do
		local s, seen = open("Full Blast")
		local t = play(s, 120, function(a: any)
			local c = a.castor
			local d = a.o.stops[a.n] - (c.x + c.v * react)
			local v2 = math.abs(d) * 2 * 1.6
			local want = math.sign(d) * math.min(6.5, math.sqrt(v2) * 0.8)
			if math.abs(d) < 0.8 and math.abs(c.v) < 0.7 then
				return Vector3.new(c.x + c.face * 6, 4, 0), false
			end
			local push = want - c.v
			-- blowing left rolls him right
			local side = if push > 0 then -1 else 1
			return Vector3.new(c.x + side * 6, 4, 0), math.abs(push) > 0.9 and c.face == side and math.abs(c.angle) < 18
		end)
		note("Full Blast", t, s, seen)
		expect(s.goalDone, "can be won")
		s:Destroy()
	end
	local s, seen = open("Full Blast")
	play(s, 8, function(a: any)
		return Vector3.new(a.castor.x - 6, 4, 0), true
	end)
	expect((seen.fell or 0) >= 1 and s.attempt.falls >= 1, "one long blast tips him")
	s:Destroy()
end)

test("Nudge: short puffs bring Yuzu to the mat; a long one wakes her", function()
	local s, seen = open("Yuzu's Nap")
	local rest = 0
	local t = play(s, 160, function(a: any)
		local c = a.castor
		local d = a.x - a.o.mat -- how far she still has to go
		local dist = c.x - a.x
		rest -= DT
		if a.back > 0 or c.mode ~= "roll" then
			return Vector3.new(c.x - 6, 4, 0), false
		end
		if dist > 6.2 and math.abs(c.v) < 3.2 and c.v > -2.5 then
			return Vector3.new(c.x + 6, 4, 0), c.face == 1 and math.abs(c.angle) < 15 -- blow right: roll left, after her
		end
		local want = math.sqrt(math.max(0, d) * 2 * 3.2) * 0.9
		local go = dist < 7.5 and -a.v < math.min(want, 3.2) and d > 0.5 and a.wake < 0.55 and c.face == -1 and math.abs(c.angle) < 16
		return Vector3.new(c.x - 6, 4, 0), go
	end)
	note("Yuzu's Nap", t, s, seen)
	expect(s.goalDone, "can be won")
	s:Destroy()
	s, seen = open("Yuzu's Nap")
	play(s, 12, function(a: any)
		a.castor.x = a.x + 5 -- right up close
		return Vector3.new(a.castor.x - 6, 4, 0), true
	end)
	expect((seen.woke or 0) >= 1, "too much air wakes her")
	s:Destroy()
end)

test("Tray: sliding under each cup fills the tray; jerking it empties it", function()
	local s, seen = open("Tea Train")
	local t = play(s, 150, function(a: any)
		local x = a.o.drops[a.dropAt]
		if a.falling then
			x = a.falling.x
		end
		-- a free spot on the tray's far side, moving gently
		local to = x + 0.9 - 0.45 * #a.cups
		local step = math.clamp(to - a.x, -0.55, 0.55)
		return Vector3.new(a.x + step, 4, 0), false
	end)
	note("Tea Train", t, s, seen)
	expect(s.goalDone, "can be won")
	local cups = #s.act.cups
	s.goalDone, s.act.done = false, false
	s.act.o = table.clone(s.act.o)
	s.act.o.need = 99
	play(s, 5, function(_a: any, now: number)
		return Vector3.new(if now % 1 < 0.5 then 4.6 else -0.6, 4, 0), false
	end)
	expect(#s.act.cups < cups, "jerking spills")
	s:Destroy()
end)

test("Rope: steadying between the notes brings the present down; hanging on gets him yanked", function()
	local s, seen = open("Down Comes Dolores's Present")
	local down = false
	local t = play(s, 150, function(a: any)
		if a.note ~= "calm" or a.tired then
			down = false
		elseif math.abs(a.a) > 0.18 and a.grip > 0.6 then
			down = true
		elseif math.abs(a.a) < 0.06 and math.abs(a.w) < 0.1 or a.grip < 0.15 then
			down = false
		end
		return a:At() - Vector3.new(0, 1, 0), down
	end)
	note("Dolores's Present", t, s, seen)
	expect(s.goalDone, "can be won")
	s:Destroy()
	s, seen = open("Down Comes Dolores's Present")
	play(s, 30, function(a: any)
		return a:At() - Vector3.new(0, 1, 0), a.note ~= "calm"
	end)
	expect((seen.yanked or 0) >= 1, "hanging on through a note yanks him")
	s:Destroy()
end)

test("Cork: the switches, and the books that fall one after another", function()
	local Cork = require(RS.Shared.Sim.Acts.Cork)
	for _, err in { 0.0, 0.06 } do
		local s, seen = open("Lights Down")
		local rng = Random.new(3)
		local pull: Vector3? = nil
		local clock = 0
		local base = Vector3.new(2, 4, Kit.Z)
		local t = play(s, 200, function(a: any)
			clock += DT
			if a.cork or a.fall > 0 then
				pull = nil
				return base, false
			end
			if not pull then
				local w = a.o.switches[a.n]
				local at = if a.n == #a.o.switches then Vector3.new(a.o.books.x, 1.4, Kit.Z) else Vector3.new(w.x, w.y, Kit.Z)
				pull = aim(a.tip, function()
					return at
				end, Cork.Power, Cork.Gravity, err, rng)
				clock = 0
			end
			local p = pull :: Vector3
			if clock < 0.1 then
				return base, true
			elseif clock < 0.55 then
				return base - p, true
			end
			pull = nil
			return base - p, false
		end)
		note("Lights Down err " .. err, t, s, seen)
		expect(s.goalDone and s.act.light < 0.6, "can be won, and it gets dark")
		s:Destroy()
	end
end)

test("Carry: steps high enough for the feet and low enough for the candles; greedy steps blow them out", function()
	for _, rel in { 0.42, 0.72 } do
		local s, seen = open("Many Happy Returns")
		local hold, more = true, 0
		local tip = math.rad(Config.ShimmyTip)
		local t = play(s, if rel < 0.5 then 120 else 40, function(a: any)
			if hold and a.sh.angle > (rel + more) * tip then
				hold = false
			elseif not hold and a.sh.angle == 0 then
				hold = true
				more = if (seen.bonk or 0) > (seen.was or 0) then 0.05 else 0
				seen.was = seen.bonk or 0
			end
			return Vector3.zero, false, if hold then 1 else 0
		end)
		note("Many Happy Returns " .. rel, t, s, seen)
		if rel < 0.5 then
			expect(s.goalDone, "can be won")
			expect((seen.friend or 0) >= 4, "past his friends")
		else
			expect((seen.candle or 0) >= 1 or s.attempt.falls > 0, "greedy steps cost candles")
		end
		s:Destroy()
	end
end)

test("Bunting: the loops ride the tines to their hooks, a jerk drops them, and the flags go up", function()
	local s, seen = open("Up the Bunting")
	local a = s.act
	local fork = s:Find("Fork") :: Model
	local at = Vector3.new(0, 4, Kit.Z)
	s.rig.Held = function()
		return fork
	end
	s.rig.TipPosition = function()
		return at
	end
	local function glide(to: Vector3, speed: number)
		for _ = 1, 600 do
			local d = to - at
			if d.Magnitude < 0.05 then
				break
			end
			at += d.Unit * math.min(d.Magnitude, speed * DT)
			s:StepAct(DT)
		end
	end
	glide(a:Stool(1), 7)
	expect(a.carrying, "picked up")
	glide(Vector3.new(4, 9, Kit.Z) * Vector3.new(-1, 1, 1), 40)
	expect(not a.carrying and a.hung == 0 and a.drops == 1, "a jerk drops it")
	for _ = 1, 90 do
		s:StepAct(DT)
	end
	for i = 1, 3 do
		glide(a:Stool(i) + Vector3.new(0, 1.5, 0), 7)
		glide(a:Stool(i), 7)
		glide(a:Nail(i), 7)
	end
	note("Up the Bunting", 0, s, seen)
	expect(s.goalDone and a.hung == 3, "all three up")
	local flags = 0
	for _, m in s.folder:GetChildren() do
		if m.Name == "Flag" then
			flags += 1
		end
	end
	expect(flags == #a.o.text, "one flag a letter, and one more: " .. flags)
	-- the real arm and fork reach every hook and the stool
	local IK = require(RS.Shared.Sim.IK)
	for i = 1, 3 do
		for _, p in { a:Nail(i), a:Stool(i) } do
			local ik = s.rig.ik
			local pivot = Vector3.new(ik.hip.X, ik.hip.Y + ik.torsoLen + 0.4, Kit.Z)
			local far = (IK.clampTarget(ik, pivot + (p - pivot).Unit * 30) - pivot).Magnitude + Config.ForkLen - 0.5
			expect(far > (p - pivot).Magnitude, string.format("reaches %s: %.1f of %.1f", tostring(p), far, (p - pivot).Magnitude))
		end
	end
	s:Destroy()
end)
