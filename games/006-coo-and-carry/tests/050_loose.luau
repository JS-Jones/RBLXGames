--!strict
-- 050 loose crates (contract §5.5; gdd §8; advice 8): the deterministic path, popped crates fly away from the
-- attacker, the head start, same-check ties, FULL, no tunnelling at 360 studs/s, a still victim recatches <= 20 %,
-- ground / sea / expiry, NPC tags kept, catches into the tower.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")

local Game = require(SSS.Server.Game) :: any
local Config = require(RS.Shared.Config) :: any
local Rules = require(RS.Shared.Rules) :: any
local T = Game.Test

local LC = Config.Loose
local OPEN = Vector3.new(-300, 250, 400)

local function runTo(t: number)
	while T.now() < t - 1e-6 do
		local d = math.min(1 / 30, t - T.now())
		T.run(d, d)
	end
end

local function ends(h: any): { any }
	local out = {}
	for _, e in T.events(h, "looseEnd") do
		table.insert(out, e[2])
	end
	return out
end

test("path: falls at CrateFall, leaves sideways away from the attacker, out of the victim's reach", function()
	T.boot(501)
	local v = T.add("Victim", { satchel = 3, cargo = { { g = "Fish", n = 9 } } })
	T.place(v, OPEN, Vector3.zero, Vector3.new(0, 0, -1))
	T.run(0.1)
	local attacker = OPEN + Vector3.new(-20, 0, 0)
	local popped = T.popTop(v, 1, "snatch", { from = attacker })
	expect(#popped == 1 and popped[1].n == 3, "one crate of 3 fish")
	local it = T.loose()[1]
	expect(it and it.g == "Fish" and it.n == 3, "a loose item")
	expect(it.v0.X > 20 and math.abs(it.v0.Z) < 12, "flies +X, away from the attacker at -X: " .. tostring(it.v0))
	expect((it.p0 - OPEN).Magnitude > LC.CatchRadius, "starts outside the catch radius")
	local p1 = Rules.loosePos(it, it.t0 + 1)
	local p2 = Rules.loosePos(it, it.t0 + 2)
	local fall = (p1.Y - p2.Y)
	expect(math.abs(fall - (LC.CrateFall - (it.v0.Y * (math.exp(-LC.PopDecay) - math.exp(-2 * LC.PopDecay)) / LC.PopDecay))) < 0.01, "fall rate")
	expect(#T.events(v, "loose") >= 1, "loose event")
end)

test("head start: only the victim for 1 s, then anyone; FULL birds can't catch", function()
	T.boot(502)
	local v = T.add("Victim", { satchel = 3 })
	local b = T.add("Bystander", { satchel = 3 })
	local f = T.add("Full", { satchel = 1, cargo = { { g = "Crusts", n = 6 } } })
	T.place(v, OPEN + Vector3.new(0, 0, 200), Vector3.zero)
	T.place(b, OPEN, Vector3.zero)
	T.place(f, OPEN + Vector3.new(4, 0, 0), Vector3.zero)
	T.run(0.1)
	local it = T.spawnLoose({ g = "Seeds", n = 3, p0 = OPEN + Vector3.new(0, 1, 0), v0 = Vector3.zero, victim = T.key(v) })
	local t0 = T.now()
	while T.now() < t0 + LC.HeadStart - 0.05 do
		local p = Rules.loosePos(it, T.now())
		T.move(b, p)
		T.move(f, p + Vector3.new(1, 0, 0))
		T.run(1 / 30, 1 / 30)
	end
	expect(#T.loose() == 1, "nobody but the victim during the head start")
	T.place(b, OPEN + Vector3.new(60, 0, 0), Vector3.zero)
	T.place(f, OPEN + Vector3.new(-60, 0, 0), Vector3.zero)
	runTo(t0 + LC.HeadStart + 0.1)
	T.place(f, Rules.loosePos(it, T.now() + 1 / 30), Vector3.zero)
	T.run(0.1, 1 / 30)
	expect(#T.events(f, "full") >= 1, "FULL! for the full bird")
	expect(#T.loose() == 1, "the item keeps falling past a full bird")
	T.move(b, Rules.loosePos(it, T.now()))
	T.run(0.1, 1 / 30)
	local e = ends(b)
	expect(#e == 1 and e[1].how == "caught" and e[1].by == T.key(b), "the bystander catches after 1 s")
	local st = T.state(b)
	expect(st.load == 3 and st.cargo[1].g == "Seeds", "onto its tower")
	expect(st.stats.catches == 1, "catches stat")
end)

test("ties: the head-start victim wins, otherwise the closest bird", function()
	T.boot(503)
	local v = T.add("Victim", { satchel = 3 })
	local b = T.add("Near", { satchel = 3 })
	local c = T.add("Far", { satchel = 3 })
	T.place(v, OPEN, Vector3.zero)
	T.place(b, OPEN + Vector3.new(50, 0, 0), Vector3.zero)
	T.place(c, OPEN + Vector3.new(-50, 0, 0), Vector3.zero)
	T.run(0.1)
	-- no head start: b at 1 stud, c at 3.5 studs in the same check
	local it = T.spawnLoose({ g = "Fish", n = 2, p0 = OPEN + Vector3.new(0, 40, 0), victim = "p0", headFor = 0 })
	local p = Rules.loosePos(it, T.now() + 1 / 30)
	T.move(b, p + Vector3.new(1, 0, 0))
	T.move(c, p + Vector3.new(-3.5, 0, 0))
	T.run(1 / 30, 1 / 30)
	local e = ends(b)
	expect(#e == 1 and e[1].by == T.key(b), "closest wins: " .. tostring(e[1] and e[1].by))
	-- head start: the victim at 4 studs beats a bird at 1 stud
	local it2 = T.spawnLoose({ g = "Fish", n = 2, p0 = OPEN + Vector3.new(0, 80, 0), victim = T.key(v) })
	local p2 = Rules.loosePos(it2, T.now() + 1 / 30)
	T.move(v, p2 + Vector3.new(4, 0, 0))
	T.move(b, p2 + Vector3.new(1, 0, 0))
	T.run(1 / 30, 1 / 30)
	local e2 = ends(v)
	expect(#e2 == 2 and e2[2].by == T.key(v), "the victim wins in its head start")
end)

test("no tunnelling: a bird at 360 studs/s through a crate catches it (swept)", function()
	T.boot(504)
	local b = T.add("Rocket", { satchel = 3 })
	T.place(b, OPEN + Vector3.new(-60, 0, 0), Vector3.zero)
	T.run(0.1)
	local it = T.spawnLoose({ g = "Cheese", n = 1, p0 = OPEN + Vector3.new(0, 2, 0), victim = "p0", headFor = 0 })
	local x = -60
	local caught = false
	for _ = 1, 20 do
		x += 360 / 30
		local p = Rules.loosePos(it, T.now() + 1 / 30)
		T.move(b, Vector3.new(OPEN.X + x, p.Y, OPEN.Z), Vector3.new(360, 0, 0))
		T.run(1 / 30, 1 / 30)
		if #ends(b) > 0 then
			caught = true
			break
		end
	end
	expect(caught and ends(b)[1].how == "caught", "caught at 12 studs per step")
end)

test("a still victim recatches <= 20 % of its popped crates", function()
	T.boot(505)
	local v = T.add("Still", { satchel = 6 })
	T.place(v, OPEN, Vector3.zero, Vector3.new(0, 0, -1))
	T.run(0.1)
	local re, total = 0, 0
	local rng = Random.new(5)
	for i = 1, 30 do
		T.seedCargo(v, { { g = "Fish", n = 12 } })
		local a = rng:NextNumber() * math.pi * 2
		T.popTop(v, 1, "snatch", { from = OPEN + Vector3.new(math.cos(a), 0, math.sin(a)) * 12 })
		T.run(LC.CrateWindow + 0.2, 1 / 30)
		total += 1
		local e = ends(v)
		if e[#e] and e[#e].how == "caught" then
			re += 1
		end
	end
	print(string.format("[050] still victim recatch: %d / %d", re, total))
	expect(re / total <= 0.2, "recatch " .. re .. "/" .. total)
end)

test("ground, sea and expiry end an item; teacups shatter; NPC tags survive a catch", function()
	T.boot(506)
	local h = T.add("Watcher", { satchel = 3 })
	T.place(h, OPEN + Vector3.new(0, 0, 300), Vector3.zero)
	T.run(0.1)
	T.spawnLoose({ g = "Teacups", n = 3, p0 = Vector3.new(-300, 6, 400), victim = "p0", headFor = 0 })
	T.spawnLoose({ g = "Fish", n = 3, p0 = Vector3.new(1300, 4, 0), victim = "p0", headFor = 0 })
	T.spawnLoose({ g = "Seeds", n = 3, p0 = Vector3.new(-300, 1000, 400), victim = "p0", headFor = 0 })
	T.run(LC.CrateWindow + 0.3, 1 / 30)
	local how = {}
	for _, e in ends(h) do
		how[e.how] = (how[e.how] or 0) + 1
	end
	expect(how.shatter == 1 and how.sea == 1 and how.expire == 1, "shatter / sea / expire")
	expect(#T.loose() == 0, "all gone")
	local it = T.spawnLoose({ g = "Fish", n = 3, npc = true, p0 = OPEN + Vector3.new(0, 40, 0), victim = "p0", headFor = 0 })
	T.move(h, Rules.loosePos(it, T.now() + 1 / 30))
	T.run(1 / 30, 1 / 30)
	local st = T.state(h)
	expect(st.cargo[1] and st.cargo[1].npc == true and h.attrs.Tower == "f", "NPC-tagged crate kept its tag")
end)

-- decision 47: crumb trails on the low routes (+1 coin per 5 crumbs, per player, back after Crumbs.Respawn)
test("crumb trails: 10 low trails of 20; flying one pays 1 coin per 5 crumbs; your own crumbs, back later", function()
	local Sky = require(RS.Shared.Sky) :: any
	local CC = Config.Crumbs
	T.boot(5100)
	local trails = Sky.crumbs()
	expect(#trails == 10, "one trail per town pair: " .. #trails)
	for _, tr in trails do
		expect(#tr.pts == CC.PerTrail, "20 crumbs")
		for _, p in tr.pts do
			expect(p.Y < Config.Sky.CloudLineY and p.Y >= Sky.groundY(p.X, p.Z) + CC.MinClear - 0.01, "low sky, above ground: " .. tostring(p))
		end
	end
	local h = T.add("Crumby", { satchel = 2 })
	local other = T.add("Other", { satchel = 2 })
	local tr = trails[1]
	local c0 = T.state(h).coins
	T.place(h, tr.pts[1] - Vector3.new(0, 0, 0.5), Vector3.zero)
	T.run(0.12, 0.04)
	for i = 2, #tr.pts do
		local a, b = tr.pts[i - 1], tr.pts[i]
		for k = 1, 4 do
			T.move(h, a:Lerp(b, k / 4), (b - a).Unit * 50)
			T.run(0.1, 0.05)
		end
	end
	local got = #T.events(h, "crumb")
	expect(got == CC.PerTrail, "all 20 crumbs: " .. got)
	expect(T.state(h).coins - c0 == CC.PerTrail // CC.PerCoin, "+1 coin per 5: " .. (T.state(h).coins - c0))
	-- again at once: nothing (taken); another bird still sees the full trail
	T.place(h, tr.pts[3], Vector3.zero)
	T.run(0.3, 0.05)
	expect(#T.events(h, "crumb") == got, "taken crumbs are gone for you")
	T.place(other, tr.pts[3], Vector3.zero)
	T.run(0.3, 0.05)
	expect(#T.events(other, "crumb") >= 1, "the other bird has its own")
	T.place(h, Vector3.new(-300, 250, 400), Vector3.zero)
	T.run(CC.Respawn + 1, 0.5)
	T.place(h, tr.pts[3], Vector3.zero)
	T.run(0.3, 0.05)
	expect(#T.events(h, "crumb") > got, "back after the respawn")
	expect(T.crumbs(h).n ~= nil, "GameSync carries the crumbs")
end)
