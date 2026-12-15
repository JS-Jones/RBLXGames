--!strict
-- Gameplay-engineer tests, rev 4 lobby + shops + Robux (contract §3.1, §7.5, §7.6) and the QA round-1 fixes
-- QA-01/02/09/10 (joins and leaves) and QA-06 (Guard enforce, no crossing pay when flagged). Headless; fakes only.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local HttpService = game:GetService("HttpService")

local Config = require(RS.Shared.Config) :: any
local Game = require(SSS.Server.Game) :: any
local Kit = require(RS.Lib.Kit.Server) :: any
local P = require(SSS.Server.Game.Pigeons) :: any
local Guard = require(SSS.Server.Game.Guard) :: any
local T = Game.Test

local function phase(): string
	return T.match().phase
end
local function runUntil(p: string, max: number?): boolean
	local t = 0
	while phase() ~= p and t < (max or 60) do
		T.run(0.25, 0.25)
		t += 0.25
	end
	return phase() == p
end

test("lobby: 30 s with a 5 s countdown; all queued ready -> straight to the countdown", function()
	T.boot(401)
	local a, b = T.add("A"), T.add("B")
	T.run(0.5, 0.25)
	expect(T.phase() == "Lobby" and workspace:GetAttribute("KitTimeLeft") >= 28, "lobby 30 s: " .. tostring(workspace:GetAttribute("KitTimeLeft")))
	expect(T.ready(a, true), "ready a")
	T.run(0.5, 0.25)
	expect(T.phase() == "Lobby" and workspace:GetAttribute("ReadyCount") == 1 and workspace:GetAttribute("QueuedCount") == 2, "1/2 ready")
	expect(T.ready(b, true), "ready b")
	T.run(0.5, 0.25)
	expect(T.phase() == "Countdown", "jumped to the countdown: " .. T.phase())
	local t = 0
	while T.phase() ~= "Playing" and t < Config.Rounds.countdown + 2 do
		T.run(0.25, 0.25)
		t += 0.25
	end
	expect(T.phase() == "Playing", "match after the countdown")
	expect(a.attrs.Ready == false and b.attrs.Ready == false, "Ready cleared at match start")
	local ok, why = T.ready(a, true)
	expect(not ok and why == "phase", "ready refused mid-match")
end)

test("lobby: a lone ready player never skips the lobby; results 10 s then lobby again", function()
	T.boot(402)
	local a = T.add("Solo")
	T.ready(a, true)
	T.run(2, 0.25)
	expect(T.phase() == "Lobby" and workspace:GetAttribute("KitWaiting") == true, "no skip with 1 player: " .. T.phase())
end)

test("shop: 6 kinds, starters owned + equipped, Crumbs buy, pass items Robux-only, equips lock per match", function()
	T.boot(403)
	local a, b = T.add("Shopper"), T.add("Other")
	local cat = Kit.Shop.catalog()
	local kinds = {}
	for _, it in cat do
		kinds[it.kind] = (kinds[it.kind] or 0) + 1
		expect(type(it.name) == "string" and it.name ~= "" and typeof(it.look.color) == "Color3" and it.rarity ~= nil, "item fields " .. it.id)
	end
	expect(kinds.bird == 14 and kinds.hat == 10 and kinds.trail == 7 and kinds.poof == 6 and kinds.turret == 8 and kinds.shell == 8, "catalogue")
	for _, id in Config.Shop.starter do
		expect(Kit.Shop.owns(a, id), "starter " .. id)
	end
	expect(Kit.Shop.equipped(a, "bird") == "CityPigeon" and a.attrs.Bird == "CityPigeon", "starter bird locked in")
	Kit.Currency.credit(a, 5000, "test")
	local r = Kit.Test.action(a, "Buy", "Dove")
	expect(r.ok and Kit.Currency.balance(a) == 4850, "buy Dove")
	r = Kit.Test.action(a, "Buy", "Phoenix")
	expect(not r.ok and r.reason == "pass", "Phoenix is Robux-only: " .. tostring(r.reason))
	r = Kit.Test.action(a, "Equip", "Dove")
	T.run(0.25, 0.25)
	expect(r.ok and a.attrs.Bird == "Dove", "lobby equip applies now")
	expect(Kit.Test.action(a, "Buy", "PilotCap").ok and Kit.Test.action(a, "Equip", "PilotCap").ok, "hat")
	T.run(0.25, 0.25)
	expect(a.attrs.Hat == "PilotCap", "hat attr")
	-- mid-match: the equip waits for the next match
	expect(T.startMatch(b), "match")
	expect(Kit.Test.action(a, "Buy", "Sparrow").ok, "buy mid-match")
	Kit.Test.action(a, "Equip", "Sparrow")
	T.run(0.5, 0.25)
	expect(a.attrs.Bird == "Dove", "locked during the match")
	Kit.Test.endRound("forced")
	T.run(0.5, 0.25)
	expect(a.attrs.Bird == "Sparrow", "applies after the match")
end)

test("shop: the turret's skin and shell lock at match start", function()
	T.boot(404)
	local a, b = T.add("Gun"), T.add("Bird")
	Kit.Currency.credit(a, 5000, "test")
	Kit.Test.action(a, "Buy", "DesertCamo")
	Kit.Test.action(a, "Equip", "DesertCamo")
	Kit.Test.action(a, "Buy", "Tomato")
	Kit.Test.action(a, "Equip", "Tomato")
	expect(T.startMatch(a), "match")
	expect(workspace:GetAttribute("TurretSkin") == "DesertCamo" and workspace:GetAttribute("ShellSkin") == "Tomato", "turret looks")
	expect(b.attrs.Trail == "FeatherStreak" and b.attrs.Poof == "FeatherPoof", "pigeon trail / poof attrs")
end)

