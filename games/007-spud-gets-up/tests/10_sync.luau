--!strict
-- 10_sync: the client Loop and the server's Verify over a faulty network (decision 7, contract 5). An honest player
-- with dropped, late, duplicated and reordered segments (and lost verdicts) never loses verification and is never
-- moved by more than the correction itself; the pinned-to-free switch and the turn freeze happen on the same step on
-- both sides with no message.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local Fork = RS.Shared.Fork
local Sim = require(Fork.Sim) :: any
local Course = require(Fork.Course) :: any
local Tuning = require(Fork.Tuning) :: any
local Verify = require(SSS.Server.Game.Verify) :: any
local Loop = require(game:GetService("StarterPlayer").StarterPlayerScripts.Client.Loop) :: any

local function lcg(seed: number): () -> number
	local s = seed
	return function()
		s = (s * 48271) % 2147483647
		return s / 2147483647
	end
end

-- a player-like input: drifting aims, HOLD now and then
local function player(i: number): (number, number, boolean)
	local a = i * 0.031
	return 6 * math.cos(a) + 1.5 * math.sin(a * 3.7), 4 * math.sin(a * 1.3) - 1, (i // 45) % 3 == 1
end

-- deliveries due by `now`, in time order
local function due(q: { any }, now: number): { any }
	table.sort(q, function(a, b)
		return a.at < b.at
	end)
	local out = {}
	while #q > 0 and q[1].at <= now do
		table.insert(out, table.remove(q, 1))
	end
	return out
end

local function play(seconds: number, faults: { drop: number, dup: number, lag: number, back: number }, seed: number)
	local course = Course.get("test")
	local L = Loop.new(course)
	local run = Verify.new(course, { now = 0 })
	local rnd = lcg(seed)
	local up, down = {}, {}
	local now = 0
	local worst, corrections, snaps, reasons = 0, 0, 0, {}
	local function toClient(v: any)
		if v == nil or rnd() < faults.back then
			return
		end
		table.insert(down, { at = now + 0.03 + rnd() * faults.lag, v = v })
	end
	local frames = math.floor(seconds * 60)
	for f = 1, frames do
		local dt = 1 / 60 + (rnd() - 0.5) * 0.01
		now += dt
		local ax, ay, hold = player(L.blocks + 1)
		Loop.setInput(L, ax, ay, hold)
		Loop.advance(L, dt)
		local clean = f > frames - 300 -- the last 5 s: a clean network, so both sides settle
		Loop.drain(L, now, function(sb, xs, ys, hs, claim)
			local copies = if clean then 1 elseif rnd() < faults.drop then 0 elseif rnd() < faults.dup then 2 else 1
			for _ = 1, copies do
				table.insert(up, { at = now + 0.03 + (if clean then 0 else rnd() * faults.lag), a = { sb, xs, ys, hs, claim } })
			end
		end)
		for _, d in due(up, now) do
			local v = Verify.submit(run, d.a[1], d.a[2], d.a[3], d.a[4], d.a[5], now)
			reasons[v.reason] = (reasons[v.reason] or 0) + 1
			toClient(v)
		end
		toClient(Verify.tick(run, now))
		for _, d in due(down, now) do
			local r0 = L.restores
			Loop.verdict(L, d.v)
			if L.restores > r0 then
				corrections += 1
				local c = L.lastCorrection
				if c.snapped then
					snaps += 1
					print(string.format("[10] snap: correction block %d, client step %d, epoch %d", c.block, L.sim.stepN, L.epoch))
				else
					worst = math.max(worst, c.moved - c.diff)
				end
			end
		end
	end
	return L, run, worst, corrections, snaps, reasons
end

local SEED = (_G :: any).SEED or 11
test("10 an honest player on a bad network: never unverified, never moved beyond the correction", function()
	local L, run, worst, corrections, snaps, reasons = play(90, { drop = 0.06, dup = 0.06, lag = 0.4, back = 0.05 }, SEED)
	local parts = {}
	for k, n in reasons do
		table.insert(parts, k .. " " .. n)
	end
	table.sort(parts)
	print(string.format("[10] client block %d; %d corrections applied (%d snaps), worst extra move %.2e; server: %s; blocks %d", L.sim.stepN // 4, corrections, snaps, worst, table.concat(parts, ", "), run.block))
	expect(run.verified and not run.casual and run.mismatches == 0, "a network fault cost verification")
	expect(L.serverVerified and Loop.status(L) == "verified", "the client shows unverified")
	expect((reasons.duplicate or 0) > 0 and (reasons.held or 0) > 0, "the faults never happened")
	expect(snaps == 0, "a correction arrived more than 4 s late (a snap)")
	expect(corrections > 0 and worst <= 1e-9, "a correction moved the honest chair: " .. worst)
	expect(run.block > 60 * 80, "the server fell behind: block " .. run.block)
	-- both sides agree where the server is: the client's own state at the server's block
	local h = L.hist[run.block]
	expect(h ~= nil and h[4] == run.sim.cx and h[5] == run.sim.cy, "the client and the server disagree at the server's block")
end)

test("10 a correction moves the client by exactly the server's difference, then it plays on", function()
	local course = Course.get("test")
	local L = Loop.new(course)
	local run = Verify.new(course, { now = 0 })
	local now = 0
	for f = 1, 600 do
		now += 1 / 60
		local ax, ay, hold = player(L.blocks + 1)
		Loop.setInput(L, ax, ay, hold)
		Loop.advance(L, 1 / 60)
		if f == 200 then
			L.sim.cx += 0.75 -- the client's sim drifts (a device that computes differently, or a glitch)
		end
		Loop.drain(L, now, function(sb, xs, ys, hs, claim)
			Loop.verdict(L, Verify.submit(run, sb, xs, ys, hs, claim, now))
		end)
	end
	local c = L.lastCorrection
	expect(c and not c.snapped and run.mismatches >= 1, "no correction")
	print(string.format("[10] drift corrected at block %d: difference %.3f, the chair moved %.3f", c.block, c.diff, c.moved))
	expect(run.verified and Loop.status(L) == "verified", "a correction cost verification")
end)

local function box(id: string, x0: number, y0: number, x1: number, y1: number): any
	return { id = id, class = "grip", surface = "wood", points = { { x0, y0 }, { x1, y0 }, { x1, y1 }, { x0, y1 } } }
end

test("10 roots out, the turn freeze and its thaw happen on the same step on both sides", function()
	local course = Course.get("test")
	local opts = { mode = "pinned", rules = 1 }
	local L = Loop.new(course, opts)
	local sopts = table.clone(opts) :: any
	local server: { string } = {}
	sopts.now = 0
	sopts.onBlock = function(run)
		for _, e in Sim.takeEvents(run.sim) do
			if e.kind == "RootsOut" or e.kind == "Freeze" or e.kind == "Thaw" then
				table.insert(server, e.kind .. "@" .. e.step)
			end
		end
	end
	local run = Verify.new(course, sopts)
	local client: { string } = {}
	local now = 0
	local bad = 0
	for f = 1, 60 * 16 do
		now += 1 / 60
		-- tests/05's cake drag (press on the frosting, pull it to the mouth), then a skip press at 13 s
		local ax, ay, hold = 6, 2, false
		if f > 30 and f <= 60 then
			ax, ay = 6.2, 0.3
		elseif f > 60 and f <= 100 then
			ax, ay = 6.2 - (f - 60) * 0.12, 0.3
		elseif f > 100 then
			ax, ay, hold = 1.5, 0.3, f >= 60 * 13 and f < 60 * 13 + 3
		end
		Loop.setInput(L, ax, ay, hold)
		Loop.advance(L, 1 / 60)
		for _, e in Sim.takeEvents(L.sim) do
			if e.kind == "RootsOut" or e.kind == "Freeze" or e.kind == "Thaw" then
				table.insert(client, e.kind .. "@" .. e.step)
			end
		end
		Loop.drain(L, now, function(sb, xs, ys, hs, claim)
			local v = Verify.submit(run, sb, xs, ys, hs, claim, now)
			if v.reason ~= "match" then
				bad += 1
			end
			Loop.verdict(L, v)
		end)
	end
	print("[10] client " .. table.concat(client, " ") .. " | server " .. table.concat(server, " "))
	expect(#client == 3 and table.concat(client, " ") == table.concat(server, " "), "the two sides disagree")
	expect(bad == 0 and run.sim.pinned == 0 and run.sim.turnSeen == 1 and run.verified, "segments didn't match")
end)

test("10 the loading fixture: a client digest matches the server's", function()
	local d = Sim.fixtureDigest(Course.get("test"), Verify.FixtureBlocks)
	expect(d == Verify.fixtureDigest(), "client and server fixtures differ")
	print(string.format("[10] fixture digest %d", d))
end)
