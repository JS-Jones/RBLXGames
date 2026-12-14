--!strict
--[[
	Game: Don't Shoot the Pigeons!, server wiring (contract §2, §3, §10). Builds the world, the StarterCharacter,
	starts the Kit, wires the remotes and runs one fixed-order tick (live: Heartbeat; tests: Game.Test.run).

	Game.Start(opts?: { manual: boolean?, seed: number? })   idempotent
	Game.tick(dt)       Guard (each system pcall-wrapped; errors count in stats.errors)
	Game.Test           headless hooks (contract §10); build step 2 ships the flight subset:
		boot(seed?)  add(name, { pos }?)  remove(h)  run(seconds, dt?)  events(h, kind?)  place(h, pos, vel?)
		pos(h)  fly(h, input, seconds, dt?)  state(h)  dash(h, dir)  guard(h, displacement, dt)  stats()  anchors()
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
local Blockout = require(script.Blockout)

local Game = {}

local started = false

-- world ------------------------------------------------------------------------------------------------------
local function buildWorld(): Instance
	local server = ServerScriptService:FindFirstChild("Server")
	local mod = server and server:FindFirstChild("World")
	local world: Instance? = nil
	if mod and mod:IsA("ModuleScript") then
		local ok, res = pcall(function()
			return (require(mod) :: any).Build()
		end)
		if ok and typeof(res) == "Instance" then
			world = res
		elseif not ok then
			warn("[Game] World.Build failed: " .. tostring(res))
		end
	end
	-- fills only what is missing (the whole grey box when there is no World yet)
	return Blockout.ensure(world)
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

-- where a pigeon belongs for its state (step 2: everyone is free = the lobby balcony)
local function homeOf(_h: any): Vector3
	return Ctx.anchors.lobbySpawn
end

local function placeCF(h: any): CFrame
	local p = homeOf(h)
	return CFrame.lookAt(p, p + Vector3.new(0, 0, -1))
end

-- kit hooks ----------------------------------------------------------------------------------------------------
local function onJoin(h: any)
	Actors.ensure(h)
	Pigeons.setup(h)
end

local function onLeave(h: any)
	Actors.remove(h)
	Guard.forget(h)
	Pigeons.forget(h)
end

local function onCharacter(h: any, char: Model)
	Actors.ensure(h)
	Character.onCharacter(h, char, placeCF(h))
	Guard.teleported(h, homeOf(h))
end

-- tick -----------------------------------------------------------------------------------------------------------
local function guarded(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if not ok then
		Ctx.stats.errors += 1
		warn("[Game] " .. name .. ": " .. tostring(err))
	end
end

function Game.tick(dt: number)
	guarded("Guard", function()
		Guard.step(dt)
	end)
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
	resolveAnchors(buildWorld())
	Character.buildStarter()
	Guard.home = homeOf
	local hooks = { onJoin = onJoin, onLeave = onLeave, onCharacter = onCharacter }
	local cfg = KitConfig.build(hooks)
	Kit.Net.on("Dash", function(h: any, dir: Vector3): any
		local ok, why = Pigeons.dash(h, dir)
		return if ok then "ok" else why
	end)
	if Ctx.manual then
		Kit.Test.start(cfg)
		Assets.folder()
		Assets.fallbackNow()
	else
		Kit.Start(cfg)
		Assets.changed.Event:Connect(function(key: string)
			if key == "Pigeon" then
				Character.redressAll()
			end
		end)
		Assets.Start()
		RunService.Heartbeat:Connect(Game.tick)
	end
end

-- test hooks (contract §10) ---------------------------------------------------------------------------------------
local T = {}
Game.Test = T

function T.boot(seed: number?)
	if not started then
		Game.Start({ manual = true, seed = seed })
	end
	Kit.Test.reset()
	Actors.reset()
	Guard.reset()
	Pigeons.reset()
	Ctx.resetStats()
	Ctx.rng = Random.new(seed or 3)
end

function T.add(name: string, opts: { pos: Vector3? }?): any
	local h = Kit.Test.addFake(name)
	Actors.ensure(h)
	if h.attrs.Role == nil then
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
	for _, e in Kit.Test.outbox(h, "GameEvent") do
		local p = e.payload or e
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

-- fly a fake with the real Flight rules (free zone, free bounds); returns the body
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
	return {
		state = Pigeons.state(h),
		role = h.attrs.Role,
		dash = { charges = d.charges, nextAt = d.nextAt, max = d.max, cooldown = d.cooldown },
		score = Kit.Score.get and Kit.Score.get(h) or 0,
	}
end

function T.dash(h: any, dir: Vector3): (boolean, string?)
	local ok, res = Kit.Test.remote(h, "Dash", dir)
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

return Game
