--!strict
-- QA (round 1): DUEL accuracy (GDD §3: aimer vs a pigeon in the open at 80-160 studs = 25-33 %), and WHY the bot
-- turret is weak. One shell at a time at a target flying in the open (y 80, above all cover), with the exact live
-- numbers (shell 150 studs/s, r 1.5, tolerance 0.5, pigeon hitbox 2.2, muzzle 17 from the pivot). Varies only:
--   aim:   perfect intercept | the Bots aimer (lead x U(0.8, 1.1) of |d|/speed, +-1.5 deg noise)
--   path:  lateral (crossing the line of fire) | approach (flying -Z toward the Goal past the tower, lane offset)
--   moves: steady | bob (vy +30 / -16 like a flapping bird) | even (50 %: a sideways Dash 0.25 s after the shot)
--   dt:    0.25 (the balance sims) | 1/30 (close to a live Heartbeat)
-- Reported, not gating (the band is the game-designer's to hit). Prints one line per config.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")

local Config = require(RS.Shared.Config) :: any
local Game = require(SSS.Server.Game) :: any
local Kit = require(RS.Lib.Kit.Server) :: any
local P = require(SSS.Server.Game.Pigeons) :: any
local Shells = require(SSS.Server.Game.Shells) :: any
local T = Game.Test

local SPEED, BARREL = Config.Shell.Speed, Config.Turret.Barrel

local function intercept(pivot: Vector3, p: Vector3, v: Vector3): Vector3
	-- |p + v t - pivot| = BARREL + SPEED t
	local r = p - pivot
	local a = v:Dot(v) - SPEED * SPEED
	local b = 2 * r:Dot(v) - 2 * BARREL * SPEED
	local c = r:Dot(r) - BARREL * BARREL
	local disc = b * b - 4 * a * c
	local t = (-b - math.sqrt(math.max(0, disc))) / (2 * a)
	if t < 0 then
		t = (-b + math.sqrt(math.max(0, disc))) / (2 * a)
	end
	return (p + v * t - pivot).Unit
end

local Flight = require(RS.Shared.Flight) :: any

local function duel(seed: number, dt: number, aim: string, path: string, moves: string, n: number): (number, number)
	T.boot(seed)
	local h = T.add("Target")
	P.setState(h, "fly")
	local rng = Random.new(seed)
	local pivot = T.anchors().pivot
	local hits, walls = 0, 0
	for _ = 1, n do
		local D = rng:NextNumber(80, 160)
		local p: Vector3, v: Vector3
		if path == "lateral" then
			local th = rng:NextNumber(-1.2, 1.2)
			local flat = math.sqrt(math.max(1, D * D - 40 * 40))
			p = Vector3.new(math.sin(th) * flat, 80, math.cos(th) * flat)
			local radial = Vector3.new(p.X, 0, p.Z).Unit
			v = Vector3.new(-radial.Z, 0, radial.X) * 42 * (if rng:NextNumber() < 0.5 then 1 else -1)
		else
			local x = rng:NextNumber(20, 80) * (if rng:NextNumber() < 0.5 then 1 else -1)
			local z = math.sqrt(math.max(1, D * D - x * x - 40 * 40))
			p = Vector3.new(x, 80, z)
			v = Vector3.new(0, 0, -42)
		end
		local body = Flight.body(p, v.Unit)
		body.vel = v
		local mods = Flight.mods({})
		local bounds = { min = Config.Field.Min, max = Config.Field.Max }
		if moves == "flight" then
			-- settle into the bot's flap rhythm first (holding y 80 like Bots hold their lane height)
			for _ = 1, 60 do
				body = Flight.step(body, { move = v.Unit, flap = body.pos.Y < 80, flapPressed = false }, mods, 1 / 30, nil, bounds, 1.3)
			end
			body.pos = p
			v = Vector3.new(body.vel.X, 0, body.vel.Z)
		end
		local function velAt(t: number): Vector3
			if moves == "flight" then
				return body.vel
			end
			if moves == "bob" then
				return Vector3.new(v.X, if (t % 0.5) < 0.17 then 30 else -16, v.Z)
			end
			return v
		end
		local rec = P.rec(h)
		rec.shields = 1000
		rec.invulnUntil = 0
		T.place(h, p, velAt(0))
		local v0 = velAt(0)
		local dir: Vector3
		if aim == "perfect" then
			dir = intercept(pivot, p, v0)
		elseif aim == "smart" then
			-- a competent human: true intercept on the HORIZONTAL velocity (ignores flap bob), same +-1.5 deg noise
			local d = intercept(pivot, p, Vector3.new(v0.X, 0, v0.Z))
			local noise = CFrame.Angles(math.rad(rng:NextNumber(-1.5, 1.5)), math.rad(rng:NextNumber(-1.5, 1.5)), 0)
			dir = noise:VectorToWorldSpace(d).Unit
		else
			local tt = (p - pivot).Magnitude / SPEED
			local at = p + v0 * tt * rng:NextNumber(0.8, 1.1)
			local d = (at - pivot).Unit
			local noise = CFrame.Angles(math.rad(rng:NextNumber(-1.5, 1.5)), math.rad(rng:NextNumber(-1.5, 1.5)), 0)
			dir = noise:VectorToWorldSpace(d).Unit
		end
		local dodge = moves == "even" and rng:NextNumber() < 0.5
		local side = Vector3.new(v.Z, 0, -v.X).Unit * (if rng:NextNumber() < 0.5 then 1 else -1)
		local before = rec.shields
		local nOut = #Kit.Test.outbox(h, "Snowballs")
		Shells.spawn(pivot + dir * BARREL, dir, { speed = SPEED, r = Config.Shell.Radius })
		local t = 0
		while Shells.count() > 0 and t < 3 do
			local vel = velAt(t)
			if dodge and t >= 0.25 and t < 0.55 then
				vel = (v.Unit + side).Unit * 105
			end
			if moves == "flight" and not (dodge and t >= 0.25 and t < 0.55) then
				local sub = math.max(1, math.ceil(dt / (1 / 30)))
				for _ = 1, sub do
					body = Flight.step(body, { move = v.Unit, flap = body.pos.Y < 80, flapPressed = false }, mods, dt / sub, nil, bounds, 1.3)
				end
				vel = body.vel
				p = body.pos
			else
				p += vel * dt
				body.pos = p
			end
			T.place(h, p, vel)
			T.run(dt, dt)
			t += dt
		end
		if rec.shields < before then
			hits += 1
		end
		local all = Kit.Test.outbox(h, "Snowballs")
		for i = nOut + 1, #all do
			for _, e in all[i][1].ends do
				if e.kind == "wall" then
					walls += 1
				end
			end
		end
	end
	return hits / n, walls
end

local N = 40
local function line(aim: string, path: string, moves: string)
	local coarse, w1 = duel(901, 0.25, aim, path, moves, N)
	local fine, w2 = duel(901, 1 / 30, aim, path, moves, N)
	print(string.format("DUEL aim=%-7s path=%-8s moves=%-6s  dt0.25 %3.0f%%   dt1/30 %3.0f%%   (walls %d/%d)", aim, path, moves, coarse * 100, fine * 100, w1, w2))
	return coarse, fine
end

test("duel: perfect aim, steady target (the sim's hit-test artefact)", function()
	local c1, f1 = line("perfect", "lateral", "steady")
	local c2, f2 = line("perfect", "approach", "steady")
	expect(f1 > 0.9 and f2 > 0.9, "a perfect lead must hit at 1/30")
	print(string.format("QA artefact: perfect lead loses %.0f%% (lateral) / %.0f%% (approach) of hits at dt 0.25", (f1 - c1) * 100, (f2 - c2) * 100))
end)

test("duel: the Bots aimer vs steady / bobbing / dodging targets", function()
	line("aimer", "lateral", "steady")
	line("aimer", "approach", "steady")
	line("aimer", "approach", "bob")
	line("aimer", "approach", "even")
	line("perfect", "approach", "even")
end)

test("duel: real Flight bob (bots hold height by flapping) vs the Bots aimer and a smart (horizontal-lead) aimer", function()
	line("aimer", "approach", "flight")
	line("smart", "approach", "flight")
	line("smart", "approach", "even")
	line("smart", "lateral", "steady")
end)
