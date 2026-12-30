--!strict
-- 08_verify: the server replays the client's input blocks and checks its claims (advice 6-7).
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local Fork = RS.Shared.Fork
local Sim = require(Fork.Sim)
local Course = require(Fork.Course)
local Tuning = require(Fork.Tuning)
local Verify = require(SSS.Server.Game.Verify)

local function clientSegment(client: any, blocks: number, f: (number) -> (number, number, boolean))
	for b = 1, blocks do
		local ax, ay, hold = f(b)
		Sim.setInput(client, ax, ay, hold)
		for _ = 1, Tuning.InputEvery do
			Sim.step(client)
		end
	end
	local log = Sim.takeInputLog(client)
	return log, Sim.checkpoint(client)
end

local function wiggle(b: number): (number, number, boolean)
	return 4 + (b % 20) * 0.2, -2 + (b % 7) * 0.3, b % 30 > 15
end

test("a genuine client is verified segment after segment", function()
	local run = Verify.new("test")
	local client = Sim.new(Course.get("test"))
	for _ = 1, 10 do
		local log, cp = clientSegment(client, 60, wiggle)
		local v = Verify.submit(run, log.start, log.x, log.y, log.h, cp)
		expect(v.ok and v.reason == "match", "genuine segment rejected: " .. v.reason)
	end
	expect(run.verified, "a genuine run lost verification")
	print(string.format("[verify] 10 genuine segments verified; best height %.2f", run.bestHeight))
end)

test("a small false claim is adopted but the run loses verification; an impossible one is refused", function()
	local run = Verify.new("test")
	local client = Sim.new(Course.get("test"))
	local log, cp = clientSegment(client, 60, wiggle)
	cp[Sim.index.cy] += 0.5 -- claim half a stud more height
	local v = Verify.submit(run, log.start, log.x, log.y, log.h, cp)
	expect(v.ok and not v.verified, "small mismatch should be adopted, unverified: " .. v.reason)
	local log2, cp2 = clientSegment(client, 60, wiggle)
	cp2[Sim.index.cy] += 500 -- teleport up
	local v2 = Verify.submit(run, log2.start, log2.x, log2.y, log2.h, cp2)
	print("[verify] " .. v.reason .. " / " .. v2.reason)
	expect(not v2.ok and v2.correction ~= nil, "a 500-stud jump was not refused")
	expect(run.sim.cy < 100, "the server took the teleport")
	expect(run.refusals == 1 and run.mismatches == 2, "counters off")
end)

test("bad arguments are rejected without touching the run", function()
	local run = Verify.new("test")
	local client = Sim.new(Course.get("test"))
	local log, cp = clientSegment(client, 10, wiggle)
	local before = Sim.hash(run.sim)
	local cases = {
		{ "x", log.x, log.y, log.h, cp },
		{ 0, { 1.5 }, { 0 }, { 0 }, cp },
		{ 0, { 0 / 0 }, { 0 }, { 0 }, cp },
		{ 0, { 99999 }, { 0 }, { 0 }, cp },
		{ 0, log.x, log.y, { 2 }, cp },
		{ 0, log.x, { 1 }, log.h, cp },
		{ 0, table.create(500, 0), table.create(500, 0), table.create(500, 0), cp },
		{ 0, log.x, log.y, log.h, { 1, 2, 3 } },
		{ 0, log.x, log.y, log.h, "cp" },
	}
	for i, c in cases do
		local v = Verify.submit(run, c[1], c[2], c[3], c[4], c[5])
		expect(not v.ok, "bad case " .. i .. " accepted")
	end
	expect(Sim.hash(run.sim) == before and run.verified and run.block == 0, "a bad call changed the run")
end)

test("out-of-order blocks are refused with the server's state; a tuned client is never verified", function()
	local run = Verify.new("test")
	local client = Sim.new(Course.get("test"))
	clientSegment(client, 30, wiggle) -- the server never sees these
	local log, cp = clientSegment(client, 30, wiggle)
	local v = Verify.submit(run, log.start, log.x, log.y, log.h, cp)
	expect(not v.ok and v.reason == "out of order" and v.correction, "gap not refused")
	local run2 = Verify.new("test")
	local tuned = Sim.new(Course.get("test"))
	Sim.setTuning(tuned, { DriveOmega = 30 }) -- the same number, but tuned
	local log2, cp2 = clientSegment(tuned, 30, wiggle)
	local v2 = Verify.submit(run2, log2.start, log2.x, log2.y, log2.h, cp2)
	expect(v2.ok and not run2.verified, "a tuned client stayed verified")
end)

test("the save pose: only a verified, resting, not-digging state", function()
	local run = Verify.new("test")
	local client = Sim.new(Course.get("test"))
	local log, cp = clientSegment(client, 60, function()
		return 4, 0.5, false
	end)
	Verify.submit(run, log.start, log.x, log.y, log.h, cp)
	local pose = Verify.savePose(run)
	expect(pose ~= nil, "no save pose after resting a second")
	local probe = Sim.new(Course.get("test"))
	Sim.restore(probe, pose :: { number })
	expect(probe.dug == 0 and probe.chairTouch == 1, "save pose not resting")
end)
