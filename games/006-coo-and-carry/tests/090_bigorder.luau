--!strict
-- 090 Big Order (gdd §12; contract §5.3): need by humans, the order attrs, delivery at 2 x the sell base (bubble not
-- moved), the first load x1.5, the delivered event, FILLED closes it and extra units sell normally, the podium and
-- its bonuses, the fill bonus, a leaver forfeits the bonuses but keeps the units, the Kit Events schedule, and
-- Postbirds delivering one load each from the real piles.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local HttpService = game:GetService("HttpService")

local Game = require(SSS.Server.Game) :: any
local Kit = require(RS.Lib.Kit.Server) :: any
local Config = require(RS.Shared.Config) :: any
local Cargo = require(RS.Shared.Cargo) :: any
local M = require(RS.Shared.Market) :: any
local T = Game.Test

local BO = Config.BigOrder
local TOWN, GOOD = "Saucerton", "Fish"

local function w(k: string): any
	return workspace:GetAttribute(k)
end

local function tally(): { any }
	local ok, t = pcall(function()
		return HttpService:JSONDecode(w("OrderTally") or "[]")
	end)
	return if ok and type(t) == "table" then t else {}
end

-- perch at the order chute and step until the chute stops handing in
local function unload(h: any, seconds: number?)
	assert(T.perch(h, TOWN .. ".Chute"), "perch on the chute")
	T.run(seconds or 4, 0.04)
end

local function events(h: any, what: string): { any }
	local out = {}
	for _, e in T.events(h, "order") do
		if e[2] and e[2].what == what then
			table.insert(out, e[2])
		end
	end
	return out
end

local function pays(h: any, pattern: string): number
	local total = 0
	for _, e in T.events(h, "pay") do
		if string.find(e[2].reason, pattern) then
			total += e[2].total
		end
	end
	return total
end

test("need = 12 + 6 x humans (capped at 8); attrs OrderTown/Good/Need/Got/Until", function()
	T.boot(901)
	T.add("Solo")
	expect(T.forceOrder(TOWN, GOOD), "forced")
	expect(w("OrderTown") == TOWN and w("OrderGood") == GOOD, "town and good")
	expect(w("OrderNeed") == 18, "solo need 18: " .. tostring(w("OrderNeed")))
	expect(w("OrderGot") == 0 and math.abs(w("OrderUntil") - (T.now() + BO.Length)) < 0.01, "got 0, 3:00")
	for i = 2, 10 do
		T.add("P" .. i)
	end
	expect(T.forceOrder(TOWN, GOOD), "forced again")
	expect(w("OrderNeed") == 60, "10 players cap at 8: 60, got " .. tostring(w("OrderNeed")))
	expect(not T.forceOrder("Saucerton", "Teacups"), "a town never orders what it makes")
end)

