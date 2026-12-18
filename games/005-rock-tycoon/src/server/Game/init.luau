--!strict
--[[
	Game: Rock Tycoon server wiring (owner: gameplay-engineer; contract §3, §5, §9).
	Game.Start()                 Kit.Start(KitConfig) + every system; Heartbeat -> Game.Step (idempotent)
	Game.Step(dt)                every system, each under pcall; the coalesced State push (<= State.MaxPerSec)
	Game.state(h): GameState     contract §4.2
	Game.SimulateDrops(n, o)     Batch.drops (pure)     Game.BestLane(board): (x, means)
	Game.Test                    headless hooks (contract §9): see the Test section below
]]

local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ctx = require(script.Ctx)
local KitConfig = require(script.KitConfig)
local Players = require(script.Players)
local Pads = require(script.Pads)
local Mining = require(script.Mining)
local Factory = require(script.Factory)
local Belt = require(script.Belt)
local Carry = require(script.Carry)
local Balls = require(script.Balls)
local Board = require(script.Board)
local SafetyNet = require(script.SafetyNet)
local Guide = require(script.Guide)
local Goals = require(script.Goals)
local Stats = require(script.Stats)
local Beacon = require(script.Beacon)
local Rebirth = require(script.Rebirth)
local AutoDrop = require(script.AutoDrop)
local Abilities = require(script.Abilities)

local Batch = require(ReplicatedStorage.Shared.Sim.Batch) :: any

local Kit = Ctx.Kit
local Config = Ctx.Config
local Formula = Ctx.Formula
local Anchors = Ctx.Anchors

local Game = {}

Ctx.sys = {
	Players = Players,
	Pads = Pads,
	Mining = Mining,
	Factory = Factory,
	Belt = Belt,
	Carry = Carry,
	Balls = Balls,
	Board = Board,
	SafetyNet = SafetyNet,
	Guide = Guide,
	Goals = Goals,
	Stats = Stats,
	Beacon = Beacon,
	Rebirth = Rebirth,
	AutoDrop = AutoDrop,
	Abilities = Abilities,
}

local started = false

local function copyRuns(runs: { any }): { any }
	local out = {}
	for _, r in runs do
		table.insert(out, { k = r.k, v = r.v, n = r.n })
	end
	return out
end

function Game.state(h: any): any
	local P = Ctx.players[h]
	local g = Ctx.data(h)
	if not (P and g) then
		return {}
	end
	local pads = {}
	for id in g.pads do
		table.insert(pads, id)
	end
	table.sort(pads)
	local areasLeft = {}
	for area in Anchors.Veins do
		areasLeft[area] = Mining.areaLeft(area)
	end
	local store = Kit.Store.get(h)
	local d = table.clone(P.d)
	d.typeSet = nil
	return {
		pads = pads,
		visible = Pads.visible(P),
		derived = d,
		pack = table.clone(g.pack),
		tank = table.clone(g.tank),
		platform = copyRuns(g.platform),
		carry = { n = Formula.runsCount(P.carry), value = Formula.runsValue(P.carry) },
		veins = table.clone(g.veins),
		areasLeft = areasLeft,
		lifetime = g.lifetime,
		best = store and store.best or 0,
		avg = Stats.avg(h),
		guide = Guide.of(P),
		guidePad = Guide.pad(P),
		guideMine = Guide.mine(P),
		goal = Goals.next(P),
		stats = table.clone(g.stats),
		tutorial = table.clone(g.tutorial),
		rebirth = {
			level = store and store.prestige or 0,
			cost = Kit.Prestige.cost(Kit.Prestige.level(h)) or 0,
			mult = Kit.Prestige.mult(h),
			boost = Kit.boost(h),
			altar = g.pads.area5 == true,
		},
		autoDrop = g.autoDrop == true,
		richLeft = g.richLeft or 0,
		total = g.total or 0,
	}
end

local hooks = {
	onJoin = Players.onJoin,
	onLeave = function(h: any)
		Players.onLeave(h)
		Beacon.onLeave(h)
	end,
	onCharacter = Players.onCharacter,
}

local AREA_PADS = { "area1", "area2", "area3", "area4", "area5" }