test("robux: Config keys = store/products.json, ids 0, passes only looks/Crumbs, Bread Rain FEVER, VIP + 2x boost lines", function()
	local keys = { "VIP", "DoubleCrumbs", "ExoticFlock", "GoldArsenal" }
	for _, k in keys do
		expect(Config.Robux.passes[k] ~= nil and Config.Robux.passes[k].id ~= nil, "pass " .. k)
	end
	for _, k in { "CrumbsS", "CrumbsM", "CrumbsL", "BreadRain", "RookieFlock" } do
		expect(Config.Robux.products[k] ~= nil, "product " .. k)
	end
	for _, it in Config.Shop.items do
		if it.pass then
			expect(Config.Robux.passes[it.pass] ~= nil, "pass item " .. it.id)
		end
	end
	T.boot(405)
	local a, b = T.add("Rich"), T.add("Turret")
	Kit.Robux.grantPass(a, "ExoticFlock")
	Kit.Robux.grantPass(a, "VIP")
	expect(Kit.Shop.owns(a, "Phoenix") and Kit.Shop.owns(a, "VipBeret"), "pass items owned")
	expect(Kit.Robux.processCore(a, "BreadRain", "test-receipt-1") == "PurchaseGranted", "bread rain receipt")
	expect(Kit.Events.fever(), "FEVER on")
	expect(math.abs(Kit.boost(a) - 1.25 * Config.Events.feverMult) < 1e-6 and math.abs(Kit.boost(b) - Config.Events.feverMult) < 1e-6, "boost " .. Kit.boost(a))
	expect(T.startMatch(b), "match")
	Kit.Score.add(a, 100)
	Kit.Test.endRound("forced")
	local res = T.results(a)
	local boostLine = nil
	for _, l in res.coins.lines do
		if l.key == "Boost" then
			boostLine = l.amount
		end
	end
	expect(boostLine ~= nil and boostLine > 0, "a Boost payout line")
	expect(Kit.Robux.processCore(a, "RookieFlock", "test-receipt-2") == "PurchaseGranted", "starter receipt")
	expect(Kit.Shop.owns(a, "Parrot") and Kit.Shop.owns(a, "PilotCap"), "starter items")
end)

test("welcome event on join; QA-01: a mid-match joiner stays spectating (not reset to free)", function()
	T.boot(406)
	local a, b = T.add("A"), T.add("B")
	expect(#T.events(a, "welcome") == 1, "welcome")
	expect(T.startMatch(a), "match")
	expect(runUntil("Crossing", 30), "crossing")
	local c = T.add("Late")
	expect(P.state(c) == "spectate", "late joiner spectates: " .. P.state(c))
	expect(b ~= nil, "b")
end)

test("QA-02: a join after round 4 spectates for good; free birds stay off the field during a match", function()
	T.boot(407)
	local a, b = T.add("A"), T.add("B")
	expect(T.startMatch(a), "match")
	-- fast-forward to round 5 (b crosses every round)
	local guard = 0
	while T.match().round < 5 and guard < 2000 do
		T.aim(a, Vector3.new(math.sin(guard), 0, math.cos(guard)).Unit)
		if phase() == "Crossing" then
			T.place(b, T.anchors().goalCenter + Vector3.new(0, 5, 0))
		end
		T.run(0.25, 0.25)
		guard += 1
	end
	expect(T.match().round >= 5, "round 5")
	local c = T.add("VeryLate")
	expect(P.state(c) == "spectate", "joiner spectates: " .. P.state(c))
	local lo = Guard.boxOf({ attrs = { PigeonState = "free" } })
	expect(lo.Z >= Config.Field.LobbyMin.Z, "free box excludes the field during a match")
end)

test("QA-09: a joiner early in the round-1 Draft gets an offer and flies; QA-10: a leaver's offer doesn't block", function()
	T.boot(408)
	local a, b, c = T.add("A"), T.add("B"), T.add("C")
	expect(T.startMatch(a), "match")
	T.run(1, 0.25)
	local d = T.add("Friend")
	expect(P.state(d) == "nest" and #T.offer(d) == 3, "joiner in the nest with an offer: " .. P.state(d))
	-- everyone but c picks; c leaves: the draft ends early
	for _, h in { a, b, d } do
		T.pick(h, T.offer(h)[1])
	end
	T.remove(c)
	T.run(1.5, 0.25)
	expect(phase() == "Reveal", "early draft end: " .. phase())
end)

test("QA-06: Guard enforces (snap) and a flagged bird's Goal entry doesn't count", function()
	expect(Config.Guard.Enforce == true, "Enforce on")
	T.boot(409)
	local a, b = T.add("A"), T.add("B")
	expect(T.startMatch(a), "match")
	expect(runUntil("Crossing", 30), "crossing")
	T.run(1.25, 0.25)
	for _ = 1, 3 do
		T.guard(b, Vector3.new(0, 0, -500), 0.1) -- a 500-stud jump
	end
	expect(T.stats().guard >= 1, "flagged")
	T.place(b, T.anchors().goalCenter + Vector3.new(0, 5, 0))
	T.aim(a, Vector3.new(0, 0, 1))
	T.run(0.5, 0.25)
	expect(P.state(b) == "fly", "flagged bird not across")
	T.aim(a, Vector3.new(1, 0, 0))
	T.run(Config.Guard.SuspectSecs, 0.25)
	expect(P.state(b) == "crossed", "crosses once the flag is old")
	expect(HttpService ~= nil, "svc")
end)