test("deliver: 2 x sell base, first load x1.5, bubble untouched, one delivered event per load", function()
	T.boot(902)
	local a = T.add("Ana", { satchel = 3 })
	local b = T.add("Ben", { satchel = 3 })
	T.forceOrder(TOWN, GOOD)
	local bub0 = T.market().bubbles[TOWN][GOOD]
	local per = M.sellBase(TOWN, GOOD) * BO.Mult
	T.seedCargo(a, { { g = GOOD, n = 5, npc = false } })
	local c0 = T.state(a).coins
	unload(a)
	local paid = T.state(a).coins - c0
	expect(paid == math.floor(per * BO.First * 5), string.format("first load 5 x %d x 1.5 = %d, got %d", per, math.floor(per * BO.First * 5), paid))
	local ev = events(a, "delivered")
	expect(#ev == 1 and ev[1].qty == 5 and ev[1].first == true and ev[1].coins == paid, "one delivered event: " .. #ev)
	expect(math.abs(T.market().bubbles[TOWN][GOOD] - bub0) < 1, "bubble not moved")
	expect(w("OrderGot") == 5, "got 5")
	T.seedCargo(b, { { g = GOOD, n = 4, npc = false }, { g = "Teacups", n = 2, npc = false } })
	local cb = T.state(b).coins
	unload(b)
	local evb = events(b, "delivered")
	expect(#evb == 1 and evb[1].qty == 4 and evb[1].first == false and evb[1].coins == per * 4, "second load no bonus: " .. tostring(evb[1] and evb[1].coins))
	expect(T.state(b).coins - cb == per * 4, "teacups don't sell at their maker; only the 4 order units paid")
	local tl = tally()
	expect(#tl == 2 and tl[1].name == "Ana" and tl[1].n == 5 and tl[2].n == 4, "tally Ana 5, Ben 4")
	expect(Cargo.units(T.state(a).cargo) == 0, "unloaded")
end)

test("filled: closes the order at once, podium + fill bonuses, extra units sell normally", function()
	T.boot(903)
	local a = T.add("Ana", { satchel = 6 })
	local b = T.add("Ben", { satchel = 6 })
	local c = T.add("Cy", { satchel = 6 })
	T.forceOrder(TOWN, GOOD)
	local need = w("OrderNeed") -- 30
	T.seedCargo(b, { { g = GOOD, n = 6, npc = false } })
	unload(b)
	T.seedCargo(c, { { g = GOOD, n = 4, npc = false } })
	unload(c)
	local bub0 = T.market().bubbles[TOWN][GOOD]
	T.seedCargo(a, { { g = GOOD, n = need, npc = false } })
	unload(a, 8)
	local o = T.order()
	expect(o.closed and o.filled and o.got == need, "filled and closed: " .. tostring(o.got))
	expect(w("OrderTown") == "" and w("OrderGot") == need, "beacon off, got stays")
	expect(#events(a, "filled") == 1 and #events(b, "filled") == 1, "filled to everyone")
	expect(Cargo.units(T.state(a).cargo) == 0, "the 10 extra units sold normally")
	expect(T.market().bubbles[TOWN][GOOD] < bub0 - 5, "the extras moved the bubble")
	local pa, pb, pc = events(a, "podium"), events(b, "podium"), events(c, "podium")
	expect(#pa == 1 and pa[1].rank == 1 and #pb == 1 and pb[1].rank == 2 and #pc == 1 and pc[1].rank == 3, "ranks 1-2-3")
	local orderA = (o.entries[T.key(a)] :: any).pay
	local want = math.floor(orderA * BO.Podium[1]) + math.floor(orderA * BO.Fill)
	expect(pa[1].coins == want and pays(a, "orderPodium") == want, string.format("Ana +25%% +20%% of %d = %d, got %d", orderA, want, pa[1].coins))
	expect(#Kit.Podium.current() == 3, "Kit podium shows 3")
	local anchor = T.world():FindFirstChild("PodiumAnchor", true)
	local L = require(RS.Shared.Layout) :: any
	expect(anchor and (anchor.Position - L.Towns[TOWN].podium.Position).Magnitude < 0.5, "podium anchor moved to the order town")
end)

test("fizzled: time runs out, delivered pay stays, podium only (no fill bonus); a leaver forfeits", function()
	T.boot(904)
	local a = T.add("Ana", { satchel = 3 })
	local b = T.add("Ben", { satchel = 3 })
	T.forceOrder(TOWN, GOOD, 20)
	T.seedCargo(a, { { g = GOOD, n = 3, npc = false } })
	unload(a)
	T.seedCargo(b, { { g = GOOD, n = 5, npc = false } })
	unload(b)
	local bid = b.id
	T.remove(b)
	T.run(20, 0.25)
	local o = T.order()
	expect(o.closed and not o.filled, "fizzled")
	local ends = events(a, "end")
	expect(#ends == 1 and ends[1].filled == false, "end event")
	local pa = events(a, "podium")
	expect(#pa == 1 and pa[1].rank == 2, "Ana 2nd behind the leaver")
	expect(pa[1].coins == math.floor(o.entries[T.key(a)].pay * BO.Podium[2]), "2nd = +15 % only")
	local tl = tally()
	expect(tl[1].id == "p" .. bid and tl[1].n == 5, "the leaver's units stay on the tally")
	expect(o.entries["p" .. bid].present == false, "leaver marked gone (no bonus paid to anyone absent)")
end)

test("NPC-tagged units pay x0.7; the Dovecote pays +10 %", function()
	T.boot(905)
	local a = T.add("Ana", { satchel = 3 })
	T.setTier(a, "roost", 4)
	T.forceOrder(TOWN, GOOD)
	T.seedCargo(a, { { g = GOOD, n = 2, npc = false } })
	unload(a) -- the first load x1.5 (out of the way)
	local per = M.sellBase(TOWN, GOOD) * BO.Mult
	T.run(1)
	T.seedCargo(a, { { g = GOOD, n = 10, npc = true } })
	local c0 = T.state(a).coins
	unload(a)
	local want = math.floor(per * Config.Loose.NpcSellMult * 1.1 * 10 + 1e-6)
	local got = T.state(a).coins - c0
	expect(math.abs(got - want) <= 1, string.format("10 tagged units with the Dovecote ~%d, got %d", want, got))
end)

test("schedule: Kit Events starts the order Gap - Length after start and ends it after Length", function()
	T.boot(906)
	T.enable("orders")
	T.add("Solo")
	T.run(BO.Gap - BO.Length - 2, 1)
	expect(w("OrderTown") == "", "quiet before the gap")
	T.run(4, 0.5)
	local town = w("OrderTown")
	expect(type(town) == "string" and town ~= "", "an order runs: " .. tostring(town))
	local f = T.flash()
	expect(not (f and f.town == town and f.good == w("OrderGood")), "never the Flash pair")
	T.run(BO.Length + 2, 1)
	expect(w("OrderTown") == "" and T.order().closed, "closed at the end")
end)

test("Postbirds: each brings one load of <= 4 from the real pile, 60-150 s in (5 seeds)", function()
	local all, late, early, total = {}, 0, 0, 0
	for seed = 907, 911 do
		T.boot(seed)
		T.enable("npcs")
		T.add("Solo")
		T.run(30, 0.1)
		local pile0 = T.market().piles[GOOD]
		T.forceOrder(TOWN, GOOD)
		local t0 = T.now()
		local seen = {}
		while T.now() - t0 < BO.Length do
			T.run(1, 0.1)
			local o = T.order()
			for k, e in o.entries do
				if string.match(k, "^n") and e.n > 0 and not seen[k] then
					seen[k] = true
					local t = T.now() - t0
					table.insert(all, string.format("%s %d @%.0fs", k, e.n, t))
					expect(e.n >= 1 and e.n <= Config.Npc.BigOrderUnits, k .. " one load (<= 4): " .. e.n)
					if t > Config.Npc.BigOrderArrive[2] then
						late += 1
					elseif t < Config.Npc.BigOrderArrive[1] then
						early += 1
					end
				end
			end
			if o.closed then
				break
			end
		end
		total += #T.npcs()
		expect(T.market().piles[GOOD] < pile0 + 30, "they bought from the real pile")
		for _, n in T.npcs() do
			local lhs = Cargo.units(n.cargo) + n.sold + n.lost
			expect(lhs == n.bought + n.caught, n.key .. " ledger holds")
		end
	end
	print(string.format("[090] Postbird deliveries over 5 orders (%d Postbirds): %s; %d early, %d late", total, table.concat(all, ", "), early, late))
	expect(#all >= total * 2 / 3, "at least 2 in 3 Postbirds deliver in 3:00: " .. #all .. "/" .. total)
end)
