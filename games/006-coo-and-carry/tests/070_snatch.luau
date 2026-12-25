--!strict
-- 070 the Snatch (contract §5.7; gdd §10; decisions 4, 18, 19; advice 2 and 3): every refusal, the push of
-- non-geometric eligibility (snatchable / eyes), the rewound range check, hit (crate away from the snatcher with its
-- head start, Ruffled, pair lock, revenge allowed), miss (dash cooldown x2), the counter (even on cooldown; at 0 / 50 /
-- 150 / 250 ms one-way lag), two snatchers on one target, Postbirds (seeded reaction, NPC lock), crates only in M1.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")

local Game = require(SSS.Server.Game) :: any
local Config = require(RS.Shared.Config) :: any
local Rules = require(RS.Shared.Rules) :: any
local MR = require(RS.Shared.MailRules) :: any
local T = Game.Test

local S = Config.Snatch
local OPEN = Vector3.new(-300, 250, 400)
local FWD = Vector3.new(0, 0, -1)

local function runTo(t: number)
	while T.now() < t - 1e-6 do
		local d = math.min(0.02, t - T.now())
		T.run(d, d)
	end
end

local function bird(name: string, pos: Vector3, opts: any?): any
	local o = opts or {}
	local h = T.add(name, {
		satchel = o.satchel or 3,
		fledged = o.fledged ~= false,
		cargo = o.cargo or { { g = "Fish", n = 9 } },
	})
	T.place(h, pos, Vector3.zero, o.heading or FWD)
	return h
end

local function pairAB(seed: number, aOpts: any?, bOpts: any?, bAt: Vector3?): (any, any)
	T.boot(seed)
	local a = bird("A", OPEN, aOpts)
	local b = bird("B", bAt or (OPEN + FWD * 20), bOpts)
	T.run(0.1)
	return a, b
end

local function lastEnd(h: any): any
	local e = T.events(h, "snatchEnd")
	return if #e > 0 then e[#e][2] else nil
end

local function refused(a: any, target: string, reason: string, what: string)
	T.run(0.6, 0.1) -- the Snatch remote allows 2/s
	local _, r = T.snatch(a, target)
	local e = lastEnd(a)
	expect(r == reason and e and e.result == "refused" and e.reason == reason, what .. ": got " .. tostring(r))
end

