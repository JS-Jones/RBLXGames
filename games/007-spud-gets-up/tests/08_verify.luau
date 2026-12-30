--!strict
-- 08_verify: the server's own sim is the authority (decisions 7-10, contract 5): corrections with epochs, stale and
-- duplicate segments dropped without penalty, held segments and resyncs, the elapsed-time budget, casual mode, a
-- tampered client gains nothing, leaving mid-fling saves where the chair lands, the loading fixture.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local Fork = RS.Shared.Fork
local Sim = require(Fork.Sim) :: any
local Course = require(Fork.Course) :: any
local Tuning = require(Fork.Tuning) :: any
local Verify = require(SSS.Server.Game.Verify) :: any

local function seg(client: any, blocks: number, f: (number) -> (number, number, boolean), epoch: number?)
	for b = 1, blocks do
		local ax, ay, hold = f(b)
		Sim.setInput(client, ax, ay, hold)
		for _ = 1, Tuning.InputEvery do
			Sim.step(client)
		end
	end
	local log = Sim.takeInputLog(client)
	local claim = Sim.checkpoint(client)
	table.insert(claim, epoch or 1)
	return log, claim
end

local function wiggle(b: number): (number, number, boolean)
	return 4 + (b % 20) * 0.2, -2 + (b % 7) * 0.3, b % 30 > 15
end

local function send(run: any, log: any, claim: any, now: number?): any
	return Verify.submit(run, log.start, log.x, log.y, log.h, claim, now or 1e6)
end

test("08 a genuine client is verified segment after segment", function()
	local run = Verify.new("test", { now = 0 })
	local client = Sim.new(Course.get("test"))
	for _ = 1, 10 do
		local log, claim = seg(client, 60, wiggle)
		local v = send(run, log, claim)
		expect(v.ok and v.reason == "match", "genuine segment: " .. v.reason)
	end
	expect(run.verified and not run.casual and run.corrections == 0, "a genuine run lost verification")
end)

test("08 a tampered claim is corrected, never adopted: the server's height is the honest one", function()
	local run = Verify.new("test", { now = 0 })
	local honest = Verify.new("test", { now = 0 })
	local client = Sim.new(Course.get("test"))
	local twin = Sim.new(Course.get("test"))
	for i = 1, 3 do
		local log, claim = seg(client, 60, wiggle, run.epoch)
		local hlog, hclaim = seg(twin, 60, wiggle)
		send(honest, hlog, hclaim)
		claim[Sim.index.cy] += if i == 1 then 0.5 else 500
		local v = send(run, log, claim)
		expect(not v.ok and v.reason == "mismatch" and v.correction and v.epoch == i + 1, "tamper " .. i .. ": " .. v.reason)
		Sim.restore(client, v.correction) -- what Loop does (with nothing to replay here)
	end
	expect(Sim.digest(run.sim) == Sim.digest(honest.sim), "the server's sim isn't the honest one")
	expect(run.bestHeight == honest.bestHeight and run.verifiedBest <= honest.verifiedBest, "the tamper gained height")
	-- 3 mismatches in 20 s: casual, and from then on nothing reaches the verified best
	expect(run.casual and not run.verified, "repeated corrections didn't go casual")
	local vb = run.verifiedBest
	local log, claim = seg(client, 60, wiggle, run.epoch)
	claim[Sim.index.cy] += 500 -- a teleport: implausible even in casual
	local v = send(run, log, claim)
	expect(v.reason == "implausible" and v.correction and run.sim.cy < 100, "casual took a teleport: " .. v.reason)
	Sim.restore(client, v.correction)
	local log2, claim2 = seg(client, 60, wiggle, run.epoch)
	local v2 = send(run, log2, claim2)
	expect(v2.ok and v2.reason == "adopted" and run.verifiedBest == vb, "casual: " .. v2.reason)
	print(string.format("[08] tampers corrected; casual after %d mismatches; verified best %.2f stays", run.mismatches, vb))
end)