-- the game side of the kit config (KitConfig.build)
local fns = {
	avg = Stats.avg,
	cheapest = function(h: any): number?
		local P = Ctx.players[h]
		if not P then
			return nil
		end
		local best: number? = nil
		for _, id in Pads.visible(P) do
			local def = Config.PadById[id]
			if def and (best == nil or def.price < best) then
				best = def.price
			end
		end
		return best or Kit.Prestige.cost(Kit.Prestige.level(h))
	end,
	rebirthReset = Rebirth.reset,
	rebirthBusy = Rebirth.busy,
	ability = Abilities.use,
	onEquip = function(h: any, item: any, kind: string)
		if kind == "trail" then
			Kit.Handles.setAttr(h, "BallTrail", if item then item.id else "")
		elseif kind == "skin" then
			Kit.Handles.setAttr(h, "PickSkin", if item then item.id else "")
		end
	end,
	richRocks = function(h: any): boolean
		local g = Ctx.data(h)
		if not g then
			return false
		end
		g.richLeft = (g.richLeft or 0) + Config.Robux.products.RichRocks.secs
		local P = Ctx.players[h]
		if P then
			Players.publish(P)
			Ctx.dirty(P)
		end
		return true
	end,
	passGranted = function(h: any, key: string)
		local P = Ctx.players[h]
		if not P then
			return
		end
		Players.rederive(P)
		if key == "AutoCarry" then
			AutoDrop.set(P, true)
		end
	end,
	padPrice = function(id: string): number?
		local def = Config.PadById[id]
		return def and def.price
	end,
	busy = function(h: any): boolean
		local P = Ctx.players[h]
		return P ~= nil and (P.drop ~= nil or P.pouring == true)
	end,
	total = function(h: any): number
		local g = Ctx.data(h)
		return g and g.total or 0
	end,
	best = function(h: any): number
		local store = Kit.Store.get(h)
		return store and store.best or 0
	end,
	areas = function(h: any): number
		local g = Ctx.data(h)
		local n = 1
		for _, id in AREA_PADS do
			if g and g.pads[id] then
				n += 1
			end
		end
		return n
	end,
	rebirths = function(h: any): number
		return Kit.Prestige.level(h)
	end,
}

local function ownerOf(h: any): any
	local P = Ctx.players[h]
	if P and P.ready then
		return P
	end
	return nil
end

local function bindRemotes()
	local Net = Kit.Net
	Net.on("Pour", function(h: any, on: boolean)
		local P = ownerOf(h)
		if P then
			Balls.pour(P, on)
		end
	end)
	Net.on("Mine", function(h: any, id: string)
		local P = ownerOf(h)
		if P then
			Mining.start(P, id)
		end
	end)
	Net.on("BuyPad", function(h: any, id: string): any
		local P = ownerOf(h)
		if not P then
			return { ok = false, reason = "loading" }
		end
		local ok, reason = Pads.buy(P, id, "click")
		return { ok = ok, reason = reason, balance = Kit.Currency.balance(h) }
	end)
	Net.on("SetAuto", function(h: any, on: boolean)
		local P = ownerOf(h)
		if P then
			AutoDrop.set(P, on)
		end
	end)
	Net.on("ClientError", function(h: any, line: string)
		Beacon.report(h, line)
	end)
	Kit.Hooks.on("Prestige", Rebirth.after)
	Net.on("GameSync", function(h: any): any
		return Game.state(h)
	end)
	Net.on("GuideSeen", function(h: any, what: string)
		local P = ownerOf(h)
		if P then
			Guide.seen(P, what)
		end
	end)
	Kit.Hooks.on("Dirty", function(h: any)
		local P = Ctx.players[h]
		if P then
			Ctx.dirty(P)
		end
	end)
end

local function pushState(now: number)
	local P = Ctx.owner
	if P and P.ready and P.stateDirty and now >= P.pushAt then
		P.stateDirty = false
		P.pushAt = now + 1 / Config.State.MaxPerSec
		Ctx.event(P.h, "State", Game.state(P.h))
	end
end

local function run(name: string, fn: (number) -> (), dt: number)
	local ok, err = pcall(fn, dt)
	if not ok then
		Ctx.err(name .. ": " .. tostring(err))
	end
end

function Game.Step(dt: number)
	run("Players", Players.step, dt)
	run("Pads", Pads.step, dt)
	run("Mining", Mining.step, dt)
	run("Factory", Factory.step, dt)
	run("Belt", Belt.step, dt)
	run("Carry", Carry.step, dt)
	run("Balls", Balls.step, dt)
	run("Board", Board.step, dt)
	run("SafetyNet", SafetyNet.step, dt)
	run("Guide", Guide.step, dt)
	run("Stats", Stats.step, dt)
	run("AutoDrop", AutoDrop.step, dt)
	run("Abilities", Abilities.step, dt)
	run("Beacon", Beacon.step, dt)
	run("State", function()
		pushState(Ctx.now())
	end, dt)