-- A lunges onto B (keeps A's ring) until the snatch resolves
local function chase(a: any, b: any, untilT: number)
	while T.now() < untilT do
		T.move(a, T.pos(b) + Vector3.new(0, 0, 1))
		T.run(0.02, 0.02)
	end
end

test("pure: Rules.canSnatch covers every rule", function()
	local base = { key = "a", fledgling = false, zone = "high", load = 3, ruffledUntil = 0, dizzyUntil = 0 }
	local tgt = { key = "b", fledgling = false, zone = "high", load = 3, ruffledUntil = 0, dizzyUntil = 0 }
	local ctx = { now = 10, pairUntil = 0, npcUntil = 0 }
	expect(Rules.canSnatch(base, tgt, ctx), "ok")
	local function why(a: any, b: any, c: any): string?
		local _, r = Rules.canSnatch(a, b, c)
		return r
	end
	local function with(t: any, k: string, v: any): any
		local c = table.clone(t)
		c[k] = v
		return c
	end
	expect(why(base, with(tgt, "key", "a"), ctx) == "self", "self")
	expect(why(with(base, "npc", true), tgt, ctx) == "npc", "Postbirds never snatch")
	expect(why(with(base, "fledgling", true), tgt, ctx) == "fledgling", "fledgling snatcher")
	expect(why(base, with(tgt, "fledgling", true), ctx) == "fledgling", "fledgling target")
	expect(why(with(base, "zone", "safe"), tgt, ctx) == "zone", "safe roof")
	expect(why(base, with(tgt, "zone", "low"), ctx) == "target", "low target")
	expect(why(with(base, "load", 2), tgt, ctx) == "carry", "snatcher carries 3+")
	expect(why(base, with(tgt, "load", 2), ctx) == "empty", "target carries 3+ (letters don't count)")
	expect(why(base, with(tgt, "ruffledUntil", 20), ctx) == "ruffled", "ruffled")
	expect(why(with(base, "dizzyUntil", 20), tgt, ctx) == "dizzy", "dizzy")
	expect(why(base, tgt, with(ctx, "pairUntil", 20)) == "pair", "pair lock")
	expect(why(base, with(tgt, "npc", true), with(ctx, "npcUntil", 20)) == "npclock", "npc lock")
end)

test("refusals by the real remote, each answered with snatchEnd refused", function()
	local a, b = pairAB(701)
	refused(a, T.key(a), "self", "self")
	refused(a, "p999", "target", "unknown target")
	-- fledgling target
	local f = bird("Fledge", OPEN + FWD * 15 + Vector3.new(5, 0, 0), { fledged = false })
	T.run(0.1)
	refused(a, T.key(f), "fledgling", "fledgling")
	T.run(1)
	-- range and cone
	local far = bird("Far", OPEN + FWD * 60 + Vector3.new(-40, 0, 0))
	local back = bird("Back", OPEN - FWD * 20 + Vector3.new(-40, 0, 0))
	T.place(far, OPEN + FWD * 60, Vector3.zero)
	T.place(back, OPEN - FWD * 20, Vector3.zero)
	T.run(0.1)
	refused(a, T.key(far), "range", "range")
	T.run(1)
	refused(a, T.key(back), "cone", "cone")
	T.run(1)
	-- cooldown: the lunge spends the dash
	T.dash(a, FWD)
	refused(a, T.key(b), "cooldown", "dash on cooldown")
	-- letters only: crates are the only thing to snatch in M1
	local a2, l = pairAB(702, nil, { cargo = {} })
	T.give(l, MR.arcSpec("Whistle", 2, OPEN, { rank = 1, wings = 1 }))
	refused(a2, T.key(l), "empty", "letters-only bird")
	local a3, b3 = pairAB(703, { cargo = { { g = "Fish", n = 2 } } })
	refused(a3, T.key(b3), "carry", "snatcher must carry 3")
	local a4, b4 = pairAB(704, nil, nil, Vector3.new(-300, 100, 380))
	refused(a4, T.key(b4), "target", "target in the low sky")
	local a5, b5 = pairAB(705)
	T.place(a5, Vector3.new(0, 250, 850), Vector3.zero, FWD)
	T.place(b5, Vector3.new(0, 250, 830), Vector3.zero)
	T.run(0.1)
	refused(a5, T.key(b5), "zone", "inside a Safe Roof")
end)

test("eligibility push: snatchable to the snatcher, eyes to the target (within 40)", function()
	local a, b = pairAB(706)
	T.run(0.5)
	local s = T.events(a, "snatchable")
	local e = T.events(b, "eyes")
	expect(#s > 0 and table.find(s[#s][2].ids, T.key(b)) ~= nil, "A sees B as snatchable")
	expect(#e > 0 and table.find(e[#e][2].ids, T.key(a)) ~= nil, "B sees the shifty eye of A")
end)

test("hit: B's top crate flies on with A's head start; B Ruffled; pair lock one way, revenge at once", function()
	local a, b = pairAB(707)
	local ok, r = T.snatch(a, T.key(b))
	expect(r == "ok", "accepted: " .. tostring(r))
	expect(#T.events(b, "glint") == 1 and a.attrs.LungeAt ~= nil and a.attrs.LungeTarget == T.key(b), "glint + lunge attrs")
	chase(a, b, T.now() + S.CounterWindow + 0.05)
	local e = lastEnd(a)
	expect(e and e.result == "hit", "hit: " .. tostring(e and e.result))
	expect(T.state(b).load == 6, "B lost one crate (3 fish)")
	local it = T.loose()[1]
	expect(it and it.head == T.key(a) and it.victim == T.key(b), "A has the head start")
	local away = Vector3.new(it.v0.X, 0, it.v0.Z).Unit
	local fromA = Vector3.new(T.pos(b).X - T.pos(a).X, 0, T.pos(b).Z - T.pos(a).Z)
	expect(fromA.Magnitude < 1e-3 or away:Dot(fromA.Unit) > 0, "flies away from A")
	expect(T.state(b).ruffledUntil > T.now() + 40, "B Ruffled 45 s")
	expect(T.state(a).stats.snatches == 1, "snatch stat")
	local c = bird("C", T.pos(b) - FWD * 15)
	T.place(c, T.pos(b) - FWD * 15, Vector3.zero, FWD)
	T.run(0.2)
	refused(c, T.key(b), "ruffled", "Ruffled immune to everyone")
	-- revenge: B may snatch A at once (B's Ruffled ends when it snatches)
	T.place(a, T.pos(b) + FWD * 15, Vector3.zero)
	T.run(0.1)
	T.seedCargo(a, { { g = "Fish", n = 9 } })
	local _, rr = T.snatch(b, T.key(a))
	expect(rr == "ok" and T.state(b).ruffledUntil == 0, "revenge allowed; Ruffled lost by snatching")
	T.run(S.Ruffled + 1)
	T.place(a, OPEN, Vector3.zero, FWD)
	T.place(b, OPEN + FWD * 20, Vector3.zero, FWD)
	T.seedCargo(b, { { g = "Fish", n = 9 } })
	T.run(0.1)
	refused(a, T.key(b), "pair", "A -> B pair lock 5 min")
end)

test("miss: the target got away; the snatcher's next dash cooldown doubles", function()
	local a, b = pairAB(708)
	T.snatch(a, T.key(b))
	T.move(b, T.pos(b) + FWD * 40)
	T.run(S.CounterWindow + 0.1, 0.02)
	expect(lastEnd(a).result == "miss" and T.state(b).load == 9, "miss")
	T.run(5)
	T.dash(a, FWD)
	local cd = Rules.dashCooldown(a.attrs.Wings)
	expect(math.abs((a.attrs.DashNextAt - T.now()) - cd * S.MissCooldownMult) < 0.05, "cooldown x2")
end)

test("counter at 0 / 50 / 150 / 250 ms: an alert dash (0.38 s after the glint) always counts, even on cooldown", function()
	for i, lag in { 0, 0.05, 0.15, 0.25 } do
		local a, b = pairAB(710 + i)
		T.setLag(b, lag)
		T.dash(b, Vector3.new(1, 0, 0)) -- B's dash is now on cooldown
		T.run(0.1, 0.02)
		local _, r = T.snatch(a, T.key(b))
		expect(r == "ok", "accepted")
		local t0 = T.now()
		runTo(t0 + lag + 0.38 + lag) -- the glint reaches B, B reacts in 0.38 s (alert), the dash comes back
		local ok, dr = T.dash(b, Vector3.new(1, 0, 0))
		expect(ok and dr == "ok", string.format("lag %.2f: counter dash accepted on cooldown (%s)", lag, tostring(dr)))
		runTo(t0 + 1.2)
		local e = lastEnd(b)
		expect(e and e.result == "countered", string.format("lag %.2f: countered (%s)", lag, tostring(e and e.result)))
		expect(T.state(a).dizzyUntil > T.now() and T.state(a).load == 6, "A Dizzy and lost its top crate")
		local it = T.loose()[1]
		expect(it and it.head == T.key(b), "B has the head start on A's crate")
		expect(T.state(b).stats.snatchDodges == 1, "snatchDodges stat")
		refused(a, T.key(b), "dizzy", "a Dizzy bird can't snatch")
		-- too late (0.6 s reaction): the snatch resolves first
		local a2, b2 = pairAB(720 + i)
		T.setLag(b2, lag)
		T.snatch(a2, T.key(b2))
		local t1 = T.now()
		local untilT = t1 + S.CounterWindow + math.min(2 * lag, S.LagCap) + 0.03
		chase(a2, b2, untilT)
		expect(lastEnd(a2).result == "hit", string.format("lag %.2f: a 0.6 s reaction is too late", lag))
	end
end)

test("rewind: A's range check uses where A saw B (2 x lag + interp ago)", function()
	T.boot(730)
	local a = bird("A", OPEN)
	local b = bird("B", OPEN + FWD * 25)
	T.setLag(a, 0.15)
	T.run(0.1)
	for k = 1, 12 do
		T.move(b, OPEN + FWD * (25 + k * (20 / 12)), FWD * 50)
		T.run(1 / 30, 1 / 30)
	end
	local _, r = T.snatch(a, T.key(b))
	expect(r == "ok", "accepted with the rewind: " .. tostring(r))
	T.boot(731)
	local a2 = bird("A", OPEN)
	local b2 = bird("B", OPEN + FWD * 25)
	T.run(0.1)
	for k = 1, 12 do
		T.move(b2, OPEN + FWD * (25 + k * (20 / 12)), FWD * 50)
		T.run(1 / 30, 1 / 30)
	end
	local _, r2 = T.snatch(a2, T.key(b2))
	expect(r2 == "range", "no lag, no rewind: " .. tostring(r2))
end)

test("two snatchers, one target: the first resolved wins, the second is late", function()
	T.boot(740)
	local b = bird("B", OPEN + FWD * 20, { cargo = { { g = "Fish", n = 12 } } })
	local a = bird("A", OPEN)
	local c = bird("C", OPEN + Vector3.new(10, 0, 0))
	T.run(0.1)
	T.snatch(a, T.key(b))
	T.run(0.04, 0.02)
	local _, r = T.snatch(c, T.key(b))
	expect(r == "ok", "both accepted")
	local untilT = T.now() + S.CounterWindow + 0.1
	while T.now() < untilT do
		T.move(a, T.pos(b) + Vector3.new(0, 0, 1))
		T.move(c, T.pos(b) + Vector3.new(1, 0, 0))
		T.run(0.02, 0.02)
	end
	expect(lastEnd(a).result == "hit" and lastEnd(c).result == "late", "A hit, C late")
	expect(T.state(b).load == 9, "B lost exactly one crate")
end)

test("Postbirds: snatchable in the high sky, seeded counter, NPC lock per player", function()
	T.boot(750)
	T.enable("npcs")
	local a = bird("A", OPEN)
	T.run(0.2)
	local n = T.npcs()[1]
	expect(n and #n.cargo > 0, "a Postbird with crates")
	n.plan = nil -- hold it still for the test
	local hits, counters = 0, 0
	for i = 1, 12 do
		T.place(a, OPEN, Vector3.zero, FWD)
		T.place(n, OPEN + FWD * 20, Vector3.zero)
		n.cargo = { { g = "Fish", n = 9, npc = true } }
		n.attrs.RuffledUntil = 0
		n.attrs.DizzyUntil = 0
		a.attrs.DizzyUntil = 0
		T.seedCargo(a, { { g = "Fish", n = 9 } })
		T.run(3.5, 0.1)
		local _, r = T.snatch(a, n.key)
		if r == "npclock" then
			expect(hits > 0, "lock only after a hit")
			break
		end
		expect(r == "ok", "accepted vs Postbird: " .. tostring(r))
		chase(a, n, T.now() + S.CounterWindow + 0.05)
		local e = lastEnd(a)
		if e.result == "hit" then
			hits += 1
			local it = T.loose()[#T.loose()]
			expect(it.npc == true, "a Postbird's crate is NPC-tagged")
		elseif e.result == "countered" then
			counters += 1
		end
	end
	expect(hits >= 1, "at least one hit on a Postbird")
end)
