--!strict
-- 011 Guard (contract §4.3): the distance budget never flags honest flight at the fastest legal speed (Wings V in a
-- ribbon, ~145 studs/s, plus dashes, knocks and bursty replication) and does flag a 2x mover within a few seconds.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")

local Game = require(SSS.Server.Game) :: any
local Guard = require(SSS.Server.Game.Guard) :: any
local Config = require(RS.Shared.Config) :: any
local T = Game.Test

local HZ = Config.Guard.Hz
local DT = 1 / HZ

local LANE = { lane = true } -- these checks are about ribbon flight (the Guard sees the lane)

local function feedFor(h: any, speed: number, seconds: number): number
	local flags0 = T.stats().guard
	for _ = 1, math.floor(seconds * HZ + 0.5) do
		T.guard(h, speed * DT, DT, LANE)
	end
	return T.stats().guard - flags0
end

local FASTEST = 55 * 1.32 * Config.Sky.RibbonMult -- Wings V riding a ribbon

test("honest: Wings V in a ribbon for 60 s never flags", function()
	T.boot(21)
	local h = T.add("Fast", { wings = 5 })
	expect(feedFor(h, FASTEST, 60) == 0, "flagged an honest ribbon flight")
end)

test("honest: ribbon speed + a dash every cooldown never flags", function()
	T.boot(22)
	local h = T.add("Dasher", { wings = 5 })
	local flags0 = T.stats().guard
	local cd = Config.Dash.Cooldown[5]
	local dashSpeed = FASTEST * Config.Dash.Mult
	for _ = 1, 20 do
		Guard.dashed(h)
		local t = 0
		while t < cd - 1e-6 do
			local v = if t < Config.Dash.Time then dashSpeed else FASTEST
			T.guard(h, v * DT, DT, LANE)
			t += DT
		end
	end
	expect(T.stats().guard == flags0, "flagged ribbon + dash")
end)

test("honest: a 300 ms replication stall then a catch-up burst doesn't flag", function()
	T.boot(23)
	local h = T.add("Bursty", { wings = 5 })
	local flags0 = T.stats().guard
	for _ = 1, 10 do
		for _ = 1, 3 do
			T.guard(h, 0, DT, LANE)
		end
		T.guard(h, FASTEST * DT * 4, DT, LANE) -- 4 ticks of travel at once
		for _ = 1, 6 do
			T.guard(h, FASTEST * DT, DT, LANE)
		end
	end
	expect(T.stats().guard == flags0, "flagged a burst")
end)

test("honest: a server knock (sea bounce) is budgeted", function()
	T.boot(24)
	local h = T.add("Knocked")
	feedFor(h, 55 * Config.Sky.RibbonMult, 5)
	local flags0 = T.stats().guard
	Guard.allow(h, Config.Sea.Bounce)
	T.guard(h, Config.Sea.Bounce + 110 * DT, DT, LANE)
	T.guard(h, 110 * DT, DT, LANE)
	expect(T.stats().guard == flags0, "flagged a knock")
end)

test("cheat: a 2x mover (Wings V ribbon speed x2) flags within 6 s", function()
	T.boot(25)
	local h = T.add("Cheat", { wings = 5 })
	local flagged = feedFor(h, FASTEST * 2, 6)
	expect(flagged >= 1, "a 2x mover was not flagged")
	expect(Guard.suspect(h, T.now()), "suspect after the flag")
end)

test("cheat: a Wings I bird flying at Wings V ribbon speed x1.6 flags", function()
	T.boot(26)
	local h = T.add("Slowcheat")
	local cap = 55 * Config.Sky.RibbonMult
	expect(feedFor(h, cap * 1.6 + 30, 12) >= 1, "not flagged")
end)

test("bounds: outside the world box, above the ceiling or below FallY is outside", function()
	T.boot(27)
	local b = Config.Flight.Bounds + Config.World.BoundsSlack
	expect(Guard.outside(Vector3.new(b + 5, 100, 0)), "x")
	expect(Guard.outside(Vector3.new(0, 100, -(b + 5))), "z")
	expect(Guard.outside(Vector3.new(0, Config.Flight.Ceiling + Config.World.CeilingSlack + 5, 0)), "ceiling")
	expect(Guard.outside(Vector3.new(0, Config.World.FallY - 1, 0)), "fall")
	expect(not Guard.outside(Vector3.new(1400, 300, 1400)), "inside")
	expect(Config.Guard.Enforce == true, "Guard enforces from G5 (test 100: honest flight never flags)")
end)


-- core gate (advice should-fix): ribbon headroom only in a lane, dive headroom only downwards, a cap per check,
-- flags in the error log, and honest flight on a bad connection never rubber-bands
local Beacon = require(SSS.Server.Game.Beacon) :: any
local DV = Config.Dive

