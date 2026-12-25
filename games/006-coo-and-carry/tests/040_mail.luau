--!strict
-- 040 mail (contract §5.4, §5.10, §11; gdd §7, §15): every M1 row of the gdd 7.3 letter table, the pay rules
-- (postage x Post Rank, tip within par, parcels x1.5 with partial parcels own-units-first, Loft, arc finale, Second
-- Copy pays no postage), Post Boards (3 own offers, >= 600 studs, never the board's town, refill, expiry, story slot
-- never expires, return lock, 1 per arc), replies, arc unlocks, logout with letters in the tube, arc progress after a
-- rejoin, hints, GameSync, and the done-criterion: the intro letter to Granny Pip (flown through the rings), the
-- reply to Barnaby and a parcel letter, end to end through the real remotes.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")

local Game = require(SSS.Server.Game) :: any
local Kit = require(RS.Lib.Kit.Server) :: any
local Config = require(RS.Shared.Config) :: any
local MR = require(RS.Shared.MailRules) :: any
local Sky = require(RS.Shared.Sky) :: any
local T = Game.Test

local L = Config.Letters

local function line(ev: any, key: string): number?
	for _, l in ev.lines or {} do
		if l.key == key then
			return l.amount
		end
	end
	return nil
end

local function last(h: any, kind: string): any
	local ev = T.events(h, kind)
	return if #ev > 0 then ev[#ev][2] else nil
end

-- delivers the tube letter with this uid (a reply may sit in another tube)
local function deliverUid(h: any, uid: number): any
	for i, l in T.tube(h) do
		if l and l.uid == uid then
			return T.deliver(h, i)
		end
	end
	return nil
end

-- empties the tube at the board the bird is perched on (RETURN)
local function clearTube(h: any)
	for i, l in T.tube(h) do
		if l then
			T.run(0.6)
			T.returnLetter(h, i)
		end
	end
end

-- steers a fake bird at a point (re-aimed every 0.1 s, flap to climb, glide to sink) until cond() or maxS
local function steer(h: any, target: Vector3, maxS: number, cond: (() -> boolean)?): boolean
	local t = 0
	while t < maxS do
		local p = T.pos(h)
		local d = target - p
		local flat = Vector3.new(d.X, 0, d.Z)
		if cond and cond() then
			return true
		end
		if not cond and flat.Magnitude < 4 and math.abs(d.Y) < 6 then
			return true
		end
		local move = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.zero
		local up = d.Y > 1 or p.Y < Sky.groundY(p.X, p.Z) + 4
		T.fly(h, { move = move, flap = up, flapPressed = up }, 0.1)
		t += 0.1
	end
	return cond ~= nil and cond()
end

test("pure rules: postage x rank, par, tip, parcel qty and price, Second Copy pays no postage", function()
	expect(MR.rank(1) == 1 and MR.rank(6) == 2.25, "rank I x1, VI x2.25")
	expect(MR.postage(1120, 1) == 16 and MR.postage(2000, 1) == 27, "postage 16-27 at rank I")
	expect(MR.postage(1120, 2.25) == 36 and MR.postage(2000, 2.25) == 61, "postage 36-61 at rank VI")
	expect(math.abs(MR.par(1000, 1) - (12 + 1000 / (55 * 0.79))) < 1e-6, "par = 12 + d / (55 x Wings x 0.79)")
	local l = { kind = "oneoff", postage = 20, par = 30, takenAt = 100 }
	expect(MR.tip(l, 129) == 12 and MR.tip(l, 131) == 0, "tip 60 % within par only")
	local a = { kind = "arc", postage = 20, par = 30, takenAt = 100 }
	expect(MR.tip(a, 110) == 24, "story tip x2")
	local s = { kind = "second", postage = 20, par = 30, takenAt = 100 }
	expect(MR.payPostage(s) == 0 and MR.tip(s, 110) == 24 and MR.payPostage(a) == 20, "Second Copy: tip only")
	expect(MR.parcelQty(6, 1) == 3 and MR.parcelQty(45, 2) == 11 and MR.parcelQty(2, 2) == 2, "parcel qty")
	local full = { Millwhistle = { Crusts = 90 }, Rindleford = { Crusts = 0 } }
	expect(MR.parcelPrice("Crusts", full) == math.round(11 * 1.5), "parcel price x1.5 the best bubble price")
end)

