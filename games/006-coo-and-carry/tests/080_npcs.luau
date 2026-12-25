--!strict
-- 080 NPC Postbirds (contract §5.8-5.9; gdd §11; decision 5): count by humans, they buy from the REAL piles and sell
-- into the REAL bubbles (a per-bird ledger: cargo + sold + lost == bought + caught; no goods from nothing), trips
-- complete solo, half the trips in the high sky where hawks dive on them, the Actors stream, and the scripted first-
-- minute dive over Crumbsby (Hawks.introDive).
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")

local Game = require(SSS.Server.Game) :: any
local Kit = require(RS.Lib.Kit.Server) :: any
local Config = require(RS.Shared.Config) :: any
local Cargo = require(RS.Shared.Cargo) :: any
local Rules = require(RS.Shared.Rules) :: any
local Sky = require(RS.Shared.Sky) :: any
local T = Game.Test

local function units(n: any): number
	return Cargo.units(n.cargo)
end

local function ledgerOk(n: any): (boolean, string)
	local lhs = units(n) + n.sold + n.lost
	local rhs = n.bought + n.caught
	return lhs == rhs, string.format("%s cargo %d + sold %d + lost %d vs bought %d + caught %d", n.key, units(n), n.sold, n.lost, n.bought, n.caught)
end

