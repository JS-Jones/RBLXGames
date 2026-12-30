--!strict
--[[
	Game: the server game (contract 3-5, package S2). Owner: gameplay-engineer. The kit (rounds off, Prestige = PLANT
	ME, session-locked saves) plus one Session per player (Game/Profile), whose server sim (Game/Verify) is the
	authority; Observe reads that sim block by block, Flow moves it, Rebirth starts the next generation.

	Game.Start(opts?: { manual: boolean? })   live: Kit.Start + raw ForkSegment / ForkState + Heartbeat;
	                                          manual (tests): Kit.Test.start, no Heartbeat
	Game.sessions: { [id]: Session }
	Game.segment(h, startBlock, xs, ys, hs, claim): Verdict?   the ForkSegment path (tests call it straight)
	Game.tick()                               Planting timers, held-segment expiry, save cadence

	Game.Test (headless; fakes are ids < 0 on the kit's memory store):
	  start()                     Game.Start{ manual = true } once, then Kit.Test.reset()
	  join(id?, blob?): h         a loaded fake; blob = data.game keys to put in first (the session is rebuilt)
	  leave(h)  rejoin(h): h      the leave rule runs, the blob is saved, then a fake with the same id joins
	  session(h): Session         events(h, kind?): { payload }  (GameEvent outbox)   clearEvents(h)
	  clock(dt)                   Kit.Test.step: the Clock, Planting, held segments, saves
	  sync(h, digest?): any       the GameSync path      remote(h, name, ...): (ok, result)   the exact Net path
	  action(h, name, a?, b?)     a KitAction (Prestige)  blob(h): data.game
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Lib = ReplicatedStorage:WaitForChild("Lib")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Kit = require(Lib:WaitForChild("Kit"):WaitForChild("Server")) :: any
local Config = require(Shared:WaitForChild("Config")) :: any
local Content = require(Shared:WaitForChild("Content")) :: any

local Verify = require(script:WaitForChild("Verify")) :: any
local Profile = require(script:WaitForChild("Profile")) :: any
local Observe = require(script:WaitForChild("Observe")) :: any
local Flow = require(script:WaitForChild("Flow")) :: any
local Rebirth = require(script:WaitForChild("Rebirth")) :: any
local Beacon = require(script:WaitForChild("Beacon")) :: any
local KitConfig = require(script:WaitForChild("KitConfig")) :: any

local Game = {}
Game.sessions = {} :: { [number]: any }

local started = false
local manual = false
local stateRemote: RemoteEvent? = nil

local function now(): number
	return Kit.Clock.now()
end

local function emitFor(h: any): (any) -> ()
	return function(p: any)
		if p.kind == "Phase" then
			Kit.Handles.setAttr(h, "Phase", p.phase)
		end
		Kit.Net.fire(h, "GameEvent", p)
	end
end

local function sendState(h: any, v: any)
	if h.fake then
		table.insert(h.outbox, { name = "ForkState", payload = v })
	elseif stateRemote and h.player then
		stateRemote:FireClient(h.player, v)
	end
end

local function save(h: any, S: any, durable: boolean)
	Profile.write(S)
	if durable then
		S.saveNow = false
		if h.fake or manual then
			Kit.Store.saveNow(h)
		else
			task.spawn(Kit.Store.saveNow, h)
		end
	end
end

local function afterChange(h: any, S: any)
	Flow.afterSubmit(S)
	if Observe.tick(S, now()) or S.saveNow then
		save(h, S, S.saveNow)
	end
end

local function onJoin(h: any)
	local d = Kit.Store.get(h)
	if not d then
		return
	end
	local S = Profile.open(h.id, d.game, now(), emitFor(h))
	Game.sessions[h.id] = S
	Kit.Handles.setAttr(h, "Phase", S.phase)
end

local function onLeave(h: any)
	local S = Game.sessions[h.id]
	if S then
		Profile.leave(S, now())
		Game.sessions[h.id] = nil
	end
	Beacon.onLeave(h)
	Kit.RateLimit.clear(h.id)
end

function Game.segment(h: any, startBlock: any, xs: any, ys: any, hs: any, claim: any): any
	local S = Game.sessions[h.id]
	if not S or not Kit.Store.isLoaded(h) or S.phase == "Loading" or S.phase == "Planting" then
		return nil
	end
	S.now = now()
	local v = Verify.submit(S.run, startBlock, xs, ys, hs, claim, S.now)
	afterChange(h, S)
	return v
end

function Game.tick()
	local t = now()
	for id, S in Game.sessions do
		local h = Kit.Handles.get(id)
		if h then
			Flow.tick(S, t)
			if S.run then
				local v = Verify.tick(S.run, t)
				if v then
					sendState(h, v)
				end
			end
			if Observe.tick(S, t) or S.saveNow then
				save(h, S, S.saveNow)
			end
		end
	end
	Beacon.step(1 / 60)
end

local function setting(g: any, id: string, v: any): boolean
	local s = Config.Settings[id]
	if not s then
		return false
	end
	if s.kind == "num" then
		if type(v) ~= "number" or v ~= v or v < s.min or v > s.max then
			return false
		end
		v = math.floor(v / s.step + 0.5) * s.step
	elseif s.kind == "bool" then
		if type(v) ~= "boolean" then
			return false
		end
	elseif table.find(s.values, v) == nil then
		return false
	end
	g.settings[id] = v
	return true
end

local function bind()
	Kit.Net.on("GameSync", function(h: any, digest: any): any
		local S = Game.sessions[h.id]
		if not S then
			return { loading = true }
		end
		if not S.fixtureDone then
			S.fixtureDone = true
			Verify.fixture(S.run, digest)
		end
		return Profile.sync(S)
	end)
	Kit.Net.on("ResetClimb", function(h: any): any
		local S = Game.sessions[h.id]
		if not S then
			return false
		end
		local ok = Flow.reset(S, now())
		if ok then
			save(h, S, false)
		end
		return ok
	end)
	Kit.Net.on("Wiggle", function(h: any): any
		local S = Game.sessions[h.id]
		if not S then
			return false
		end
		local ok, why = Flow.wiggle(S)
		if ok then
			Beacon.report(h, string.format("[QA] wiggle at (%.1f, %.1f)", S.run.sim.cx, S.run.sim.cy))
			save(h, S, false)
		end
		return ok, why
	end)
	Kit.Net.on("SetSetting", function(h: any, id: string, v: any): any
		local S = Game.sessions[h.id]
		return S ~= nil and setting(S.g, id, v)
	end)
	Kit.Net.on("HintSeen", function(h: any, id: string): any
		local S = Game.sessions[h.id]
		if not S then
			return false
		end
		local hints = Content.Hints
		if type(hints) == "table" and hints[id] == nil then
			return false
		end
		local n = 0
		for _ in S.g.hintsSeen do
			n += 1
		end
		if n >= Config.MaxHints then
			return false
		end
		S.g.hintsSeen[id] = true
		return true
	end)
	Kit.Net.on("ClientError", function(h: any, line: string): any
		return Beacon.report(h, line)
	end)
end

local function prestige()
	return {
		busy = function(h: any): string?
			return Rebirth.allowed(Game.sessions[h.id])
		end,
		reset = function(h: any, d: any)
			local S = Game.sessions[h.id]
			if S then
				Rebirth.reset(S, d.game)
				Flow.plant(S, now())
			end
		end,
	}
end

local function rawRemotes()
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local function remote(name: string): RemoteEvent
		local r = remotes:FindFirstChild(name)
		if not r then
			r = Instance.new("RemoteEvent")
			r.Name = name
			r.Parent = remotes
		end
		return r :: RemoteEvent
	end
	local segment = remote("ForkSegment")
	stateRemote = remote("ForkState")
	segment.OnServerEvent:Connect(function(player: Player, startBlock: any, xs: any, ys: any, hs: any, claim: any)
		local h = Kit.Handles.of(player)
		if not h or not Kit.RateLimit.allow(h.id, "ForkSegment", Verify.SegmentsPerSecond, 6) then
			return
		end
		local ok, v = pcall(Game.segment, h, startBlock, xs, ys, hs, claim)
		if ok and v then
			sendState(h, v)
		elseif not ok then
			warn("[Game] segment: " .. tostring(v))
		end
	end)
end

function Game.Start(opts: { manual: boolean? }?)
	if started then
		return
	end
	started = true
	manual = opts ~= nil and opts.manual == true
	Beacon.setManual(manual)
	bind()
	local cfg = KitConfig.build({ onJoin = onJoin, onLeave = onLeave }, prestige())
	if manual then
		Kit.Test.start(cfg)
	else
		Kit.Start(cfg)
		rawRemotes()
		RunService.Heartbeat:Connect(Game.tick)
	end
end

-- test hooks (contract 8) -------------------------------------------------------------------------------------------
local T = {}
Game.Test = T

function T.start()
	if not started then
		Game.Start({ manual = true })
	end
	Kit.Test.reset()
	table.clear(Game.sessions)
	Beacon.reset()
end

function T.join(id: number?, blob: { [string]: any }?): any
	local h = Kit.Test.addFake("Spud", id)
	if blob then
		Kit.Store.update(h, function(d: any)
			for k, v in blob do
				d.game[k] = v
			end
		end)
		onJoin(h)
	end
	return h
end

function T.leave(h: any)
	Kit.Test.removeFake(h)
end

function T.rejoin(h: any): any
	local id = h.id
	Kit.Test.removeFake(h)
	return Kit.Test.addFake("Spud", id)
end

function T.session(h: any): any
	return Game.sessions[h.id]
end

function T.blob(h: any): any
	return (Kit.Store.get(h) :: any).game
end

function T.events(h: any, kind: string?): { any }
	local out = {}
	for _, p in Kit.Test.outbox(h, "GameEvent") do
		local e = if type(p) == "table" and p[1] ~= nil then p[1] else p
		if kind == nil or e.kind == kind then
			table.insert(out, e)
		end
	end
	return out
end

function T.clearEvents(h: any)
	Kit.Test.clearOutbox(h)
end

function T.clock(dt: number)
	Kit.Test.step(dt)
	Game.tick()
end

function T.sync(h: any, digest: number?): any
	local ok, res = Kit.Test.remote(h, "GameSync", digest)
	return if ok then res else nil
end

function T.remote(h: any, name: string, ...: any): (boolean, any)
	return Kit.Test.remote(h, name, ...)
end

function T.action(h: any, name: string, a: any?, b: any?): any
	return Kit.Test.action(h, name, a, b)
end

return Game
