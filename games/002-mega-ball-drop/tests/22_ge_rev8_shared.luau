--!strict
-- 22_ge_rev8_shared (gameplay-engineer): rev 8 step 2, the shared layer offline (advisor #6). Dense shafts and the 8
-- elements, Splitter children, Wire rev 5, and the MEASUREMENTS that gate the Layout freeze: fall p50/p95/max, events,
-- bytes and ms per ball per floor, and the aim ratio (HOME RING sweep vs a random pour on an always-moving rail).
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.Shared.Config)
local Layout = require(RS.Shared.Layout)
local Formula = require(RS.Shared.Formula)
local Motion = require(RS.Shared.Motion)
local Wire = require(RS.Shared.Wire)
local Sim = require(RS.Shared.Sim)
local Batch = require(RS.Shared.Sim.Batch)

local K = Sim.Kinds

test("elements: placed per floor, portals exit lower, one vortex, rings clear, slot ids stable", function()
	local counts: { [string]: number } = {}
	for _, p: any in Layout.Pegs do
		counts[p.el] = (counts[p.el] or 0) + 1
	end
	local parts = {}
	for el, n in counts do
		table.insert(parts, el .. " " .. n)
	end
	table.sort(parts)
	print("slots: " .. table.concat(parts, ", "))
	for _, el in { "Bumper", "Spinner", "BouncePad", "GoldPeg", "Splitter", "Portal", "CometPeg", "Vortex" } do
		expect((counts[el] or 0) >= 1, "no " .. el)
	end
	expect(counts.Vortex == 1, "one vortex")
	for _, p: any in Layout.Elements.Portal do
		expect(p.exit and p.exit.y < p.y - 4, "portal exit below its entry")
		for _, r in Layout.Rings do
			expect(not (r.y < p.y and r.y >= p.exit.y - 4), "a portal jumps over ring " .. r.k)
		end
	end
	for _, p: any in Layout.Pegs do
		if p.el ~= "Peg" and p.el ~= "PortalExit" and not p.gone then
			expect(p.shaft >= Config.Elements[p.el].New, ("%s %d below its floor's shaft"):format(p.el, p.id))
		end
	end
end)

local function drops(floor: number, n: number, seed: number): { any }
	local out = {}
	local rng = Random.new(seed)
	for _ = 1, n do
		table.insert(out, Sim.drop(Layout, Config, {
			floor = floor,
			x = rng:NextNumber() * 100 - 50,
			t0 = rng:NextNumber() * 3600,
			seed = rng:NextInteger(1, 2 ^ 30),
			machine = { MachineT0 = 0 },
		}))
	end
	return out
end