end

function Game.Start()
	if started then
		return
	end
	started = true
	Kit.Start(KitConfig.build(hooks, fns))
	bindRemotes()
	Pads.bindPrompts()
	Belt.reset()
	AutoDrop.reset()
	RunService.Heartbeat:Connect(Game.Step)
end

function Game.SimulateDrops(n: number, o: any): any
	return Batch.drops(n, o)
end

function Game.BestLane(board: any): (number, { number })
	local r = Board.measureNow(board)
	return r.bestX, r.means
end

-- Test hooks (contract §9) ------------------------------------------------------------------------------------------
local Test = {}
Game.Test = Test
Test.Ctx = Ctx
Test.sys = Ctx.sys

local testStarted = false

function Test.start()
	if not testStarted then
		testStarted = true
		started = true
		Ctx.manual = true
		Kit.Test.start(KitConfig.build(hooks, fns))
		bindRemotes()
	end
	Test.reset()
end

function Test.reset()
	Kit.Test.reset()
	table.clear(Ctx.players)
	Ctx.owner = nil
	table.clear(Ctx.errors)
	Players.reset()
	Pads.reset()
	table.clear(Ctx.missing)
	Factory.reset()
	Belt.reset()
	Carry.reset()
	Balls.reset()
	Balls.seed(7)
	Board.reset()
	SafetyNet.reset()
	Guide.reset()
	AutoDrop.reset()
	Beacon.reset()
	pcall(Kit.Events.force, nil)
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

function Test.grant(h: any, cash: number)
	Ctx.credit(h, cash, "test")
end

function Test.setPads(h: any, ids: { string })
	local g = Ctx.data(h)
	local P = Ctx.players[h]
	for _, id in ids do
		g.pads[id] = true
	end
	Players.rederive(P)
	Board.apply(P, false)
	Pads.refresh(P)
end

-- where: "platform" | "ledge" | "tank" | "spawn" | "pad:<id>" | "vein:<id>" | Vector3 (or { x = ledge x } via Test.ledge)
function Test.spot(where: any): Vector3
	if typeof(where) == "Vector3" then
		return where
	end
	local up = Vector3.new(0, 3, 0)
	if where == "platform" then
		return Anchors.Platform.center + up
	elseif where == "ledge" then
		return Vector3.new(0, Anchors.Ledge.y + 3, 3)
	elseif where == "tank" then
		return Anchors.TankPad.center + up
	elseif where == "spawn" then
		return Anchors.Spawn.Position + up
	elseif type(where) == "string" and string.sub(where, 1, 4) == "pad:" then
		return Anchors.Pads[string.sub(where, 5)].Position + up
	elseif type(where) == "string" and string.sub(where, 1, 5) == "vein:" then
		local e = Anchors.vein(string.sub(where, 6))
		return e.pos + Vector3.new(0, 3, if e.big then 6 else 4.5)
	end
	error("Test.spot: unknown " .. tostring(where))
end

function Test.moveTo(h: any, where: any)
	local P = Ctx.players[h]
	P.vpos = Test.spot(where)
	Players.markMoved(P)
end

function Test.ledge(h: any, x: number)
	Test.moveTo(h, Vector3.new(x, Anchors.Ledge.y + 3, 3))
end

function Test.buy(h: any, id: string): (boolean, string?)
	local P = Ctx.players[h]
	Test.moveTo(h, "pad:" .. id)
	return Pads.buy(P, id, "click")
end

function Test.stepOn(h: any, id: string): (boolean, string?)
	local g = Ctx.data(h)
	local before = g.pads[id] == true
	Test.moveTo(h, "spawn")
	Test.run(0.2)
	Test.moveTo(h, "pad:" .. id)
	Test.run(0.2)
	local after = g.pads[id] == true
	return after and not before, if after then nil else "notbought"
end

function Test.mine(h: any, veinId: string, seconds: number): number
	local P = Ctx.players[h]
	local g = Ctx.data(h)
	Test.moveTo(h, "vein:" .. veinId)
	local before = g.stats.rocks
	local t = 0
	while t < seconds do
		Mining.start(P, veinId)
		Test.run(0.5, 0.1)
		t += 0.5
		if P.mining == nil then
			break
		end
	end
	Mining.stop(P)
	return g.stats.rocks - before
end

function Test.load(h: any): number
	local P = Ctx.players[h]
	Test.moveTo(h, "tank")
	local n = Factory.load(P)
	Test.run(0.1)
	return n
end

