--!strict
-- 24_s2: rev-4 S2 rules (contract 16.5; redesign-plan "QA minimum"): Rex loss, Bump/KNOCKOUT, every-hit scoring,
-- ghost tier stream and callouts, the potion cap, abilities, and the equippedAbility migration.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local Config = require(RS.Shared.Config)
local Game = require(SSS.Server.Game)
local T = Game.Test
local Sys = T.Sys
local Clock = Sys.Clock
local RC = Config.Rex
local PV = Config.Pvp
local V = Config.Validation

local function count(ps: any, name: string): number
	return #T.Outbox(ps, name)
end

local function noErrors()
	expect(#Sys.errors == 0, "Sys.errors: " .. table.concat(Sys.errors, " | "))
end

local function newPlayers(n: number, seed: number, gamesPlayed: number?, data: any?): { any }
	T.Init({ seed = seed, ambient = false })
	local out = {}
	for i = 1, n do
		out[i] = T.AddFake({ name = "S" .. i, gamesPlayed = gamesPlayed or 5, data = data })
	end
	return out
end

-- keeps a ball reported at (x, y), moving (speed 40), through `seconds` of server time
local function hold(ps: any, x: number, y: number, seconds: number)
	local t = 0
	while t < seconds - 1e-6 do
		T.Report(ps, x, y, 0, -40, "Play")
		T.Play(ps, "Input")
		local s = math.min(0.5, seconds - t)
		T.Advance(s, 0.05)
		t += s
	end
	T.Report(ps, x, y, 0, -40, "Play")
end

-- the Rex parked far away (no stalking target within range) while a test sets up
local function parkRex()
	T.PlaceRex(70, 260, false)
end

-- puts the Rex on top of ps's ball and lets one tick run: a gulp if ps is gulpable
local function rexOnto(ps: any, x: number, y: number)
	T.PlaceRex(x, y, true)
	T.Report(ps, x, y, 0, -40, "Play")
	T.Advance(0.1, 0.05)
end

---------------------------------------------------------------------------------------------------------------------
-- Rex loss
---------------------------------------------------------------------------------------------------------------------
test("Rex: a gulp outside the save costs exactly one ball (RexLoss, BallLost{Rex}); a drain while held is refused", function()
	local ps = newPlayers(1, 1)[1]
	T.StartGame(ps)
	parkRex()
	hold(ps, -60, 100, Config.Game.BallSave + 0.5) -- past the save (and the post-launch gulp immunity of 10 s)
	hold(ps, -60, 100, math.max(0, RC.GulpImmunity - Config.Game.BallSave))
	T.ClearOutbox(ps)
	rexOnto(ps, 0, 150)
	local g = T.Outbox(ps, "Gulp")
	expect(#g == 1 and g[1].payload.victim == ps.id and g[1].payload.saved == false, "Gulp{saved=false} missing")
	-- the client's drain claim while held is refused (gulp + drain = one ball)
	local ok, why = T.Play(ps, "Drain", 0, 8)
	expect(not ok and why == "State", "drain while held: " .. tostring(ok) .. " " .. tostring(why))
	T.Advance(RC.GulpHold + 0.3, 0.05)
	expect(count(ps, "RexLoss") == 1, "RexLoss missing")
	local lost = T.Outbox(ps, "BallLost")
	expect(#lost == 1 and lost[1].payload.cause == "Rex" and lost[1].payload.ballsLeft == 2, "BallLost{Rex, 2}")
	local a, s = T.Balls(ps)
	expect(a == 2 and s == 2, "Balls after a gulp " .. a .. "/" .. s)
	expect(count(ps, "GulpSpit") == 0, "spat although not saved")
	-- a late drain for the same ball costs nothing more
	T.Report(ps, 0, 8, 0, -60, "Play")
	T.Play(ps, "Drain", 0, 8)
	a = T.Balls(ps)
	expect(a == 2, "gulp + drain cost two balls: " .. a)
	expect(ps.gulpImmuneUntil >= Clock.now() + RC.GulpImmunity - 0.5, "no immunity after the loss")
	noErrors()
end)

test("Rex: a gulp inside the save is spat back (Gulp{saved=true}, GulpSpit, Balls unchanged, save used)", function()
	-- first ball ever: 15 s save, longer than the 10 s gulp immunity
	local ps = newPlayers(1, 2, 0)[1]
	T.StartGame(ps)
	parkRex()
	hold(ps, -60, 100, RC.GulpImmunity + 0.5)
	expect(Sys.TableRules.saveActive(ps), "save not active at " .. RC.GulpImmunity + 0.5 .. " s on the first ball")
	T.ClearOutbox(ps)
	rexOnto(ps, 0, 150)
	local g = T.Outbox(ps, "Gulp")
	expect(#g == 1 and g[1].payload.saved == true, "Gulp{saved=true} missing")
	T.Advance(RC.GulpHold + 0.3, 0.05)
	expect(count(ps, "GulpSpit") == 1 and count(ps, "RexLoss") == 0 and count(ps, "BallLost") == 0, "saved gulp not spat")
	local a = T.Balls(ps)
	expect(a == 3, "Balls after a saved gulp " .. a)
	expect(not Sys.TableRules.saveActive(ps), "the save was not used up by the gulp")
	noErrors()
end)

test("Rex: a GIANT bonk rescues a held ball: RexRescue, the victim keeps its balls", function()
	local ps = newPlayers(2, 3)
	local a, b = ps[1], ps[2]
	T.StartGame(a)
	T.StartGame(b)
	parkRex()
	for _ = 1, 22 do -- both past the save and the immunity
		T.Report(a, -60, 100, 0, -40, "Play")
		T.Report(b, 60, 100, 0, -40, "Play")
		T.Play(a, "Input")
		T.Play(b, "Input")
		T.Advance(0.5, 0.05)
	end
	T.ClearOutbox(a)
	rexOnto(a, 0, 150)
	expect(#T.Outbox(a, "Gulp") == 1, "A not gulped")
	T.SetSize(b, "Giant", 10)
	T.Report(b, 0, 150 + 14, 0, -40, "Play")
	T.Advance(0.1, 0.05)
	expect(#T.Outbox(a, "RexRescue") == 1, "RexRescue missing")
	T.Advance(RC.GulpHold + 0.3, 0.05)
	local n = T.Balls(a)
	expect(n == 3 and count(a, "RexLoss") == 0 and count(a, "BallLost") == 0, "rescued ball cost a ball: " .. n)
	noErrors()
end)

---------------------------------------------------------------------------------------------------------------------
-- Bump and KNOCKOUT
---------------------------------------------------------------------------------------------------------------------
local function bumpPair(seed: number): (any, any)
	local ps = newPlayers(2, seed)
	local a, b = ps[1], ps[2]
	T.StartGame(a)
	T.StartGame(b)
	parkRex()
	return a, b
end

local function place2(a: any, b: any, ax: number, ay: number, bx: number, by: number)
	T.Report(a, ax, ay, 0, -40, "Play")
	T.Report(b, bx, by, 0, 40, "Play")
end

test("Bump: accepted in range, rejected far, rejected over 4/s per pair", function()
	local a, b = bumpPair(4)
	a.gulpImmuneUntil, b.gulpImmuneUntil = math.huge, math.huge
	place2(a, b, 0, 150, 7, 150)
	local now = Clock.now()
	local ok, why = T.Play(a, "Bump", b.slot, 0, 150, now, now)
	expect(ok, "in-range bump rejected: " .. tostring(why))
	-- far
	T.Advance(0.3, 0.05)
	place2(a, b, 0, 150, 40, 150)
	now = Clock.now()
	ok, why = T.Play(a, "Bump", b.slot, 0, 150, now, now)
	expect(not ok and why == "Far", "far bump: " .. tostring(ok) .. " " .. tostring(why))
	-- vt outside [t - 0.5, t]
	place2(a, b, 0, 150, 7, 150)
	ok, why = T.Play(a, "Bump", b.slot, 0, 150, now, now - 1)
	expect(not ok, "bump with vt 1 s old accepted")
	-- rate: the pair cap is shared by both reporters
	T.Advance(1.1, 0.05)
	local accepted = 0
	local reasons = {}
	for i = 1, 6 do
		local rep = if i % 2 == 0 then b else a
		local oth = if rep == a then b else a
		place2(a, b, 0, 150, 7, 150)
		now = Clock.now()
		local x = if rep == a then 0 else 7
		local okb, w = T.Play(rep, "Bump", oth.slot, x, 150, now, now)
		table.insert(reasons, if okb then "ok" else tostring(w))
		if okb then
			accepted += 1
		end
		T.Advance(0.05, 0.05)
	end
	print("[s2] 6 bumps in 0.3 s: " .. table.concat(reasons, ","))
	expect(accepted == PV.BumpMaxPerSecPair, "accepted " .. accepted .. " (want " .. PV.BumpMaxPerSecPair .. ")")
	noErrors()
end)

test("KNOCKOUT: paid once to the bumper after a real loss; never inside the save", function()
	local a, b = bumpPair(5)
	-- inside b's save: bump (after the launch grace), then b drains -> saved, no KO
	for _ = 1, 8 do
		place2(a, b, 0, 150, 7, 150)
		a.gulpImmuneUntil, b.gulpImmuneUntil = math.huge, math.huge
		T.Play(a, "Input")
		T.Play(b, "Input")
		T.Advance(0.5, 0.05)
	end
	expect(Sys.TableRules.saveActive(b), "b's save should still be active at 4 s")
	place2(a, b, 0, 150, 7, 150)
	local now = Clock.now()
	expect((T.Play(a, "Bump", b.slot, 0, 150, now, now)), "bump rejected")
	T.Report(b, 0, 8, 0, -60, "Play")
	local ok = T.Play(b, "Drain", 0, 8)
	expect(ok and count(b, "BallSave") == 1, "b's drain was not saved")
	expect(count(a, "Knockout") == 0 and count(b, "Knockout") == 0, "KO paid inside the save")
	-- relaunch b, wait out the launch grace, bump, then a real loss
	expect((T.Play(b, "Launch", 0.6, false)), "relaunch")
	table.clear(b.track)
	for _ = 1, 8 do
		place2(a, b, 0, 150, 7, 150)
		a.gulpImmuneUntil, b.gulpImmuneUntil = math.huge, math.huge
		T.Play(a, "Input")
		T.Play(b, "Input")
		T.Advance(0.5, 0.05)
	end
	place2(a, b, 0, 150, 7, 150)
	now = Clock.now()
	expect((T.Play(a, "Bump", b.slot, 0, 150, now, now)), "second bump rejected")
	local scoreA = a.run.score
	T.Advance(1, 0.05)
	T.Report(b, 0, 8, 0, -60, "Play")
	ok = T.Play(b, "Drain", 0, 8)
	expect(ok and T.Balls(b) == 2, "b did not lose a ball")
	local ko = T.Outbox(a, "Knockout")
	expect(#ko == 1 and ko[1].payload.victim == b.id and ko[1].payload.bumper == a.id, "Knockout to the bumper")
	expect(#T.Outbox(b, "Knockout") == 1, "Knockout to the victim")
	expect(a.run.score - scoreA == PV.KnockoutPoints, "KO points " .. (a.run.score - scoreA))
	-- the next loss without a new bump pays nothing
	expect((T.Play(b, "Launch", 0.6, false)), "relaunch 2")
	table.clear(b.track)
	for _ = 1, 20 do
		place2(a, b, 0, 150, 60, 100)
		a.gulpImmuneUntil, b.gulpImmuneUntil = math.huge, math.huge
		T.Play(a, "Input")
		T.Play(b, "Input")
		T.Advance(0.5, 0.05)
	end
	T.Report(b, 0, 8, 0, -60, "Play")
	T.Play(b, "Drain", 0, 8)
	expect(T.Balls(b) == 1 and #T.Outbox(a, "Knockout") == 1, "KO paid twice for one bump")
	noErrors()
end)

---------------------------------------------------------------------------------------------------------------------
-- Every-hit scoring
---------------------------------------------------------------------------------------------------------------------
local function scorer(seed: number): any
	local ps = newPlayers(1, seed)[1]
	T.StartGame(ps)
	parkRex()
	ps.gulpImmuneUntil = math.huge
	return ps
end

local function lastDelta(ps: any): number
	local l = T.Outbox(ps, "ScoreUpdate")
	return if #l > 0 then l[#l].payload.delta else 0
end

local function claimAt(ps: any, kind: string, id: string, c: any, vy: number?): (boolean, string?)
	local x, y = c.x, c.y - c.r - Sys.Potions.radiusOf(ps)
	T.Report(ps, x, y, 0, vy or -40, "Play")
	return T.Play(ps, kind, id, x, y)
end

test("scoring: PostHit 25, BumperHit C 100 (x2 GIANT), Nest Skull 250 (no GIANT x2)", function()
	local ps = scorer(6)
	local mult = function()
		return ps.run.multiplier * Sys.Cycle.pointsMult()
	end
	local postId
	for id in Sys.Geo.posts do
		postId = id
		break
	end
	expect(postId ~= nil, "no posts in Geo")
	local ok, why = claimAt(ps, "PostHit", postId, Sys.Geo.posts[postId])
	expect(ok and lastDelta(ps) == Config.Post.Points * mult(), "PostHit: " .. tostring(why) .. " delta " .. lastDelta(ps))
	T.Advance(0.2, 0.05)
	expect(Sys.Geo.bumpers.C ~= nil, "BumperC missing from Geo")
	ok, why = claimAt(ps, "BumperHit", "C", Sys.Geo.bumpers.C)
	expect(ok and lastDelta(ps) == Config.Bumper.Points * mult(), "BumperC: " .. tostring(why) .. " delta " .. lastDelta(ps))
	T.Advance(0.2, 0.05)
	ok, why = claimAt(ps, "BumperHit", "Nest", Sys.Geo.bumpers.Nest)
	expect(ok and lastDelta(ps) == Config.NestSkull.Points * mult(), "Nest: " .. tostring(why) .. " delta " .. lastDelta(ps))
	-- GIANT
	T.SetSize(ps, "Giant", 10)
	T.Advance(0.2, 0.05)
	ok = claimAt(ps, "BumperHit", "C", Sys.Geo.bumpers.C)
	expect(ok and lastDelta(ps) == Config.Bumper.Points * Config.Bumper.GiantMult * mult(), "GIANT C delta " .. lastDelta(ps))
	T.Advance(0.2, 0.05)
	ok = claimAt(ps, "BumperHit", "Nest", Sys.Geo.bumpers.Nest)
	expect(ok and lastDelta(ps) == Config.NestSkull.Points * mult(), "GIANT Nest delta " .. lastDelta(ps) .. " (no x2 expected)")
	noErrors()
end)

test("scoring: per-element cooldown, Slow refused, 15/s cap over all hits", function()
	local ps = scorer(7)
	local ids = {}
	for id in Sys.Geo.posts do
		table.insert(ids, id)
	end
	table.sort(ids)
	print("[s2] posts: " .. #ids)
	local p1 = Sys.Geo.posts[ids[1]]
	-- cooldown on the same post (claim t)
	expect((claimAt(ps, "PostHit", ids[1], p1)), "first post hit")
	local ok, why = claimAt(ps, "PostHit", ids[1], p1)
	expect(not ok and why == "Rate", "same post at once: " .. tostring(why))
	-- Slow: every sample near t below HitMinSpeed
	T.Advance(0.5, 0.05)
	table.clear(ps.track)
	ok, why = claimAt(ps, "PostHit", ids[1], p1, -(V.HitMinSpeed - 5))
	expect(not ok and why == "Slow", "slow post hit: " .. tostring(ok) .. " " .. tostring(why))
	-- the cap: distinct elements, all inside one second
	T.Advance(1.1, 0.05)
	local elems = {}
	for _, id in ids do
		table.insert(elems, { "PostHit", id, Sys.Geo.posts[id] })
	end
	for _, id in { "L", "R", "C", "Nest" } do
		if Sys.Geo.bumpers[id] then
			table.insert(elems, { "BumperHit", id, Sys.Geo.bumpers[id] })
		end
	end
	for _, side in { "L", "R" } do
		local sl = Sys.Geo.slings[side]
		local m = (sl.a + sl.c) / 2
		table.insert(elems, { "SlingHit", side, { x = m.X, y = m.Y, r = -Sys.Potions.radiusOf(ps) } })
	end
	-- with fewer elements than the cap, the list wraps; a repeat comes >= 0.28 s later, past every element cooldown
	expect(#elems >= 8, "only " .. #elems .. " elements")
	local accepted, reasons = 0, {}
	for i = 1, V.HitMaxPerSec + 1 do
		local e = elems[(i - 1) % #elems + 1]
		local okc, w = claimAt(ps, e[1], e[2], e[3])
		table.insert(reasons, if okc then "ok" else tostring(w))
		if okc then
			accepted += 1
		end
		T.Advance(0.02, 0.02)
	end
	print("[s2] " .. (V.HitMaxPerSec + 1) .. " hits in 0.3 s: " .. table.concat(reasons, ","))
	expect(accepted == V.HitMaxPerSec, "accepted " .. accepted .. " of " .. (V.HitMaxPerSec + 1))
	noErrors()
end)

---------------------------------------------------------------------------------------------------------------------
-- Ghosts and potions
---------------------------------------------------------------------------------------------------------------------
test("ghosts: tier at any range for Rare+, hidden for Common out of tint range, species only when revealed; callout tier 5+", function()
	local ps = newPlayers(1, 8)[1]
	T.StartGame(ps)
	parkRex()
	ps.gulpImmuneUntil = math.huge
	local lobby = T.AddFake({ name = "Lobby", gamesPlayed = 5 }) -- not in the round
	T.ClearOutbox(ps)
	local common = T.SpawnGhost({ species = "Raptor", tier = 1, x = 40, y = 240 })
	local rare = T.SpawnGhost({ species = "Trike", tier = 3, x = -40, y = 240 })
	T.Report(ps, 0, 20, 0, -40, "Play")
	local function sample(id: number): any
		for _, s in T.Frame(ps) do
			if s.id == id then
				return s
			end
		end
		return nil
	end
	local sc, sr = sample(common), sample(rare)
	expect(sc and sc.tier == 0, "Common tier sent out of tint range: " .. tostring(sc and sc.tier))
	expect(sr and sr.tier == 3 and sr.species == 0, "Rare: tier " .. tostring(sr and sr.tier) .. " species " .. tostring(sr and sr.species))
	expect(bit32.band(sc.flags, 1) == 0 and bit32.band(sr.flags, 1) == 0, "Warm flag set")
	-- Common inside tint range
	T.Report(ps, 40, 240 - (Config.Ghost.TintRange - 5), 0, -40, "Play")
	sc = sample(common)
	expect(sc and sc.tier == 1 and sc.species == 0, "Common inside tint range: tier " .. tostring(sc and sc.tier))
	-- the Rex is always in the frame, flagged visible
	local rex = sample(Sys.Rex.state().id)
	expect(rex ~= nil and bit32.band(rex.flags, 16) ~= 0 and bit32.band(rex.flags, 32) ~= 0, "Rex not in the frame as Rex+RexVisible")
	-- callouts
	expect(count(ps, "GhostCallout") == 0, "callout for tier < 5")
	T.SpawnGhost({ species = "Raptor", tier = Config.Ghost.BeaconMinTier, x = 0, y = 200 })
	local co = T.Outbox(ps, "GhostCallout")
	expect(#co == 1 and co[1].payload.tier == Config.Ghost.BeaconMinTier and co[1].payload.private == false, "GhostCallout tier 5")
	expect(count(lobby, "GhostCallout") == 0, "callout sent to a player not in the round")
	noErrors()
end)

test("potions: at most 2 shared flasks on the table (6 players, 3 pads active)", function()
	local ps = newPlayers(6, 9)
	for _, p in ps do
		T.StartGame(p)
	end
	parkRex()
	local gs = Sys.gameState
	local maxOut, spawns = 0, 0
	for _ = 1, 240 do -- 120 s
		for i, p in ps do
			p.gulpImmuneUntil = math.huge
			T.Report(p, -60 + i * 15, 100, 0, -40, "Play")
			T.Play(p, "Input")
		end
		T.Advance(0.5, 0.1)
		local out = 0
		for _, id in { "P1", "P2", "P3" } do
			local k = gs:GetAttribute("Potion_" .. id)
			if type(k) == "string" and k ~= "" then
				out += 1
			end
		end
		maxOut = math.max(maxOut, out)
	end
	spawns = count(ps[1], "PotionSpawn")
	print(string.format("[s2] potions: max on table %d, spawns %d", maxOut, spawns))
	expect(spawns >= 2, "no potions spawned in 120 s")
	expect(maxOut <= Config.Potion.MaxOnTable, "max on table " .. maxOut)
	noErrors()
end)

---------------------------------------------------------------------------------------------------------------------
-- Abilities and migration
---------------------------------------------------------------------------------------------------------------------
test("abilities: buy (equips in the lobby), equip refused in a run, Long Save gives a 12 s save", function()
	T.Init({ seed = 10, ambient = false })
	local ps = T.AddFake({ name = "Buyer", gamesPlayed = 5, data = { fossils = 10000 } })
	local plain = T.AddFake({ name = "Plain", gamesPlayed = 5 })
	local f0 = ps.data.fossils
	local res = T.Hub(ps, "Buy", "ab_longsave")
	expect(res.ok, "buy: " .. tostring(res.reason))
	local price = 0
	for _, it in Config.Shop.Abilities do
		if it.id == "ab_longsave" then
			price = it.price
		end
	end
	expect(ps.data.fossils == f0 - price, "price not charged")
	expect(ps.data.owned.ab_longsave == true and ps.data.equippedAbility == "ab_longsave" and ps.attrs.Ability == "ab_longsave", "not equipped")
	res = T.Hub(ps, "Buy", "ab_longsave")
	expect(not res.ok and res.reason == "Owned", "double buy: " .. tostring(res.reason))
	-- round entry locks it in
	T.StartGame(ps)
	T.StartGame(plain)
	parkRex()
	expect(ps.run.ability == "ab_longsave", "run.ability " .. tostring(ps.run.ability))
	res = T.Hub(ps, "Equip", "ab_longsave")
	expect(not res.ok and res.reason == "InRound", "equip during a run: " .. tostring(res.reason))
	-- buying another ability in a run: owned, not equipped
	res = T.Hub(ps, "Buy", "ab_ghostsense")
	expect(res.ok and ps.data.owned.ab_ghostsense and ps.data.equippedAbility == "ab_longsave", "buy in run changed the equip")
	-- Long Save: 12 s
	local t = 0
	while t < Config.Abilities.LongSaveBallSave - 1 do
		ps.gulpImmuneUntil, plain.gulpImmuneUntil = math.huge, math.huge
		T.Report(ps, -60, 100, 0, -40, "Play")
		T.Report(plain, 60, 100, 0, -40, "Play")
		T.Play(ps, "Input")
		T.Play(plain, "Input")
		T.Advance(0.5, 0.05)
		t += 0.5
	end
	T.Report(ps, 0, 8, 0, -60, "Play")
	T.Report(plain, 0, 8, 0, -60, "Play")
	T.Play(ps, "Drain", 0, 8)
	T.Play(plain, "Drain", 0, 8)
	expect(count(ps, "BallSave") == 1 and T.Balls(ps) == 3, "Long Save did not save at " .. t .. " s")
	expect(count(plain, "BallSave") == 0 and T.Balls(plain) == 2, "plain player saved at " .. t .. " s")
	noErrors()
end)

test("migration: equippedAbility defaults to \"\" and is cleared unless owned", function()
	local Save = Sys.Save
	expect(Save.migrate({}).equippedAbility == "", "default not \"\"")
	expect(Save.migrate({ equippedAbility = 5 }).equippedAbility == "", "non-string kept")
	expect(Save.migrate({ equippedAbility = "ab_longsave", owned = {} }).equippedAbility == "", "unowned ability kept")
	expect(Save.migrate({ equippedAbility = "ab_longsave", owned = { ab_longsave = true } }).equippedAbility == "ab_longsave", "owned ability dropped")
	local old = Save.migrate({ fossils = 123, owned = { orb_basic = true } })
	expect(old.fossils == 123 and old.equippedAbility == "", "old profile not migrated")
end)
