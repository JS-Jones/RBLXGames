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
	expect(why(base, with(tgt, "load", 2), ctx) == "empty", "target carries 3+ or a letter")
	expect(why(base, with(with(tgt, "load", 0), "letters", 1), ctx) == nil, "a crate-less bird with a letter (decision 44)")
	expect(why(base, with(with(with(tgt, "load", 0), "letters", 1), "fledgling", true), ctx) == "fledgling", "a Fledgling's letters are safe")
	expect(why(base, with(with(with(tgt, "load", 0), "letters", 1), "npc", true), ctx) == "empty", "Postbirds carry no letters")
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
	-- nothing to take: no crates and no letter
	local a2, l = pairAB(702, nil, { cargo = {} })
	refused(a2, T.key(l), "empty", "an empty bird")
	-- a Fledgling's letters can't be touched
	local fl = bird("FledgeMail", OPEN + FWD * 15 + Vector3.new(-5, 0, 0), { fledged = false, cargo = {} })
	T.give(fl, MR.arcSpec("Whistle", 2, OPEN, { rank = 1, wings = 1 }))
	T.run(0.1)
	refused(a2, T.key(fl), "fledgling", "a Fledgling with a letter")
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


-- letter stealing (decisions 34, 44; gdd 7.3, 10) -------------------------------------------------------------
local LC = Config.Loose

local function oneoff(): any
	local spec = MR.pickOne("Crumbsby", OPEN, Random.new(7), { rank = 1, wings = 1, cap = 10 })
	spec.parcel = nil
	return spec
end

local function l0to(): string
	return MR.inPlace("Millwhistle")[1]
end

local function letterItem(): any
	for _, it in T.loose() do
		if it.kind == "letter" then
			return it
		end
	end
	return nil
end

-- flies h onto the falling item (placed beside it first so the Guard sees no jump); true when someone caught it
local function catchIt(h: any, it: any, maxT: number): boolean
	T.place(h, Rules.loosePos(it, T.now()) + Vector3.new(0, 0, 3), Vector3.zero)
	local t1 = T.now() + maxT
	while T.now() < t1 do
		if not table.find(T.loose(), it) then
			return true
		end
		T.move(h, Rules.loosePos(it, T.now()))
		T.run(1 / 30, 1 / 30)
	end
	return not table.find(T.loose(), it)
end

-- A snatches crate-less B carrying one letter; returns the falling letter item
local function knockLetter(seed: number, spec: any, bOpts: any?): (any, any, any)
	local o = bOpts or {}
	o.cargo = o.cargo or {}
	local a, b = pairAB(seed, nil, o)
	T.give(b, spec)
	T.run(0.1)
	local _, r = T.snatch(a, T.key(b))
	expect(r == "ok", "snatch accepted on a letters-only bird: " .. tostring(r))
	chase(a, b, T.now() + S.CounterWindow + 0.05)
	local e = lastEnd(a)
	expect(e and e.result == "hit" and e.letter == true, "hit took a letter: " .. tostring(e and e.result))
	T.place(a, T.pos(a) + Vector3.new(0, 0, 40), Vector3.zero) -- out of the way
	return a, b, letterItem()
end