test("the 7.3 table: every M1 row, story vs one-off, and refusals", function()
	local n = 0
	for _, r in MR.Rows do
		if r.m1 then
			for _, kind in { "oneoff", "arc", "intro" } do
				local story = kind ~= "oneoff"
				if r.who == "any" or (r.who == "story") == story then
					local to, eff = MR.transition({ state = r.from, kind = kind }, r.event)
					expect(to == r.to, r.from .. " " .. r.event .. " " .. kind .. " -> " .. tostring(to))
					expect(#eff == #r.effects, "effects " .. r.from .. " " .. r.event)
					n += 1
				end
			end
		end
	end
	expect(n >= 12, "rows walked " .. n)
	local to, eff = MR.transition({ state = "OFFERED", kind = "oneoff" }, "deliver")
	expect(to == "OFFERED" and eff[1] == "refused", "an offer can't be delivered")
	local _, e2 = MR.transition({ state = "IN_TUBE", kind = "oneoff" }, "snatch")
	expect(e2[1] == "loose", "the 4B snatch row exists as data")
	expect(MR.transition({ state = "OFFERED", kind = "arc" }, "expire") == "OFFERED", "story offers never expire")
end)

test("done: intro letter through the rings to Granny Pip, reply to Barnaby, a parcel letter, all by the remotes", function()
	T.boot(401)
	local h = T.add("Newbie", { introDone = false })
	local intro = last(h, "intro")
	expect(intro and intro.letter and intro.letter.to == "GrannyPip", "intro event with Gus's letter")
	expect(#intro.lines == 3, "3 intro lines")
	local tube = T.tube(h)
	expect(tube[1] and tube[1].kind == "intro" and tube[1].arc == "Whistle" and tube[1].step == 1, "Whistle1 in tube 1")
	expect(tube[1].takenAt == nil, "par clock waits for the bird to leave the basket")
	expect(h.attrs.Tubes == "1", "tube cap red for everyone: " .. tostring(h.attrs.Tubes))
	expect(last(h, "hint") and last(h, "hint").id == "Flap", "HOLD FLAP hint")
	-- fly the rings
	local Lay = Sky.layout()
	for i, cf in Lay.Intro.rings do
		local ok = steer(h, cf.Position, 20, function()
			return #T.events(h, "introRing") >= i
		end)
		expect(ok, "ring " .. i .. " passed")
	end
	expect(tube[1].takenAt ~= nil, "par clock started")
	-- on to Pip's window
	local ok = steer(h, T.sill("GrannyPip"), 30, function()
		return #T.events(h, "delivered") >= 1
	end)
	expect(ok, "delivered to Granny Pip by flying")
	local d = last(h, "delivered")
	expect(d.to == "GrannyPip" and d.say == "...He has not." and d.react == "Deadpan", "Pip's deadpan")
	local dist = (T.sill("GrannyPip") - Sky.spawn().Position).Magnitude
	expect(line(d, "Postage") == MR.postage(dist, 1), "postage from the basket: " .. tostring(line(d, "Postage")))
	expect((line(d, "Tip") or 0) > 0, "flown in par: tip x2 (story)")
	expect(T.state(h).coins == Config.Start.Coins + d.coins, "coins " .. T.state(h).coins)
	expect(d.reply and d.reply.to == "Barnaby" and d.reply.step == 2, "reply for Barnaby")
	expect(T.tube(h)[1] and T.tube(h)[1].to == "Barnaby", "the reply sits in the tube")
	expect(Kit.Store.get(h).game.introDone == true, "introDone saved")
	expect(T.arcs(h).Whistle.step == 2, "Whistle at step 2")
	-- FILL crusts, then the reply to Barnaby (the 2nd delivery unlocks Crust Feud and Pen Pals)
	expect(T.perch(h, "Crumbsby.Stall"), "Crumbsby stall")
	local bok, br = T.buy(h, 0)
	expect(bok and br == "ok" and T.state(h).load == 6, "FILL 6 Crusts")
	local d2 = T.deliver(h, 1)
	expect(d2 and d2.to == "Barnaby" and (line(d2, "Postage") or 0) >= 14, "Barnaby paid")
	expect(d2.reply and d2.reply.to == "GrannyPip" and d2.reply.step == 3, "Whistle3 back to Pip")
	local arcs = T.arcs(h)
	expect(arcs.CrustFeud and arcs.CrustFeud.step == 1 and arcs.PenPals and arcs.PenPals.step == 1, "children unlocked")
	-- a parcel letter: take it on the Millwhistle board (TakeLetter), FILL Seeds, deliver both to Bess
	T.setTier(h, "satchel", 3)
	T.credit(h, 200)
	expect(T.perch(h, "Millwhistle.Board"), "Millwhistle board")
	local offers = T.offers(h, "Millwhistle.Board")
	expect(offers[1] and offers[1].arc == "PenPals", "Pen Pals 1 waits in slot 1")
	local pl = T.offer(h, "Millwhistle.Board", { to = "Bess", parcel = { good = "Seeds" } }, 3)
	expect(pl.parcel.qty == MR.parcelQty(15, 1), "qty = 50 % of capacity")
	local tok, tr = T.take(h, 3)
	expect(tok and tr == "ok", "TakeLetter: " .. tostring(tr))
	expect(T.tube(h)[2] and T.tube(h)[2].uid == pl.uid and h.attrs.Tubes == "11", "parcel in tube 2")
	expect(T.perch(h, "Millwhistle.Stall"), "Millwhistle stall")
	T.run(0.5)
	bok, br = T.buy(h, pl.parcel.qty)
	expect(bok and br == "ok", "bought seeds: " .. tostring(br))
	local c0 = T.state(h).coins
	local d3 = T.deliver(h, 2)
	expect(d3 and d3.to == "Bess" and d3.parcel and d3.parcel.n == pl.parcel.qty, "parcel delivered")
	expect(line(d3, "Parcel") == pl.parcel.qty * pl.parcel.price, "parcel pays qty x locked price")
	expect(T.state(h).coins - c0 == d3.coins, "coins credited")
	local seeds = 0
	for _, s in T.state(h).cargo do
		if s.g == "Seeds" then
			seeds += s.n
		end
	end
	expect(seeds == 0, "the seeds left with the letter")
	expect(T.state(h).stats.lettersDelivered == 3, "3 letters delivered")
end)

test("boards: 3 own offers, far and never the board's town; take, refill, full, return, expiry", function()
	T.boot(402)
	local h = T.add("Clerk", { satchel = 3 })
	local other = T.add("Other", { satchel = 3 })
	expect(T.perch(h, "Crumbsby.Board"), "board pad")
	local offers = T.offers(h, "Crumbsby.Board")
	for i = 1, 3 do
		local l = offers[i]
		expect(l and l.kind == "oneoff", "offer " .. i)
		expect(l.town ~= "Crumbsby" and l.dist >= L.MinDistance, "far, not Crumbsby: " .. l.town .. " " .. l.dist)
		expect(MR.place(l.from) == "Crumbsby", "sender lives here")
		expect(l.owner == h.id, "own offers")
	end
	local m = last(h, "mail")
	expect(m and m.board == "Crumbsby.Board" and m.offers and m.offers[1] and m.offers[1].text ~= "", "mail push")
	local ov = T.offers(other, "Crumbsby.Board")
	expect(ov[1].owner == other.id, "another bird sees its own offers")
	T.perch(h, "Crumbsby.Stall")
	local ok, r = T.take(h, 1)
	expect(r == "perch", "take needs the board: " .. tostring(r))
	T.perch(h, "Crumbsby.Board")
	ok, r = T.take(h, 1)
	expect(ok and r == "ok", "take 1")
	expect(T.offers(h, "Crumbsby.Board")[1] == false, "slot empty")
	T.run(0.5)
	ok, r = T.take(h, 2)
	expect(r == "ok", "take 2")
	T.run(0.5)
	ok, r = T.take(h, 3)
	expect(r == "full", "tube full: " .. tostring(r))
	ok, r = T.take(h, 1)
	expect(r == "empty", "empty slot: " .. tostring(r))
	T.run(L.OfferRefill)
	expect(T.offers(h, "Crumbsby.Board")[1] ~= false, "slot refilled after 15 s")
	local u = T.tube(h)[1].uid
	ok, r = T.returnLetter(h, 1)
	expect(r == "ok" and T.tube(h)[1] == false and h.attrs.Tubes == "01", "RETURN drops a one-off")
	for _, l in T.offers(h, "Crumbsby.Board") do
		expect(not l or l.uid ~= u, "a returned one-off is gone")
	end
	ok, r = T.returnLetter(h, 1)
	expect(r == "empty", "empty tube")
	local third = T.offers(h, "Crumbsby.Board")[3]
	T.run(L.OfferLife + 1)
	local after = T.offers(h, "Crumbsby.Board")[3]
	expect(after and after.uid ~= third.uid, "untaken offers reroll after 120 s")
	-- the remote validates its argument
	ok, r = T.take(h, 7)
	expect(not ok, "slot 7 rejected by the remote spec")
end)

test("story slot never expires; RETURN puts it back with a 60 s lock; 1 per arc", function()
	T.boot(403)
	local h = T.add("Story", { satchel = 3 })
	Kit.Store.update(h, function(d: any)
		d.game.arcs.CrustFeud = { step = 1, done = false, second = false }
	end)
	expect(T.perch(h, "Crumbsby.Board"), "board")
	local s1 = T.offers(h, "Crumbsby.Board")[1]
	expect(s1 and s1.arc == "CrustFeud" and s1.step == 1 and s1.to == "BakerDough", "Crust1 in slot 1")
	T.run(L.OfferLife + 10)
	local s1b = T.offers(h, "Crumbsby.Board")[1]
	expect(s1b and s1b.uid == s1.uid, "slot 1 story letter never expires")
	local ok, r = T.take(h, 1)
	expect(r == "ok" and T.tube(h)[1].arc == "CrustFeud", "took Crust1")
	expect(T.offers(h, "Crumbsby.Board")[1] == false or T.offers(h, "Crumbsby.Board")[1].arc == nil, "not offered twice")
	T.offer(h, "Crumbsby.Board", { kind = "arc", arc = "CrustFeud", step = 1, from = "BakerCrumble", to = "BakerDough" }, 3)
	T.run(0.5)
	ok, r = T.take(h, 3)
	expect(r == "arc", "1 letter per arc in the tube: " .. tostring(r))
	T.run(0.5)
	ok, r = T.returnLetter(h, 1)
	expect(r == "ok", "returned")
	local back = T.offers(h, "Crumbsby.Board")[1]
	expect(back and back.arc == "CrustFeud" and back.step == 1, "back to OFFERED at its sender")
	T.run(0.5)
	ok, r = T.take(h, 1)
	expect(r == "lock", "can't retake for 60 s: " .. tostring(r))
	T.run(L.ReturnLock)
	ok, r = T.take(h, 1)
	expect(r == "ok", "retake after the lock")
end)

test("tip only within par; partial parcels pay per unit, own units before NPC-tagged at 70 %", function()
	T.boot(404)
	local h = T.add("Parcels", { satchel = 3 })
	T.perch(h, "Gullhaven.Board")
	local l = T.offer(h, "Gullhaven.Board", { to = "Barnaby" }, 1)
	T.take(h, 1)
	T.run(l.par + 1)
	local d = deliverUid(h, l.uid)
	expect(d and line(d, "Postage") == l.postage and line(d, "Tip") == nil, "late: postage only")
	T.perch(h, "Gullhaven.Board")
	clearTube(h)
	l = T.offer(h, "Gullhaven.Board", { to = "Barnaby" }, 1)
	T.run(0.5)
	T.take(h, 1)
	d = deliverUid(h, l.uid)
	expect(line(d, "Tip") == math.round(l.postage * L.TipShare), "in par: tip 60 %")
	-- partial parcel: 2 own + 2 NPC-tagged seeds for a 6-seed parcel
	T.seedCargo(h, { { g = "Seeds", n = 2, npc = true }, { g = "Seeds", n = 2 }, { g = "Fish", n = 3 } })
	T.perch(h, "Gullhaven.Board")
	clearTube(h)
	l = T.offer(h, "Gullhaven.Board", { to = "MayorBrie", parcel = { good = "Seeds", qty = 6, price = 20 } }, 1)
	T.run(0.5)
	T.take(h, 1)
	d = deliverUid(h, l.uid)
	expect(d.parcel.n == 4 and d.parcel.need == 6, "4 of 6 delivered")
	expect(line(d, "Parcel") == 40 and line(d, "ParcelNpc") == 2 * 14, "own x20, NPC x14")
	expect(#T.state(h).cargo == 1 and T.state(h).cargo[1].g == "Fish", "fish stay, seeds gone")
	-- no units: the letter still pays postage (+ tip)
	T.perch(h, "Gullhaven.Board")
	clearTube(h)
	l = T.offer(h, "Gullhaven.Board", { to = "MayorBrie", parcel = { good = "Cheese", qty = 4, price = 30 } }, 1)
	T.run(0.5)
	T.take(h, 1)
	d = deliverUid(h, l.uid)
	expect(d.parcel.n == 0 and line(d, "Parcel") == nil and line(d, "Postage") == l.postage, "no parcel, postage paid")
end)

test("replies: about half of one-offs reply, from the recipient to someone >= 600 studs away", function()
	T.boot(405)
	local h = T.add("Busy", { satchel = 3 })
	local replies = 0
	for i = 1, 24 do
		T.perch(h, "Saucerton.Board")
		T.run(0.6)
		for k = 1, 2 do
			if T.tube(h)[k] then
				T.returnLetter(h, k)
				T.run(0.6)
			end
		end
		local to = if i % 2 == 0 then "Barnaby" else "CaptainFlounder"
		T.offer(h, "Saucerton.Board", { to = to }, 1)
		T.take(h, 1)
		local d = T.deliver(h, 1)
		expect(d ~= nil, "delivered " .. i)
		if d.reply then
			replies += 1
			expect(d.reply.from == to, "reply from the recipient")
			expect(d.reply.dist >= L.MinDistance and d.reply.town ~= MR.place(to), "reply goes far")
			expect(d.reply.takenAt ~= nil, "reply in the tube with its clock running")
		end
	end
	expect(replies >= 5 and replies <= 19, "about half replied: " .. replies)
end)

test("logout with letters in the tube: one-offs dropped, arcs back on the board, progress kept on rejoin", function()
	T.boot(406)
	local h = T.add("Leaver", { satchel = 3 })
	Kit.Store.update(h, function(d: any)
		d.game.arcs.PenPals = { step = 1, done = false, second = false }
	end)
	T.perch(h, "Millwhistle.Board")
	expect(T.offers(h, "Millwhistle.Board")[1].arc == "PenPals", "Pen1 offered")
	T.take(h, 1)
	local d = T.deliver(h, 1)
	expect(d and d.reply and d.reply.step == 2, "Pen1 delivered, Pen2 in the tube")
	T.perch(h, "Millwhistle.Board")
	T.run(0.5)
	T.take(h, 2)
	local tube = T.tube(h)
	expect(tube[1] and tube[1].arc == "PenPals" and tube[2] and tube[2].kind == "oneoff", "arc + one-off in the tube")
	local id = h.id
	T.remove(h)
	T.run(1)
	local h2 = T.rejoin(id, "Leaver")
	expect(T.tube(h2)[1] == false and T.tube(h2)[2] == false and h2.attrs.Tubes == "00", "tube empty after rejoin")
	expect(T.arcs(h2).PenPals.step == 2, "arc progress saved: " .. tostring(T.arcs(h2).PenPals.step))
	local wick = MR.arcBoard("PenPals", 2)
	expect(wick == "Gullhaven.Board", "Pen2 waits at Keeper Wick's board")
	expect(T.perch(h2, wick), "Gullhaven board")
	local o = T.offers(h2, wick)[1]
	expect(o and o.arc == "PenPals" and o.step == 2 and o.to == "FarmerOats", "Pen2 back as OFFERED in slot 1")
	expect(#T.events(h2, "intro") == 0, "no intro for a returning bird")
end)

test("finale pays 100 x Post Rank, Loft +15 %, Second Copy tip only; everyone hears the finale", function()
	T.boot(407)
	local h = T.add("Finisher", { satchel = 2 })
	local other = T.add("Watcher")
	T.setTier(h, "roost", 3)
	Kit.Store.update(h, function(d: any)
		d.game.arcs.Whistle = { step = 4, done = false, second = false }
	end)
	local origin = T.sill("GrannyPip")
	local spec = MR.arcSpec("Whistle", 4, origin, { rank = MR.rank(2), wings = 1 })
	T.give(h, spec)
	local d = T.deliver(h, 1)
	expect(d and d.finale == "Whistle", "finale")
	expect(line(d, "Finale") == 125, "100 x 1.25")
	local base = (line(d, "Postage") or 0) + (line(d, "Tip") or 0)
	expect(line(d, "Loft") == math.floor(base * 0.15), "Loft +15 % of postage + tip")
	expect(T.arcs(h).Whistle.done == true and d.reply == nil, "done, no reply")
	expect(T.state(h).stats.arcsDone == 1, "arcsDone stat")
	expect(last(other, "finale") and last(other, "finale").arc == "Whistle", "the town cheers for everyone")
	-- a Second Copy (4B path, rule already live): no postage, tip and story progress only
	Kit.Store.update(h, function(dd: any)
		dd.game.arcs.CrustFeud = { step = 1, done = false, second = true }
	end)
	T.perch(h, "Crumbsby.Board")
	local s = T.offers(h, "Crumbsby.Board")[1]
	expect(s and s.kind == "second", "Second Copy offered: " .. tostring(s and s.kind))
	T.take(h, 1)
	local d2 = T.deliver(h, 1)
	expect(line(d2, "Postage") == nil and (line(d2, "Tip") or 0) > 0, "no postage, tip paid")
	expect(T.arcs(h).CrustFeud.step == 2 and T.arcs(h).CrustFeud.second == false, "story progress")
end)

test("hints once, HintSeen saves them; IntroDone skips; GameSync snapshot", function()
	T.boot(408)
	local h = T.add("Hinty", { introDone = false })
	expect(#T.events(h, "hint") == 1, "Flap hint")
	local ok, r = T.hintSeen(h, "Flap")
	expect(r == "ok" and Kit.Store.get(h).game.hintsSeen.Flap == true, "HintSeen saved")
	ok, r = T.hintSeen(h, "NotAHint")
	expect(r ~= "ok", "unknown hint key refused")
	T.run(0.5)
	ok, r = T.introDone(h)
	expect(r == "ok" and Kit.Store.get(h).game.introDone == true, "IntroDone saves")
	expect(T.tube(h)[1] and T.tube(h)[1].takenAt ~= nil, "letter kept, clock running")
	T.run(1.1)
	ok, r = T.introDone(h)
	expect(r ~= "ok", "IntroDone twice")
	T.perch(h, "Crumbsby.Stall")
	T.run(1)
	local hints = {}
	for _, e in T.events(h, "hint") do
		hints[e[2].id] = (hints[e[2].id] or 0) + 1
	end
	expect(hints.Buy == 1, "Buy hint on the first stall perch")
	T.perch(h, "Millwhistle.Stall")
	T.run(1)
	local again = 0
	for _, e in T.events(h, "hint") do
		if e[2].id == "Buy" then
			again += 1
		end
	end
	expect(again == 1, "Buy hint only once")
	T.run(1)
	local sok, snap = T.sync(h)
	expect(sok and type(snap) == "table" and snap.tube and snap.arcs and snap.arcs.Whistle, "GameSync snapshot")
	expect(snap.introDone == true and snap.hintsSeen.Flap == true and snap.stats, "sync carries intro, hints, stats")
end)

test("private extras for the UI: exact cargo on change and in GameSync, a reason when Buy is refused", function()
	T.boot(409)
	local h = T.add("Trader")
	T.perch(h, "Crumbsby.Stall")
	T.clear(h)
	local ok, r = T.buy(h, 2)
	expect(ok and r == "ok", "bought 2")
	local c = last(h, "cargo")
	expect(c and c.cargo[1] and c.cargo[1].g == "Crusts" and c.cargo[1].n == 2, "cargo event with exact stacks")
	local _, snap = T.sync(h)
	expect(snap.cargo and snap.cargo[1].n == 2, "GameSync carries the cargo")
	T.perch(h, "Crumbsby.Board")
	T.run(0.5)
	T.buy(h, 1)
	local f = last(h, "buyFail")
	expect(f and f.reason == "perch", "buyFail reason: " .. tostring(f and f.reason))
end)
