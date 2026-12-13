--!strict
-- 23_ge_rev8_server (gameplay-engineer): rev 8 steps 3-4 on the server. Splitter children (own allowance, the slam waits
-- for them, a cap doubles the weight), skins / trails in BallMsg, quest top-ups, and the LOAD TEST: 8 fakes pouring on
-- floor 10 with the real sim budget (p95 release -> send <= 0.2 s, p99 events < MaxEvents (240), <= 200 live).
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local Config = require(RS.Shared.Config)
local Game = require(SSS.Server.Game)
local Balls = require(SSS.Server.Game.Balls)
local T = Game.Test
local Kit = T.Ctx.Kit

local function noErrors()
	expect(#T.Ctx.errors == 0, "server errors: " .. table.concat(T.Ctx.errors, " | "))
end

local function vet(name: string, floors: number, strength: number): any
	local h = T.addFake(name)
	T.setTutorial(h, Config.Tutorial.Done)
	T.setLevel(h, "speed", 40)
	T.setLevel(h, "strength", strength)
	T.setFloors(h, floors)
	return h
end

test("splitter: children are separate balls (flag, inherit, slam waits), own allowance; at the cap w doubles", function()
	expect(Config.Split.Enabled, "Split.Enabled")
	T.start()
	local h = vet("Splitty", 10, 30)
	local found, slams = false, 0
	for _ = 1, 8 do
		local r = T.runTrip(h, 10)
		expect(r.error == nil, "trip " .. tostring(r.error))
		slams += 1
		local kids, parents = 0, 0
		local slamEv = T.outbox(h, "Slam")
		local dropId = slamEv[#slamEv].dropId
		local seen = {}
		for _, m in T.balls(h) do
			if m.owner == h.id and m.dropId == dropId and not seen[m.ballId] then
				seen[m.ballId] = true
				if m.child then
					kids += 1
					expect(m.events[1].kind == 16, "a child starts with its Split event")
				else
					parents += 1
				end
			end
		end
		if kids > 0 then
			found = true
			expect(r.reps == parents + kids, ("slam reps %d = %d + %d"):format(r.reps, parents, kids))
			break
		end
	end
	expect(found, "no Splitter child in 8 floor-10 trips")
	expect((T.P(h).childLive or 0) == 0, "child allowance released after landing")
	-- at the cap: no child, the parent's weight doubles
	local before = Balls.stats.splitDoubles or 0
	local p = T.P(h)
	for _ = 1, 6 do
		p.childLive = Config.Split.ChildCap
		T.runTrip(h, 10)
		if (Balls.stats.splitDoubles or 0) > before then
			break
		end
	end
	expect((Balls.stats.splitDoubles or 0) > before, "a capped split doubles the weight")
	noErrors()
end)

test("skins and trails ride in every BallMsg (Config.Cosmetics indices)", function()
	T.start()
	local h = vet("Shiny", 1, 3)
	T.grant(h, 5e6) -- patch 4 prices: Lime 250K + Comet 1M
	expect(Kit.Test.action(h, "Buy", "skin_lime").ok and Kit.Test.action(h, "Equip", "skin_lime").ok, "skin")
	expect(Kit.Test.action(h, "Buy", "trail_comet").ok and Kit.Test.action(h, "Equip", "trail_comet").ok, "trail")
	T.runTrip(h, 1)
	local m = T.balls(h)[1]
	expect(m.skin == table.find(Config.Cosmetics.Skins, "skin_lime") and m.trail == table.find(Config.Cosmetics.Trails, "trail_comet"),
		("skin %d trail %d"):format(m.skin, m.trail))
	noErrors()
end)

test("daily quest: the kit's fixed reward plus the game's top-up to k x avg", function()
	T.start()
	local h = vet("Quester", 1, 1)
	T.data(h).last10 = { 5000 }
	local v = Kit.Daily.view(h)
	local c = v.challenges[1]
	expect(c ~= nil, "a challenge")
	local bal = Kit.Currency.balance(h)
	T.Ctx.sys.Goals.count(T.P(h), c.stat, c.target, if c.stat == "deep" then "max" else nil)
	local ev = T.outbox(h, "QuestTopUp")
	local k = Config.Goals.Quest[c.stat]
	expect(#ev == 1 and ev[1].total == math.floor(k * 5000), "top-up event " .. tostring(ev[1] and ev[1].total))
	expect(Kit.Currency.balance(h) == bal + math.floor(k * 5000), "credited total")
	noErrors()
end)

test("LOAD: 8 fakes pour on floor 10 together (budgeted sims): p95 release->send <= 0.2 s, p99 events < MaxEvents (240)", function()
	T.start()
	local hs = {}
	for i = 1, 8 do
		local h = vet("Load" .. i, 10, 60)
		T.pickUp(h)
		T.climb(h, Config.Floors[10].Y + 1)
		expect(T.enterDeck(h, 10, if i % 2 == 0 then 1 else -1), "deck")
		table.insert(hs, h)
	end
	Balls.recordLag = true
	Balls.budgeted = true
	for _, h in hs do
		Kit.Test.remote(h, "Pour", true)
	end
	local peak, steps = 0, 0
	local dt = 1 / 60
	local wall = os.clock()
	local lastYield = os.clock()
	for _ = 1, 60 * 25 do
		T.step(dt)
		steps += 1
		peak = math.max(peak, Balls.liveCount())
		if os.clock() - lastYield > 1 then
			task.wait()
			lastYield = os.clock()
		end
	end
	Balls.budgeted = false
	Balls.recordLag = false
	local lag = table.clone(Balls.lag)
	table.sort(lag)
	local evs = {}
	for _, m in T.balls(hs[1]) do
		table.insert(evs, #m.events)
	end
	table.sort(evs)
	local p95 = lag[math.max(1, math.floor(#lag * 0.95))] or math.huge
	local p99e = evs[math.max(1, math.floor(#evs * 0.99))] or 0
	local slams = 0
	for _, h in hs do
		slams += #T.outbox(h, "Slam")
	end
	print(("load: %d balls sent, lag p50 %.3f p95 %.3f max %.3f s | events p99 %d max %d | peak live %d | slams %d | children %d | sim %.2f ms avg | wall %.1f s")
		:format(#lag, lag[math.max(1, #lag // 2)] or 0, p95, lag[#lag] or 0, p99e, evs[#evs] or 0, peak, slams,
			Balls.stats.children or 0, Balls.stats.simMs / math.max(1, Balls.stats.sims), os.clock() - wall))
	expect(#lag > 100, "balls sent")
	expect(p95 <= 0.2, ("p95 release->send %.3f s"):format(p95))
	expect(p99e < Config.Sim.MaxEvents, "p99 events " .. p99e)
	expect(peak <= Config.Pour.PerServer, "server cap")
	expect(slams >= 8, "every pour slammed")
	noErrors()
end)