test("letters: a crate-less bird loses one letter; it flutters slowly, the victim has the head start", function()
	local a, b, it = knockLetter(720, oneoff())
	expect(it ~= nil and it.head == T.key(b) and it.victim == T.key(b), "a letter item, B's head start")
	expect(not string.find(b.attrs.Tubes or "", "1"), "B's tube is empty: " .. tostring(b.attrs.Tubes))
	expect(it.expireAt - it.t0 == LC.LetterWindow, "catchable 8 s")
	local p1, p2 = Rules.loosePos(it, it.t0 + 3), Rules.loosePos(it, it.t0 + 4)
	expect(math.abs((p1.Y - p2.Y) - LC.LetterFall) < 1, "flutters at about 6 studs/s: " .. (p1.Y - p2.Y))
	local ev = T.events(b, "letterKnocked")
	expect(#ev == 1, "letterKnocked to the victim")
	-- the thief can't catch it during the head start; the owner can, and gets it back
	expect(catchIt(b, it, 0.6), "the owner catches it back")
	local tube = T.tube(b)
	local l = tube[1] or tube[2]
	expect(l and l.state == "IN_TUBE" and not l.stolen, "back in B's tube, not stolen")
	expect(#T.events(b, "letterBack") == 1, "letterBack")
	expect(#T.events(a, "letterGot") == 0, "A got nothing")
end)

test("letters: the thief catches it after the head start -> STOLEN, postage only, the recipient sniffs", function()
	local a, b, it = knockLetter(721, oneoff())
	T.run(LC.HeadStart + 0.05)
	expect(catchIt(a, it, 3), "A catches it")
	local l = T.tube(a)[1]
	expect(l and l.state == "STOLEN" and l.owner == b.id, "STOLEN in A's tube")
	local st = T.events(b, "letterStolen")
	expect(#st == 1 and st[1][2].by == T.key(a), "B told who took it")
	local coins = T.state(a).coins
	local d = T.deliver(a, 1)
	expect(d and d.stolen == true and d.react == "Sniff", "a stolen delivery")
	local Content = require(RS.Shared.Content) :: any
	local per = Content.Recipients[l.to].Personality
	expect(d.stolenSay == Content.StolenBy[per] and d.say == d.stolenSay, "the StolenBy line: " .. tostring(d.stolenSay))
	expect(#d.lines == 1 and d.lines[1].key == "Postage" and d.coins == l.postage, "postage only: " .. d.coins)
	expect(T.state(a).coins - coins == l.postage, "paid once")
	expect(T.deliver(a, 1) == nil, "nothing left to deliver")
	expect(T.state(a).stats.lettersDelivered == 0, "no delivery stat")
end)

test("letters: a full tube can't catch; a thief who leaves drops it; Postbirds never catch letters", function()
	local a, b, it = knockLetter(722, oneoff(), nil)
	T.give(a, oneoff())
	T.give(a, oneoff())
	T.run(LC.HeadStart + 0.05)
	expect(not catchIt(a, it, 1), "A's tube is full: no catch")
	expect(#T.events(a, "full") >= 1, "FULL told once")
	-- a Postbird flying through a falling letter doesn't take it
	T.enable("npcs", true)
	local tries = 0
	while #T.npcs() == 0 and tries < 600 do
		T.run(0.1)
		tries += 1
	end
	local n = T.npcs()[1]
	expect(n ~= nil, "a Postbird spawned")
	local fake = { uid = 9999, kind = "oneoff", state = "FALLING", owner = b.id, to = l0to(), town = "Millwhistle", postage = 10 }
	local np = T.pos(n)
	local li = T.spawnLoose({ kind = "letter", letter = fake, g = "", n = 0, p0 = np + Vector3.new(0, 0, 4), v0 = Vector3.zero, headFor = 0 })
	expect(not catchIt(n, li, 1), "the Postbird never catches a letter")
	expect(fake.state == "FALLING", "still falling")
	T.enable("npcs", false)
	-- a thief who leaves drops a stolen letter for good
	local a2, b2, it2 = knockLetter(723, oneoff())
	T.run(LC.HeadStart + 0.05)
	expect(catchIt(a2, it2, 3), "A2 steals it")
	local loose0 = #T.loose()
	T.remove(a2)
	T.run(1)
	expect(#T.loose() <= loose0 and letterItem() == nil, "leaving drops nothing loose")
	expect(#T.events(b2, "secondCopy") == 0, "a one-off has no Second Copy")
end)

test("letters: hawks never take letters", function()
	T.boot(724)
	local b = bird("Mailbird", OPEN, { cargo = {} })
	T.give(b, oneoff())
	T.run(0.1)
	local at = T.forceDive(T.key(b), { hit = true })
	if at then
		runTo(at + 1)
	end
	local tube = T.tube(b)
	expect(tube[1] or tube[2], "the letter stays in the tube")
	expect(letterItem() == nil, "no letter knocked loose")
end)

test("letters: a stolen letter knocked out again stays stolen, even for its owner", function()
	local a, b, it = knockLetter(725, oneoff())
	T.run(LC.HeadStart + 0.05)
	expect(catchIt(a, it, 3), "A steals it")
	-- B snatches it back off A (revenge allowed) and catches it: still STOLEN, postage only
	T.run(S.Ruffled + 1)
	T.seedCargo(b, { { g = "Fish", n = 9 } })
	T.seedCargo(a, {})
	T.place(b, OPEN, Vector3.zero, FWD)
	T.place(a, OPEN + FWD * 20, Vector3.zero, FWD)
	T.run(0.6)
	local _, r = T.snatch(b, T.key(a))
	expect(r == "ok", "revenge: " .. tostring(r))
	chase(b, a, T.now() + S.CounterWindow + 0.05)
	local it2 = letterItem()
	expect(it2 ~= nil, "knocked out of A")
	T.place(b, T.pos(b) + Vector3.new(0, 0, 40), Vector3.zero)
	T.run(LC.HeadStart + 0.05)
	expect(catchIt(b, it2, 3), "B catches its own letter")
	local mine
	for _, l in T.tube(b) do
		if l then
			mine = l
		end
	end
	expect(mine and mine.state == "STOLEN", "a stolen letter stays stolen")
end)

-- decision 47: during a Big Order the Snatch also works in the bell town's approach lane, any height
test("approach lane: low birds 220-450 from the Big Order town can snatch; not without an order, not outside it", function()
	local Sky = require(RS.Shared.Sky) :: any
	T.boot(740)
	local town = "Millwhistle"
	local c = Sky.center(town) :: Vector3
	local dir = Vector3.new(1, 0, 0)
	local laneAt = c + dir * 330 + Vector3.new(0, 90, 0) -- low sky, mid-lane
	local a = bird("A", laneAt, { heading = -dir })
	local b = bird("B", laneAt - dir * 18, nil)
	T.place(a, laneAt, Vector3.zero, -dir)
	T.place(b, laneAt - dir * 18, Vector3.zero, -dir)
	T.run(0.1)
	refused(a, T.key(b), "zone", "low sky without a Big Order")
	expect(T.forceOrder(town, "Crusts", 120), "a Big Order in " .. town) -- Millwhistle wants Crusts
	T.run(0.6)
	local _, r = T.snatch(a, T.key(b))
	expect(r == "ok", "lane snatch during the order: " .. tostring(r))
	chase(a, b, T.now() + S.CounterWindow + 0.05)
	expect(lastEnd(a) and lastEnd(a).result == "hit", "hit in the lane")
	-- outside the lane (too far out), still low: refused
	local far = c + dir * 600 + Vector3.new(0, 90, 0)
	local a2 = bird("A2", far, { heading = -dir })
	local b2 = bird("B2", far - dir * 18, nil)
	T.place(a2, far, Vector3.zero, -dir)
	T.place(b2, far - dir * 18, Vector3.zero, -dir)
	T.run(0.1)
	refused(a2, T.key(b2), "zone", "outside the approach lane")
end)
