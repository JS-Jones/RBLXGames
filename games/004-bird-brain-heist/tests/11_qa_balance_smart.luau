--!strict
-- QA (round 1): difficulty bands with the SMART aimer (what a competent human turret does) (GDD §3), reported against the targets, not gating. Two turrets:
--   bot   = the engineer's Bots aimer through T.simulateMatch (dt 0.25), as the 04 file
--   smart = a QA aimer driven from this file: nearest exposed flying pigeon <= 170, 0.15 s reaction, true intercept
--           on the HORIZONTAL velocity incl. the 17-stud barrel, +-1.5 deg noise, real TurretAim / TurretFire path
-- Prints: wipe rate, mean rounds, hit rate per shot, sweep share of outs, mean match length.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")

local Config = require(RS.Shared.Config) :: any
local Game = require(SSS.Server.Game) :: any
local Kit = require(RS.Lib.Kit.Server) :: any
local Ctx = require(SSS.Server.Game.Ctx) :: any
local Actors = require(SSS.Server.Game.Actors) :: any
local Turret = require(SSS.Server.Game.Turret) :: any
local T = Game.Test

local function intercept(pivot: Vector3, p: Vector3, v: Vector3, speed: number): Vector3
	local barrel = Config.Turret.Barrel
	local r = p - pivot
	local a = v:Dot(v) - speed * speed
	local b = 2 * r:Dot(v) - 2 * barrel * speed
	local c = r:Dot(r) - barrel * barrel
	local disc = math.max(0, b * b - 4 * a * c)
	local t = (-b - math.sqrt(disc)) / (2 * a)
	if t < 0 then
		t = (-b + math.sqrt(disc)) / (2 * a)
	end
	return (p + v * t - pivot).Unit
end

-- a match with the smart aimer; pigeons are Bots with `policy`
local function smartMatch(flock: number, seed: number, policy: string, dt: number): { [string]: any }
	T.boot(seed)
	local a = T.add("Turret")
	local hs = {}
	for k = 1, flock do
		local h = T.add("P" .. k)
		T.bot(h, policy)
		table.insert(hs, h)
	end
	-- the turret picks like a bot (Bots.set "aimer" would also aim: give it no bot; pick its cards here)
	local ok = T.startMatch(a)
	expect(ok, "start")
	local rng = Random.new(seed)
	local target, seenAt = nil, 0
	local t0 = Kit.Clock.now()
	while T.match().ended == nil and Kit.Clock.now() - t0 < 700 do
		local now = Kit.Clock.now()
		if T.match().phase == "Draft" and #T.offer(a) > 0 then
			T.pick(a, T.offer(a)[rng:NextInteger(1, #T.offer(a))])
		end
		local pivot = T.anchors().pivot
		local best, bestD = nil, math.huge
		for _, h in hs do
			if h.present and h.attrs.PigeonState == "fly" then
				local p = Actors.pos(h)
				if p then
					local d = (p - pivot).Magnitude
					if d < bestD and d < 170 and workspace:Raycast(pivot, p - pivot, Ctx.solidParams()) == nil then
						best, bestD = h, d
					end
				end
			end
		end
		if best ~= target then
			target, seenAt = best, now
		end
		local dir = Vector3.new(math.sin(now * 0.7), -0.2, math.cos(now * 0.7)).Unit
		if best then
			local v = Actors.vel(best)
			local speed = tonumber(workspace:GetAttribute("BallSpeed")) or Config.Shell.Speed
			local d = intercept(pivot, Actors.pos(best), Vector3.new(v.X, 0, v.Z), speed)
			local noise = CFrame.Angles(math.rad(rng:NextNumber(-1.5, 1.5)), math.rad(rng:NextNumber(-1.5, 1.5)), 0)
			dir = noise:VectorToWorldSpace(d).Unit
		end
		T.aim(a, dir)
		if best and now - seenAt >= 0.15 and now >= Turret.readyAt() then
			T.fire(a, dir)
		end
		T.run(dt, dt)
	end
	local rounds = T.match().round
	local reason = T.match().ended or "timeout"
	local P = require(SSS.Server.Game.Pigeons) :: any
	local pigeons = {}
	for _, h in hs do
		pigeons[h.name] = { outRound = P.rec(h).outRound }
	end
	return { reason = reason, rounds = rounds, seconds = Kit.Clock.now() - t0, turret = Turret.stats(), pigeons = pigeons }
end

local function causes(): (number, number)
	local sweep, all = 0, 0
	local seen = {}
	for _, h in Kit.Handles.all() do
		for _, e in T.events(h, "poof") do
			local id = e[2].id
			if not seen[id] then
				seen[id] = true
				all += 1
				if e[2].cause == "sweep" then
					sweep += 1
				end
			end
		end
		break -- poof is sent to everyone: one outbox is enough
	end
	return sweep, all
end

local function band(label: string, turret: string, policy: string, flock: number, seeds: { number }, dt: number)
	local wipes, rounds, shots, hits, sweep, outs, secs = 0, 0, 0, 0, 0, 0, 0
	local roundList = {}
	local early, pigeonsN = 0, 0
	for _, seed in seeds do
		local r
		if turret == "bot" then
			local names = { "Turret" }
			for k = 1, flock do
				table.insert(names, "P" .. k)
			end
			r = T.simulateMatch(names, seed, { policy = policy, dt = dt })
			for _, pg in r.pigeons do
				pigeonsN += 1
				if pg.outRound and pg.outRound <= 3 then
					early += 1
				end
			end
		else
			r = smartMatch(flock, seed, policy, dt)
			for _, pg in r.pigeons do
				pigeonsN += 1
				if pg.outRound and pg.outRound <= 3 then
					early += 1
				end
			end
		end
		expect(r.reason ~= "timeout" and r.reason ~= "error", label .. " seed " .. seed .. " " .. r.reason)
		if r.reason == "wipe" then
			wipes += 1
		end
		rounds += r.rounds
		table.insert(roundList, r.rounds)
		shots += r.turret.shots
		hits += r.turret.hits
		secs += r.seconds
		local s, a = causes()
		sweep += s
		outs += a
	end
	table.sort(roundList)
	local n = #seeds
	print(string.format(
		"BAND %-24s flock %d: wipe %d/%d (%.0f%%), rounds mean %.1f median %d, hit/shot %.0f%% (%d/%d), sweep %d/%d outs, %.1f min, %d/%d pigeons out by round 3",
		label, flock, wipes, n, wipes / n * 100, rounds / n, roundList[math.ceil(n / 2)], if shots > 0 then hits / shots * 100 else 0, hits, shots, sweep, outs, secs / n / 60, early, pigeonsN
	))
end

test("band: SMART aimer vs even bots, flock 1 and 3 (dt 0.25)", function()
	band("smart/even dt.25", "smart", "even", 1, { 501, 502, 503, 504, 505, 506 }, 0.25)
	band("smart/even dt.25", "smart", "even", 3, { 511, 512, 513, 514, 515, 516 }, 0.25)
end)

test("band: SMART aimer vs even bots at dt 0.1 (less hit-test artefact), flock 1 and 3", function()
	band("smart/even dt.1", "smart", "even", 1, { 501, 502, 503 }, 0.1)
	band("smart/even dt.1", "smart", "even", 3, { 511, 512, 513 }, 0.1)
end)
