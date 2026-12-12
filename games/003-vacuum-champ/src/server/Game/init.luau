--!strict
--[[
	Game: Knock Out the Vacuum, server wiring (contract v2 §2). Builds the world, starts the Kit, wires the remotes
	and runs one fixed-order tick per kit round step (live: Heartbeat; tests: Kit.Test.step).

	Game.Start(opts?: { manual: boolean?, seed: number? })   idempotent
	Game.tick(dt, elapsed)   Bots -> Ragdoll -> history -> Fight (Corner, AFK, HP scaling) -> Boss (brain, attacks,
	                         ring) -> KOs (respawns) -> Cash (4 Hz flush) -> the KO (Rounds.endNow from here only).
	                         Each system is pcall-wrapped; 3 errors in a fight end it with "error" (back to the break).
	Game.Test                headless hooks (contract v2 §10)
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local PhysicsService = game:GetService("PhysicsService")

local Kit = require(ReplicatedStorage.Lib.Kit.Server)
local Config = require(ReplicatedStorage.Shared.Config)
local Rules = require(ReplicatedStorage.Shared.Rules)

local Ctx = require(script.Ctx)
local Actors = require(script.Actors)
local Ragdoll = require(script.Ragdoll)
local Fight = require(script.Fight)
local Boss = require(script.Boss)
local Shots = require(script.Shots)
local Guns = require(script.Guns)
local Cash = require(script.Cash)
local KOs = require(script.KOs)
local Bots = require(script.Bots)
local Assets = require(script.Assets)
local KitConfig = require(script.KitConfig)
local Blockout = require(script.Blockout)

local Game = {}

local started = false
local roundErrors = 0
local lastFight: { [string]: any } = {}

Ctx.S.Actors = Actors
Ctx.S.Ragdoll = Ragdoll
Ctx.S.Fight = Fight
Ctx.S.Boss = Boss
Ctx.S.Attacks = Boss.Attacks
Ctx.S.Shots = Shots
Ctx.S.Guns = Guns
Ctx.S.Cash = Cash
Ctx.S.KOs = KOs
Ctx.S.Bots = Bots
Ctx.S.Assets = Assets

-- world ------------------------------------------------------------------------------------------------------
local function buildWorld(): Instance
	local server = ServerScriptService:FindFirstChild("Server")
	local mod = server and server:FindFirstChild("World")
	if mod and mod:IsA("ModuleScript") then
		local ok, res = pcall(function()
			local World = require(mod) :: any
			return World.Build()
		end)
		if ok and typeof(res) == "Instance" and Blockout.hasAnchors(res) then
			return res
		end
		if not ok then
			warn("[Game] World.Build failed: " .. tostring(res))
		end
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
	for _, g in { "Players", "Bagged", "DenSolid", "BossHit" } do
		reg(g)
	end
	for _, other in { "Default", "Players", "Bagged", "DenSolid", "BossHit" } do
		pcall(PhysicsService.CollisionGroupSetCollidable, PhysicsService, "Bagged", other, false)
		pcall(PhysicsService.CollisionGroupSetCollidable, PhysicsService, "BossHit", other, false)
	end
end

local function asPart(x: Instance?): BasePart?
	return if x and x:IsA("BasePart") then x else nil
end

local function resolveAnchors(world: Instance)
	Ctx.world = world
	local den = world:FindFirstChild("Den")
	Ctx.den = den
	Ctx.resetParams()
	if not den then
		return
	end
	local start = asPart(den:FindFirstChild("BossStart"))
	if start then
		Ctx.floorY = start.Position.Y - start.Size.Y / 2
		local p = Vector3.new(start.Position.X, Ctx.floorY, start.Position.Z)
		local look = Rules.flat(start.CFrame.LookVector)
		Ctx.bossStart = CFrame.lookAt(p, p + (if look.Magnitude > 0.1 then look.Unit else Vector3.new(1, 0, 0)))
	end
	local ring = asPart(den:FindFirstChild("Ring"))
	if ring then
		local hx = ring.Size.X / 2 - Config.Boss.HalfLength
		local hz = ring.Size.Z / 2 - Config.Boss.HalfLength
		local c = ring.Position
		Ctx.ring = { min = Vector3.new(c.X - hx, 0, c.Z - hz), max = Vector3.new(c.X + hx, 0, c.Z + hz) }
	end
	local floor = asPart(den:FindFirstChild("Floor"))
	if floor then
		local c, s = floor.Position, floor.Size
		Ctx.denBox = { min = Vector3.new(c.X - s.X / 2 + 2, 0, c.Z - s.Z / 2 + 2), max = Vector3.new(c.X + s.X / 2 - 2, 0, c.Z + s.Z / 2 - 2) }
	end
	local root = asPart(den:FindFirstChild("BossRoot"))
	if not root then
		local r = Instance.new("Part")
		r.Name = "BossRoot"
		r.Size = Vector3.new(15, 20, 26)
		r.Transparency = 1
		r.Parent = den
		root = r
	end
	if root then
		root.Anchored = true
		root.CanCollide = false
		root.CanQuery = false
		root.CanTouch = false
		root.Transparency = 1
		Ctx.root = root
	end
	local corner = den:FindFirstChild("Corner")
	Ctx.cornerZone = corner and asPart(corner:FindFirstChild("Zone"))
	local spawn = corner and asPart(corner:FindFirstChild("Spawn"))
	if spawn then
		Ctx.cornerSpawn = spawn.CFrame
	end
	Ctx.respawnSpots = {}
	local spots = corner and corner:FindFirstChild("RespawnSpots")
	if spots then
		local list = spots:GetChildren()
		table.sort(list, function(a, b)
			return a.Name < b.Name
		end)
		for _, s in list do
			if s:IsA("BasePart") then
				table.insert(Ctx.respawnSpots, s.CFrame)
			end
		end
	end
	local solid = den:FindFirstChild("Solid")
	if solid then
		for _, d in solid:GetDescendants() do
			if d:IsA("BasePart") then
				pcall(function()
					d.CollisionGroup = "DenSolid"
				end)
			end
		end
	end
end

-- fight hooks ------------------------------------------------------------------------------------------------
local function onJoin(h: any)
	local a = Actors.ensure(h)
	if not h.fake and Config.Grace.mode == "rookie" then
		local d = Kit.Store.get(h)
		local g = d and (d :: any).game
		if g and not g.firstFight then
			local now = Ctx.now()
			a.rookieUntil = now + Config.Grace.secs
			a.rookieFrom = now
			Kit.Store.update(h, function(data: any)
				data.game.firstFight = true
			end)
		end
	end
	Actors.publish(a)
	Guns.onJoin(h)
end

local function snapshot(reason: string)
	local players = {}
	local mvp = Fight.mvp()
	for _, a in Actors.fighters() do
		players[a.h.name] = {
			id = a.h.id,
			damage = a.dmgFight,
			cash = a.earned,
			kod = a.kod,
			ragdolls = a.ragdolls,
			bonked = a.bonked,
			uptime = a.uptime,
			oneShotsSeen = a.oneShotsSeen,
			oneShotsEscaped = a.oneShotsEscaped,
			shots = a.shotsAccepted,
			mvp = a == mvp and reason == "ko",
			fb = a == Fight.finalBlow(),
		}
	end
	lastFight = { reason = reason, seconds = Ctx.elapsed, maxHP = Fight.maxHP(), hp = Fight.hp(), errors = roundErrors, players = players }
end

local function onRoundStart(list: { any })
	roundErrors = 0
	Ctx.elapsed = 0
	Ctx.resetStats()
	Cash.reset()
	Actors.newFight()
	for _, h in list do
		local a = Actors.enter(h, false)
		Actors.toCorner(a)
	end
	Boss.reset()
	Fight.start()
	Kit.Announce.all("FightStart", {}, { cooldown = 1 })
end

local function onEnter(h: any, late: boolean)
	local a = Actors.enter(h, late)
	if late then
		Actors.toCorner(a)
		Ctx.emit(h, "joinedMid", {})
	end
end

local function onRoundEnd(_ranking: { any }, reason: string)
	Cash.flush()
	Fight.finish(reason)
	snapshot(reason)
	KOs.releaseAll()
	for _, a in Actors.fighters() do
		a.firing = false
		Kit.Handles.setAttr(a.h, "Firing", false)
		Ragdoll.clear(a)
	end
end

local function onLeave(h: any)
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
		local a = Actors.ensure(h)
		a.standLift = Actors.liftOf(char)
		for _, d in char:GetDescendants() do
			if d:IsA("BasePart") then
				pcall(function()
					d.CollisionGroup = "Players"
				end)
			end
		end
		if hum:IsA("Humanoid") then
			hum.WalkSpeed = Config.WalkSpeed
			hum.Died:Connect(function()
				KOs.onDied(a)
			end)
		end
		KOs.onCharacter(a, char)
		Guns.giveTool(a)
	end)
end

local function nextGun(h: any): any
	local owned = Guns.owned(h)
	if owned >= Rules.gunCount() or (Config.M1 and owned >= Config.M1Guns) then
		return nil
	end
	local g = Rules.gun(owned + 1)
	return { kind = "Gun", id = g.key, progress = Kit.Currency.balance(h), target = g.price }
end

-- the tick ---------------------------------------------------------------------------------------------------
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
	guarded("Bots", function()
		Bots.step(dt)
	end)
	guarded("Ragdoll", function()
		Ragdoll.step(dt)
	end)
	guarded("History", Actors.record)
	guarded("Fight", function()
		Fight.step(dt)
	end)
	guarded("Boss", function()
		Boss.step(dt)
	end)
	guarded("KOs", function()
		KOs.step(dt)
	end)
	guarded("Cash", function()
		Cash.step(dt)
	end)
	if Fight.koPending() then
		guarded("KO", Fight.finishKO)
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
	resolveAnchors(buildWorld())
	local hooks = {
		onJoin = onJoin,
		onRoundStart = onRoundStart,
		onEnter = onEnter,
		onRoundTick = Game.tick,
		onRoundEnd = onRoundEnd,
		onLeave = onLeave,
		onCharacter = onCharacter,
	}
	local cfg = KitConfig.build(hooks, { nextGun = nextGun })
	if Ctx.manual then
		Kit.Test.start(cfg)
		Assets.folder()
		Assets.fallbackNow()
	else
		Kit.Start(cfg)
		Assets.Start()
	end
	Kit.Net.on("Shot", function(h: any, tier: number, t: number, origin: Vector3, dir: Vector3, box: string, pos: Vector3, pellets: number): any
		local _, r = Shots.handle(h, tier, t, origin, dir, box, pos, pellets)
		return r
	end)
	Kit.Net.on("FireState", Shots.fireState)
	Kit.Net.on("GunBuy", function(h: any, tier: number): string
		local ok, why = Guns.buy(h, tier)
		return if ok then "ok" else (why or "no")
	end)
	Kit.Net.on("GunEquip", function(h: any, tier: number): string
		local ok, why = Guns.equip(h, tier)
		return if ok then "ok" else (why or "no")
	end)
	Boss.reset()
end

-- test hooks (contract v2 §10) -------------------------------------------------------------------------------
local T = {}
Game.Test = T

function T.boot(seed: number?)
	if not started then
		Game.Start({ manual = true, seed = seed })
	end
	Kit.Test.reset()
	Actors.reset()
	Ragdoll.reset()
	Fight.reset()
	Cash.reset()
	Bots.reset(seed)
	Boss.reset()
	Ctx.resetStats()
	Ctx.rng = Random.new(seed or 3)
	roundErrors = 0
	lastFight = {}
end

function T.add(name: string, opts: { [string]: any }?): any
	local o = opts or {}
	local h = Kit.Test.addFake(name)
	local a = Actors.ensure(h)
	if o.owned or o.gun then
		Kit.Store.update(h, function(d: any)
			d.game.gunsOwned = o.owned or math.max(d.game.gunsOwned, o.gun)
			d.game.gun = o.gun or o.owned
		end)
		Guns.publish(h)
	end
	if o.cash then
		Kit.Currency.credit(h, o.cash, "Test")
	end
	if o.rookie then
		local now = Ctx.now()
		a.rookieUntil = now + Config.Grace.secs
		a.rookieFrom = now
		Actors.publish(a)
	end
	if not a.virtual then
		local cf = Actors.cornerSpot()
		a.virtual = Vector3.new(cf.Position.X, Ctx.floorY, cf.Position.Z)
	end
	if o.pos then
		T.place(h, o.pos)
	end
	if o.policy then
		Bots.set(h, o.policy)
	end
	return h
end

function T.remove(h: any)
	Kit.Test.removeFake(h)
end

function T.toFight(): boolean
	return Kit.Test.toPhase("Playing", 60, 0.25)
end

function T.run(seconds: number, dt: number?)
	Kit.Test.run(seconds, dt or 0.25)
end

function T.place(h: any, pos: Vector3)
	local a = Actors.get(h)
	if a then
		Actors.setPos(a, Vector3.new(pos.X, Ctx.floorY, pos.Z))
		a.lastPos = a.virtual
		table.clear(a.history)
		Actors.record()
	end
end

function T.pos(h: any): Vector3?
	local a = Actors.get(h)
	return if a then Actors.pos(a) else nil
end

-- boss-relative floor point: `fwd` studs in front of his pivot, `right` to his right
function T.front(fwd: number, right: number?): Vector3
	local cf = Boss.pivot()
	local p = cf.Position + Rules.flat(cf.LookVector).Unit * fwd + Rules.flat(cf.RightVector).Unit * (right or 0)
	return Vector3.new(p.X, Ctx.floorY, p.Z)
end

function T.jump(h: any, secs: number, from: number?)
	local a = Actors.get(h)
	if a then
		a.jumpFrom = from or Ctx.now()
		a.jumpUntil = a.jumpFrom + secs
	end
end

function T.afk(h: any, secs: number)
	local a = Actors.get(h)
	if a then
		a.lastActive = Ctx.now() - secs
		a.lastPos = Actors.pos(a)
	end
end

function T.boss(): { [string]: any }
	local i = Boss.info()
	i.hp = Fight.hp()
	i.maxHP = Fight.maxHP()
	return i
end

function T.setBoss(pivot: CFrame, state: string?)
	Boss.setPivot(pivot)
	if state then
		Boss.setState(state)
	end
	Boss.record()
end

function T.setHP(frac: number)
	Fight.setHP(frac)
end

-- forces `name` now (target h) and runs until it resolved; returns the ids KO'd, ragdolled (rookie bonks + rings), bagged
function T.attack(name: string, h: any?, dt: number?): { ko: { number }, ragdoll: { number }, bagged: { number } }
	local before = {}
	for _, x in Actors.all() do
		before[x] = { kod = x.kod, rag = x.ragdolls, bonk = x.bonked, bag = x.bagged }
	end
	Boss.setState("ROAM")
	Boss.begin(name, if h then Actors.get(h) else nil)
	Boss.record()
	local step = dt or 0.05
	local limit = Ctx.now() + 8
	while Ctx.now() < limit do
		Kit.Test.step(step)
		local st = Boss.state()
		if st ~= "TELL" and st ~= "ACTIVE" then
			break
		end
	end
	local out = { ko = {}, ragdoll = {}, bagged = {} }
	for x, b in before do
		if x.kod > b.kod then
			table.insert(out.ko, x.h.id)
		end
		if x.bonked > b.bonk or x.ragdolls > b.rag then
			table.insert(out.ragdoll, x.h.id)
		end
		if x.bagged and not b.bag then
			table.insert(out.bagged, x.h.id)
		end
	end
	return out
end

function T.hitboxes(t: number?): { any }
	return Boss.boxesAt(t or Ctx.now())
end

function T.area(name: string): Rules.Area
	local c = Boss.Attacks.cur()
	return Rules.area(name, if c then c.tellCF else Boss.pivot())
end

-- builds a valid Shot (opts override any field) and runs the exact `Shot` remote path.
-- returns (accepted, reason?, dmg?)
function T.shoot(h: any, box: string, opts: { [string]: any }?): (boolean, string?, number?)
	local a = Actors.get(h)
	if not a then
		return false, "actor", nil
	end
	local o = opts or {}
	local s = Shots.validShot(a, box, o.t) or {}
	for k, v in o do
		s[k] = v
	end
	local ok, r = Kit.Test.remote(h, "Shot", s.tier, s.t, s.origin, s.dir, s.box, s.pos, s.pellets)
	if not ok then
		return false, tostring(r), nil
	end
	if type(r) == "number" then
		return true, nil, r
	end
	return false, tostring(r), nil
end

-- sustained valid fire at the gun's rate for `seconds` (the world keeps stepping)
function T.fire(h: any, seconds: number, box: string?): number
	local a = Actors.get(h)
	local total = 0
	if not a then
		return 0
	end
	local acc = 0
	local dt = 0.05
	local t = 0
	while t < seconds do
		local g = Rules.gun((Guns.effective(a)))
		acc += g.rate * dt
		while acc >= 1 do
			acc -= 1
			local ok, _, d = T.shoot(h, box or "Torso")
			if ok and d then
				total += d
			end
		end
		Kit.Test.step(dt)
		t += dt
	end
	return total
end

function T.buy(h: any, tier: number): (boolean, any)
	return Kit.Test.remote(h, "GunBuy", tier)
end

function T.equip(h: any, tier: number): (boolean, any)
	return Kit.Test.remote(h, "GunEquip", tier)
end

function T.fireState(h: any, on: boolean): (boolean, any)
	return Kit.Test.remote(h, "FireState", on)
end

function T.ko(h: any, cause: string?): string
	local a = Actors.get(h)
	return if a then KOs.ko(a, cause or "punch") else "skip"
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

function T.stats(): any
	return Ctx.stats
end

function T.bot(h: any, policy: string)
	Bots.set(h, policy)
end

function T.systems(): { [string]: any }
	return Ctx.S
end

function T.lastFight(): { [string]: any }
	return lastFight
end

function T.simulateFight(names: { string }, seed: number, opts: { [string]: any }?): { [string]: any }
	local o = opts or {}
	T.boot(seed)
	for i, n in names do
		local policy = if type(o.policy) == "table" then o.policy[i] else (o.policy or "shooter")
		local gun = if o.guns then o.guns[i] else nil
		T.add(n, { policy = policy, owned = gun, gun = gun, rookie = o.rookie })
	end
	local _, reason = Kit.Test.simulateRound(o.maxSeconds or 400, 0.25)
	local r = table.clone(lastFight)
	r.reason = reason or r.reason
	return r
end

return Game
