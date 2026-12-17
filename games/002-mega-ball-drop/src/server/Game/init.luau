--!strict
--[[
	Game rev 4: the Mega Ball Drop server (owner: gameplay-engineer; contract §10). Built on Lib.Kit.Server.
	4B-1 steps 3-5: trips from both stairs, weighted balls, the slam, teleport home, floor unlocks, save migration,
	the drop-open jackpot roll + the cup dash (Balls), Ring Slow re-scoring, tutorial rev 4 (Tutorial + Balls).
	Game.warp(lead?, duration?, factor?): (ok, reason?)   Ring Slow: Machine.warp, then Balls.rescoreLive

	Game.Start()                 Kit.Start(KitConfig) + every system; Heartbeat -> Game.Step (idempotent)
	Game.Step(dt)                one tick of every system (machine, trips/rail, pour/sims/slams, best, state pushes)
	Game.state(h): GameState     (GameSync remote and the GameEvent "State" push; contract §4.2)
	Game.SimulateDrop(p): BallMsg            pure (Sim.drop + Formula), no players. p = { floor, x, t0?, seed?, ... }
	Game.SimulateDrops(n, o): stats          Sim/Batch.drops (o = { floor, x?, seed?, reach?, golden? })
	Game.SimulateTrips(n, o): stats          Sim/Batch.trips (o = { floor, policy, balls?, ... })
	Game.Test                    headless hooks on the Kit's fake Clock; Test.step drives every queue; no task.wait

	Test.start() Test.reset() Test.step(dt?) Test.run(seconds, dt?) Test.addFake(name?, id?) Test.P(h)
	Test.pickUp(h) Test.sample(h, y) Test.climb(h, studs) Test.enterDeck(h, floor, side?) Test.pour(h, seconds)
	Test.runTrip(h, floor, { side?, maxSeconds?, policy? ("line": ride until the drop line is over a ring),
		ride? (ride the slide down; default: SKIP it) }?) -> TripResult
		TripResult = { balls, reps, total, hits, rings, gold, jackpot, lines, slamAt, homeAt, home (CFrame?),
		               xp = { strength, speed }, tickets, error? }
	Test.upgrade(h, id, count?) Test.grant(h, n) Test.setLevel(h, stat, level) Test.setTutorial(h, n)
	Test.leave(h) Test.liveBalls() Test.outbox(h, name?) Test.fx(h, name?) Test.balls(h) Test.ballBytes(h)
	Test.setCup(x, dir) (base drift; clears a dash)  Test.busyCup(seconds) (a dummy dash holds the cup)
	Test.warp(lead, duration, factor): (ok, reason?, rescored)   Test.golden(on)   Test.shiftMachine(dt) (ring phases)
	TripResult also has `waited` (tutorial gate s) and `pending` (held jackpots)
	Test.train(h, id, seconds) -> { xp, stopped } Test.useAbility(h, id) (buys + equips)
	Test.skip(h) (SkipSlide) Test.setHype(n) Test.session(o) (Game/Session)
	Test.data(h) (the saved game blob)   Test.Ctx   Test.Wire   Test.Machine
	rev 7 (contract-monetization §7): Test.receipt(h, key, purchaseId) Test.failSaves(n) Test.failReceiptStore(n)
	Test.lockReceipt(id, on) Test.quote(h, key) Test.setPass(h, key, on) Test.tool(h, key, on) Test.carpet(h, floor, where?)
	Test.forceEvent(kind?, seconds?) Test.invite(inviterH?, inviteeH, { inviter?, launch?, friend?, secs?, drops? (default MinDrops) })
	Test.inviteStore() Test.boost(h) Test.Robux Test.Invites Test.Tools
	rev 8 step 1: Test.buyFloor(h, k) (the BuyFloor remote) Test.setFloors(h, k) Test.migrate(blob) (Players.migrate)
	rev 8 steps 3-4: Test.claim(h, track) (ClaimMilestone); Balls.recordLag / Balls.budgeted / Balls.lag (load test)
	patch 4: GameState.guide ("pile" | "train" | "pile2" | "upgrades" | "supersize" | "done", Game/Guide) and
	GameState.supersizeReady (bool); remote GuideSeen (event, str: "upgrades"). Test.guide(h) -> (guide, ready)
	Test.guideSeen(h, what) (the GuideSeen remote)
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
local Floors = require(script.Floors)
local Milestones = require(script.Milestones)
local Stations = require(script.Stations)
local Events = require(script.Events)
local Abilities = require(script.Abilities)
local Goals = require(script.Goals)
local Supersize = require(script.Supersize)
local Boards = require(script.Boards)
local Robux = require(script.Robux)
local Tools = require(script.Tools)
local Offers = require(script.Offers)
local Invites = require(script.Invites)
local Guide = require(script.Guide)

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Formula = require(Shared.Formula)
local Wire = require(Shared.Wire)
local Batch = require(Shared.Sim.Batch)
local Motion = require(Shared.Motion)

local Kit = Ctx.Kit

local Game = {}

local started = false

local function stateOf(h: any): { [string]: any }
	local d = Ctx.data(h)
	if not d then
		return {}
	end
	local strength, speed = d.strength, d.speed
	local binMult = {}
	for i = 1, #Config.Bins.Mult do
		binMult[i] = Formula.binMult(i, d.upgrades.binPower)
	end
	local S = d.supersize or 0
	return {
		upgrades = table.clone(d.upgrades),
		costs = Upgrades.costs(h),
		maxBuy = Upgrades.maxBuy(h),
		strength = { level = strength.level, xp = strength.xp, need = Formula.xpNeed(strength.level) },
		speed = { level = speed.level, xp = speed.xp, need = Formula.xpNeed(speed.level) },
		balls = Formula.balls(strength.level),
		walkSpeed = Formula.walkSpeed(speed.level),
		ringReach = Formula.ringReach(d.upgrades.ringReach or 1),
		binMult = binMult,
		topFloor = Floors.owned(h), -- = floorsOwned (kept for older client code)
		floorsOwned = Floors.owned(h),
		nextFloorCost = Formula.floorCost(Floors.owned(h) + 1),
		goals = { milestones = Milestones.rows(h), claimable = Milestones.claimable(h), daily = Milestones.daily(h),
			avg = Milestones.avg(h) },
		visited = d.visited,
		tutorial = d.tutorial,
		supersize = S,
		supersizeCost = if Formula.supersizeMaxed(S) then 0 else Formula.supersizeCost(S),
		supersizeMax = Formula.supersizeMaxed(S), -- the client shows MAX
		bonus = { tickets = Formula.bonus(S), xp = Formula.bonus(S) },
		charges = {
			lucky = if Ctx.players[h] then Ctx.players[h].lucky or 0 else 0,
			burst = Ctx.players[h] ~= nil and Ctx.players[h].burst == true,
			split = Ctx.players[h] ~= nil and Ctx.players[h].split == true,
		},
		pendingJackpot = if Ctx.players[h] then Ctx.players[h].pendingJackpot or 0 else 0,
		stats = table.clone(d.stats),
		best = Kit.Score.best(h),
		goal = Goals.goal(h),
		afk = if Ctx.players[h] then Ctx.players[h].afkSeconds or 0 else 0,
		passes = if Ctx.players[h] then table.clone(Ctx.players[h].passes or {}) else {},
		offers = if Ctx.players[h] then Offers.view(Ctx.players[h]) else nil, -- rev 10 §18.2-18.3
		-- the first-ever Pile pickup (saved); saves from before it count as true once they have a drop
		firstPickup = d.firstPickup == true or (type(d.stats) == "table" and (tonumber(d.stats.drops) or 0) > 0),
		tools = if Ctx.players[h]
			then {
				SpeedCoil = Robux.toolOn(Ctx.players[h], "SpeedCoil"),
				JumpCoil = Robux.toolOn(Ctx.players[h], "JumpCoil"),
			}
			else {},
		boost = if Ctx.players[h] then Robux.boost(Ctx.players[h]) else 1,
		invites = { count = tonumber(d.invites) or 0, bonus = if Ctx.players[h] then Invites.percent(Ctx.players[h]) else 0 },
		carpetReadyAt = if Ctx.players[h] then (Ctx.players[h].carpetLast or -math.huge) + Config.Tools.CarpetCooldown else 0,
		-- patch 4 (Game/Guide): the saved tutorial chain the ground / UI arrows follow, and "can pay Supersize now"
		guide = Guide.of(h), -- "pile" | "train" | "pile2" | "upgrades" | "supersize" | "done"
		supersizeReady = Guide.ready(h),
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
	Floors = Floors,
	Milestones = Milestones,
	Stations = Stations,
	Events = Events,
	Abilities = Abilities,
	Goals = Goals,
	Supersize = Supersize,
	Boards = Boards,
	Robux = Robux,
	Tools = Tools,
	Offers = Offers,
	Invites = Invites,
	Guide = Guide,
	state = stateOf,
	warp = function(): (boolean, string?)
		return Game.warp()
	end,
}

local hooks = {
	onJoin = Players.onJoin,
	onLeave = Players.onLeave,
	onCharacter = Players.onCharacter,
	onAbility = Abilities.use,
	onRoundStart = Events.onRoundStart,
	onRoundEnd = Events.onRoundEnd,
	onEquip = function(h: any, item: any?, kind: string)
		Players.equipLook(h, item, kind)
	end,
}

local function bindRemotes()
	Kit.Net.on("Pour", function(h: any, on: boolean): any
		local p = Ctx.players[h]
		if not p then
			return "loading"
		end
		return Trips.pour(p, on)
	end)
	Kit.Net.on("Upgrade", function(h: any, id: string, count: number?): any
		local p = Ctx.players[h]
		if not p then
			return { ok = false, reason = "loading", level = 0, bought = 0, balance = 0 }
		end
		return Upgrades.buy(p, id, count)
	end)
	Kit.Net.on("ClaimMilestone", function(h: any, track: string): any
		local p = Ctx.players[h]
		if not p then
			return { ok = false, reason = "loading", reward = 0 }
		end
		return Milestones.claim(p, track)
	end)
	Kit.Net.on("BuyFloor", function(h: any, k: number): any
		local p = Ctx.players[h]
		if not p then
			return { ok = false, reason = "loading", floor = 0, balance = 0 }
		end
		return Floors.buy(p, k)
	end)
	Kit.Net.on("Train", function(h: any, id: number)
		local p = Ctx.players[h]
		if p then
			local ok, why = Stations.start(p, id)
			if not ok and why == "occupied" then
				Ctx.toast(h, "Training.StationBusy")
			end
		end
	end)
	Kit.Net.on("Supersize", function(h: any, confirm: boolean): any
		local p = Ctx.players[h]
		if not p then
			return { ok = false, reason = "loading" }
		end
		return Supersize.request(p, confirm)
	end)
	Kit.Net.on("SkipSlide", function(h: any)
		local p = Ctx.players[h]
		if p then
			Trips.skip(p)
		end
	end)
	Kit.Net.on("StoreQuote", function(h: any, key: string): any
		local p = Ctx.players[h]
		if not p or not p.ready then
			return nil
		end
		return Robux.quote(p, key)
	end)
	Kit.Net.on("Tool", function(h: any, key: string, on: boolean)
		local p = Ctx.players[h]
		if p and p.ready then
			Robux.setTool(p, key, on)
		end
	end)
	Kit.Net.on("CantAfford", function(h: any, item: string): any
		local p = Ctx.players[h]
		if not p then
			return { ok = false, reason = "loading" }
		end
		return Offers.cantAfford(p, item)
	end)
	Kit.Net.on("GuideSeen", function(h: any, what: string)
		local p = Ctx.players[h]
		if p then
			Guide.seen(p, what)
		end
	end)
	Kit.Net.on("Carpet", function(h: any, floor: number): any
		local p = Ctx.players[h]
		if not p then
			return { ok = false, reason = "busy" }
		end
		return Tools.carpet(p, floor)
	end)
	Kit.Net.on("TasteTop", function(h: any): any
		local p = Ctx.players[h]
		if not p then
			return { ok = false, reason = "busy" }
		end
		return Tools.taste(p)
	end)
	Kit.Net.on("GameSync", function(h: any): any
		if not Ctx.players[h] then
			return nil
		end
		return stateOf(h)
	end)
	Kit.Hooks.on("Dirty", function(h: any)
		Stats.refresh(h)
		Milestones.onDirty(h)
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
	run("Stations", Stations.step, dt)
	run("Events", Events.step, dt)
	run("Boards", Boards.step, dt)
	run("Tools", Tools.step, dt)
	run("Robux", Robux.step, dt)
	run("Offers", Offers.step, dt)
	run("Invites", Invites.step, dt)
	run("Trips", Trips.step, dt)
	run("Balls", Balls.step, dt)
	run("Stats", Stats.step, dt)
	run("Guide", Guide.step, dt)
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
	Events.reset()
	Stations.bindPrompts()
	Supersize.bindPad()
	Robux.start()
	Invites.start()
	RunService.Heartbeat:Connect(Game.Step)
end

function Game.warp(lead: number?, duration: number?, factor: number?): (boolean, string?)
	local ok, reason = Machine.warp(Ctx.now(), lead, duration, factor)
	if ok then
		Balls.rescoreLive()
	end
	return ok, reason
end

-- Pure simulation -------------------------------------------------------------------------------------------------
function Game.SimulateDrop(p: any): any
	return Balls.simulate(p, 0, p.upgrades)
end

function Game.SimulateDrops(n: number, o: { [string]: any }): { [string]: any }
	return Batch.drops(n, o)
end

function Game.SimulateTrips(n: number, o: { [string]: any }): { [string]: any }
	return Batch.trips(n, o)
end

-- Test hooks ------------------------------------------------------------------------------------------------------
local Test = {}
Game.Test = Test
Test.Ctx = Ctx
Test.Wire = Wire
Test.Machine = Machine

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
	Stations.reset()
	Boards.reset()
	Machine.start(Ctx.now())
	Events.reset()
	Robux.resetTest()
	Offers.resetTest()
	Invites.resetTest()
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

function Test.data(h: any): any
	return Ctx.data(h)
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
	while y < target - 1e-9 and guard < 100000 do
		guard += 1
		local _, speed = Players.levels(p)
		local cap = Config.Training.SampleEvery * Formula.walkSpeed(speed) + Config.Training.SampleCapBase
		y = math.min(target, y + cap)
		Trips.sample(p, y)
	end
end

function Test.enterDeck(h: any, floor: number, side: number?): (boolean, string?)
	local p = Ctx.players[h]
	if not p then
		return false, "loading"
	end
	local x = if (side or -1) < 0 then Config.Rail.XMin else Config.Rail.XMax
	return Trips.enterDeck(p, floor, x)
end

local function gameEvents(h: any, remote: string, name: string?): { any }
	local out = {}
	for _, m in h.outbox do
		if m.name == remote then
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

function Test.outbox(h: any, name: string?): { any }
	return gameEvents(h, "GameEvent", name)
end

function Test.fx(h: any, name: string?): { any }
	return gameEvents(h, "Fx", name)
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

function Test.runTrip(h: any, floor: number, o: { [string]: any }?): any
	local p = Ctx.players[h]
	if not p then
		return { error = "loading" }
	end
	local opts = o or {}
	Kit.Test.clearOutbox(h)
	if Test.pickUp(h) <= 0 then
		return { error = "pickUp" }
	end
	Test.climb(h, Config.Floors[floor].Y + 1)
	local ok, reason = Test.enterDeck(h, floor, opts.side)
	if not ok then
		Trips.returnStack(p, "test")
		return { error = reason }
	end
	if opts.policy == "line" then
		-- ride the rail (at most one leg) until the drop line is over a ring
		local R = Config.Rail
		local reach = Formula.ringReach((Ctx.data(h) or { upgrades = {} }).upgrades.ringReach or 1)
		local ride = 0
		while ride < (R.XMax - R.XMin) / R.Speed do
			local now = Ctx.now()
			if #Motion.lineRings(floor, Trips.railX(p, now), now, Machine.attrs, reach) > 0 then
				break
			end
			Test.step(0.1)
			ride += 0.1
		end
	end
	Kit.Test.remote(h, "Pour", true)
	local slam = nil
	local t = 0
	local maxT = opts.maxSeconds or 60
	while t < maxT do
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
	while (p.deck > 0 or (p.slideDeck or 0) > 0) and t2 < 120 do
		if (p.slideDeck or 0) > 0 and not opts.ride then
			Trips.skip(p)
		end
		Test.step(0.1)
		t2 += 0.1
	end
	if not slam then
		return { error = "noSlam" }
	end
	local strength, speed = Players.levels(p)
	local homes = Test.outbox(h, "Home")
	return {
		balls = slam.balls,
		reps = slam.reps,
		total = slam.total,
		hits = slam.hits,
		rings = slam.rings,
		gold = slam.gold,
		jackpot = slam.jackpot,
		lines = slam.lines,
		slamAt = slam.at,
		homeAt = if #homes > 0 then homes[#homes].at else nil,
		home = p.lastPivot,
		xp = { strength = strength, speed = speed },
		tickets = Kit.Currency.balance(h),
		waited = p.gateWaited,
		pending = p.pendingJackpot,
	}
end

local DASH_KEYS = { "CupDashT0", "CupDashT1", "CupDashX", "CupDashHold", "CupDashBack" }

function Test.setCup(x: number, dir: number)
	-- the base path passes x (heading dir) right now
	local now = Ctx.now()
	local tau = Motion.tau(Machine.attrs, now)
	local C = Config.Cup
	local u = math.clamp(x, C.XMin, C.XMax) - C.XMin
	local len = C.XMax - C.XMin
	local phase = if dir < 0 then 2 * len - u else u
	local p0 = (phase - C.Speed * tau) % (2 * len)
	Machine.set("CupX0", if p0 <= len then C.XMin + p0 else C.XMin + 2 * len - p0)
	Machine.set("CupDir", if p0 <= len then 1 else -1)
	for _, k in DASH_KEYS do
		Machine.set(k, nil)
	end
end

function Test.busyCup(seconds: number)
	local now = Ctx.now()
	local x = Machine.cupX(now)
	Machine.commitDash({ CupDashT0 = now, CupDashT1 = now + 0.01, CupDashX = x, CupDashHold = now + seconds, CupDashBack = now + seconds + 0.01 })
end

function Test.warp(lead: number?, duration: number?, factor: number?): (boolean, string?, number)
	local ok, reason = Machine.warp(Ctx.now(), lead, duration, factor)
	local n = 0
	if ok then
		n = Balls.rescoreLive()
	end
	return ok, reason, n
end

function Test.golden(on: boolean)
	Events.override(on)
end

function Test.shiftMachine(dt: number)
	Machine.set("MachineT0", (Machine.attrs.MachineT0 or 0) - dt)
end

-- 4B-2 hooks ------------------------------------------------------------------------------------------------------
function Test.train(h: any, stationId: number, seconds: number): { [string]: any }
	local p = Ctx.players[h]
	local d = Ctx.data(h)
	if not p or not d then
		return { xp = 0, stopped = true }
	end
	local ok, why = Kit.Test.remote(h, "Train", stationId)
	if not ok or p.station ~= stationId then
		return { xp = 0, stopped = true, reason = why }
	end
	local function total(): number
		local sum = 0
		for _, k in { "strength", "speed" } do
			local s = d[k]
			for l = 1, s.level - 1 do
				sum += Formula.xpNeed(l)
			end
			sum += s.xp
		end
		return sum
	end
	local before = total()
	Test.run(seconds)
	return { xp = total() - before, stopped = p.station ~= stationId }
end

-- buys (granting the price), equips and uses an ability through the exact KitAction path
function Test.useAbility(h: any, id: string): (boolean, string?)
	local item = Kit.Shop.item(id)
	if not item then
		return false, "unknown"
	end
	if not Kit.Shop.owns(h, id) then
		Ctx.credit(h, item.price, "test")
		local r = Kit.Test.action(h, "Buy", id)
		if not r.ok then
			return false, r.reason
		end
	end
	if Kit.Shop.equipped(h, "ability") ~= id then
		local r = Kit.Test.action(h, "Equip", id)
		if not r.ok then
			return false, r.reason
		end
	end
	local r = Kit.Test.action(h, "UseAbility")
	return r.ok, r.reason
end

function Test.skip(h: any): boolean
	local p = Ctx.players[h]
	return p ~= nil and Trips.skip(p)
end

function Test.session(o: { [string]: any }): { [string]: any }
	return (require(script.Session) :: any).run(Test, o)
end

function Test.supersize(h: any, confirm: boolean): { [string]: any }
	local ok, r = Kit.Test.remote(h, "Supersize", confirm)
	if not ok then
		return { ok = false, reason = r }
	end
	return r
end

function Test.setHype(n: number)
	Events.setHype(n)
end

function Test.upgrade(h: any, id: any, count: number?): { [string]: any }
	local ok, res = Kit.Test.remote(h, "Upgrade", id, count)
	if not ok then
		return { ok = false, reason = res, level = 0, bought = 0, balance = Kit.Currency.balance(h) }
	end
	return res
end

function Test.grant(h: any, n: number)
	Ctx.credit(h, n, "test")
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

function Test.leave(h: any)
	Kit.Test.removeFake(h)
end

function Test.liveBalls(): number
	return Balls.liveCount()
end

-- rev 7: Robux, tools, events, invites (contract-monetization §7) ----------------------------------------------------
Test.Robux = Robux
Test.Invites = Invites
Test.Tools = Tools

function Test.receipt(h: any, key: string, purchaseId: string): string
	return Robux.processCore(h, key, purchaseId)
end

function Test.failSaves(n: number)
	Robux.failSaves(n)
end

function Test.failReceiptStore(n: number)
	Robux.failReceiptStore(n)
end

function Test.lockReceipt(id: string, on: boolean)
	Robux.lock(id, on)
end

function Test.quote(h: any, key: string): any
	local ok, r = Kit.Test.remote(h, "StoreQuote", key)
	return if ok then r else nil
end

Test.Offers = Offers

function Test.cantAfford(h: any, item: string): { [string]: any }
	local ok, r = Kit.Test.remote(h, "CantAfford", item)
	return if ok then r else { ok = false, reason = r }
end

function Test.setPass(h: any, key: string, on: boolean)
	local p = Ctx.players[h]
	if p then
		if on then
			Robux.grantPass(p, key)
		else
			Robux.revokePass(p, key)
		end
	end
end

function Test.tool(h: any, key: string, on: boolean): boolean
	local ok = Kit.Test.remote(h, "Tool", key, on)
	return ok
end

function Test.carpet(h: any, floor: number, where: string?): { [string]: any }
	local p = Ctx.players[h]
	if not p then
		return { ok = false, reason = "busy" }
	end
	return Tools.carpet(p, floor, where)
end

function Test.taste(h: any, where: string?): { [string]: any }
	local p = Ctx.players[h]
	if not p then
		return { ok = false, reason = "busy" }
	end
	return Tools.taste(p, where)
end

function Test.forceEvent(kind: string?, seconds: number?)
	Events.force(kind, seconds)
end

-- o = { inviter? (id; default inviterH.id), launch? (use LaunchData instead of ReferredByPlayerId), friend?, secs? }
function Test.invite(inviterH: any?, inviteeH: any, o: { [string]: any }?): boolean
	local opts = o or {}
	local p = Ctx.players[inviteeH]
	if not p then
		return false
	end
	local id = opts.inviter or (inviterH and inviterH.id) or 0
	local jd = if opts.launch
		then { LaunchData = game:GetService("HttpService"):JSONEncode({ inviter = id }) }
		else { ReferredByPlayerId = id }
	local ok = Invites.fromJoinData(p, jd, function(_id: number): boolean
		return opts.friend == true
	end)
	Invites.claim(p)
	-- rev 9: the invitee also needs Invite.MinDrops drops; the helper credits them (o.drops = 0 to test the rule)
	local gd = Ctx.data(inviteeH)
	local add = opts.drops or Config.Invite.MinDrops
	if ok and gd and add > 0 then
		gd.stats = gd.stats or {}
		gd.stats.drops = (tonumber(gd.stats.drops) or 0) + add
	end
	if opts.secs and opts.secs > 0 then
		Test.run(opts.secs, 1)
	end
	return ok
end

function Test.inviteStore(): { [string]: any }
	return Invites.memory
end

function Test.buyFloor(h: any, k: number): { [string]: any }
	local ok, r = Kit.Test.remote(h, "BuyFloor", k)
	if not ok then
		return { ok = false, reason = r }
	end
	return r
end

function Test.setFloors(h: any, k: number)
	local p = Ctx.players[h]
	if p then
		Floors.set(p, k)
	end
end

function Test.claim(h: any, track: string): { [string]: any }
	local ok, r = Kit.Test.remote(h, "ClaimMilestone", track)
	if not ok then
		return { ok = false, reason = r, reward = 0 }
	end
	return r
end

function Test.migrate(d: { [string]: any }): boolean
	return Players.migrate(d)
end

function Test.guide(h: any): (string, boolean)
	return Guide.of(h), Guide.ready(h)
end

function Test.guideSeen(h: any, what: any): boolean
	local ok = Kit.Test.remote(h, "GuideSeen", what)
	return ok
end

function Test.boost(h: any): number
	local p = Ctx.players[h]
	return if p then Robux.boost(p) else 1
end

return Game