test("count: 3 Postbirds solo, 2 at 7-10 players, 1 at 11+", function()
	T.boot(801)
	T.enable("npcs")
	local hs = { T.add("Solo") }
	T.run(0.2)
	expect(#T.npcs() == 3, "3 solo: " .. #T.npcs())
	expect(workspace:FindFirstChild("Npcs") and #workspace.Npcs:GetChildren() == 3, "3 folders")
	for i = 2, 8 do
		table.insert(hs, T.add("P" .. i))
	end
	T.run(0.2)
	expect(#T.npcs() == 2, "2 at 8 players: " .. #T.npcs())
	for i = 9, 11 do
		table.insert(hs, T.add("P" .. i))
	end
	T.run(0.2)
	expect(#T.npcs() == 1, "1 at 11 players")
	local n = T.npcs()[1]
	expect(n.folder:GetAttribute("Name") == n.name and n.folder:GetAttribute("Tower") ~= nil, "public attrs")
end)

test("real piles: a Postbird's FILL lowers the pile by what it bought; no goods from nothing", function()
	T.boot(802)
	for _, g in Config.Goods.Order do
		T.setPile(g, Config.Goods[g].pileMax)
	end
	local piles0 = table.clone(T.market().piles)
	T.enable("npcs")
	T.add("Solo")
	T.run(0.05, 0.05)
	local piles1 = T.market().piles
	local bought = 0
	for _, n in T.npcs() do
		bought += n.bought
		expect(n.bought > 0 and n.coins < Config.Npc.Coins, n.key .. " paid for its goods")
		local ok, why = ledgerOk(n)
		expect(ok, why)
	end
	local drop = 0
	for g, v in piles0 do
		drop += v - piles1[g]
	end
	expect(math.abs(drop - bought) < 1, string.format("piles fell %.2f for %d units bought", drop, bought))
end)

test("solo trips: Postbirds fly, sell at the chute, rebuy; half the trips high; the ledger always holds", function()
	T.boot(803)
	T.enable("npcs")
	T.add("Solo")
	local highTrips, trips = 0, 0
	local seen: { [string]: any } = {}
	for _ = 1, 600 do
		T.run(1, 0.1)
		for _, n in T.npcs() do
			local p = n.plan
			if p and p.state == "fly" and p.pts and seen[n.key] ~= p then
				seen[n.key] = p
				trips += 1
				if p.high then
					highTrips += 1
				end
			end
		end
	end
	local sold = 0
	for _, n in T.npcs() do
		sold += n.sold
		local ok, why = ledgerOk(n)
		expect(ok, why)
	end
	print(string.format("[080] 600 s: %d trips (%d high), %d units sold", trips, highTrips, sold))
	expect(trips >= 9 and sold > 0, "trips completed: " .. trips)
	expect(highTrips >= 2 and highTrips <= trips - 2, "a share of trips is high: " .. highTrips .. "/" .. trips)
end)

test("hawks dive on Postbirds in the high sky; their lost crates are NPC-tagged and catchable", function()
	T.boot(804)
	T.enable("npcs")
	T.enable("hawks")
	local h = T.add("Watcher")
	local dives, hits = 0, 0
	for _ = 1, 900 do
		T.run(1, 0.1)
	end
	for _, e in T.diveLog() do
		if string.match(e.target or "", "^n") then
			dives += 1
			if e.result == "hit" then
				hits += 1
			end
		end
	end
	local tagged = 0
	for _, n in T.npcs() do
		tagged += n.lost
	end
	print(string.format("[080] 900 s solo: %d dives on Postbirds, %d hits, %d NPC-tagged units knocked loose", dives, hits, tagged))
	expect(dives >= 3 and hits >= 1 and tagged >= 1, "dives " .. dives .. " hits " .. hits)
	for _, n in T.npcs() do
		local ok, why = ledgerOk(n)
		expect(ok, why)
	end
end)

test("stream: one buffer with every hawk and Postbird; unpack matches", function()
	T.boot(805)
	T.enable("npcs")
	T.enable("stream")
	local h = T.add("Viewer")
	T.run(0.5, 0.1)
	local snap = T.stream()
	local hawks, birds = 0, 0
	for _, a in snap do
		if a.kind == 1 then
			hawks += 1
		elseif a.kind == 2 then
			birds += 1
		end
	end
	expect(hawks == #T.hawks() and birds == 3, "2 hawks + 3 Postbirds: " .. hawks .. " " .. birds)
	local out = Kit.Test.outbox(h, "Actors")
	expect(#out >= 1, "Actors sent")
	local buf = out[#out][1]
	expect(typeof(buf) == "buffer" and buffer.len(buf) == 18 * #snap, "18 bytes per entity")
	local back = Rules.unpackActors(buf)
	for i, a in back do
		expect(a.id == snap[i].id and a.kind == snap[i].kind and (a.pos - snap[i].pos).Magnitude < 0.01, "round trip " .. i)
	end
end)

test("scripted first dive: a new bird sees a hawk hit a Postbird just outside Crumbsby's roof at ~1:00", function()
	T.boot(806)
	T.enable("npcs")
	local h = T.add("Newbie", { introDone = false })
	T.run(Config.Intro.HawkAt + 3, 0.1)
	local hit = nil
	for _, e in T.diveLog() do
		if string.match(e.target or "", "^n") then
			hit = e
		end
	end
	expect(hit and hit.result == "hit", "the scripted dive hits a Postbird")
	local p = hit.pos
	local c = Sky.center("Crumbsby")
	local d = (Vector3.new(p.X, 0, p.Z) - Vector3.new(c.X, 0, c.Z)).Magnitude
	print(string.format("[080] scripted dive at %.0f studs from Crumbsby, y %.0f", d, p.Y))
	expect(d > Config.World.Towns.Crumbsby.safe and d < 400 and Sky.isHigh(p + Vector3.new(0, 25, 0)), "over Crumbsby, above the clouds")
	local hints = {}
	for _, e in T.events(h, "hint") do
		hints[e[2].id] = true
	end
	expect(hints.Hawks, "Hawks hint")
	-- once per player, and at most once per ScriptedGap per server
	local h2 = T.add("Second", { introDone = false })
	T.run(Config.Intro.HawkAt + 3, 0.1)
	local again = 0
	for _, e in T.diveLog() do
		if string.match(e.target or "", "^n") then
			again += 1
		end
	end
	expect(again >= 2, "a second newbie a minute later sees one too (gap " .. Config.Intro.ScriptedGap .. " s)")
end)

test("client error beacon: ClientError lines land in the ring, capped per player", function()
	T.boot(807)
	local h = T.add("Crashy")
	local ok, r = T.clientError(h, "View/TowerView:12: attempt to index nil\n")
	expect(ok and r == "ok", "accepted: " .. tostring(r))
	local ring = T.beacon()
	expect(#ring == 1 and ring[1].line == "View/TowerView:12: attempt to index nil ", "cleaned and stored")
	for i = 1, 8 do
		T.run(1.1)
		T.clientError(h, "error " .. i)
	end
	expect(#T.beacon() <= 5, "at most 5 a minute per player: " .. #T.beacon())
end)