test("08 bad arguments are rejected without touching the run", function()
	local run = Verify.new("test", { now = 0 })
	local client = Sim.new(Course.get("test"))
	local log, claim = seg(client, 10, wiggle)
	local before = Sim.digest(run.sim)
	local bigEpoch = table.clone(claim)
	bigEpoch[#bigEpoch] = 9
	local cases = {
		{ "x", log.x, log.y, log.h, claim },
		{ 0, { 1.5 }, { 0 }, { 0 }, claim },
		{ 0, { 0 / 0 }, { 0 }, { 0 }, claim },
		{ 0, { 99999 }, { 0 }, { 0 }, claim },
		{ 0, log.x, log.y, { 2 }, claim },
		{ 0, log.x, { 1 }, log.h, claim },
		{ 0, table.create(500, 0), table.create(500, 0), table.create(500, 0), claim },
		{ 0, log.x, log.y, log.h, { 1, 2, 3 } },
		{ 0, log.x, log.y, log.h, "cp" },
		{ 0, log.x, log.y, log.h, bigEpoch },
	}
	for i, c in cases do
		local v = Verify.submit(run, c[1], c[2], c[3], c[4], c[5], 1e6)
		expect(not v.ok and v.reason == "bad", "bad case " .. i .. ": " .. v.reason)
	end
	expect(Sim.digest(run.sim) == before and run.verified and run.block == 0 and run.epoch == 1, "a bad call changed the run")
end)

test("08 stale, duplicate, held and late segments: never a penalty", function()
	local run = Verify.new("test", { now = 0 })
	local client = Sim.new(Course.get("test"))
	local l1, c1 = seg(client, 30, wiggle)
	local l2, c2 = seg(client, 30, wiggle)
	local l3, c3 = seg(client, 30, wiggle)
	-- reordered: 3, 2 held; 1 fills the hole and all three run
	expect(send(run, l3, c3, 1).reason == "held" and send(run, l2, c2, 1).reason == "held", "not held")
	local v = send(run, l1, c1, 1)
	expect(v.reason == "match" and run.block == 90 and #run.held == 0, "held segments didn't run: " .. v.reason)
	-- a duplicate
	expect(send(run, l2, c2, 1).reason == "duplicate", "duplicate not dropped")
	-- a hole that never fills: a resync after HeldWait, then the old epoch is stale
	seg(client, 30, wiggle) -- lost
	local l5, c5 = seg(client, 30, wiggle)
	expect(send(run, l5, c5, 2).reason == "held", "not held")
	expect(Verify.tick(run, 2.6) ~= nil and run.epoch == 2, "no resync after the wait")
	local l6, c6 = seg(client, 30, wiggle)
	local s = send(run, l6, c6, 3)
	expect(s.reason == "stale" and s.correction and s.epoch == 2, "an old-epoch segment wasn't stale with the correction")
	expect(run.verified and not run.casual and run.mismatches == 0 and run.resyncs == 1, "a network fault was penalised")
end)

test("08 the elapsed-time budget: no more input than real time allows", function()
	local run = Verify.new("test", { now = 0 })
	local client = Sim.new(Course.get("test"))
	local got = {}
	for i = 1, 10 do
		local log, claim = seg(client, 120, wiggle)
		got[i] = send(run, log, claim, 1).reason
	end
	-- 1 s after the start: 60 + 300 blocks fit, so 3 segments of 120 run and the 4th is over budget
	expect(got[3] == "match" and got[4] == "budget", "budget: " .. table.concat(got, ","))
	expect(run.block == 360, "blocks past the budget ran")
end)

test("08 leaving mid-fling saves where the chair lands, never in the air or back on the ledge", function()
	local run = Verify.new("test", { now = 0 })
	Verify.place(run, 20, 18, 1, 0)
	run.sim.cvx, run.sim.cvy = 12, 25 -- a fling on its way up
	local y0 = run.sim.cy
	local land = Verify.landing(run)
	print(string.format("[08] mid-fling quit at y %.1f: lands (%.2f, %.2f) after %d steps, rested %s", y0, land.x, land.y, land.steps, tostring(land.rested)))
	expect(land.rested and math.abs(land.y - Tuning.RestHeight) < 0.1 and land.x > 20, "didn't land on the floor ahead")
	expect(run.sim.cy == y0, "landing moved the live sim")
	-- withheld input: the lag since the last segment
	expect(Verify.lag(run, 10) == 10, "lag")
end)

test("08 the loading fixture: the right digest stays verified, a wrong or missing one is casual", function()
	local a, b, c = Verify.new("test"), Verify.new("test"), Verify.new("test")
	local d = Sim.fixtureDigest(Course.get("test"), Verify.FixtureBlocks)
	expect(Verify.fixture(a, d) and a.verified and not a.casual, "the right digest failed")
	expect(not Verify.fixture(b, d + 1) and b.casual, "a wrong digest stayed verified")
	expect(not Verify.fixture(c, nil) and c.casual and c.casualWhy == "fixture", "a missing digest stayed verified")
end)
