--!strict
--[[
	Sim/Batch: pure batch measurements on the drop sim (owner: gameplay-engineer; contract §10-§11). No services.
	Game.SimulateDrops wraps Batch.drops; tests call these directly (they need only ReplicatedStorage.Shared).

	Batch.drops(n, o): Stats      n single balls. o = { floor, x? (nil = uniform -50..50), seed?, reach?, golden? }
		-> { n, avgBin, binHist, avgHits, avgRings, ringRate = { [k]: rate }, gold, nearMiss, avgFall, p50Fall, p95Fall,
		     maxFall, avgEvents, p95Events, p99Events, maxEvents, nudges, settles, outs, msPerBall, bytesPerBall,
		     avgCruise, homeRate, splitRate, elementHits = { [kind]: count } }
	Batch.trips(n, o): TripStats  n whole drops on a moving rail. o = { floor, policy = "now" | "line", balls? (N, default 24),
		seed?, reach?, golden?, upgrades? = { ballValue, pegBonus, binPower }, rate? (balls/s; default the live schedule Formula.releaseT),
		pause? (default Config.Pour.PauseRail: the rail stops while pouring, every ball drops from the start x) }
		"now": pour at a random rail moment. "line": ride up to one leg (7.1 s) and pour at the first moment with
		the most rings under the drop line (Motion.lineRings). "home" (rev 8): within half a leg, start the sweep so the most
		balls cross the home ring's lane. One jackpot roll per drop (contract §1.5, counted, not steered).
		rev 8 options: railSpeed?, split? (simulate Splitter children and add their pay).
		-> { n, avgPay, avgPayNoJackpot, avgRings, maxRings, goldRate, jackpots, avgWait, avgLineRings, homeRate, children }
	Batch.arriveCached(floor): number   s from release to the home ring (Config.Fall.Arrive, else measured once)
	Batch.measureArrive(floor, n, seed?): { number }   mean s from release to each ring's y, top ring first
]]

local Config = require(script.Parent.Parent.Config)
local Layout = require(script.Parent.Parent.Layout)
local Motion = require(script.Parent.Parent.Motion)
local Formula = require(script.Parent.Parent.Formula)
local Wire = require(script.Parent.Parent.Wire)
local Sim = require(script.Parent)

local Batch = {}

local function machine(golden: boolean?): { [string]: any }
	if golden then
		return { MachineT0 = 0, EventKind = "GoldenHour", EventFrom = -1e9, EventUntil = 1e12 }
	end
	return { MachineT0 = 0 }
end

