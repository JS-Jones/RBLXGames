--!strict
--[[
	Game: the Mega Ball Drop server (owner: gameplay-engineer; contract §9). Built on Lib.Kit.Server.

	Game.Start()                 Kit.Start(KitConfig) + every system; Heartbeat -> Game.Step (idempotent)
	Game.Step(dt)                one tick of every system (ring, tutorial gate, trips/rail/slide, pour/sims/slams, best)
	Game.state(h): GameState     (GameSync remote and the GameEvent "State" push; contract §4.3)
	Game.SimulateDrop(p: DropParams): BallMsg       pure (Sim.drop + Formula), no players
	Game.SimulateDrops(n, o): stats                 o = { deck, x?, timed?, seed?, balls?, lane?, upgrades?, park?, cupSpeed?, ringWidth?, jackpotChance?, anyGold? }
		-> { avgBin (mean multiplier), binHist, avgHits, avgFall, jackpots, gold, nudges, settles, avgPay, outs,
		     maxEvents, avgEvents, msPerBall, n }
	Game.Test                    headless hooks (below), on the Kit's fake Clock; no task.wait anywhere

	Test.start() Test.reset() Test.step(dt?) Test.run(seconds, dt?) Test.addFake(name?, id?) Test.pickUp(h)
	Test.climb(h, studs) Test.sample(h, y) Test.enterDeck(h, deck, x?) Test.pour(h, seconds) -> { BallMsg }
	Test.runTrip(h, deck, { wait? }?) -> TripResult?   Test.train(h, station, held) -> false (M2)
	Test.upgrade(h, id) Test.grant(h, n) Test.setLevel(h, stat, level) Test.setRing(lane) Test.setCup(x, dir)
	Test.leave(h) Test.liveBalls() Test.outbox(h, name?) Test.balls(h) Test.ballBytes(h) Test.P(h) Test.Ctx
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Ctx = require(script.Ctx)
local KitConfig = require(script.KitConfig)
local Players = require(script.Players)
local Trips = require(script.Trips)
local Balls = require(script.Balls)
local Machine = require(script.Machine)
local Training = require(script.Training)
local Upgrades = require(script.Upgrades)
local Tutorial = require(script.Tutorial)
local Stats = require(script.Stats)

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Layout = require(Shared.Layout)
local Formula = require(Shared.Formula)
local Motion = require(Shared.Motion)
local Wire = require(Shared.Wire)

local Kit = Ctx.Kit

local Game = {}

local started = false

local function stateOf(h: any): { [string]: any }
	local d = Ctx.data(h)
	if not d then
		return {}
	end
	local strength, speed = d.strength, d.speed
	return {
		upgrades = table.clone(d.upgrades),
		costs = Upgrades.costs(h),
		strength = { level = strength.level, xp = strength.xp, need = Formula.xpNeed(strength.level) },
		speed = { level = speed.level, xp = speed.xp, need = Formula.xpNeed(speed.level) },
		carryCap = Formula.carryCap(strength.level),
		walkSpeed = Formula.walkSpeed(speed.level),
		pumped = { strength = 0, speed = 0 },
		decks = {
			true,
			speed.level >= Config.Decks[2].Speed,
			speed.level >= Config.Decks[3].Speed,
		},
		tutorial = d.tutorial,
		supersize = d.supersize,
		stats = table.clone(d.stats),
		best = Kit.Score.best(h),
	}
end
Game.state = stateOf

Ctx.sys = {
	Players = Players,
	Trips = Trips,
	Balls = Balls,
	Machine = Machine,
	Training = Training,
	Upgrades = Upgrades,
	Tutorial = Tutorial,
	Stats = Stats,
	state = stateOf,
}

local hooks = {
	onJoin = Players.onJoin,
	onLeave = Players.onLeave,
	onCharacter = Players.onCharacter,
}

local function bindRemotes()
	Kit.Net.on("Pour", function(h: any, on: boolean): any
		local p = Ctx.players[h]
		if not p then
			return "loading"
		end
		return Trips.pour(p, on)
	end)
	Kit.Net.on("Upgrade", function(h: any, id: string): any
		local p = Ctx.players[h]
		if not p then
			return { ok = false, reason = "loading", level = 0, balance = 0 }
		end
		return Upgrades.buy(p, id)
	end)
	Kit.Net.on("GameSync", function(h: any): any
		if not Ctx.players[h] then
			return nil
		end
		return stateOf(h)
	end)
	Kit.Hooks.on("Dirty", function(h: any)
		Stats.refresh(h)
		local p = Ctx.players[h]
		if p then
			Ctx.dirty(p)
		end
	end)
end

local function pushStates(now: number)
	for _, p in Ctx.order do
		if p.ready and p.stateDirty and now >= p.pushAt then
			p.stateDirty = false
			p.pushAt = now + Config.Training.PushEvery
			Ctx.event(p.h, "State", stateOf(p.h))
		end
	end
end

local function run(name: string, fn: (number) -> (), dt: number)
	local ok, err = pcall(fn, dt)
	if not ok then
		Ctx.err(name .. ": " .. tostring(err))
	end
end

function Game.Step(dt: number)
	run("Machine", Machine.step, dt)
	run("Tutorial", Tutorial.step, dt)
	run("Trips", Trips.step, dt)
	run("Balls", Balls.step, dt)
	run("Stats", Stats.step, dt)
	run("State", function()
		pushStates(Ctx.now())
	end, dt)
end

function Game.Start()
	if started then
		return
	end
	started = true
	Players.ensureGroup()
	Kit.Start(KitConfig.build(hooks))
	bindRemotes()
	Machine.start(Ctx.now())
	RunService.Heartbeat:Connect(Game.Step)
end

-- Pure simulation -------------------------------------------------------------------------------------------------
function Game.SimulateDrop(p: any): any
	return Balls.simulate(p, 0, p.upgrades)
end

function Game.SimulateDrops(n: number, o: { [string]: any }): { [string]: any }
	local rng = Random.new(o.seed or 1)
	local deck = o.deck or 1
	local balls = o.balls or 1
	local up = o.upgrades or { ballValue = 1, pegBonus = 1, binPower = 1 }
	local res = {
		n = n,
		avgBin = 0,
		binHist = table.create(11, 0),
		avgHits = 0,
		avgFall = 0,
		jackpots = 0,
		gold = 0,
		nudges = 0,
		settles = 0,
		avgPay = 0,
		outs = 0,
		maxEvents = 0,
		avgEvents = 0,
		msPerBall = 0,
		nearMiss = 0,
		kicked = 0,
	}
	local count = 0
	local t0c = os.clock()
	for _ = 1, n do
		local lane = o.lane or Config.Ring.Lanes[rng:NextInteger(1, #Config.Ring.Lanes)]
		local laneX = Layout.laneX(lane)
		local railDir = if rng:NextNumber() < 0.5 then -1 else 1
		local cupDir = if rng:NextNumber() < 0.5 then -1 else 1
		local park = o.park or Config.Cup.Park
		local attrs: { [string]: any } = {
			RingLane = lane,
			RingNextLane = lane,
			RingMoveAt = 1e9,
			RingWidth = o.ringWidth or Config.Ring.Width,
			CupSpeed = o.cupSpeed or Config.Cup.Speed,
			CupPark = park,
			CupDir = cupDir,
		}
		local x
		if o.timed then
			-- live timing: the pour starts as LINED UP appears (within TimedReact s of the cup parking), as
			-- the rail enters the GateLane window on its approach side, plus a reaction of 0..0.25 s of rail travel
			local left = park - Config.Cup.TimedReact * rng:NextNumber() -- poured on LINED UP's onset
			attrs.CupT0 = left - park
			attrs.CupX0 = laneX - cupDir * Config.Cup.ParkOffset
			attrs.CupParkUntil = left
			local off = Config.Tutorial.GateLane - Config.Rail.Speed * 0.25 * rng:NextNumber()
			x = o.x or (laneX - railDir * off)
		else
			-- untimed: any moment (the cup's history, parks included, from a random start 0-60 s ago)
			attrs.CupT0 = -60 * rng:NextNumber()
			attrs.CupX0 = Config.Cup.XMin + rng:NextNumber() * (Config.Cup.XMax - Config.Cup.XMin)
			attrs.CupParkUntil = 0
			x = o.x or (rng:NextNumber() * 2 - 1) * Config.Rail.XMax
		end
		local dropGold, dropJackpot, dropNear = false, false, false
		local shotUsed = false
		for k = 0, balls - 1 do
			local t = k / Config.Pour.Rate
			-- one gold shot per drop: the first ball released while LINED UP (+ grace)
			local shotNow = false
			if not shotUsed and (o.anyGold == true or Motion.goldWindow(t, attrs)) then
				shotUsed = true
				shotNow = true
			end
			local msg = Balls.simulate({
				deck = deck,
				x = Motion.railX(x, railDir, t),
				t0 = t,
				seed = rng:NextInteger(1, 1073741823),
				goldEligible = shotNow,
				ring = attrs,
				cup = attrs,
				upgrades = up,
				stack = balls,
				jackpotChance = o.jackpotChance,
			}, 0, up)
			count += 1
			dropGold = dropGold or msg.gold
			dropJackpot = dropJackpot or msg.jackpot
			dropNear = dropNear or msg.nearMiss
			res.kicked += if msg.kicked then 1 else 0
			res.avgBin += Config.Bins.Mult[msg.bin]
			res.binHist[msg.bin] += 1
			res.avgHits += msg.hits
			res.avgFall += msg.landT
			res.nudges += msg.nudges
			res.settles += if msg.settled then 1 else 0
			res.outs += if msg.out then 1 else 0
			res.avgPay += msg.pay
			res.avgEvents += #msg.events
			res.maxEvents = math.max(res.maxEvents, #msg.events)
		end
		res.gold += if dropGold then 1 else 0
		res.jackpots += if dropJackpot then 1 else 0
		res.nearMiss += if dropNear and not dropJackpot then 1 else 0
	end
	res.msPerBall = (os.clock() - t0c) * 1000 / math.max(1, count)
	local c = math.max(1, count)
	res.avgBin /= c
	res.avgHits /= c
	res.avgFall /= c
	res.avgPay /= c
	res.avgEvents /= c
	return res
end

-- Test hooks ------------------------------------------------------------------------------------------------------
local Test = {}
Game.Test = Test
Test.Ctx = Ctx
Test.Wire = Wire

local testStarted = false

function Test.start()
	if not testStarted then
		testStarted = true
		started = true
		Ctx.manual = true
		Players.ensureGroup()
		Kit.Test.start(KitConfig.build(hooks))
		bindRemotes()
	end
	Test.reset()
end

function Test.reset()
	Kit.Test.reset()
	table.clear(Ctx.players)
	table.clear(Ctx.order)
	table.clear(Ctx.errors)
	Players.reset()
	Balls.reset()
	Balls.seed(7)
	Machine.seed(11)
	Trips.reset()
	Machine.start(Ctx.now())
end

function Test.step(dt: number?)
	local d = dt or 0.1
	Kit.Test.step(d)
	Game.Step(d)
end

function Test.run(seconds: number, dt: number?)
	local d = dt or 0.1
	local t = 0
	while t < seconds - 1e-9 do
		Test.step(d)
		t += d
	end
end

function Test.addFake(name: string?, id: number?): any
	return Kit.Test.addFake(name, id)
end

function Test.P(h: any): any
	return Ctx.players[h]
end

function Test.pickUp(h: any): number
	local p = Ctx.players[h]
	if not p then
		return 0
	end
	return Trips.pickUp(p, 3)
end

function Test.sample(h: any, y: number)
	local p = Ctx.players[h]
	if p then
		Trips.sample(p, y)
	end
end

function Test.climb(h: any, studs: number)
	local p = Ctx.players[h]
	if not p or p.carry <= 0 then
		return
	end
	local y = p.tripMaxY
	local target = y + studs
	local guard = 0
	while y < target - 1e-9 and guard < 10000 do
		guard += 1
		local _, speed = Players.levels(p)
		local cap = Config.Training.SampleEvery * Formula.walkSpeed(speed) + Config.Training.SampleCapBase
		y = math.min(target, y + cap)
		Trips.sample(p, y)
	end
end

function Test.enterDeck(h: any, deck: number, x: number?): (boolean, string?)
	local p = Ctx.players[h]
	if not p then
		return false, "loading"
	end
	return Trips.enterDeck(p, deck, x)
end

function Test.outbox(h: any, name: string?): { any }
	local out = {}
	for _, m in h.outbox do
		if m.name == "GameEvent" then
			local evName, payload = m.payload[1], m.payload[2]
			if name == nil then
				table.insert(out, { name = evName, payload = payload })
			elseif evName == name then
				table.insert(out, payload)
			end
		end
	end
	return out
end

function Test.balls(h: any): { any }
	local out = {}
	for _, m in h.outbox do
		if m.name == "Balls" then
			for _, b in Wire.decode(m.payload[1]) do
				table.insert(out, b)
			end
		end
	end
	return out
end

function Test.ballBytes(h: any): number
	local n = 0
	for _, m in h.outbox do
		if m.name == "Balls" then
			n += buffer.len(m.payload[1])
		end
	end
	return n
end

function Test.pour(h: any, seconds: number): { any }
	local before: { [number]: boolean } = {}
	for _, b in Test.balls(h) do
		before[b.ballId] = true
	end
	Kit.Test.remote(h, "Pour", true)
	Test.run(seconds)
	Kit.Test.remote(h, "Pour", false)
	local out = {}
	for _, b in Test.balls(h) do
		if b.owner == h.id and not before[b.ballId] then
			table.insert(out, b)
		end
	end
	return out
end

function Test.runTrip(h: any, deck: number, o: { [string]: any }?): any
	local p = Ctx.players[h]
	if not p then
		return nil
	end
	local opts = o or {}
	Kit.Test.clearOutbox(h)
	if Test.pickUp(h) <= 0 then
		return nil
	end
	Test.climb(h, Config.Decks[deck].Y + 1)
	local ok, reason = Test.enterDeck(h, deck, opts.x or Config.Rail.XMin)
	if not ok then
		Trips.returnStack(p, "test")
		return { error = reason }
	end
	if opts.wait then
		local t = 0
		while t < 180 do
			local now = Ctx.now()
			local lx = Machine.laneX(now)
			if lx and Motion.linedUp(now, Machine.attrs, deck) and math.abs(Trips.railX(p, now) - lx) <= Config.Tutorial.GateLane then
				break
			end
			Test.step(0.05)
			t += 0.05
		end
	end
	Kit.Test.remote(h, "Pour", true)
	local slam = nil
	local t = 0
	while t < 240 do
		Test.step(0.1)
		t += 0.1
		local s = Test.outbox(h, "Slam")
		if #s > 0 then
			slam = s[#s]
			break
		end
	end
	Kit.Test.remote(h, "Pour", false)
	local t2 = 0
	while (p.slideDeck > 0 or p.deck > 0) and t2 < 20 do
		Test.step(0.1)
		t2 += 0.1
	end
	if not slam then
		return { error = "noSlam" }
	end
	local strength, speed = Players.levels(p)
	return {
		balls = slam.balls,
		total = slam.total,
		hits = slam.hits,
		gold = slam.gold,
		jackpot = slam.jackpot,
		bonus = slam.bonus,
		slamAt = slam.at,
		xp = { strength = strength, speed = speed },
		tickets = Kit.Currency.balance(h),
		waited = t,
	}
end

function Test.train(_h: any, _station: string, _held: number): boolean
	return false -- training stations are M2
end

function Test.upgrade(h: any, id: any): { [string]: any }
	local ok, res = Kit.Test.remote(h, "Upgrade", id)
	if not ok then
		return { ok = false, reason = res, level = 0, balance = Kit.Currency.balance(h) }
	end
	return res
end

function Test.grant(h: any, n: number)
	Kit.Currency.credit(h, n, "test")
end

function Test.setLevel(h: any, stat: string, level: number)
	local p = Ctx.players[h]
	if p then
		Training.setLevel(p, stat, level)
	end
end

function Test.setTutorial(h: any, step: number)
	local d = Ctx.data(h)
	if d then
		d.tutorial = step
	end
end

function Test.setRing(lane: number)
	Machine.setRing(lane, Ctx.now())
end

function Test.setCup(x: number, dir: number)
	Machine.setCup(x, dir, Ctx.now())
end

function Test.leave(h: any)
	Kit.Test.removeFake(h)
end

function Test.liveBalls(): number
	return Balls.liveCount()
end

return Game
