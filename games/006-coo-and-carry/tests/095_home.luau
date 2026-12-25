--!strict
-- 095 HOME, Roost Row, sea and the respawn drop (gdd §13, §16; contract §5.1; advice 1, 10): 12 plots (a 13th gets
-- plot 0 and lands at the Post Office), a freed plot is reused, a rejoin gets its saved plot back, HOME's refusals
-- (cargo, letter, intro, cooldown), the 3 s channel and the landing on the plot's perch, a catch or a hit cancels it,
-- respawns land on the plot, the roost tier model on the plot, SPLOOSH (no loose item), and dying drops every crate
-- as loose items while letters stay.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")

local Game = require(SSS.Server.Game) :: any
local Home = require(SSS.Server.Game.Home) :: any
local Config = require(RS.Shared.Config) :: any
local Layout = require(RS.Shared.Layout) :: any
local MR = require(RS.Shared.MailRules) :: any
local Cargo = require(RS.Shared.Cargo) :: any
local T = Game.Test

local FAR = Vector3.new(-300, 120, 300)

test("12 plots, a 13th gets plot 0 (Post Office); a freed plot is reused; a rejoin keeps its plot", function()
	T.boot(951)
	local hs = {}
	local seen = {}
	for i = 1, 12 do
		local h = T.add("P" .. i)
		hs[i] = h
		local p = h.attrs.Plot
		expect(type(p) == "number" and p >= 1 and p <= 12 and not seen[p], "a free plot for P" .. i .. ": " .. tostring(p))
		seen[p] = true
	end
	local x = T.add("Thirteen")
	expect(x.attrs.Plot == 0, "13th = plot 0")
	expect((Home.perch(x) - Layout.Spawn.Position).Magnitude < 0.5, "plot 0 lands at the Post Office (Layout.Spawn)")
	expect((Home.perch(hs[3]) - Layout.Roost.plots[hs[3].attrs.Plot].perch).Magnitude < 0.01, "a plot's perch from Layout")
	local freed = hs[5].attrs.Plot
	local id5 = hs[5].id
	T.remove(hs[5])
	expect(T.homeOwners()[freed] == nil, "plot freed on leave")
	T.remove(x)
	local y = T.add("Late")
	expect(y.attrs.Plot == freed, "the first free plot goes to the next joiner")
	T.remove(y)
	local back = T.rejoin(id5, "P5")
	expect(back.attrs.Plot == freed, "rejoin gets its saved plot back: " .. tostring(back.attrs.Plot))
end)

