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

local function feedFor(h: any, speed: number, seconds: number): number
	local flags0 = T.stats().guard
	for _ = 1, math.floor(seconds * HZ + 0.5) do
		T.guard(h, speed * DT, DT)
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
			T.guard(h, v * DT, DT)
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
			T.guard(h, 0, DT)
		end
		T.guard(h, FASTEST * DT * 4, DT) -- 4 ticks of travel at once
		for _ = 1, 6 do
			T.guard(h, FASTEST * DT, DT)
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
	T.guard(h, Config.Sea.Bounce + 110 * DT, DT)
	T.guard(h, 110 * DT, DT)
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
