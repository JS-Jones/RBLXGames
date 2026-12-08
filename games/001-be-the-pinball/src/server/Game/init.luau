--!strict
--[[
	Game: every server system for Be the Pinball: Ghost Rex (design/contract.md 5, 12.4). Owner: gameplay-engineer WP-Server.

	Game.Start()       remotes, GameState, Save, Registry, Social, Boards, Cycle; one Heartbeat calling Game.Step. Idempotent.
	Game.Step(dt)      one server tick: TableRules, Potions, Nest, Ghosts (Ghost.AiHz), Rex, Crown, Cycle, the streams
	                   (OrbStream at Net.OrbStreamHz, GhostStream at Ghost.StreamHz) and 1 Hz attributes. Each subsystem
	                   is pcall-wrapped: an error warns at most once per 10 s per system and never stops the others.
	Game.Test          headless hooks (contract 12.4), no players needed:
		Test.Init({ seed?, ambient? })    fake clock at 0, everything reset, no Heartbeat (ambient = false: no auto ghosts)
		Test.AddFake({ name?, gamesPlayed?, data? }) -> PState      Test.Remove(ps, "Leave" | "Shutdown")
		Test.Advance(seconds, dt?)        steps the fake clock and Game.Step (default dt 0.05); yields to the watchdog
		Test.Report(ps, x, y, vx?, vy?, state?, strict?) -> boolean  a ball report at Clock.now() (places the ball;
		                                  strict = true also applies the movement check)
		Test.Play(ps, kind, ...) -> (ok, reason)   the Play remote's path (a missing t defaults to now)
		Test.Hub(ps, action, arg?) -> HubResult    Test.Outbox(ps, name?)   Test.ClearOutbox(ps)
		Test.StartGame(ps)                EnterRound, Launch, ball in Play at (0, 150)
		Test.StartRound() Test.EndRound() Test.RoundState() Test.EnterRound(ps) Test.Balls(ps) -> (attr, stat)   (rev 4)
		Test.SetSize(ps, size, seconds?)  Test.SetCycleTime(t)   Test.SpawnGhost(opts) -> id   Test.PlaceRex(x, y, revealed?)
		Test.SetFriends(a, b, friends)    Test.Snapshot(ps)      Test.Frame(ps) -> { GhostSample }
		Test.SimulateCycle({ players?, seconds?, game1Fakes?, script? }) -> CycleReport
		Test.Sys                          every system module (Rarity, Economy, NextGoal, Daily, Save, ...)
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local HuntWire = require(ReplicatedStorage.Shared.HuntWire)
local Protocol = require(ReplicatedStorage.Shared.Protocol)

local Sys = require(script.Sys)
local Clock = require(script.Clock)
local RateLimit = require(script.RateLimit)
local Registry = require(script.Registry)
local Net = require(script.Net)
local Track = require(script.Track)
local Save = require(script.Save)
local Score = require(script.Score)
local TableRules = require(script.TableRules)
local Rarity = require(script.Rarity)
local Economy = require(script.Economy)
local Collection = require(script.Collection)
local Ghosts = require(script.Ghosts)
local Rex = require(script.Rex)
local Potions = require(script.Potions)
local Nest = require(script.Nest)
local Lantern = require(script.Lantern)
local Shop = require(script.Shop)
local Daily = require(script.Daily)
local NextGoal = require(script.NextGoal)
local Social = require(script.Social)
local Onboarding = require(script.Onboarding)
local Cycle = require(script.Cycle)
local Crown = require(script.Crown)
local Podium = require(script.Podium)
local Boards = require(script.Boards)
local Hub = require(script.Hub)
local Geo = require(script.Geo)
local Lobby = require(script.Lobby)
local Pvp = require(script.Pvp)

type PState = Registry.PState

Sys.Net = Net
Sys.Pvp = Pvp
Sys.Track = Track
Sys.Save = Save
Sys.Score = Score
Sys.TableRules = TableRules
Sys.Rarity = Rarity
Sys.Economy = Economy
Sys.Collection = Collection
Sys.Ghosts = Ghosts
Sys.Rex = Rex
Sys.Potions = Potions
Sys.Nest = Nest
Sys.Lantern = Lantern
Sys.Shop = Shop
Sys.Daily = Daily
Sys.NextGoal = NextGoal
Sys.Social = Social
Sys.Onboarding = Onboarding
Sys.Cycle = Cycle
Sys.Crown = Crown
Sys.Podium = Podium
Sys.Boards = Boards
Sys.Hub = Hub
Sys.Registry = Registry
Sys.Clock = Clock
Sys.Geo = Geo

local Game = {}

local started = false
local live = false
local heartbeat: RBXScriptConnection? = nil
local lastWarn: { [string]: number } = {}
local acc = { ai = 0, orb = 0, ghost = 0, attrs = 0, save = 0 }

local function wireModule(): any
	local m = ReplicatedStorage.Shared:FindFirstChild("Wire")
	if m and m:IsA("ModuleScript") then
		local ok, mod = pcall(require, m)
		if ok then
			return mod
		end
	end
	return nil
end
local Wire = wireModule()

local function safe(name: string, fn: (...any) -> (), ...: any)
	local ok, err = pcall(fn, ...)
	if not ok then
		local msg = name .. ": " .. tostring(err)
		if #Sys.errors < 200 then
			table.insert(Sys.errors, msg)
		end
		local now = os.clock()
		if now - (lastWarn[name] or -math.huge) >= 10 then
			lastWarn[name] = now
			warn("[Game] " .. msg)
		end
	end
end

local function gameStateFolder(): Folder
	local f = ReplicatedStorage:FindFirstChild("GameState")
	if f and f:IsA("Folder") then
		return f
	end
	local nf = Instance.new("Folder")
	nf.Name = "GameState"
	nf.Parent = ReplicatedStorage
	return nf
end

local function initGameState()
	local gs = gameStateFolder()
	Sys.gameState = gs
	gs:SetAttribute("CyclePhase", "Intermission")
	gs:SetAttribute("CycleStart", 0)
	gs:SetAttribute("PhaseEndsAt", Clock.now() + Config.Cycle.Intermission)
	gs:SetAttribute("RoundState", "Intermission")
	gs:SetAttribute("RoundEndsAt", Clock.now() + Config.Cycle.Intermission)
	gs:SetAttribute("RoundStartedAt", 0)
	gs:SetAttribute("RumbleRange", Config.Rex.RumbleCalm)
	gs:SetAttribute("Jackpot", Config.Rex.JackpotBase)
	gs:SetAttribute("CrownHolder", 0)
	gs:SetAttribute("NonAfkPlayers", 0)
	gs:SetAttribute("CycleBest", 0)
	gs:SetAttribute("CycleBestName", "")
	if gs:GetAttribute("GlobalTop") == nil then
		gs:SetAttribute("GlobalTop", "[]")
	end
end

local function resetSystems(seed: number?)
	Sys.rng = if seed then Random.new(seed) else Random.new()
	table.clear(Sys.errors)
	Sys.dayOffset = 0
	table.clear(lastWarn)
	for k in acc do
		acc[k] = 0
	end
	initGameState()
	RateLimit.reset()
	Ghosts.clear()
	Crown.reset()
	Social.reset()
	Save.reset()
	Potions.reset()
	Rex.reset()
	Pvp.reset()
	Cycle.build()
end

---------------------------------------------------------------------------------------------------------------------
-- Streams
---------------------------------------------------------------------------------------------------------------------
local function anyRealPlayers(): boolean
	for _, ps in Registry.all() do
		if ps.player then
			return true
		end
	end
	return false
end

local function streamOrbs()
	if not Wire then
		return
	end
	local list = {}
	for _, ps in Registry.all() do
		local s = Track.latest(ps)
		if ps.run and s and s.state ~= Track.State.Off then
			table.insert(list, {
				slot = ps.slot,
				x = s.x,
				y = s.y,
				vx = s.vx,
				vy = s.vy,
				radius = s.radius,
				state = s.state,
				flags = ps.orbFlags,
			})
		end
		ps.orbFlags = 0
	end
	local remote = Net.remote(Protocol.Remotes.OrbStream)
	if remote and remote:IsA("UnreliableRemoteEvent") and anyRealPlayers() then
		remote:FireAllClients(Wire.encodeOrbs(Clock.now(), list))
	end
end

local function streamGhosts()
	local remote = Net.remote(Protocol.Remotes.GhostStream)
	if not (remote and remote:IsA("UnreliableRemoteEvent")) then
		return
	end
	for _, ps in Registry.all() do
		local p = ps.player
		if p and ps.loaded then
			remote:FireClient(p, Ghosts.frameFor(ps))
		end
	end
end

local function attrs1Hz()
	local gs = Sys.gameState
	if gs then
		gs:SetAttribute("Jackpot", Rex.jackpot())
		gs:SetAttribute("NonAfkPlayers", Registry.nonAfkCount())
		gs:SetAttribute("RumbleRange", Cycle.rumbleRange())
	end
	for _, ps in Registry.all() do
		Registry.setAttr(ps, "CyclePoints", ps.cyclePoints)
		local run = ps.run
		if run then
			Registry.setAttr(ps, "Score", run.score)
		end
	end
end

---------------------------------------------------------------------------------------------------------------------
-- The tick
---------------------------------------------------------------------------------------------------------------------
function Game.Step(dt: number)
	local d = math.clamp(dt, 0, 0.5)
	safe("TableRules", TableRules.step, d)
	safe("Potions", Potions.step, d)
	safe("Nest", Nest.step, d)
	local aiStep = 1 / Config.Ghost.AiHz
	acc.ai += d
	local n = 0
	while acc.ai >= aiStep and n < 5 do
		acc.ai -= aiStep
		n += 1
		safe("Ghosts", Ghosts.step, aiStep)
	end
	if acc.ai > aiStep then
		acc.ai = 0
	end
	safe("Rex", Rex.step, d)
	safe("Crown", Crown.step, d)
	safe("Cycle", Cycle.step, d)
	safe("Pvp", Pvp.step, d)
	if live then
		acc.orb += d
		if acc.orb >= 1 / Config.Net.OrbStreamHz then
			acc.orb = 0
			safe("OrbStream", streamOrbs)
		end
		acc.ghost += d
		if acc.ghost >= 1 / Config.Ghost.StreamHz then
			acc.ghost = 0
			safe("GhostStream", streamGhosts)
		end
	end
	acc.attrs += d
	if acc.attrs >= 1 then
		acc.attrs = 0
		safe("Attributes", attrs1Hz)
		if live then
			safe("Boards", Boards.step)
		end
	end
	if live then
		acc.save += d
		if acc.save >= 5 then
			acc.save = 0
			safe("Save", Save.step)
		end
	end
end

function Game.Start()
	if started then
		return
	end
	started = true
	live = true
	Clock.useReal()
	resetSystems(nil)
	Net.Start()
	Registry.Start()
	Save.Start()
	Boards.Start()
	Lobby.Start()
	heartbeat = RunService.Heartbeat:Connect(function(dt)
		Game.Step(dt)
	end)
end

---------------------------------------------------------------------------------------------------------------------
-- Test hooks (contract 12.4)
---------------------------------------------------------------------------------------------------------------------
local Test = {}
Game.Test = Test
Test.Sys = Sys

local friendPairs: { [string]: boolean } = {}
local function pairKey(a: PState, b: PState): string
	return if a.id < b.id then a.id .. ":" .. b.id else b.id .. ":" .. a.id
end

local cpuMark = os.clock()
local function maybeYield()
	if os.clock() - cpuMark >= 0.2 then
		task.wait()
		cpuMark = os.clock()
	end
end

function Test.Init(opts: { seed: number?, ambient: boolean? }?)
	local o = opts or {}
	local hb = heartbeat
	if hb then
		hb:Disconnect()
		heartbeat = nil
	end
	live = false
	started = false
	Clock.useFake(0)
	Registry.reset()
	Podium.clear()
	resetSystems(o.seed or 1)
	Ghosts.ambient = o.ambient ~= false
	table.clear(friendPairs)
	Social.setFriendCheck(function(a, b)
		return friendPairs[pairKey(a, b)] == true
	end)
end

function Test.AddFake(opts: { name: string?, gamesPlayed: number?, data: { [string]: any }? }?): PState
	local o = opts or {}
	local data = Save.deepCopy(o.data or {})
	if o.gamesPlayed then
		data.gamesPlayed = o.gamesPlayed
	end
	local ps = Registry.addFake({ name = o.name, data = data })
	ps.canSave = false
	Hub.refreshAttrs(ps)
	Save.ready(ps)
	return ps
end

function Test.Remove(ps: PState, reason: ("Leave" | "Shutdown")?)
	Registry.remove(ps, reason or "Leave")
end

function Test.Advance(seconds: number, dt: number?)
	local step = dt or 0.05
	local t = 0
	while t < seconds - 1e-9 do
		local s = math.min(step, seconds - t)
		Clock.advance(s)
		Game.Step(s)
		t += s
		maybeYield()
	end
end

local STATE_CODES = Track.State :: { [string]: number }

-- Places the ball (no movement check between reports) unless `strict` is true.
function Test.Report(ps: PState, x: number, y: number, vx: number?, vy: number?, state: string?, strict: boolean?): boolean
	local now = Clock.now()
	if not strict then
		ps.jumpUntil = math.max(ps.jumpUntil, now)
	end
	return Track.accept(ps, {
		seq = ps.lastSeq + 1,
		t = now,
		x = x,
		y = y,
		vx = vx or 0,
		vy = vy or 0,
		radius = Potions.radiusOf(ps),
		state = STATE_CODES[state or "Play"] or Track.State.Play,
		flags = 0,
		recvAt = now,
	} :: any)
end

function Test.Play(ps: PState, kind: string, ...: any): (boolean, string?)
	local spec = Net.Specs[kind]
	local args = table.pack(...)
	if spec then
		for i, a in spec.args do
			if a == "t" and args[i] == nil then
				args[i] = Clock.now()
			end
		end
		return Net.handlePlay(ps, kind, table.unpack(args, 1, #spec.args))
	end
	return Net.handlePlay(ps, kind, table.unpack(args, 1, args.n))
end

function Test.Hub(ps: PState, action: string, arg: any?): Protocol.HubResult
	return Net.handleHub(ps, action, arg)
end

function Test.Outbox(ps: PState, name: string?): { { name: string, payload: any } }
	local out = {}
	for _, e in ps.outbox or {} do
		if name == nil or e.name == name then
			table.insert(out, e)
		end
	end
	return out
end

function Test.ClearOutbox(ps: PState)
	if ps.outbox then
		table.clear(ps.outbox)
	end
end

-- rev 4 round hooks (contract 16.6)
function Test.StartRound()
	Cycle.forceStart()
end

function Test.EndRound()
	Cycle.forceEnd()
end

function Test.RoundState(): { state: string, round: number, r: number, endsAt: number, entered: { number } }
	local gs = Sys.gameState
	return {
		state = Cycle.state(),
		round = Cycle.roundNumber(),
		r = Cycle.time(),
		endsAt = if gs then gs:GetAttribute("RoundEndsAt") or 0 else 0,
		entered = Cycle.enteredIds(),
	}
end

-- Starts a round if none is Playing, then enters ps (no late-join time check).
function Test.EnterRound(ps: PState): (boolean, string?)
	if Cycle.state() ~= "Playing" then
		Cycle.forceStart()
		if ps.run then
			return true, nil
		end
	end
	return Cycle.enter(ps, false)
end

function Test.Balls(ps: PState): (number, number)
	return ps.attrs.Balls or 0, ps.stats.Balls
end

function Test.StartGame(ps: PState)
	if not ps.run then
		Test.EnterRound(ps)
	end
	Net.handlePlay(ps, "Launch", 0.5, false)
	table.clear(ps.track)
	Track.allowJump(ps, 0.5)
	Test.Report(ps, 0, 150, 0, 0, "Play")
end

function Test.SetSize(ps: PState, size: "Normal" | "Giant" | "Shrink", seconds: number?)
	if size == "Normal" then
		ps.prevRadius = Potions.radiusOf(ps)
		ps.size = "Normal"
		ps.sizeEndsAt = 0
		Registry.setAttr(ps, "Size", "Normal")
		Registry.setAttr(ps, "SizeEndsAt", 0)
		return
	end
	Potions.applySize(ps, if size == "Giant" then "Grow" else "Shrink", seconds)
	ps.sizeChangedAt = -100 -- tests want the new size to validate at once
end

function Test.SetCycleTime(t: number)
	Cycle.setTime(t)
end

function Test.SpawnGhost(opts: { species: string?, tier: number?, x: number, y: number, revealed: boolean? }): number
	local id = Ghosts.spawn({ species = opts.species, tier = opts.tier, x = opts.x, y = opts.y })
	if opts.revealed then
		Ghosts.reveal(id, nil)
	end
	return id
end

function Test.PlaceRex(x: number, y: number, revealed: boolean?)
	Rex.place(x, y, revealed)
end

function Test.SetFriends(a: PState, b: PState, friends: boolean)
	friendPairs[pairKey(a, b)] = friends
	Social.setFriendCheck(function(p, q)
		return friendPairs[pairKey(p, q)] == true
	end)
	Social.refreshPair(a, b)
end

function Test.Snapshot(ps: PState): { [string]: any }
	return Save.deepCopy(ps.data)
end

function Test.Frame(ps: PState): { HuntWire.GhostSample }
	local _, list = HuntWire.decode(Ghosts.frameFor(ps))
	return list
end

export type CycleReport = {
	phases: { { phase: string, t: number } },
	medals: { [number]: number },
	podium: { number },
	crownChanges: number,
	errors: { string },
	fakes: { PState },
	rexVisibleOutsideRampage: number,
	rexVisibleInRampage: number,
}

-- Runs one whole cycle with `players` fakes that play continuously (bumper hits, flips).
function Test.SimulateCycle(opts: {
	players: number?,
	seconds: number?,
	game1Fakes: number?,
	script: ((number, { PState }) -> ())?,
}?): CycleReport
	local o = opts or {}
	local n = o.players or 4
	local seconds = o.seconds or (Config.Cycle.Length + 1)
	local g1 = o.game1Fakes or (if n >= 3 then 1 else 0)
	local report: CycleReport = {
		phases = {},
		medals = {},
		podium = {},
		crownChanges = 0,
		errors = {},
		fakes = {},
		rexVisibleOutsideRampage = 0,
		rexVisibleInRampage = 0,
	}
	local fakes = {}
	for i = 1, n do
		fakes[i] = Test.AddFake({ name = "Sim" .. i, gamesPlayed = if i > n - g1 then 0 else 5 })
	end
	report.fakes = fakes
	local crown0 = Crown.changes()
	local err0 = #Sys.errors
	Cycle.setPhaseListener(function(phase, t)
		table.insert(report.phases, { phase = phase, t = t })
		if phase == "Results" then
			for i, ps in fakes do
				report.medals[i] = ps.medal
			end
		end
	end)
	Cycle.build()
	local bumpers = { "L", "R" }
	local step = 0.1
	local t = 0
	local nextAct = 0
	local hit = 0
	while t < seconds do
		if o.script then
			local ok, err = pcall(o.script, t, fakes)
			if not ok then
				table.insert(Sys.errors, "script: " .. tostring(err))
			end
		elseif t >= nextAct then
			nextAct = t + 0.5
			hit += 1
			for i, ps in fakes do
				if ps.removed then
					continue
				end
				if not ps.run then
					Net.handleHub(ps, "Play", nil)
				end
				local run = ps.run
				if run and run.state == "Plunger" then
					Net.handlePlay(ps, "Flip", true)
					Net.handlePlay(ps, "Launch", 0.6, false)
					table.clear(ps.track)
				end
				Net.handlePlay(ps, "Flip", (hit + i) % 2 == 0)
				if Clock.now() < ps.heldUntil then
					local rs = Rex.state()
					Test.Report(ps, rs.x, rs.y, 0, 0, "Held")
				else
					local id = bumpers[(hit + i) % 2 + 1]
					local b = Geo.bumpers[id]
					local x, y = b.x, b.y + b.r + Potions.radiusOf(ps)
					Test.Report(ps, x, y, 0, 60, "Play")
					Net.handlePlay(ps, "BumperHit", id, x, y, Clock.now())
				end
			end
		end
		Clock.advance(step)
		Game.Step(step)
		local rs = Rex.state()
		if g1 < n and rs.alive then
			local watcher = fakes[1]
			local fr = Ghosts.samplesFor(watcher)
			for _, s in fr do
				if bit32.band(s.flags, HuntWire.Flag.RexVisible) ~= 0 then
					if Cycle.phase() == "Rampage" then
						report.rexVisibleInRampage += 1
					else
						report.rexVisibleOutsideRampage += 1
					end
				end
			end
		end
		t += step
		maybeYield()
	end
	Cycle.setPhaseListener(nil)
	report.podium = table.clone(Cycle.lastPodium())
	report.crownChanges = Crown.changes() - crown0
	for i = err0 + 1, #Sys.errors do
		table.insert(report.errors, Sys.errors[i])
	end
	return report
end

return Game