test("sim: every element fires from the top floor; portal teleports, vortex holds, comet, splitter child inherits", function()
	local seen: { [number]: number } = {}
	local hold, portal, child = false, false, false
	local paths = drops(10, 300, 21)
	for _, path in paths do
		for i, e in path.events do
			seen[e.kind] = (seen[e.kind] or 0) + 1
			if e.kind == K.VortexIn then
				local nx = path.events[i + 1]
				expect(nx and nx.kind == K.VortexOut and math.abs(nx.t - e.t - Config.Elements.Vortex.Hold) < 1e-6, "vortex hold")
				local hx, hy = Motion.sample({ t0 = 0, landT = path.landT, events = path.events }, e.t + 0.4)
				expect(math.abs(hx - e.x) < 1e-6 and math.abs(hy - e.y) < 1e-6, "held in place")
				hold = true
			elseif e.kind == K.Portal then
				portal = true
			end
		end
		if path.comet then
			expect(Formula.ballPay({ ballValue = 1, pegValue = 1, hits = path.hits, pts = path.pts, bin = 6, binPower = 1, floor = 1, comet = true })
				== math.floor((1 + path.pts) * 25 * Config.Elements.CometPeg.Mult), "comet x1.5")
		end
		local s = path.split
		if s and not child then
			local c = Sim.drop(Layout, Config, { floor = 10, x = s.x, t0 = 0, seed = 5, machine = { MachineT0 = 0 }, from = s })
			expect(c.child and c.split == nil and c.events[1].kind == K.Split and c.events[1].t == s.t, "child starts at the split")
			expect(c.pts >= s.pts and c.hits >= s.hits and bit32.band(c.ringMask, s.ringMask) == s.ringMask, "child inherits")
			expect(c.landT > s.t, "child lands after the split")
			child = true
		end
	end
	local parts = {}
	for _, kind in { 13, 14, 15, 16, 17, 18, 19, 21 } do
		table.insert(parts, ("k%d %d"):format(kind, seen[kind] or 0))
	end
	print("element events over 300 top drops: " .. table.concat(parts, ", "))
	expect(hold and portal and child, ("hold %s portal %s child %s"):format(tostring(hold), tostring(portal), tostring(child)))
	for _, kind in { K.Bumper, K.Spinner, K.BouncePad, K.GoldPeg, K.Split, K.CometPeg } do
		expect((seen[kind] or 0) > 0, "never hit kind " .. kind)
	end
	-- deterministic
	local a = Sim.drop(Layout, Config, { floor = 10, x = 3.3, t0 = 77, seed = 99, machine = { MachineT0 = 0 } })
	local b = Sim.drop(Layout, Config, { floor = 10, x = 3.3, t0 = 77, seed = 99, machine = { MachineT0 = 0 } })
	expect(#a.events == #b.events and a.landT == b.landT and a.pts == b.pts, "deterministic")
end)

test("wire rev 5: 13-byte events (+2 with ax), 57-byte header, flags, skin/trail, round trip", function()
	local path = drops(10, 1, 3)[1]
	local evs = path.events
	evs[2] = table.clone(evs[2])
	evs[2].ax = 12.5
	local msg = { t0 = 1.8e9 + 0.123, ballId = 7, owner = 123, dropId = 9, floor = 10, gold = true, jackpot = false,
		nearMiss = false, split = false, child = true, comet = true, home = true, bin = path.bin, landT = path.landT, pay = 1234,
		pegPts = 2.5, rings = path.rings, ringMask = path.ringMask, weight = 3, skin = 5, trail = 2, events = evs }
	local b = Wire.encode({ msg })
	local expectLen = 2 + 57 + 13 * #evs + 2
	expect(buffer.len(b) == expectLen and Wire.size({ msg }) == expectLen, ("bytes %d vs %d"):format(buffer.len(b), expectLen))
	local d = Wire.decode(b)[1]
	expect(d.child and d.comet and d.home and d.gold and d.skin == 5 and d.trail == 2 and d.weight == 3, "header")
	expect(#d.events == #evs and math.abs(d.events[2].ax - 12.5) < 1e-9 and d.events[3].ax == 0, "ax flag")
	for i, e in evs do
		local q = d.events[i]
		expect(q.kind == e.kind and q.id == e.id and math.abs(q.x - e.x) <= 0.0051 and math.abs(q.vy - e.vy) <= 0.0051
			and math.abs(q.t - e.t) <= 0.00026, "event " .. i)
	end
end)

test("MEASURE: per floor fall p50/p95/max, events, bytes and ms per ball", function()
	print("floor | fall p50 p95 max (s) | events avg p95 p99 max | bytes/ball | ms/ball | home | split | settles")
	for f = 1, 10 do
		task.wait()
		local s = Batch.drops(if f >= 7 then 150 else 120, { floor = f, seed = 40 + f })
		print(("F%-2d | %.2f %.2f %.2f | %.0f %d %d %d | %.0f | %.2f | %.2f | %.2f | %d"):format(f, s.p50Fall, s.p95Fall, s.maxFall,
			s.avgEvents, s.p95Events, s.p99Events, s.maxEvents, s.bytesPerBall, s.msPerBall, s.homeRate, s.splitRate, s.settles))
		expect(s.maxFall < Config.Sim.SettleAt + 0.01 and s.maxEvents <= Config.Sim.MaxEvents, "limits F" .. f)
		expect(s.outs == 0, "outs F" .. f)
	end
end)

test("MEASURE: aim ratio, HOME RING sweep vs random pour (rail 10/s, 1 ball / 0.1 s, 16 balls, never pauses)", function()
	local ratios = {}
	for _, f in { 2, 4, 6, 8, 10 } do
		task.wait()
		local o = { floor = f, balls = 16, pause = false, railSpeed = 10, rate = 10, seed = 70 + f }
		o.policy = "now"
		local now = Batch.trips(40, o)
		task.wait()
		o.policy = "home"
		local aim = Batch.trips(40, o)
		local r = aim.avgPayNoJackpot / math.max(1, now.avgPayNoJackpot)
		table.insert(ratios, r)
		print(("F%d now pay %.0f home %.2f | aimed pay %.0f home %.2f lane balls %.1f | ratio %.2f"):format(f,
			now.avgPayNoJackpot, now.homeRate, aim.avgPayNoJackpot, aim.homeRate, aim.avgLineRings, r))
	end
	local sum = 0
	for _, r in ratios do
		sum += r
	end
	print(("aim ratio mean %.2f (target >= 1.3)"):format(sum / #ratios))
end)
