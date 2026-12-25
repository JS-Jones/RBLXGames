--!strict
--[[
	Game: Coo & Carry, server wiring (contract §3, §11). Builds the World (world-builder; a flat stub when the World
	module isn't in yet), the StarterCharacter, starts the Kit, wires the remotes and runs one fixed-order tick
	(live: Heartbeat; tests: Game.Test.run): Actors -> Guard -> Birds -> Market -> Mail -> Intro -> Loose -> Snatch ->
	Hawks -> Npcs -> Orders -> Stream, each pcall-wrapped. G4: loose crates, hawks, the Snatch, Postbirds, the stream. Built so far: G1a (the flyable bird), G2 (market, Flash, Pay, Profile, BUY, the chute, upgrades via
	Kit Shop K8), G3 (mail: boards, tubes, parcels, replies, arcs; the intro; hints; GameSync).

	Game.Start(opts?: { manual: boolean?, seed: number? })   idempotent
	Game.tick(dt)
	Game.Test   headless hooks (contract §11):
		boot(seed?)  add(name, opts?)  remove(h)  rejoin(id, name?)  run(seconds, dt?)  now()  events(h, kind?)  clear(h)
		place(h, pos, vel?, heading?)  pos(h)  fly(h, input, seconds, opts?)  flyUntil(h, input, cond, maxSeconds, opts?)
		mods(h, pos?, heading?)  stamina(h)  dash(h, dir?)  guard(h, dist, dt)  seedCargo(h, cargo)  setTier(h, kind, n)
		state(h)  stats()  world()  settleLoaded(h) (onJoin for a bird out before its data)
		perch(h, padId)  buy(h, n)  upgrade(h, itemId)  market()  setPile(g, n)  setBubble(town, g, n)
		forceFlash(town, good, secs?)  flash()  died(h)  credit(h, n)  setCoins(h, n)  trip(h, from, to, opts?)
		G3: take(h, slot)  returnLetter(h, tube)  introDone(h)  hintSeen(h, id)  sync(h)  (exact remote paths)
		    offer(h, boardId, spec, slot?)  offers(h, boardId)  tube(h)  arcs(h)  mail(h)  deliver(h, tube)
		    give(h, spec)  intro(h) (begin)  sill(rid)
		Dive: fly(h, { move, flap, flapPressed, dive = true }, ...) dives (sets Diving like the remote)  dive(h, on) (the remote)
	G5: simulateSession(names, seed, opts?)  home(h)  plot(h)  homeOwners()  forceOrder(town?, good?, secs?)  order()  endOrder()  enable("orders") (the Kit Events schedule)
	G4: move(h, pos, vel?) (keeps the ring)  enable("npcs" | "hawks", on?)  snatch(h, key)  key(h)  setLag(h, s)  popTop(h, n?, cause?, opts?)  loose()  spawnLoose(spec)  hawks()
		    forceDive(key, opts?)  diveLog()  clientError(h, line)  beacon()  npcs()  npc(key)  npcCounts()  lunges()  stream()
		add(name, opts): opts.introDone == false starts the intro (fakes skip it by default: introDone = true)
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local RunService = game:GetService("RunService")

local Kit = require(ReplicatedStorage.Lib.Kit.Server) :: any
local Config = require(ReplicatedStorage.Shared.Config)
local Flight = require(ReplicatedStorage.Shared.Flight)
local Sky = require(ReplicatedStorage.Shared.Sky)
local Cargo = require(ReplicatedStorage.Shared.Cargo)

local Ctx = require(script.Ctx)
local Actors = require(script.Actors)
local Guard = require(script.Guard)
local Character = require(script.Character)
local Assets = require(script.Assets)
local Birds = require(script.Birds)
local KitConfig = require(script.KitConfig)
local Pay = require(script.Pay)
local Orders = require(script.Orders)
local Market = require(script.Market)
local Profile = require(script.Profile)
local Mail = require(script.Mail)
local Intro = require(script.Intro)
local MailRules = require(ReplicatedStorage.Shared.MailRules)
local Who = require(script.Who)
local Loose = require(script.Loose)
local Hawks = require(script.Hawks)
local Snatch = require(script.Snatch)
local Npcs = require(script.Npcs)
local Stream = require(script.Stream)
local Beacon = require(script.Beacon)
local Home = require(script.Home)
local Bots = require(script.Bots)
local Full = require(script.Full)
local Crumbs = require(script.Crumbs)

local Game = {}

local started = false

-- world ------------------------------------------------------------------------------------------------------
-- a flat stub so flight can be tested before the world-builder's World lands (never used once World exists)
local function stubWorld(): Instance
	local existing = workspace:FindFirstChild("World")
	if existing then
		return existing
	end
	local world = Instance.new("Model")
	world.Name = "World"
	local solid = Instance.new("Folder")
	solid.Name = "Solid"
	solid.Parent = world
	local half = Config.Flight.GroundHalf
	local grass = (require(ReplicatedStorage.Shared.Theme) :: any).Colors.Meadow
	-- 3 x 3 slabs (a part is at most 2,048 studs on a side)
	local tile = half * 2 / 3
	for ix = -1, 1 do
		for iz = -1, 1 do
			local p = Instance.new("Part")
			p.Name = "Ground"
			p.Anchored = true
			p.Size = Vector3.new(tile, 4, tile)
			p.Position = Vector3.new(ix * tile, -2, iz * tile)
			p.Material = Enum.Material.Grass
			p.Color = grass
			p.TopSurface = Enum.SurfaceType.Smooth
			p.Parent = solid
		end
	end
	world.Parent = workspace
	return world
end

local function buildWorld(meshes: boolean): Instance
	local server = ServerScriptService:FindFirstChild("Server")
	local mod = server and server:FindFirstChild("World")
	if mod and mod:IsA("ModuleScript") then
		local ok, res = pcall(function()
			return (require(mod) :: any).Build({ meshes = meshes })
		end)
		if ok and typeof(res) == "Instance" then
			return res
		end
		warn("[Game] World.Build failed, using the flat stub: " .. tostring(res))
	end
	return stubWorld()
end

local function resolveWorld(world: Instance)
	Ctx.world = world
	Ctx.resetParams()
	local solid = world:FindFirstChild("Solid")
	if solid then
		for _, d in solid:GetDescendants() do
			if d:IsA("BasePart") then
				d.CollisionGroup = "Solid"
			end
		end
	end
end

local function spawnCF(h: any): CFrame
	local cf = if Kit.Store.isLoaded(h) then Intro.spawnFor(h) else Sky.spawn()
	return cf + Vector3.new(0, Config.Birds.SpawnUp, 0)
end

local function lookOpts(h: any): Character.LookOpts
	local tubes = Config.Satchel[Birds.tier(h, "satchel")].tubes
	return { tubes = tubes, fledgling = h.attrs.Fledgling == true }
end

-- kit hooks ----------------------------------------------------------------------------------------------------
-- the data just loaded and the bird is already out: it spawned at the intro basket (spawnCF before the load), so a
-- returning player is moved to their roost perch (QA Q6); a new player starts the intro where they are
local function settleLoaded(h: any)
	if not Intro.pending(h) then
		local cf = spawnCF(h)
		Actors.setPos(h, cf.Position, Vector3.zero, cf.LookVector)
		Ctx.emit(h, "snap", { pos = cf.Position })
		Guard.teleported(h, cf.Position)
	end
	Intro.onReady(h)
end

local function onJoin(h: any)
	Profile.onJoin(h)
	if Kit.Handles.character(h) then
		settleLoaded(h)
	end
end

local function onLeave(h: any)
	-- leaving never drops cargo (advice 1): it stays in the saved blob
	Profile.onLeave(h)
	Home.onLeave(h)
	Full.forget(h)
	Orders.forget(h)
	Mail.forget(h)
	Crumbs.forget(h)
	Intro.forget(h)
	Snatch.forget(h)
	Beacon.onLeave(h)
	Market.forget(h)
	Actors.remove(h)
	Guard.forget(h)
	Birds.forget(h)
end

local function onCharacter(h: any, char: Model)
	Actors.ensure(h)
	local cf = spawnCF(h)
	Character.onCharacter(h, char, cf, lookOpts(h))
	Guard.teleported(h, cf.Position)
	if Profile.ready(h) then
		Intro.onReady(h)
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.Died:Connect(function()
			pcall(Birds.onDied, h)
		end)
	end
end

-- tick -----------------------------------------------------------------------------------------------------------
local warnedKeys: { [string]: boolean } = {}

local function guarded(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if not ok then
		Ctx.stats.errors += 1
		if not warnedKeys[name] then
			warnedKeys[name] = true
			warn("[Game] " .. name .. ": " .. tostring(err))
		end
	end
end

function Game.tick(dt: number)
	local now = Ctx.now()
	guarded("Actors", function()
		Actors.sample(now)
	end)
	guarded("Guard", function()
		Guard.step(dt)
	end)
	guarded("Birds", function()
		Birds.step(now, dt)
	end)
	guarded("Market", function()
		Market.step(now, dt)
	end)
	guarded("Mail", function()
		Mail.step(now, dt)
	end)
	guarded("Intro", function()
		Intro.step(now, dt)
	end)
	guarded("Home", function()
		Home.step(now)
	end)
	guarded("Full", function()
		Full.step(now, dt)
	end)
	guarded("Loose", function()
		Loose.step(now, dt)
	end)
	guarded("Crumbs", function()
		Crumbs.step(now, dt)
	end)
	guarded("Snatch", function()
		Snatch.step(now, dt)
	end)
	guarded("Hawks", function()
		Hawks.step(now, dt)
	end)
	guarded("Npcs", function()
		Npcs.step(now, dt)
	end)
	guarded("Orders", function()
		Orders.step(now)
	end)
	guarded("Stream", function()
		Stream.step(now, dt)
	end)
	guarded("Beacon", function()
		Beacon.step(dt)
	end)
end

-- K8: upgrades only in order, only perched at a Post Board (a town's Post Office counter) or Gus's counter
local function canBuy(h: any, item: any): (boolean, string?)
	local kind, n = string.match(tostring(item.id), "^(%a+)(%d+)$")
	if kind == "satchel" or kind == "wings" or kind == "roost" then
		if not Profile.ready(h) then
			return false, "loading"
		end
		if Birds.tier(h, kind) ~= (tonumber(n) or 0) - 1 then
			return false, "tier"
		end
		local pad = h.attrs.PerchAt
		if type(pad) ~= "string" or not (string.match(pad, "%.Board$") or pad == "Roost.Counter") then
			return false, "perch"
		end
	end
	return true, nil
end

local function onBuy(h: any, item: any)
	Birds.publish(h)
	if item.kind == "roost" then
		Home.refresh(h)
	end
	Ctx.emit(h, "upgraded", { id = item.id, kind = item.kind })
end

local function result(ok: boolean, why: string?): string
	if not ok then
		Ctx.stats.rejected += 1
	end
	return if ok then "ok" else (why or "no")
end

function Game.Start(opts: { manual: boolean?, seed: number? }?)
	if started then
		return
	end
	started = true
	local o = opts or {}
	Ctx.manual = o.manual == true
	Ctx.setSeed(o.seed or os.time())
	Character.registerGroups()
	Ctx.S.Beacon = Beacon -- the Guard writes its flags into the error log
	Character.buildStarter() -- before the world: the first player must never spawn as a default avatar
	resolveWorld(buildWorld(not Ctx.manual))
	Guard.home = function(h: any): Vector3
		return spawnCF(h).Position
	end
	Ctx.S.redress = function(h: any)
		if h.player then
			Character.redress(h.player, lookOpts(h))
		end
	end
	local cfg = KitConfig.build({ onJoin = onJoin, onLeave = onLeave, onCharacter = onCharacter }, { canBuy = canBuy, onBuy = onBuy })
	Kit.Net.on("Dash", function(h: any, dir: Vector3): any
		if not Profile.ready(h) then
			return result(false, "loading")
		end
		return result(Birds.dash(h, dir))
	end)
	Kit.Net.on("Buy", function(h: any, n: number): any
		if not Profile.ready(h) then
			return result(false, "loading")
		end
		local ok, res = Market.buy(h, n)
		if not ok then
			-- the panel says why: "perch" | "full" (no room) | "funds" (coins) | "soldout" | "bad"
			Ctx.emit(h, "buyFail", { reason = res })
		end
		return result(ok, if ok then nil else res)
	end)
	Kit.Net.on("TakeLetter", function(h: any, slot: number): any
		if not Profile.ready(h) then
			return result(false, "loading")
		end
		return result(Mail.take(h, slot))
	end)
	Kit.Net.on("ReturnLetter", function(h: any, tube: number): any
		if not Profile.ready(h) then
			return result(false, "loading")
		end
		return result(Mail.returnLetter(h, tube))
	end)
	Kit.Net.on("IntroDone", function(h: any): any
		if not Profile.ready(h) then
			return result(false, "loading")
		end
		return result(Intro.skip(h))
	end)
	Kit.Net.on("HintSeen", function(h: any, id: string): any
		if not Profile.ready(h) then
			return result(false, "loading")
		end
		return result(Intro.hintSeen(h, id))
	end)
	Kit.Net.on("GameSync", function(h: any): any
		if not Profile.ready(h) then
			return { loading = true }
		end
		local snap = Mail.sync(h)
		local d = Kit.Store.get(h)
		local g = d and d.game or {}
		snap.hintsSeen = table.clone(g.hintsSeen or {})
		snap.introDone = g.introDone == true
		snap.intro = Intro.running(h)
		snap.stats = table.clone(g.stats or {})
		snap.cargo = Birds.cargo(h)
		snap.crumbs = Crumbs.sync(h) -- decision 47: your taken crumbs { taken = { [id]: backAt }, n }
		return snap
	end)
	-- the client error beacon (no Profile.ready gate: a client may fail before it loads)
	Kit.Net.on("ClientError", function(h: any, line: string): any
		return result(Beacon.report(h, line), "limited")
	end)
	Kit.Net.on("Dive", function(h: any, on: boolean): any
		if not Profile.ready(h) then
			return result(false, "loading")
		end
		return result(Birds.setDiving(h, on))
	end)
	Kit.Net.on("Unstuck", function(h: any): any
		if not Profile.ready(h) then
			return result(false, "loading")
		end
		return result(Home.unstuck(h))
	end)
	Kit.Net.on("Home", function(h: any): any
		if not Profile.ready(h) then
			return result(false, "loading")
		end
		return result(Home.request(h))
	end)
	Kit.Net.on("Snatch", function(h: any, target: string): any
		if not Profile.ready(h) then
			return result(false, "loading")
		end
		return result(Snatch.request(h, target))
	end)
	Home.Start()
	Orders.Start()
	Market.Start()
	Mail.Start()
	Intro.Start()
	Loose.Start()
	Crumbs.Start()
	Hawks.Start()
	Snatch.Start()
	Npcs.Start()
	Stream.Start()
	if Ctx.manual then
		Kit.Test.start(cfg)
		Assets.folder()
		Assets.fallbackNow()
	else
		Kit.Start(cfg)
		Assets.changed.Event:Connect(function(key: string)
			if key == "Pigeon" then
				for _, h in Ctx.handles() do
					Ctx.S.redress(h)
				end
			end
		end)
		Assets.Start()
		RunService.Heartbeat:Connect(Game.tick)
	end
end

-- test hooks (contract §11) ---------------------------------------------------------------------------------------
local T = {}
Game.Test = T

local stam: { [number]: Flight.Stamina } = {}

function T.boot(seed: number?)
	if not started then
		Game.Start({ manual = true, seed = seed })
	end
	Kit.Test.reset()
	Ctx.flags.npcs = false
	Ctx.flags.hawks = false
	Ctx.flags.stream = false
	Ctx.flags.orders = false
	Actors.reset()
	Guard.reset()
	Birds.reset()
	Profile.reset()
	Home.reset()
	Full.reset()
	Ctx.resetStats()
	Ctx.setSeed(seed or 3)
	table.clear(stam)
	Sky.reset()
	Orders.reset()
	Market.reset()
	Mail.reset()
	Intro.reset()
	Loose.reset()
	Crumbs.reset()
	Hawks.reset()
	Snatch.reset()
	Npcs.reset()
	Stream.reset()
	Beacon.reset()
end

-- the onJoin step for a bird that spawned before its data loaded (fakes have no character, so tests call it)
function T.settleLoaded(h: any)
	settleLoaded(h)
end

function T.world(): Instance?
	return Ctx.world
end

function T.setTier(h: any, kind: string, n: number)
	Kit.Store.update(h, function(d: any)
		for k = 2, 8 do
			d.shop.owned[kind .. k] = if k <= n then true else nil
		end
	end)
	Birds.publish(h)
	if kind == "roost" then
		Home.refresh(h)
	end
end

function T.seedCargo(h: any, c: { any })
	Birds.setCargo(h, c)
end

function T.add(name: string, opts: { pos: Vector3?, satchel: number?, wings: number?, cargo: { any }?, fledged: boolean?, id: number? }?): any
	local o = opts or {}
	local h = Kit.Test.addFake(name, o.id)
	Actors.ensure(h)
	if not Profile.ready(h) then
		Profile.onJoin(h)
	end
	if o.satchel then
		T.setTier(h, "satchel", o.satchel)
	end
	if o.wings then
		T.setTier(h, "wings", o.wings)
	end
	if o.fledged then
		Kit.Store.update(h, function(d: any)
			d.game.fledged = true
		end)
		Birds.publish(h)
	end
	if o.cargo then
		T.seedCargo(h, o.cargo)
	end
	if (o :: any).introDone == false then
		Intro.onReady(h)
	elseif Intro.pending(h) then
		Kit.Store.update(h, function(d: any)
			d.game.introDone = true
		end)
	end
	if o.pos then
		Actors.setPos(h, o.pos)
	end
	return h
end

function T.remove(h: any)
	Kit.Test.removeFake(h)
	onLeave(h)
end

function T.rejoin(id: number, name: string?): any
	local h = Kit.Test.addFake(name or "Rejoin", id)
	Actors.ensure(h)
	if not Profile.ready(h) then
		Profile.onJoin(h)
	end
	Intro.onReady(h)
	return h
end

function T.run(seconds: number, dt: number?)
	local step = dt or 0.1
	local n = math.max(1, math.floor(seconds / step + 0.5))
	for _ = 1, n do
		Kit.Test.step(step)
		Game.tick(step)
	end
end

function T.now(): number
	return Ctx.now()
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

function T.clear(h: any)
	Kit.Test.clearOutbox(h)
end

function T.place(h: any, pos: Vector3, vel: Vector3?, heading: Vector3?)
	Actors.setPos(h, pos, vel)
	stam[h.id] = nil -- a placed bird starts on a full stamina bar
	local b = Actors.body(h)
	if b and heading then
		local nb = table.clone(b)
		local f = Vector3.new(heading.X, 0, heading.Z)
		nb.heading = if f.Magnitude > 1e-3 then f.Unit else b.heading
		nb.grounded = false
		Actors.setBody(h, nb)
	end
end

function T.pos(h: any): Vector3?
	return Actors.pos(h)
end

function T.body(h: any): Flight.Body?
	return Actors.body(h)
end

function T.stamina(h: any): Flight.Stamina
	local s = stam[h.id]
	if not s then
		s = { value = Flight.staminaMax(h.attrs.Wings), puffed = false }
		stam[h.id] = s
	end
	return s :: Flight.Stamina
end

function T.mods(h: any, pos: Vector3?, heading: Vector3?): Flight.Mods
	local b = Actors.body(h)
	return Flight.live(function(k: string): any
		return h.attrs[k]
	end, Ctx.now(), pos or (b and b.pos), heading or (b and b.heading), { puffed = T.stamina(h).puffed })
end

-- steps a fake's virtual body exactly like the client Pilot (mods from attrs + Sky, stamina, ground); also runs the
-- game tick so zone / perch / sea and the Guard see the flight. opts = { dt = 1/30, tick = true }
local function stepFake(h: any, input: Flight.Input, dt: number, first: boolean)
	local a = Actors.ensure(h)
	local b = a.body or Flight.body(spawnCF(h).Position)
	local s = T.stamina(h)
	local m = T.mods(h, b.pos, b.heading)
	local diving = (input :: any).dive == true
	if diving ~= (h.attrs.Diving == true) then
		Birds.setDiving(h, diving) -- what the client's Dive remote does
	end
	local inp = { move = input.move, flap = input.flap, flapPressed = input.flapPressed and first, dive = diving }
	local climbing = (inp.flap or inp.flapPressed) and not m.noFlap and not diving and (m.lift or 0) <= 0 -- thermals are free
	stam[h.id] = Flight.stamina(s, climbing, tonumber(h.attrs.Fill) or 0, tonumber(h.attrs.StaminaMax) or Flight.staminaMax(1), dt)
	a.body = Flight.step(b, inp, m, dt, nil, Sky.groundY(b.pos.X, b.pos.Z) + Config.Flight.RootSize / 2)
end

function T.fly(h: any, input: Flight.Input, seconds: number, opts: { dt: number?, tick: boolean? }?): Flight.Body
	local o = opts or {}
	local dt = o.dt or 1 / 30
	local t = 0
	local first = true
	while t < seconds - 1e-6 do
		stepFake(h, input, dt, first)
		first = false
		t += dt
		if o.tick ~= false then
			Kit.Test.step(dt)
			Game.tick(dt)
		end
	end
	return Actors.body(h) :: Flight.Body
end

function T.flyUntil(h: any, input: Flight.Input, cond: (Flight.Body) -> boolean, maxSeconds: number, opts: { dt: number?, tick: boolean? }?): (number?, Flight.Body)
	local o = opts or {}
	local dt = o.dt or 1 / 30
	local t = 0
	local first = true
	while t < maxSeconds do
		stepFake(h, input, dt, first)
		first = false
		t += dt
		if o.tick ~= false then
			Kit.Test.step(dt)
			Game.tick(dt)
		end
		local b = Actors.body(h) :: Flight.Body
		if cond(b) then
			return t, b
		end
	end
	return nil, Actors.body(h) :: Flight.Body
end

function T.dive(h: any, on: boolean): (boolean, any)
	return Kit.Test.remote(h, "Dive", on)
end

function T.dash(h: any, dir: Vector3?): (boolean, any)
	return Kit.Test.remote(h, "Dash", dir or Vector3.zero)
end

function T.guard(h: any, dist: any, dt: number, opts: { lane: boolean?, dive: boolean? }?): number
	return Guard.feed(h, dist, dt, opts)
end

function T.state(h: any): { [string]: any }
	local c = Birds.cargo(h)
	return {
		coins = Kit.Currency.balance(h),
		satchel = Birds.tier(h, "satchel"),
		wings = Birds.tier(h, "wings"),
		roost = Birds.tier(h, "roost"),
		cargo = c,
		tower = h.attrs.Tower,
		load = Cargo.weight(c),
		cap = Birds.cap(h),
		zone = h.attrs.Zone,
		perch = h.attrs.PerchAt,
		fledgling = h.attrs.Fledgling == true,
		dizzyUntil = tonumber(h.attrs.DizzyUntil) or 0,
		dashNextAt = tonumber(h.attrs.DashNextAt) or 0,
		ruffledUntil = tonumber(h.attrs.RuffledUntil) or 0,
		tube = Mail.tube(h),
		arcs = Mail.arcs(h),
		stats = (Kit.Store.get(h) or { game = {} }).game.stats,
	}
end

function T.stats(): { [string]: number }
	return table.clone(Ctx.stats)
end

-- G2 hooks ---------------------------------------------------------------------------------------------------
-- puts the bird on a perch pad (still) and steps until PerchAt shows it; false if the pad doesn't exist
function T.perch(h: any, padId: string): boolean
	local p = Sky.pads()[padId]
	if not p then
		return false
	end
	T.place(h, p + Vector3.new(0, 1, 0), Vector3.zero)
	T.run(0.1, 0.05)
	return h.attrs.PerchAt == padId
end

function T.buy(h: any, n: number): (boolean, any)
	return Kit.Test.remote(h, "Buy", n)
end

function T.upgrade(h: any, itemId: string): any
	return Kit.Test.action(h, "Buy", itemId)
end

function T.market(): { [string]: any }
	local lv = Market.levels()
	return { piles = lv.piles, bubbles = lv.bubbles, flash = Orders.flash() }
end

function T.setPile(g: string, n: number)
	Market.setPile(g, n)
end

function T.setBubble(town: string, g: string, n: number)
	Market.setBubble(town, g, n)
end

function T.forceFlash(town: string, g: string, secs: number?): boolean
	return Orders.forceFlash(town, g, secs)
end

function T.flash(): any
	return Orders.flash()
end

-- G5: HOME and plots
function T.home(h: any): (boolean, any)
	return Kit.Test.remote(h, "Home")
end

-- Roblox's Reset button = Unstuck (the exact remote path)
function T.unstuck(h: any): (boolean, any)
	return Kit.Test.remote(h, "Unstuck")
end

function T.plot(h: any): number
	return Home.plot(h)
end

function T.homeOwners(): { [number]: number }
	return Home.owners()
end

-- G5: the session sim (Game/Bots): bots on the real systems; see Bots.session for opts and the result
function T.simulateSession(names: { string }, seed: number, opts: { [string]: any }?): { [string]: any }
	return Bots.session(T, names, seed, opts)
end

-- G5: Big Order
function T.forceOrder(town: string?, g: string?, seconds: number?): boolean
	return Orders.forceOrder(town, g, seconds)
end

function T.order(): any
	return Orders.big()
end

function T.endOrder()
	Orders.endOrder("test")
end

function T.died(h: any)
	Birds.onDied(h)
end

function T.setCoins(h: any, n: number)
	Pay.spend(h, Pay.balance(h))
	if n > 0 then
		T.credit(h, n)
	end
end

function T.credit(h: any, n: number)
	Pay.credit(h, "test", { { key = "Test", amount = n } }, { silent = true })
end

-- one trade trip by the exact remote paths: perch at from's stall, FILL, perch at to's chute until the chute stops
-- (flight time is not simulated here; 100 sims do that). Returns { cost, pay, bought, sold }
function T.trip(h: any, from: string, to: string, opts: { maxSeconds: number? }?): { [string]: number }
	local c0 = Pay.balance(h)
	assert(T.perch(h, from .. ".Stall"), "no stall pad for " .. from)
	local ok, res = T.buy(h, 0)
	local bought = if ok and res == "ok" then Cargo.units(Birds.cargo(h)) else 0
	local c1 = Pay.balance(h)
	assert(T.perch(h, to .. ".Chute"), "no chute pad for " .. to)
	local t = 0
	local maxS = (opts and opts.maxSeconds) or 30
	local before = Cargo.units(Birds.cargo(h))
	while t < maxS do
		T.run(0.12, 0.04)
		t += 0.12
		local now = Cargo.units(Birds.cargo(h))
		if now == before and t > 0.5 then
			break
		end
		before = now
	end
	local c2 = Pay.balance(h)
	return { cost = c0 - c1, pay = c2 - c1, bought = bought, sold = bought - Cargo.units(Birds.cargo(h)) }
end

-- G3 hooks (mail, intro) -------------------------------------------------------------------------------------
function T.take(h: any, slot: number): (boolean, any)
	return Kit.Test.remote(h, "TakeLetter", slot)
end

function T.returnLetter(h: any, tube: number): (boolean, any)
	return Kit.Test.remote(h, "ReturnLetter", tube)
end

function T.introDone(h: any): (boolean, any)
	return Kit.Test.remote(h, "IntroDone")
end

function T.hintSeen(h: any, id: string): (boolean, any)
	return Kit.Test.remote(h, "HintSeen", id)
end

function T.sync(h: any): (boolean, any)
	return Kit.Test.remote(h, "GameSync")
end

function T.offer(h: any, boardId: string, spec: { [string]: any }, slot: number?): any
	return Mail.offer(h, boardId, spec, slot)
end

function T.offers(h: any, boardId: string): { any }
	return Mail.view(h, boardId)
end

function T.tube(h: any): { any }
	return Mail.tube(h)
end

function T.arcs(h: any): { [string]: any }
	return Mail.arcs(h)
end

function T.mail(h: any): { [string]: any }
	return Mail.sync(h)
end

function T.give(h: any, spec: { [string]: any }): any
	return Mail.give(h, spec)
end

function T.intro(h: any)
	Intro.begin(h)
end

function T.sill(rid: string): Vector3?
	return MailRules.sill(rid)
end

-- flies (teleports) the bird onto the tube letter's sill and steps until it's delivered; returns the
-- "delivered" event data (nil if it didn't deliver)
function T.deliver(h: any, tube: number): any
	local l = Mail.tube(h)[tube]
	if not l then
		return nil
	end
	local sill = MailRules.sill(l.to) :: Vector3
	local before = #T.events(h, "delivered")
	T.place(h, sill, Vector3.zero)
	T.run(0.1, 0.05)
	local ev = T.events(h, "delivered")
	if #ev > before then
		return ev[#ev][2]
	end
	return nil
end

-- G4 hooks (loose, hawks, snatch, Postbirds, stream) ----------------------------------------------------------
-- turns on what tests boot without: "npcs" (Postbirds), "hawks" (dive scheduling), "stream" (the Actors remote)
function T.enable(name: string, on: boolean?)
	(Ctx.flags :: any)[name] = on ~= false
end

-- moves a fake (or Postbird) body WITHOUT clearing its position ring (swept tests), velocity optional
function T.move(h: any, pos: Vector3, vel: Vector3?)
	local b = Actors.body(h)
	if b then
		local nb = table.clone(b)
		nb.pos = pos
		nb.vel = vel or Vector3.zero
		local f = Vector3.new(nb.vel.X, 0, nb.vel.Z)
		if f.Magnitude > 0.5 then
			nb.heading = f.Unit
		end
		Actors.setBody(h, nb)
	end
end

function T.key(h: any): string
	return Who.key(h)
end

function T.setLag(h: any, seconds: number?)
	Actors.setLag(h, seconds)
end

function T.snatch(h: any, target: string): (boolean, any)
	return Kit.Test.remote(h, "Snatch", target)
end

function T.popTop(h: any, n: number?, cause: string?, opts: { [string]: any }?): { any }
	return Who.popTop(h, n or 1, cause or "test", opts)
end

function T.loose(): { any }
	return Loose.items()
end

-- crumb trails (decision 47)
function T.crumbs(h: any): { [string]: any }
	return Crumbs.sync(h)
end

function T.spawnLoose(spec: { [string]: any }): any
	return Loose.spawn(spec)
end

function T.hawks(): { any }
	return Hawks.list()
end

function T.clientError(h: any, line: string): (boolean, any)
	return Kit.Test.remote(h, "ClientError", line)
end

function T.beacon(): { any }
	return Beacon.ring
end

function T.diveLog(): { any }
	return Hawks.log()
end

function T.forceDive(key: string, opts: { hit: boolean? }?): number?
	return Hawks.forceDive(key, opts)
end

function T.npcs(): { any }
	return Npcs.list()
end

function T.npc(key: string): any
	return Npcs.get(key)
end

function T.npcCounts(): { [string]: number }
	return Npcs.counts()
end

function T.lunges(): { any }
	return Snatch.lunges()
end

function T.stream(): { any }
	return Stream.snapshot()
end

return Game
