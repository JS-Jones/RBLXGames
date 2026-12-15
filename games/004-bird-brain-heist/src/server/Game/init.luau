--!strict
--[[
	Game: Don't Shoot the Pigeons!, server wiring (contract §2, §3, §10). Builds the World (world-builder), the
	StarterCharacter, starts the Kit, wires the remotes and runs one fixed-order tick (live: Heartbeat; tests:
	Game.Test.run): Bots -> Guard -> Seat (lobby) -> Match -> Turret -> Shells -> Pigeons, each pcall-wrapped;
	3 errors in one match end it with "error" (the kit returns to the lobby).

	Game.Start(opts?: { manual: boolean?, seed: number? })   idempotent
	Game.Test   headless hooks (contract §10):
		boot(seed?)  add(name, { pos }?)  remove(h)  run(seconds, dt?)  events(h, kind?)  place(h, pos, vel?)  pos(h)
		fly(h, input, seconds, dt?)  state(h)  dash(h, dir)  guard(h, displacement, dt)  stats()  anchors()
		startMatch(turret?)  skip()  match()  offer(h)  pick(h, id)  give(h, id, n?)  ability(h, id)  aim(h, dir, assist?)
		fire(h, dir)  shoot(origin, dir, opts?)  hit(h)  poof(h, cause?)  turret()  seat()  bot(h, policy)
		aimer(h)  simulateMatch(names, seed, opts?)  results(h)  phase()  ready(h, on)
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local RunService = game:GetService("RunService")

local Kit = require(ReplicatedStorage.Lib.Kit.Server) :: any
local Config = require(ReplicatedStorage.Shared.Config)
local Flight = require(ReplicatedStorage.Shared.Flight)

local Ctx = require(script.Ctx)
local Actors = require(script.Actors)
local Guard = require(script.Guard)
local Pigeons = require(script.Pigeons)
local Character = require(script.Character)
local Assets = require(script.Assets)
local KitConfig = require(script.KitConfig)
local Scoring = require(script.Scoring)
local Seat = require(script.Seat)
local Shells = require(script.Shells)
local Turret = require(script.Turret)
local Draft = require(script.Draft)
local Match = require(script.Match)
local Bots = require(script.Bots)
local Lobby = require(script.Lobby)

local Game = {}

Ctx.S.Pigeons = Pigeons
Ctx.S.Scoring = Scoring
Ctx.S.Shells = Shells
Ctx.S.Turret = Turret
Ctx.S.Draft = Draft
Ctx.S.Match = Match
Ctx.S.Bots = Bots
Ctx.S.Lobby = Lobby

local started = false
local matchErrors = 0

-- world ------------------------------------------------------------------------------------------------------
local function buildWorld(meshes: boolean): Instance
	local server = ServerScriptService:FindFirstChild("Server")
	local mod = server and server:FindFirstChild("World")
	assert(mod and mod:IsA("ModuleScript"), "[Game] ServerScriptService.Server.World is missing")
	return (require(mod) :: any).Build({ meshes = meshes })
end

local function asPart(x: Instance?): BasePart?
	return if x and x:IsA("BasePart") then x else nil
end

local function resolveAnchors(world: Instance)
	Ctx.world = world
	local A = Ctx.anchors
	local nests = world:FindFirstChild("Nests")
	local start = asPart(nests and nests:FindFirstChild("Start"))
	local goal = asPart(nests and nests:FindFirstChild("Goal"))
	if start then
		A.startCenter = start.Position
		A.nestRadius = start.Size.X / 2
		A.spawns = {}
		local sp = start:FindFirstChild("Spawns")
		for _, p in (if sp then sp:GetChildren() else {}) do
			if p:IsA("BasePart") then
				table.insert(A.spawns, p.Position)
			end
		end
	end
	if goal then
		A.goalCenter = goal.Position
	end
	local tower = world:FindFirstChild("Tower")
	local pivot = asPart(tower and tower:FindFirstChild("Pivot"))
	if pivot then
		A.pivot = pivot.Position
	end
	local spec = asPart(world:FindFirstChild("Spectate"))
	if spec then
		A.spectate = spec.Position
	end
	local lobby = world:FindFirstChild("Lobby")
	local spawn = asPart(lobby and lobby:FindFirstChild("Spawn"))
	if spawn then
		A.lobbySpawn = spawn.Position + Vector3.new(0, spawn.Size.Y / 2 + Config.Flight.RootSize / 2 + 0.5, 0)
	end
	A.solid = world:FindFirstChild("Solid")
	if A.solid then
		for _, d in (A.solid :: Instance):GetDescendants() do
			if d:IsA("BasePart") then
				d.CollisionGroup = "Solid"
			end
		end
	end
end

-- where a (re)spawning character belongs for its state
local function placeCF(h: any): (CFrame, boolean)
	local s = Pigeons.state(h)
	local A = Ctx.anchors
	local face = Vector3.new(0, 0, -1)
	if s == "turret" then
		local tower = Ctx.world and Ctx.world:FindFirstChild("Tower")
		local cab = asPart(tower and tower:FindFirstChild("Cab"))
		local p = if cab then cab.Position else A.pivot
		return CFrame.new(p), true
	elseif s == "out" or s == "spectate" then
		return CFrame.new(A.spectate), true
	elseif s == "nest" or s == "fly" or s == "crossed" then
		local p = A.spawns[1] or (A.startCenter + Vector3.new(0, 6, 0))
		if s == "fly" or s == "crossed" then
			Pigeons.setState(h, "nest")
		end
		return CFrame.lookAt(p, p + face), false
	end
	return CFrame.lookAt(A.lobbySpawn, A.lobbySpawn + face), false
end

-- kit hooks ----------------------------------------------------------------------------------------------------
local function onJoin(h: any)
	Actors.ensure(h)
	-- the kit's join() may already have run Rounds.enter -> Match.join (spectate / mid-Draft): keep that (QA-01)
	if not Match.has(h) then
		Pigeons.setup(h)
		if Ctx.M.active and not Ctx.M.ended and h.attrs.KitQueued ~= false then
			Match.join(h, true) -- QA-02: any join during a match watches (or flies from the next Draft)
		end
	end
	Lobby.lockLooks(h)
	Ctx.emit(h, "welcome", { first = Kit.Store.isNew(h) })
end

local function onLeave(h: any)
	pcall(Match.leave, h)
	Actors.remove(h)
	Guard.forget(h)
	Pigeons.forget(h)
end

local function onCharacter(h: any, char: Model)
	Actors.ensure(h)
	local cf, anchored = placeCF(h)
	Character.onCharacter(h, char, cf)
	local root = char:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		root.Anchored = anchored
	end
	Guard.teleported(h, cf.Position)
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.Died:Connect(function()
			if Pigeons.alive(h) then
				Pigeons.poof(h, "reset")
			end
		end)
	end
end

local function onRoundStart(list: { any })
	matchErrors = 0
	for _, h in list do
		Lobby.lockLooks(h) -- the bird you fly is locked at match start
	end
	Match.begin(list)
	if Ctx.M.turret then
		Lobby.lockTurret(Ctx.M.turret)
	end
end

local function onEnter(h: any, late: boolean)
	Match.join(h, late)
end

local function onRoundEnd(_ranking: any, _reason: string)
	Match.clear()
	Scoring.clear()
end

-- tick -----------------------------------------------------------------------------------------------------------
local function guarded(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if not ok then
		Ctx.stats.errors += 1
		warn("[Game] " .. name .. ": " .. tostring(err))
		if Ctx.M.active and not Ctx.M.ended then
			matchErrors += 1
			if matchErrors >= Config.Match.MaxErrors then
				pcall(Match.finish, "error")
			end
		end
	end
end

function Game.tick(dt: number)
	local now = Ctx.now()
	guarded("Bots", function()
		Bots.step(dt)
	end)
	guarded("Guard", function()
		Guard.step(dt)
	end)
	guarded("Lobby", function()
		Lobby.step()
	end)
	local kp = workspace:GetAttribute("KitPhase")
	if kp == "Lobby" or kp == "Countdown" then
		guarded("Seat", function()
			Seat.update(Kit.Handles.all())
		end)
	end
	guarded("Match", function()
		Match.step(now)
	end)
	guarded("Turret", function()
		Turret.step(now)
	end)
	guarded("Shells", function()
		Shells.step(now)
	end)
	guarded("Pigeons", function()
		Pigeons.step(now)
	end)
end

local function remoteResult(ok: boolean, why: string?): string
	return if ok then "ok" else (why or "no")
end

function Game.Start(opts: { manual: boolean?, seed: number? }?)
	if started then
		return
	end
	started = true
	local o = opts or {}
	Ctx.manual = o.manual == true
	Ctx.rng = Random.new(o.seed or os.time())
	Character.registerGroups()
	resolveAnchors(buildWorld(not Ctx.manual))
	Character.buildStarter()
	Guard.home = function(h: any): Vector3
		local cf = placeCF(h)
		return cf.Position
	end
	Guard.boxOf = function(h: any): (Vector3, Vector3)
		if Pigeons.state(h) == "free" then
			if Ctx.M.active then
				return Config.Field.LobbyMin, Config.Field.FreeMax
			end
			return Config.Field.FreeMin, Config.Field.FreeMax
		end
		return Config.Field.Min, Config.Field.Max
	end
	local hooks = {
		onJoin = onJoin,
		onLeave = onLeave,
		onCharacter = onCharacter,
		onRoundStart = onRoundStart,
		onEnter = onEnter,
		onRoundEnd = onRoundEnd,
	}
	local cfg = KitConfig.build(hooks, {
		won = function(h: any)
			return Scoring.won(h)
		end,
		boost = function(h: any): number
			return Kit.boost(h)
		end,
		onEquip = Lobby.onEquip,
		breadRain = function(h: any): boolean
			Kit.Events.queueFever(h.name, Config.Events.breadRainSecs)
			pcall(Kit.Announce.all, "BreadRain", { name = h.name })
			Ctx.emitAll("breadRain", { name = h.name, secs = Config.Events.breadRainSecs })
			return true
		end,
		busy = function(h: any): boolean
			-- never during the Draft or a Crossing the player is flying in (gdd §14)
			local s = Pigeons.state(h)
			return Ctx.M.active and (Ctx.M.phase == "Draft" or s == "fly" or s == "nest" or s == "turret")
		end,
	})
	Kit.Net.on("Dash", function(h: any, dir: Vector3): any
		return remoteResult(Pigeons.dash(h, dir))
	end)
	Kit.Net.on("TurretAim", function(h: any, dir: Vector3, assist: boolean): any
		return remoteResult(Turret.aim(h, dir, assist))
	end)
	Kit.Net.on("TurretFire", function(h: any, dir: Vector3): any
		return remoteResult(Turret.fire(h, dir))
	end)
	Kit.Net.on("TurretAbility", function(h: any, id: string): any
		return remoteResult(Turret.ability(h, id))
	end)
	Kit.Net.on("PigeonAbility", function(h: any, id: string, dir: Vector3?): any
		return remoteResult(Pigeons.ability(h, id, dir))
	end)
	Kit.Net.on("Ready", function(h: any, on: boolean): any
		return remoteResult(Lobby.ready(h, on))
	end)
	Kit.Net.on("DraftPick", function(h: any, id: string): any
		return remoteResult(Draft.pick(h, id))
	end)
	if Ctx.manual then
		Kit.Test.start(cfg)
		Assets.folder()
		Assets.fallbackNow()
	else
		Kit.Start(cfg)
		Assets.changed.Event:Connect(function(key: string)
			if key == "Pigeon" or key == "PigeonPlain" or key == "Helmet" then
				Character.redressAll()
			end
		end)
		Assets.Start()
		if Ctx.world then
			Lobby.bindPad(Ctx.world :: Instance)
		end
		RunService.Heartbeat:Connect(Game.tick)
	end
	Turret.reset()
end

-- test hooks (contract §10) ---------------------------------------------------------------------------------------
local T = {}
Game.Test = T

function T.boot(seed: number?)
	if not started then
		Game.Start({ manual = true, seed = seed })
	end
	Kit.Test.reset()
	Match.clear()
	Actors.reset()
	Guard.reset()
	Pigeons.reset()
	Seat.reset()
	Shells.clear()
	Turret.reset()
	Lobby.reset()
	Bots.reset(seed)
	Ctx.resetStats()
	Ctx.rng = Random.new(seed or 3)
	matchErrors = 0
end

function T.add(name: string, opts: { pos: Vector3? }?): any
	local h = Kit.Test.addFake(name)
	Actors.ensure(h)
	if h.attrs.PigeonState == nil then
		Pigeons.setup(h)
	end
	if opts and opts.pos then
		Actors.setPos(h, opts.pos)
	end
	return h
end

function T.remove(h: any)
	Kit.Test.removeFake(h)
	onLeave(h)
end

function T.run(seconds: number, dt: number?)
	local step = dt or 0.25
	local n = math.max(1, math.floor(seconds / step + 0.5))
	for _ = 1, n do
		Kit.Test.step(step)
		Game.tick(step)
	end
end

function T.events(h: any, kind: string?): { any }
	local out = {}
	for _, p in Kit.Test.outbox(h, "GameEvent") do
		if kind == nil or p[1] == kind then
			table.insert(out, p)
		end
	end
	return out
end

function T.place(h: any, pos: Vector3, vel: Vector3?)
	Actors.setPos(h, pos, vel)
end

function T.pos(h: any): Vector3?
	return Actors.pos(h)
end

function T.fly(h: any, input: Flight.Input, seconds: number, dt: number?): Flight.Body
	local a = Actors.ensure(h)
	local step = dt or 1 / 30
	local m = Flight.mods({ speedMult = tonumber(h.attrs.SpeedMult) or 1, climbMult = tonumber(h.attrs.ClimbMult) or 1 })
	local bounds = { min = Config.Field.FreeMin, max = Config.Field.FreeMax }
	local b = a.body or Flight.body(Ctx.anchors.lobbySpawn)
	local first = true
	local t = 0
	while t < seconds - 1e-6 do
		local inp = { move = input.move, flap = input.flap, flapPressed = input.flapPressed and first }
		b = Flight.step(b, inp, m, step, nil, bounds, Config.Flight.RootSize / 2)
		first = false
		t += step
	end
	a.body = b
	return b
end

function T.state(h: any): { [string]: any }
	local d = Pigeons.dashInfo(h)
	local r = Pigeons.rec(h)
	return {
		state = Pigeons.state(h),
		role = h.attrs.Role,
		shields = r.shields,
		invulnUntil = r.invulnUntil,
		secondChances = r.secondChances,
		crossedRound = r.crossedRound,
		stacks = Draft.stacks(h),
		dash = { charges = d.charges, nextAt = d.nextAt, max = d.max, cooldown = d.cooldown },
		score = Kit.Score.get(h),
	}
end

function T.dash(h: any, dir: Vector3): (boolean, string?)
	local ok, res = Kit.Test.remote(h, "Dash", dir)
	if not ok then
		return false, res
	end
	return res == "ok", if res == "ok" then nil else res
end

local function viaRemote(h: any, name: string, ...: any): (boolean, string?)
	local ok, res = Kit.Test.remote(h, name, ...)
	if not ok then
		return false, res
	end
	return res == "ok", if res == "ok" then nil else res
end

function T.guard(h: any, displacement: Vector3, dt: number): number
	return Guard.feed(h, displacement.Magnitude, dt)
end

function T.stats(): { guard: number, snaps: number, errors: number, dashes: number }
	return table.clone(Ctx.stats)
end

function T.anchors(): { [string]: any }
	return Ctx.anchors
end

function T.phase(): string
	return tostring(workspace:GetAttribute("KitPhase"))
end

function T.startMatch(turret: any?): boolean
	if turret then
		Seat.force(turret)
	end
	local ok = Kit.Test.toPhase("Playing", 120)
	return ok and Ctx.M.active and not Ctx.M.ended
end

function T.skip(): string
	return Match.skip()
end

function T.match(): { [string]: any }
	return Match.info()
end

function T.offer(h: any): { string }
	return Draft.offer(h)
end

function T.pick(h: any, id: string): (boolean, string?)
	return viaRemote(h, "DraftPick", id)
end

function T.give(h: any, id: string, n: number?)
	Draft.give(h, id, n)
end

function T.ability(h: any, id: string, dir: Vector3?): (boolean, string?)
	if table.find(Turret.ABILITIES, id) then
		return viaRemote(h, "TurretAbility", id)
	end
	if dir then
		return viaRemote(h, "PigeonAbility", id, dir)
	end
	return viaRemote(h, "PigeonAbility", id)
end

function T.ready(h: any, on: boolean): (boolean, string?)
	return viaRemote(h, "Ready", on)
end

function T.aim(h: any, dir: Vector3, assist: boolean?): boolean
	return (viaRemote(h, "TurretAim", dir, assist == true))
end

function T.fire(h: any, dir: Vector3): (boolean, string?)
	return viaRemote(h, "TurretFire", dir)
end

function T.shoot(origin: Vector3, dir: Vector3, opts: { [string]: any }?): number
	local o = table.clone(opts or {})
	o.speed = o.speed or Config.Shell.Speed
	o.r = o.r or Config.Shell.Radius
	return Shells.spawn(origin, dir, o)
end

function T.hit(h: any): string?
	return Pigeons.hit(h, nil)
end

function T.poof(h: any, cause: string?)
	Pigeons.poof(h, cause or "shot")
end

function T.turret(): { [string]: any }
	local t = Ctx.M.turret
	return {
		player = if t then t.id else nil,
		readyAt = Turret.readyAt(),
		derived = Turret.derived(),
		splatUntil = workspace:GetAttribute("TurretSplatUntil") or 0,
		stormUntil = workspace:GetAttribute("StormUntil") or 0,
		stats = Turret.stats(),
	}
end

function T.seat(): number?
	local h = Seat.pick(Kit.Handles.all())
	return if h then h.id else nil
end

function T.bot(h: any, policy: string)
	Bots.set(h, policy)
end

function T.results(h: any): any
	return Kit.Test.results(h)
end

-- a whole match with bots: { reason, rounds, seconds, side, pigeons = { [name] = { score, crossed, outRound } }, turret }
function T.simulateMatch(names: { string }, seed: number, opts: { [string]: any }?): { [string]: any }
	local o = opts or {}
	T.boot(seed)
	local hs = {}
	for _, n in names do
		table.insert(hs, T.add(n))
	end
	local turretH = hs[1]
	for i, h in hs do
		if i == 1 then
			if o.turret ~= "none" then
				Bots.set(h, o.turret or "human") -- Balance v2: the human aimer is the default; "aimer" = the ceiling
			end
		else
			Bots.set(h, o.policy or "route")
		end
	end
	local t0 = Ctx.now()
	local ok = T.startMatch(turretH)
	local dt = o.dt or 0.1 -- QA-05: dt 0.25 made perfect shots miss; sims run at 0.1
	local maxS = o.maxSeconds or 700
	local seconds = 0
	local reason: string? = nil
	local rounds = 0
	local scores = {}
	-- per round: pigeons alive at the gate and how many of them were poofed (P(poofed | alive), advisor gate #5c)
	local roundLog: { { alive: number, poofed: number } } = {}
	local atGate: { any } = {}
	local lastPhase = ""
	while ok and seconds < maxS do
		T.run(dt, dt)
		seconds += dt
		local ph = Ctx.M.phase
		if ph ~= lastPhase then
			if ph == "Crossing" then
				atGate = {}
				for _, h in hs do
					if Pigeons.state(h) == "fly" then
						table.insert(atGate, h)
					end
				end
			elseif lastPhase == "Crossing" and #atGate > 0 then
				local poofed = 0
				for _, h in atGate do
					if Pigeons.state(h) == "out" then
						poofed += 1
					end
				end
				table.insert(roundLog, { alive = #atGate, poofed = poofed })
				atGate = {}
			end
			lastPhase = ph
		end
		if Ctx.M.round > rounds then
			rounds = Ctx.M.round
		end
		if Ctx.M.ended and not reason then
			reason = Ctx.M.ended
			for _, h in hs do
				scores[h.id] = { score = Kit.Score.get(h), crossed = Pigeons.rec(h).crossedRound, outRound = Pigeons.rec(h).outRound }
			end
		end
		if reason and workspace:GetAttribute("KitPhase") == "Results" then
			break
		end
	end
	local res = Scoring.result() or {}
	local out = {
		reason = reason or "timeout",
		rounds = rounds,
		seconds = Ctx.now() - t0,
		side = res.side,
		roundLog = roundLog,
		pigeons = {},
		turret = Turret.stats(),
	}
	for i, h in hs do
		if i > 1 then
			out.pigeons[h.name] = scores[h.id] or { score = 0, crossed = 0 }
		end
	end
	return out
end

return Game
