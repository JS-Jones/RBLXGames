--!strict
-- 14_ge_tutorial (gameplay-engineer): 4B-1 step 5, tutorial rev 4 (contract §8; §11 test 5). Trip 1 threads Golden into
-- a x6 bin (>= 60), trip 2 is a forced jackpot delivered by the dash, across ring phases and cup starts, and a busy cup
-- holds it (the trip-2 flow repeats, then delivers).
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local Config = require(RS.Shared.Config)
local Game = require(SSS.Server.Game)
local T = Game.Test
local Balls = require(SSS.Server.Game.Balls)

local function noErrors()
	expect(#T.Ctx.errors == 0, "server errors: " .. table.concat(T.Ctx.errors, " | "))
end

local function gateEvents(h: any): (number, boolean)
	local waits, opened = 0, false
	for _, e in T.outbox(h, "Tutorial") do
		if e.gate and e.wait then
			waits += 1
			expect(type(e.left) == "number" and e.left <= Config.Tutorial.GateCap, "left")
		elseif e.gate and e.wait == false then
			opened = true
		end
	end
	return waits, opened
end

test("tutorial trip 1: gate <= 10 s, Golden threaded into a x6 bin, pays >= 60, tutorial -> 1", function()
	local worst, sum = 0, 0
	for i = 1, 6 do
		T.start()
		T.shiftMachine(i * 3.7)
		local h = T.addFake("New" .. i)
		expect(T.data(h).tutorial == 0, "fresh tutorial 0")
		local r = T.runTrip(h, 1)
		expect(r.error == nil, "trip 1 " .. tostring(r.error))
		local _, opened = gateEvents(h)
		expect(opened, "no gate-open event")
		expect(r.waited ~= nil and r.waited <= Config.Tutorial.GateCap + 0.15, "gate waited " .. tostring(r.waited))
		expect(r.gold and r.rings >= 1, "trip 1 not gold")
		expect(r.total >= Config.Tutorial.Trip1Pay, "trip 1 pays " .. r.total)
		local b = T.balls(h)[1]
		expect(b and table.find(Config.Tutorial.Trip1Bins, b.bin) ~= nil, "bin " .. tostring(b and b.bin))
		expect(T.data(h).tutorial == 1 and not r.jackpot, "tutorial after trip 1")
		worst = math.max(worst, r.waited)
		sum += r.waited
		noErrors()
	end
	print(("trip 1 gate: avg %.1f s, worst %.1f s"):format(sum / 6, worst))
end)

test("tutorial trip 2: JACKPOT by the dash across ring phases and cup starts; tutorial -> 2", function()
	local worst, sum, n, onTwo, cases = 0, 0, 0, 0, 12
	for i = 1, cases do
		T.start()
		T.shiftMachine(i * 5.3)
		T.setCup(-48 + ((i - 1) * 13.7) % 96, if i % 2 == 0 then -1 else 1)
		local h = T.addFake("Two" .. i)
		T.setTutorial(h, 1)
		T.setLevel(h, "strength", 3)
		local got, trips = false, 0
		for trip = 1, Config.Tutorial.Trip2Tries do
			local r = T.runTrip(h, 1)
			expect(r.error == nil, "trip 2 " .. tostring(r.error))
			trips = trip
			worst = math.max(worst, r.waited or 99)
			sum += r.waited or 0
			n += 1
			if r.jackpot then
				expect(r.total >= 2000, "jackpot pay " .. r.total)
				got = true
				break
			end
			local st = Balls.stats
			local b = T.balls(h)[1]
			print(("case %d trip %d miss: fails %d held %d | rings %d bin %d landT %.2f waited %.2f")
				:format(i, trip, st.dashFails, st.held, b and b.rings or -1, b and b.bin or -1, b and b.landT or -1, r.waited or -1))
			T.run(4)
		end
		if got and trips == 1 then
			onTwo += 1
		end
		expect(got, ("case %d: no tutorial jackpot in %d trips"):format(i, trips))
		expect(T.data(h).tutorial == 2 and T.P(h).pendingJackpot == 0, "tutorial/pending after the jackpot")
		noErrors()
	end
	print(("trip 2 jackpot on the first try %d/%d; gate avg %.1f s, worst %.1f s"):format(onTwo, cases, sum / n, worst))
	expect(onTwo >= cases - 2, "trip 2 jackpot too unreliable")
	expect(worst <= Config.Tutorial.GateCap + 0.15, "gate over the cap")
end)

test("tutorial trip 2 with a busy cup: gate waits to the cap, jackpot held, then delivered next trip", function()
	T.start()
	local h = T.addFake("BusyNew")
	T.setTutorial(h, 1)
	T.busyCup(14)
	local r = T.runTrip(h, 1)
	expect(r.error == nil, "trip " .. tostring(r.error))
	local waits = gateEvents(h)
	expect(waits >= 2, "WAIT events while busy")
	expect(r.waited >= Config.Tutorial.GateCap - 0.15, "gate should hit the cap: " .. tostring(r.waited))
	expect(not r.jackpot and r.pending == 1, "held while busy")
	expect(T.data(h).tutorial == 1, "trip-2 flow repeats")
	T.run(6)
	local r2 = T.runTrip(h, 1)
	expect(r2.error == nil and r2.jackpot, "held jackpot not delivered on the next trip")
	expect(r2.pending == 0 and T.data(h).tutorial == 2, "tutorial done after delivery")
	-- trip 3+: no gate
	local r3 = T.runTrip(h, 1)
	expect(r3.error == nil and r3.waited == nil, "gate after the tutorial")
	print(("busy cup: waited %.1f s, then jackpot %d"):format(r.waited, r2.total))
	noErrors()
end)
