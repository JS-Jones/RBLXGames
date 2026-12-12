--!strict
--[[
	Game: Escape the Vacuum Champ, server wiring (contract 3.2). Builds the world, starts the Kit, wires the remotes
	and runs one fixed-order tick per kit round step (live: Heartbeat; tests: Kit.Test.step).

	Game.Start(opts?: { manual: boolean?, seed: number? })   idempotent
	Game.tick(dt, elapsed)   order: Bells -> Sizes -> Bots -> Ragdoll -> history -> ACTION context -> Nozzle -> Gloves
	                         -> Bin -> Popcorn -> Sniff -> Doors -> final bell. Each system is pcall-wrapped; 3 errors
	                         in a round end it with reason "error" (the kit returns to the lobby).
	Game.Test                headless hooks (contract 8): boot, add, remove, toRound, run, place, pos, bell, nozzle,
	                         setNozzle, attack, suck, action, shove, steer, eject, crank, lure, knockdowns, glove, actor,
	                         events, bot, lastRound, simulateRound
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local PhysicsService = game:GetService("PhysicsService")

local Kit = require(ReplicatedStorage.Lib.Kit.Server)
local Config = require(ReplicatedStorage.Shared.Config)
local Rules = require(ReplicatedStorage.Shared.Rules)

local Ctx = require(script.Ctx)
local Actors = require(script.Actors)
local Bells = require(script.Bells)
local Sizes = require(script.Sizes)
local Ragdoll = require(script.Ragdoll)
local Nozzle = require(script.Nozzle)
local Bin = require(script.Bin)
local Gloves = require(script.Gloves)
local Popcorn = require(script.Popcorn)
local Sniff = require(script.Sniff)
local Shove = require(script.Shove)
local Doors = require(script.Doors)
local Scoring = require(script.Scoring)
local Bots = require(script.Bots)
local Monetization = require(script.Monetization)
local KitConfig = require(script.KitConfig)
local Blockout = require(script.Blockout)

local Game = {}

local started = false
local roundErrors = 0
local finalDone = false
local lastRound: { [string]: any } = {}

Ctx.S.Actors = Actors
Ctx.S.Bells = Bells
Ctx.S.Sizes = Sizes
Ctx.S.Ragdoll = Ragdoll
Ctx.S.Nozzle = Nozzle
Ctx.S.Nav = Nozzle.Nav
Ctx.S.Attacks = Nozzle.Attacks
Ctx.S.Bin = Bin
Ctx.S.Gloves = Gloves
Ctx.S.Popcorn = Popcorn
Ctx.S.Sniff = Sniff
Ctx.S.Shove = Shove
Ctx.S.Doors = Doors
Ctx.S.Scoring = Scoring
Ctx.S.Bots = Bots
Ctx.S.Monetization = Monetization

-- world ------------------------------------------------------------------------------------------------------
local function buildWorld(): Instance
	local server = ServerScriptService:FindFirstChild("Server")
	local mod = server and server:FindFirstChild("World")
	if mod and mod:IsA("ModuleScript") then
		local ok, res = pcall(function()
			local World = require(mod) :: any
			return World.Build()
		end)
		if ok and typeof(res) == "Instance" then
			return res
		end
		warn("[Game] World.Build failed: " .. tostring(res))
	end
	return Blockout.build()
end

local function registerGroups()
	local function reg(name: string)
		local ok, has = pcall(PhysicsService.IsCollisionGroupRegistered, PhysicsService, name)
		if ok and not has then
			pcall(PhysicsService.RegisterCollisionGroup, PhysicsService, name)
		end
	end
	reg("Players")
	reg("Binned")
	reg("DenSolid")
	for _, other in { "Default", "Players", "Binned", "DenSolid" } do
		pcall(PhysicsService.CollisionGroupSetCollidable, PhysicsService, "Binned", other, false)
	end
end

local function resolveAnchors(world: Instance)
	Ctx.world = world
	local den = world:FindFirstChild("Den")
	Ctx.den = den
	Ctx.resetParams()
	local spawn = den and den:FindFirstChild("DenSpawn")
	if spawn and spawn:IsA("BasePart") then
		Ctx.floorY = spawn.Position.Y - spawn.Size.Y / 2
		Ctx.denSpawn = spawn.CFrame
	end
	local start = den and den:FindFirstChild("NozzleStart")
	if start and start:IsA("BasePart") then
		local look = Rules.flat(start.CFrame.LookVector)
		local p = Vector3.new(start.Position.X, Ctx.floorY, start.Position.Z)
		Ctx.nozzleStart = CFrame.lookAt(p, p + (if look.Magnitude > 0.1 then look.Unit else Vector3.new(1, 0, 0)))
	end
	local root = den and den:FindFirstChild("NozzleRoot")
	if not root and den then
		local r = Instance.new("Part")
		r.Name = "NozzleRoot"
		r.Size = Vector3.new(6, 7, 15)
		r.Transparency = 1
		r.Parent = den
		root = r
	end
	if root and root:IsA("BasePart") then
		root.Anchored = true
		root.CanCollide = false
		root.CanQuery = false
		root.CanTouch = false
		Ctx.root = root
	end
	local solid = den and den:FindFirstChild("Solid")
	if solid then
		for _, d in solid:GetDescendants() do
			if d:IsA("BasePart") then
				pcall(function()
					d.CollisionGroup = "DenSolid"
				end)
			end
		end
	end
	local lobby = world:FindFirstChild("KitLobby", true) or world:FindFirstChild("Lobby")
	Ctx.lobby = lobby
	local ls = lobby and lobby:FindFirstChild("Spawn", true)
	if ls and ls:IsA("BasePart") then
		Ctx.lobbySpawn = ls.CFrame
	end
	Nozzle.Nav.load(den and den:FindFirstChild("Nav"))
	Gloves.load()
	Popcorn.load()
	Doors.load()
end

local function podiumSpots(): { CFrame }
	local lobby = Ctx.lobby
	if not lobby then
		return {}
	end
	local ok, spots = pcall(function()
		local Lobby = require(ReplicatedStorage.Lib.Kit.World.Lobby) :: any
		return Lobby.PodiumSpots(lobby)
	end)
	return if ok and type(spots) == "table" then spots else {}
end

-- round state ------------------------------------------------------------------------------------------------
local function resetRoundState()
	Bin.reset()
	Ragdoll.reset()
	Sizes.reset()
	Actors.reset()
	Scoring.reset()
	Bells.reset()
	Gloves.reset()
	Popcorn.reset()
	Nozzle.reset()
	roundErrors = 0
	finalDone = false
	Ctx.elapsed = 0
end

local function snapshot(reason: string)
	local players = {}
	for _, a in Actors.all() do
		local h = a.h
		players[h.name] = {
			id = h.id,
			score = Kit.Score.get(h),
			lives = Kit.Lives.get(h),
			out = a.out,
			captures = a.captures,
			slips = a.slips,
			rescues = a.rescues,
			size = a.size,
			payout = Scoring.lastPayout(h),
		}
	end
	lastRound = {
		reason = reason,
		knockdowns = Gloves.knockdowns(),
		seconds = Ctx.elapsed,
		stuck = Ctx.stats.stuck,
		hops = Ctx.stats.hops,
		snaps = Ctx.stats.snaps,
		captures = Ctx.stats.captures,
		errors = roundErrors,
		players = players,
	}
end

local function onRoundStart(list: { any })
	resetRoundState()
	Ctx.resetStats()
	Monetization.roundStart()
	for _, h in list do
		Actors.enter(h, false)
		Monetization.onEnter(h)
		Scoring.tip(h, "FirstArrow")
	end
	Bells.recount()
	Bells.step(0)
	Nozzle.spawn()
	workspace:SetAttribute("KnockdownsToWin", Config.KnockdownsToWin)
	Kit.Announce.all("RoundStart", {}, { cooldown = 1 })
end

local function onEnter(h: any, late: boolean)
	Actors.enter(h, late)
	Monetization.onEnter(h)
end

local function onRoundEnd(ranking: { any }, reason: string)
	Scoring.roundEnd(ranking, reason)
	if reason == "allOut" then
		Nozzle.flex()
	end
	for _, a in Actors.all() do
		Monetization.publishCredit(a.h)
	end
	snapshot(reason)
	for _, a in Actors.all() do
		Ragdoll.clear(a)
	end
	Bin.reset()
	for _, a in Actors.all() do
		Sizes.apply(a, "Normal")
		Actors.toLobby(a)
	end
	Actors.reset()
	Bells.reset()
	Ctx.emitAll("roundEnd", { reason = reason, knockdowns = Gloves.knockdowns() })
end

local function onOut(h: any)
	local a = Actors.get(h)
	if a and not a.out then
		Actors.markOut(a)
	end
end

local function onLeave(h: any)
	local a = Actors.get(h)
	if a then
		a.holding = false
		if a.binned then
			a.binned = false
			a.binSlot = 0
		end
	end
	Actors.leave(h)
end

local function onCharacter(h: any, char: Model)
	task.spawn(function()
		local root = char:WaitForChild("HumanoidRootPart", 10)
		local hum = char:WaitForChild("Humanoid", 10)
		if not root or not hum or not char.Parent then
			return
		end
		Ragdoll.prepare(char)
		Sizes.measure(char)
		Bin.setGroup(char, "Players")
		if hum:IsA("Humanoid") then
			hum.Died:Connect(function()
				local a = Actors.get(h)
				if a and (Ragdoll.isPulled(a) or Ragdoll.isDown(a)) then
					a.diedGrabbed = true
				end
			end)
		end
		local a = Actors.get(h)
		if not a or not Kit.Rounds.inRound(h) or a.out then
			Sizes.apply({ h = h, size = "Normal" }, "Normal")
			return
		end
		if a.binned then
			Bin.setGroup(char, "Binned")
			Sizes.apply(a, "Bin")
			Bin.placeInSlot(a)
		elseif a.diedGrabbed then
			a.diedGrabbed = false
			Sizes.apply(a, a.size)
			Bin.capture(a)
		else
			Sizes.apply(a, a.size)
			Actors.spawnInDen(a)
		end
	end)
end

-- remotes ----------------------------------------------------------------------------------------------------
local function onAction(h: any, down: boolean): string
	local a = Actors.get(h)
	if not a or not Kit.Rounds.inRound(h) or a.out then
		return "out"
	end
	if not Actors.isFree(a) or Ragdoll.isDown(a) then
		a.holding = false
		return "notFree"
	end
	if down and not a.holding then
		a.holdSince = Ctx.now()
	end
	a.holding = down
	return "ok"
end

local function onSteer(h: any, dir: number): string
	local a = Actors.get(h)
	if not a or not a.binned then
		return "notBinned"
	end
	a.steer = math.clamp(dir, -1, 1)
	return "ok"
end

-- the tick ---------------------------------------------------------------------------------------------------
local function computeContexts()
	local binCount = Bin.count()
	for _, a in Actors.all() do
		if a.holding and Actors.isFree(a) then
			local p = Actors.pos(a)
			local gid = Gloves.nearCrank(a)
			a.ctx = Rules.actionContext({
				nearLatch = Bin.nearLatch(a) and Nozzle.state() ~= "KNOCKED_DOWN",
				binCount = binCount,
				nearCrank = gid ~= nil,
				crankable = gid ~= nil and Gloves.crankable(gid),
				bellyFull = false,
				size = a.size,
				inGap = p ~= nil and Doors.inGap(p) ~= nil,
			})
		else
			a.ctx = nil
		end
	end
end

local function guarded(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if not ok then
		roundErrors += 1
		Ctx.stats.errors += 1
		warn("[Game] " .. name .. " error: " .. tostring(err))
		if roundErrors >= 3 then
			Kit.Rounds.endNow("error")
		end
	end
end

function Game.tick(dt: number, elapsed: number)
	Ctx.elapsed = elapsed
	guarded("Bells", function()
		Bells.step(elapsed)
	end)
	guarded("Sizes", Sizes.step)
	guarded("Bots", function()
		Bots.step(dt)
	end)
	guarded("Ragdoll", function()
		Ragdoll.step(dt)
	end)
	guarded("History", Actors.record)
	guarded("Context", computeContexts)
	guarded("Nozzle", function()
		Nozzle.step(dt)
	end)
	guarded("Gloves", function()
		Gloves.step(dt)
	end)
	guarded("Bin", function()
		Bin.step(dt)
	end)
	guarded("Popcorn", function()
		Popcorn.step(dt)
	end)
	guarded("Sniff", function()
		Sniff.step(dt)
	end)
	guarded("Doors", Doors.step)
	if not finalDone and elapsed >= Config.Rounds.roundTime then
		finalDone = true
		guarded("FinalBell", Scoring.finalBell)
	end
end

-- start ------------------------------------------------------------------------------------------------------
function Game.Start(opts: { manual: boolean?, seed: number? }?)
	if started then
		return
	end
	started = true
	local o = opts or {}
	Ctx.manual = o.manual == true
	Ctx.rng = Random.new(o.seed or os.time())
	registerGroups()
	local world = buildWorld()
	resolveAnchors(world)
	local hooks = {
		onRoundStart = onRoundStart,
		onEnter = onEnter,
		onRoundTick = Game.tick,
		onRoundEnd = onRoundEnd,
		onOut = onOut,
		onLeave = onLeave,
		onCharacter = onCharacter,
		onJoin = function(h: any)
			Monetization.publishCredit(h)
		end,
	}
	local cfg = KitConfig.build(hooks, {
		grantSelfEject = Monetization.grantSelfEject,
		grantParty = Monetization.grantParty,
		podiumSpots = podiumSpots,
	})
	if Ctx.manual then
		Kit.Test.start(cfg)
	else
		Kit.Start(cfg)
	end
	Kit.Net.on("Action", onAction)
	Kit.Net.on("Shove", function(h: any): string
		local ok, why = Shove.try(h)
		return if ok then "ok" else (why or "no")
	end)
	Kit.Net.on("Steer", onSteer)
	Kit.Net.on("EjectUse", function(h: any): string
		local ok, why = Monetization.ejectUse(h)
		return if ok then "ok" else (why or "no")
	end)
	Kit.Hooks.on("Purchase", function(h: any, key: string)
		Monetization.onPurchase(h, key)
	end)
	Bells.reset()
	Gloves.reset()
	Nozzle.spawn()
	local lobby = Ctx.lobby
	local pad = lobby and lobby:FindFirstChild("EntryPad", true)
	if pad and pad:IsA("BasePart") and not Ctx.manual then
		Kit.bindEntryPad(pad)
	end
end

-- test hooks (contract 8) ------------------------------------------------------------------------------------
local T = {}
Game.Test = T

function T.boot(seed: number?)
	if not started then
		Game.Start({ manual = true, seed = seed })
	end
	Kit.Test.reset()
	resetRoundState()
	Bots.reset(seed)
	Scoring.resetTips()
	Monetization.reset()
	Ctx.resetStats()
	Ctx.rng = Random.new(seed or 3)
	lastRound = {}
end

function T.add(name: string, opts: { pos: Vector3?, policy: string? }?): any
	local h = Kit.Test.addFake(name)
	local o = opts or {}
	local a = Actors.get(h)
	if a and o.pos then
		Actors.setPos(a, o.pos)
	end
	if o.policy then
		Bots.set(h, o.policy)
	end
	return h
end

function T.remove(h: any)
	Kit.Test.removeFake(h)
end

function T.toRound(): boolean
	return Kit.Test.toPhase("Playing", 60, 0.25)
end

function T.run(seconds: number, dt: number?)
	Kit.Test.run(seconds, dt or 0.25)
end

function T.den(x: number, z: number): Vector3
	-- a den-local floor point; the den origin is the Den attribute "Origin" (Vector3) or the blockout's
	local den = Ctx.den
	local o = den and den:GetAttribute("Origin")
	local origin = if typeof(o) == "Vector3" then o else Blockout.Origin
	return Vector3.new(origin.X + x, Ctx.floorY, origin.Z + z)
end

function T.place(h: any, pos: Vector3)
	local a = Actors.get(h)
	if a then
		Actors.setPos(a, Vector3.new(pos.X, Ctx.floorY, pos.Z))
		table.clear(a.history)
		Actors.record()
	end
end

function T.pos(h: any): Vector3?
	local a = Actors.get(h)
	return if a then Actors.pos(a) else nil
end

function T.bell(n: number)
	Bells.force(n)
end

function T.nozzle(): { [string]: any }
	return Nozzle.info()
end

function T.setNozzle(pos: Vector3, state: string?, look: Vector3?)
	local p = Vector3.new(pos.X, Ctx.floorY, pos.Z)
	local lk = look or Rules.flat(Nozzle.cf().LookVector)
	Nozzle.setPivot(CFrame.lookAt(p, p + lk))
	if state then
		Nozzle.setState(state)
	end
end

function T.attack(name: string, h: any?): { hit: { number }, slipped: { number } }
	local a = if h then Actors.get(h) else nil
	local before = {}
	for _, x in Actors.all() do
		before[x.h.id] = { r = x.ragdollUntil, s = x.slips }
	end
	Nozzle.beginAttack(name, a)
	local spec = (Config.Attacks :: any)[name]
	Kit.Test.run(spec.tell + 0.05, 0.05)
	local out = { hit = {}, slipped = {} }
	for _, x in Actors.all() do
		local b = before[x.h.id]
		if b and x.ragdollUntil > b.r then
			table.insert(out.hit, x.h.id)
		end
		if b and x.slips > b.s then
			table.insert(out.slipped, x.h.id)
		end
	end
	return out
end

function T.suck(h: any): boolean
	local a = Actors.get(h)
	return a ~= nil and Bin.capture(a)
end

function T.action(h: any, down: boolean): (boolean, any)
	return Kit.Test.remote(h, "Action", down)
end

function T.shove(h: any): (boolean, any)
	return Kit.Test.remote(h, "Shove")
end

function T.steer(h: any, dir: number): (boolean, any)
	return Kit.Test.remote(h, "Steer", dir)
end

function T.eject(h: any): (boolean, any)
	return Kit.Test.remote(h, "EjectUse")
end

function T.crank(h: any, gloveId: number, seconds: number)
	local cp = Gloves.crankPos(gloveId)
	if cp then
		T.place(h, cp)
	end
	T.action(h, true)
	Kit.Test.run(seconds, 0.1)
	T.action(h, false)
end

function T.lure(gloveId: number)
	local z = Gloves.zoneCenter(gloveId)
	if z then
		T.setNozzle(z, "HUNT")
		Kit.Test.step(0.1)
	end
end

function T.knockdowns(): number
	return Gloves.knockdowns()
end

function T.glove(id: number): { state: string, progress: number }
	return { state = Gloves.state(id), progress = Gloves.progress(id) }
end

function T.actor(h: any): any
	return Actors.get(h)
end

function T.events(h: any, kind: string?): { any }
	local out = {}
	for _, m in Kit.Test.outbox(h, "GameEvent") do
		if kind == nil or m[1] == kind then
			table.insert(out, { kind = m[1], data = m[2] })
		end
	end
	return out
end

function T.bot(h: any, policy: string)
	Bots.set(h, policy)
end

function T.lastRound(): { [string]: any }
	return lastRound
end

function T.systems(): { [string]: any }
	return Ctx.S
end

function T.simulateRound(names: { string }, seed: number, opts: { policy: string?, maxSeconds: number? }?): { [string]: any }
	local o = opts or {}
	T.boot(seed)
	for _, n in names do
		T.add(n, { policy = o.policy or "mixed" })
	end
	local _, reason = Kit.Test.simulateRound(o.maxSeconds or 300, 0.25)
	local r = table.clone(lastRound)
	r.reason = reason or r.reason
	return r
end

return Game