test("ribbon headroom only in a lane: ribbon speed outside one flags", function()
	T.boot(28)
	local h = T.add("NoLane", { wings = 5 })
	local flags0 = T.stats().guard
	for _ = 1, 60 do
		T.guard(h, FASTEST * DT, DT, { lane = false })
	end
	expect(T.stats().guard > flags0, "ribbon speed with no ribbon flagged")
	T.boot(28)
	local h2 = T.add("InLane", { wings = 5 })
	local f2 = T.stats().guard
	for _ = 1, 600 do
		T.guard(h2, FASTEST * DT, DT, { lane = true })
	end
	expect(T.stats().guard == f2, "in a lane it never flags")
end)

test("dive headroom only downwards: the dive's sink rate upwards flags, downwards doesn't", function()
	T.boot(29)
	local h = T.add("Diver", { wings = 5 })
	local sink = DV.Sink * (1 + DV.FillSink) * 2 -- straight down at twice the tuck's sink: inside the dive's slack
	local down0 = T.stats().guard
	for _ = 1, 600 do
		T.guard(h, Vector3.new(0, -sink * DT, 0), DT, { lane = false, dive = true })
	end
	expect(T.stats().guard == down0, "an honest dive never flags")
	T.boot(29)
	local u = T.add("Riser", { wings = 5 })
	local up0 = T.stats().guard
	for _ = 1, 600 do
		T.guard(u, Vector3.new(0, sink * DT, 0), DT, { lane = false, dive = true })
	end
	expect(T.stats().guard > up0, "rising at the dive's sink speed flags")
end)

test("cap per check: a banked budget can't hide a teleport; the flag goes into the error log", function()
	T.boot(30)
	local h = T.add("Jumper", { wings = 5 })
	for _ = 1, 30 do
		T.guard(h, 0, DT, LANE) -- hovering banks the full budget
	end
	local f0 = T.stats().guard
	local allow = Guard.allowance(h, true, false, true)
	T.guard(h, allow * Config.Guard.Slack * (DT + Config.Guard.BurstSeconds) + 20, DT, LANE)
	expect(T.stats().guard == f0 + 1, "one jump over the cap flags at once")
	local line = Beacon.ring[#Beacon.ring]
	expect(line and string.find(line.line, "[guard] flag", 1, true) ~= nil, "logged: " .. tostring(line and line.line))
end)

test("bad connection: 300 ms, 10 % loss and bursts on honest ribbon flight + dashes + dives never flag", function()
	T.boot(31)
	local h = T.add("Laggy", { wings = 5 })
	local rng = Random.new(31)
	local f0 = T.stats().guard
	-- the client moves at 60 Hz; the server sees the latest sample that arrived (300 ms late, 10 % of packets lost,
	-- every 2-5 s a 0.2-0.9 s stall after which everything arrives at once)
	local clientHz = 60
	local samples: { { t: number, pos: Vector3 } } = {}
	local pos = Vector3.zero
	local t = 0
	local stallUntil, nextStall = -1, 3
	local seen = Vector3.zero
	local lastSeen = Vector3.zero
	local seenT = 0
	local acc = 0
	local nextDash = 2
	local diveUntil = -1
	local dashLeft = 0
	for _ = 1, 300 * clientHz do -- 5 minutes
		local dt = 1 / clientHz
		t += dt
		local speed = FASTEST
		if t >= nextDash then
			nextDash = t + Config.Dash.Cooldown[5] + rng:NextNumber() * 2
			Guard.dashed(h)
			dashLeft = Config.Dash.Time
		end
		local v = Vector3.new(speed, 0, 0)
		if dashLeft > 0 then
			dashLeft -= dt
			v = Vector3.new(FASTEST * Config.Dash.Mult, 0, 0)
		end
		if rng:NextNumber() < 0.004 then
			diveUntil = t + 2
		end
		local dive = t < diveUntil
		if dive then
			v = Vector3.new(55 * 1.32 * DV.Speed, -DV.Sink, 0)
		end
		pos += v * dt
		if rng:NextNumber() > 0.1 then
			table.insert(samples, { t = t, pos = pos })
		end
		if t >= nextStall then
			stallUntil = t + 0.2 + rng:NextNumber() * 0.7
			nextStall = t + 2 + rng:NextNumber() * 3
		end
		-- what has arrived by now (300 ms late; nothing during a stall)
		if t >= stallUntil then
			while #samples > 0 and samples[1].t <= t - 0.3 do
				local s = table.remove(samples, 1) :: any
				seen = s.pos
			end
		end
		acc += dt
		if acc >= DT - 1e-9 then
			Guard.setDiving(h, dive)
			T.guard(h, seen - lastSeen, acc, { lane = true })
			lastSeen = seen
			T.run(acc, acc) -- the Kit clock moves with the checks (dive grace)
			acc = 0
			seenT = t
		end
	end
	expect(seenT > 0 and T.stats().guard == f0, "flags on a bad connection: " .. (T.stats().guard - f0))
end)