test("HOME: refusals (cargo, letter, intro), the 3 s channel, landing on the perch, cooldown", function()
	T.boot(952)
	local h = T.add("Homer", { satchel = 3, cargo = { { g = "Crusts", n = 2 } } })
	T.place(h, FAR)
	local ok, r = T.home(h)
	expect(r == "load", "cargo refuses: " .. tostring(r))
	T.seedCargo(h, {})
	T.give(h, MR.arcSpec("Whistle", 2, T.sill("GrannyPip"), { rank = 1, wings = 1 }))
	ok, r = T.home(h)
	expect(r == "tube", "a letter refuses: " .. tostring(r))
	local n = T.add("Newbie", { introDone = false })
	ok, r = T.home(n)
	expect(r == "intro", "no HOME in the intro: " .. tostring(r))
	local e = T.add("Empty")
	T.place(e, FAR)
	T.clear(e)
	ok, r = T.home(e)
	expect(ok and r == "ok", "empty bird homes: " .. tostring(r))
	local hu = e.attrs.HomingUntil
	expect(math.abs(hu - (T.now() + Config.Home.Channel)) < 0.01, "HomingUntil = now + 3")
	expect(math.abs(e.attrs.HomeNextAt - (T.now() + Config.Home.Cooldown)) < 0.01, "HomeNextAt = now + 30")
	expect(#T.events(e, "homing") == 1, "homing event")
	T.run(Config.Home.Channel - 0.3, 0.1)
	expect((T.pos(e) - FAR).Magnitude < 1, "still out there during the channel")
	T.run(0.5, 0.1)
	local perch = Home.perch(e)
	expect((T.pos(e) - perch).Magnitude < Config.Birds.SpawnUp + 1, "landed on the plot perch")
	expect(e.attrs.HomingUntil == hu, "HomingUntil kept on arrival (the UI's arrival check)")
	local snaps = T.events(e, "snap")
	expect(#snaps == 1, "a snap event moves the client body")
	T.run(1)
	ok, r = T.home(e)
	expect(r == "cooldown", "cooldown: " .. tostring(r))
	T.run(Config.Home.Cooldown, 0.5)
	ok, r = T.home(e)
	expect(r == "ok", "ready again after 30 s: " .. tostring(r))
	ok, r = T.home(e)
	expect(r == "homing" or r == "cooldown", "not twice: " .. tostring(r))
end)

test("HOME is cancelled by a catch or a hit (no teleport)", function()
	T.boot(953)
	local e = T.add("Cancel")
	T.place(e, FAR)
	T.home(e)
	T.run(1)
	T.seedCargo(e, { { g = "Fish", n = 1 } })
	T.run(3)
	expect(e.attrs.HomingUntil == 0, "picking up cargo cancels")
	expect((T.pos(e) - FAR).Magnitude < 5, "no teleport")
	local f = T.add("Hit")
	T.place(f, FAR + Vector3.new(50, 0, 0))
	T.home(f)
	T.run(1)
	T.popTop(f, 1, "hawk")
	expect(f.attrs.HomingUntil == 0, "a hit cancels")
end)

test("respawn at the plot; dying drops every crate as loose items, letters stay", function()
	T.boot(954)
	local h = T.add("Dier", { satchel = 4, cargo = { { g = "Crusts", n = 6 }, { g = "Fish", n = 6 } } })
	local cf = Home.spawnCF(h)
	expect((cf.Position - Layout.Roost.plots[h.attrs.Plot].perch).Magnitude < 0.01, "respawn CFrame = the plot perch")
	T.give(h, MR.arcSpec("Whistle", 2, T.sill("GrannyPip"), { rank = 1, wings = 1 }))
	T.place(h, FAR)
	local crates = Cargo.crates(T.state(h).cargo)
	local before = #T.loose()
	T.died(h)
	expect(#T.state(h).cargo == 0, "cargo gone from the bird")
	expect(#T.loose() - before == crates, string.format("%d crates loose, got %d", crates, #T.loose() - before))
	expect(T.tube(h)[1] ~= false, "the letter stays in the tube")
	local x = T.add("Leaver", { satchel = 4, cargo = { { g = "Seeds", n = 5 } } })
	T.place(x, FAR + Vector3.new(30, 0, 0))
	local l0 = #T.loose()
	T.remove(x)
	expect(#T.loose() == l0, "leaving never drops cargo")
end)

test("sea: SPLOOSH sinks the top crate (no loose item) and bounces up", function()
	T.boot(955)
	local h = T.add("Swim", { satchel = 2, cargo = { { g = "Crusts", n = 3 }, { g = "Fish", n = 3 } } })
	T.clear(h)
	T.place(h, Vector3.new(1320, Config.World.SeaLevel + 0.5, -400))
	local l0 = #T.loose()
	T.run(0.2)
	expect(#T.events(h, "sploosh") == 1 and h.attrs.Tower == "C", "top crate sank: " .. tostring(h.attrs.Tower))
	expect(#T.loose() == l0, "nothing to catch")
	expect(#T.events(h, "knock") >= 1, "bounced up")
end)

test("roost tiers build on the plot (Models.Roost.tier) and the Loft/Dovecote perks are live", function()
	T.boot(956)
	local h = T.add("Builder")
	local plot = T.world():FindFirstChild("Roost") and T.world().Roost:FindFirstChild("Plot" .. h.attrs.Plot)
	expect(plot ~= nil, "World.Roost.Plot" .. h.attrs.Plot)
	local Models = require(RS.Shared.Models) :: any
	if Models.Roost and type(Models.Roost.tier) == "function" then
		expect(plot:FindFirstChild("RoostTier") ~= nil, "Twig on join")
		T.setTier(h, "roost", 4)
		local m = plot:FindFirstChild("RoostTier")
		expect(m ~= nil, "Dovecote model")
		T.remove(h)
		expect(plot:FindFirstChild("RoostTier") == nil, "cleared on leave")
	else
		print("[095] Models.Roost.tier not in yet: plots keep the world's tile + post")
	end
	local b = T.add("Shopper", { satchel = 1 })
	T.setCoins(b, 900)
	expect(T.perch(b, "Roost.Counter"), "perched at Gus's counter")
	local res = T.upgrade(b, "roost2")
	expect(T.state(b).roost == 2, "bought the Nest at the counter: " .. tostring(res))
	expect(b.attrs.Roost == 2, "Roost attr")
end)

-- core gate: Roblox's Reset button = Unstuck (cargo kept, nearest plaza pad, 60 s cooldown, refused under danger)
test("Unstuck: nearest plaza pad, cargo and letters kept, 60 s cooldown, refused under a dive or a glint", function()
	local Sky = require(RS.Shared.Sky) :: any
	T.boot(951)
	local h = T.add("Stuck", { satchel = 3, fledged = true, cargo = { { g = "Fish", n = 6 } } })
	T.give(h, MR.arcSpec("Whistle", 2, FAR, { rank = 1, wings = 1 }))
	local here = Vector3.new(-300, 250, 400)
	T.place(h, here, Vector3.zero)
	T.run(0.1)
	-- under a hawk dive: refused
	local at = T.forceDive(T.key(h), { hit = false })
	local _, r = T.unstuck(h)
	expect(r == "hawk", "refused under a dive: " .. tostring(r))
	T.run((at or T.now()) - T.now() + 1.5)
	T.place(h, here, Vector3.zero)
	T.run(0.1)
	local _, r2 = T.unstuck(h)
	expect(r2 == "ok", "unstuck: " .. tostring(r2))
	local best, bd = nil, math.huge
	for _, p in Sky.pads() do
		if (p - here).Magnitude < bd then
			best, bd = p, (p - here).Magnitude
		end
	end
	expect(best and (T.pos(h) - best).Magnitude < Config.Birds.SpawnUp + 1, "at the nearest pad")
	expect(T.state(h).load > 0 and (T.tube(h)[1] or T.tube(h)[2]), "cargo and letter kept")
	expect((T.stats().dropped or 0) == 0, "no crate dropped")
	T.run(1.2)
	local _, r3 = T.unstuck(h)
	expect(r3 == "cooldown", "60 s cooldown: " .. tostring(r3))
	-- a snatch glint on you: refused
	T.run(Config.Home.UnstuckCooldown + 1)
	local a = T.add("Snatcher", { satchel = 3, fledged = true, cargo = { { g = "Fish", n = 9 } } })
	T.place(a, here, Vector3.zero, Vector3.new(0, 0, -1))
	T.place(h, here + Vector3.new(0, 0, -20), Vector3.zero)
	T.run(0.6)
	local _, rs = T.snatch(a, T.key(h))
	expect(rs == "ok", "lunge: " .. tostring(rs))
	local _, r4 = T.unstuck(h)
	expect(r4 == "glint", "refused under a glint: " .. tostring(r4))
end)