function Batch.drops(n: number, o: { [string]: any }): { [string]: any }
	local floor = o.floor or 1
	local rng = Random.new(o.seed or 1)
	local m = machine(o.golden)
	local hist = table.create(11, 0)
	local ringHits = table.create(floor, 0)
	local falls = table.create(n)
	local evCounts = table.create(n)
	local homes, splits, elHits = 0, 0, {} :: { [number]: number }
	local s: { [string]: any } = { n = n, avgBin = 0, avgHits = 0, avgRings = 0, gold = 0, nearMiss = 0, avgFall = 0, maxFall = 0,
		avgEvents = 0, maxEvents = 0, nudges = 0, settles = 0, outs = 0, avgCruise = 0, bytesPerBall = 0 }
	local bytes = 0
	local clock = os.clock()
	for i = 1, n do
		local x = o.x or (rng:NextNumber() * 100 - 50)
		local path = Sim.drop(Layout, Config, {
			floor = floor,
			x = x,
			t0 = rng:NextNumber() * 3600,
			seed = rng:NextInteger(1, 2 ^ 30),
			reach = o.reach,
			machine = m,
		})
		hist[path.bin] += 1
		s.avgBin += Config.Bins.Mult[path.bin]
		s.avgHits += path.hits
		s.avgRings += path.rings
		for k = 1, floor do
			if bit32.btest(path.ringMask, bit32.lshift(1, k - 1)) then
				ringHits[k] += 1
			end
		end
		if path.gold then
			s.gold += 1
		end
		if path.nearMiss then
			s.nearMiss += 1
		end
		s.avgFall += path.landT
		falls[i] = path.landT
		s.maxFall = math.max(s.maxFall, path.landT)
		s.avgEvents += #path.events
		evCounts[i] = #path.events
		if path.home then
			homes += 1
		end
		if path.split then
			splits += 1
		end
		for _, e in path.events do
			if e.kind >= 13 then
				elHits[e.kind] = (elHits[e.kind] or 0) + 1
			end
		end
		s.maxEvents = math.max(s.maxEvents, #path.events)
		s.nudges += path.nudges
		s.avgCruise += path.cruise
		if path.settled then
			s.settles += 1
		end
		if path.out then
			s.outs += 1
		end
		bytes += Wire.Header
		for _, e in path.events do
			bytes += Wire.eventBytes(e)
		end
	end
	s.msPerBall = (os.clock() - clock) * 1000 / n
	s.avgBin /= n
	s.avgHits /= n
	s.avgRings /= n
	s.avgFall /= n
	s.avgEvents /= n
	s.avgCruise /= n
	s.bytesPerBall = bytes / n
	table.sort(falls)
	s.p95Fall = falls[math.max(1, math.floor(n * 0.95))]
	s.p50Fall = falls[math.max(1, math.floor(n * 0.5))]
	table.sort(evCounts)
	s.p95Events = evCounts[math.max(1, math.floor(n * 0.95))]
	s.p99Events = evCounts[math.max(1, math.floor(n * 0.99))]
	s.homeRate = homes / n
	s.splitRate = splits / n
	s.elementHits = elHits
	s.binHist = hist
	local rate = {}
	for k = 1, floor do
		rate[k] = ringHits[k] / n
	end
	s.ringRate = rate
	return s
end

function Batch.trips(n: number, o: { [string]: any }): { [string]: any }
	local floor = o.floor or 1
	local policy = o.policy or "now"
	local rng = Random.new(o.seed or 7)
	local m = machine(o.golden)
	local up = o.upgrades or {}
	local weights = Formula.weights(o.balls or Config.Pour.Reps)
	local pause = if o.pause == nil then Config.Pour.PauseRail else o.pause
	local R = Config.Rail
	local railSpeed = o.railSpeed or R.Speed
	local leg = (R.XMax - R.XMin) / railSpeed
	local M = #weights
	local function relT(i: number): number -- owner patch 3: the live schedule, or a fixed o.rate (balls/s)
		return if o.rate then (i - 1) / o.rate else Formula.releaseT(M, i)
	end
	local function railAt(x0: number, dir: number, dt: number): number
		local x = Motion.pingPong(x0, dir, railSpeed, dt, R.XMin, R.XMax)
		return x
	end
	local arriveHome = Batch.arriveCached(floor)
	local reachHome = Config.Rings.Radius + (o.reach or 0) + Config.HomeRing.Catch
	local splitOn = o.split == true
	local s: { [string]: any } = { n = n, avgPay = 0, avgPayNoJackpot = 0, avgRings = 0, maxRings = 0, goldRate = 0, jackpots = 0,
		avgWait = 0, avgLineRings = 0, homeRate = 0, children = 0 }
	local balls = 0
	for _ = 1, n do
		local t0 = rng:NextNumber() * 3600
		local x0 = rng:NextNumber() * 100 - 50
		local dir = if rng:NextNumber() < 0.5 then -1 else 1
		local start = t0
		if policy == "line" then
			local best, bestT = -1, t0
			local t = t0
			while t <= t0 + leg do
				local c = #Motion.lineRings(floor, Motion.railX(x0, dir, t - t0), t, m, o.reach)
				if c > best then
					best, bestT = c, t
				end
				t += 0.1
			end
			start = bestT
			s.avgLineRings += best
		elseif policy == "home" then
			-- rev 8 aim: within half a leg, start the sweep so the most balls of the pour cross the HOME ring's lane
			-- (where the ring under your deck will be when each ball gets there)
			local best, bestT = -1, t0
			local t = t0
			while t <= t0 + leg / 2 do
				local c = 0
				for i = 1, #weights do
					local tr = t + relT(i)
					local xr = railAt(x0, dir, (if pause then t else tr) - t0)
					local rx = Motion.ringX(floor, Motion.tau(m, tr + arriveHome))
					if math.abs(xr - rx) <= reachHome then
						c += 1
					end
				end
				if c > best then
					best, bestT = c, t
				end
				t += 0.1
			end
			start = bestT
			s.avgLineRings += best
		end
		s.avgWait += start - t0
		local u = rng:NextNumber()
		local won = false
		local S = 0
		local pay = 0
		for i, w in weights do
			local tr = start + relT(i)
			local path = Sim.drop(Layout, Config, {
				floor = floor,
				x = railAt(x0, dir, (if pause then start else tr) - t0),
				t0 = tr,
				seed = rng:NextInteger(1, 2 ^ 30),
				reach = o.reach,
				machine = m,
			})
			if path.home then
				s.homeRate += 1
			end
			local c = {
				ballValue = up.ballValue or 1,
				pegValue = up.pegBonus or 1,
				hits = path.hits,
				pts = path.pts,
				home = path.home,
				comet = path.comet,
				bin = path.bin,
				binPower = up.binPower or 1,
				floor = floor,
				rings = path.rings,
				weight = w,
			}
			local split = path.split
			if splitOn and split then
				local child = Sim.drop(Layout, Config, {
					floor = floor, x = split.x, t0 = tr, seed = rng:NextInteger(1, 2 ^ 30), reach = o.reach, machine = m, from = split,
				})
				s.children += 1
				pay += Formula.ballPay({
					ballValue = up.ballValue or 1, pegValue = up.pegBonus or 1, hits = child.hits, pts = child.pts,
					home = child.home, comet = child.comet, bin = child.bin, binPower = up.binPower or 1, floor = floor,
					rings = child.rings, weight = w,
				})
			end
			local jp = 1
			if o.golden then
				jp = Config.Jackpot.Golden
			end
			-- rev 9 (QA-26): the drop's one roll is against the running SUM of rings (home ring = HomeRing.Count)
			S += Formula.ringCount(path.rings, path.home)
			if not won and path.rings > 0 and u < Formula.jackpotP(S, jp) then
				won = true
				s.jackpots += 1
				pay += Formula.jackpotPay(c)
			else
				local v = Formula.ballPay(c)
				pay += v
				s.avgPayNoJackpot += v
			end
			s.avgRings += path.rings
			s.maxRings = math.max(s.maxRings, path.rings)
			if path.gold then
				s.goldRate += 1
			end
			balls += 1
		end
		s.avgPay += pay
	end
	s.avgPay /= n
	s.avgPayNoJackpot /= n
	s.avgWait /= n
	s.avgLineRings /= n
	s.avgRings /= balls
	s.goldRate /= balls
	s.homeRate /= balls
	return s
end

local arriveCache: { [number]: number } = {}
-- mean s from release to the floor's OWN ring (the home ring); the measured table if present
function Batch.arriveCached(floor: number): number
	local row = Config.Fall.Arrive[floor]
	if row and row[1] then
		return row[1]
	end
	local v = arriveCache[floor]
	if not v then
		v = Batch.measureArrive(floor, 200, 11)[1]
		arriveCache[floor] = v
	end
	return v
end

function Batch.measureArrive(floor: number, n: number, seed: number?): { number }
	local rng = Random.new(seed or 3)
	local sum = table.create(floor, 0)
	local cnt = table.create(floor, 0)
	for _ = 1, n do
		local path = Sim.drop(Layout, Config, {
			floor = floor,
			x = rng:NextNumber() * 100 - 50,
			t0 = 0,
			seed = rng:NextInteger(1, 2 ^ 30),
		})
		for _, e in path.events do
			if e.kind == Sim.Kinds.RingPass then
				local k = if e.id > Sim.MissBase then e.id - Sim.MissBase else e.id
				sum[k] += e.t
				cnt[k] += 1
			end
		end
	end
	local out = {}
	for k = floor, 1, -1 do
		table.insert(out, if cnt[k] > 0 then math.floor(sum[k] / cnt[k] * 100 + 0.5) / 100 else 0)
	end
	return out
end

return Batch