function Test.waitPlatform(h: any, n: number, maxSeconds: number): boolean
	local g = Ctx.data(h)
	local t = 0
	while Formula.runsCount(g.platform) < n and t < maxSeconds do
		Test.run(0.5, 0.25)
		t += 0.5
	end
	return Formula.runsCount(g.platform) >= n
end

function Test.grab(h: any): number
	local P = Ctx.players[h]
	Test.moveTo(h, "platform")
	return Carry.grab(P)
end

-- pours everything carried at x (default 0), steps until the slam; returns the Slam payload (nil if none)
function Test.pour(h: any, x: number?, maxSeconds: number?): any
	local P = Ctx.players[h]
	Test.ledge(h, x or 0)
	Balls.lastSlam = nil
	Balls.pour(P, true)
	local t = 0
	local limit = maxSeconds or 60
	while t < limit do
		Test.step(0.1)
		t += 0.1
		if Balls.lastSlam and P.drop == nil and Formula.runsCount(P.carry) == 0 then
			break
		end
	end
	Balls.pour(P, false)
	return Balls.lastSlam
end

function Test.drop(h: any, x: number?): any
	Test.grab(h)
	return Test.pour(h, x)
end

function Test.setVeins(h: any, map: { [string]: number })
	local g = Ctx.data(h)
	for id, n in map do
		g.veins[id] = n
	end
end

function Test.setPack(h: any, list: { string })
	Ctx.data(h).pack = table.clone(list)
	Players.publish(Ctx.players[h])
end

function Test.setTank(h: any, list: { string })
	Ctx.data(h).tank = table.clone(list)
	Players.publish(Ctx.players[h])
end

function Test.setPlatform(h: any, runs: { any })
	Ctx.data(h).platform = copyRuns(runs)
	Players.publish(Ctx.players[h])
end

function Test.setCarry(h: any, runs: { any })
	local P = Ctx.players[h]
	P.carry = copyRuns(runs)
	Players.publish(P)
end

function Test.leave(h: any)
	Kit.Test.removeFake(h)
end

function Test.rejoin(h: any): any
	local id, name = h.id, h.name
	Kit.Test.removeFake(h)
	return Kit.Test.addFake(name, id)
end

function Test.fallOff(h: any)
	local P = Ctx.players[h]
	P.vpos = Vector3.new(0, 100, 30)
	Test.run(0.2)
end

function Test.die(h: any)
	local P = Ctx.players[h]
	Players.returnCarry(P)
	Mining.stop(P)
end

function Test.saveCount(h: any): number
	local P = Ctx.players[h]
	return P and P.saves or 0
end

function Test.measure(board: any): any
	return Board.measureNow(board)
end

function Test.safetyNet(h: any): boolean
	return SafetyNet.check(Ctx.players[h])
end

function Test.outbox(h: any, name: string?): { any }
	return Kit.Test.outbox(h, name)
end

function Test.events(h: any, name: string): { any }
	local out = {}
	for _, e in Kit.Test.outbox(h, "GameEvent") do
		if e[1] == name then
			table.insert(out, e[2])
		end
	end
	return out
end

function Test.liveBalls(): number
	return Balls.liveCount()
end

function Test.belt(): { any }
	return Belt.items()
end

-- M2 hooks ---------------------------------------------------------------------------------------------------------
-- the exact ClientError remote path (validation + rate limit + the ring)
function Test.clientError(h: any, line: any): (boolean, any)
	return Kit.Test.remote(h, "ClientError", line)
end

function Test.errorRing(): { any }
	return Beacon.ring
end

-- the BuyPrompt handler (M1 gate #8): a ProximityPrompt inside a stand-in pad model with PadId
function Test.prompt(h: any, padId: string): (boolean, string?)
	local m = Instance.new("Model")
	m:SetAttribute("PadId", padId)
	local pp = Instance.new("ProximityPrompt")
	pp.Name = "BuyPrompt"
	pp.Parent = m
	Test.moveTo(h, "pad:" .. padId)
	local ok, why = Pads.onPrompt(Ctx.players[h], pp)
	m:Destroy()
	return ok, why
end

-- KitAction Prestige(confirm) (the card's button)
function Test.rebirth(h: any, confirm: boolean): any
	return Kit.Test.action(h, "Prestige", confirm)
end

function Test.forceEvent(kind: string?, seconds: number?)
	Kit.Events.force(kind, seconds)
	Test.step(0.1)
end

function Test.setAuto(h: any, on: boolean): (boolean, any)
	return Kit.Test.remote(h, "SetAuto", on)
end

function Test.session(o: any): any
	return require(script.Session).run(Test, o)
end

return Game
