--!strict
--[[
	Hunt: the client mirror of the server's hunt systems (design/contract.md 4.4). Owner: gameplay-engineer WP-Server.

	Hunt.Start()        after TableClient.Start; subscribes to GhostStream, the Bus and TableClient.OnFrame. Returns at once.
	Hunt.GetVisible(): { { id, x, y, species: string?, tier: number?, rex: boolean } }   revealed or lantern-lit (for UI)

	Submodules (each gets the shared `ctx` in Start(ctx) and a per-frame Step(dt)):
	  Ghosts    revealed ghost models, world bursts, reveal/catch detection for the own ball
	  Prints    footprint trails for every entity (and the tutorial ghost), tint and FootprintsNear
	  Rex       the Rex model, rumble, jaw/stars, the GIANT bonk claim
	  Flasks    flasks on the pedestals from the GameState attributes, labels, touch claims
	  Lantern   the private 5 s look
	  Tutorial  the first round's one-time prompts (rev 4)
	Never errors: missing models, theme keys, Bus or TableClient fall back to plain parts or no-ops.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local HuntWire = require(Shared:WaitForChild("HuntWire"))
local Protocol = require(Shared:WaitForChild("Protocol"))

local Hunt = {}

local Client = script.Parent
local player = Players.LocalPlayer

local function tryRequire(inst: Instance?): any
	if inst and inst:IsA("ModuleScript") then
		local ok, mod = pcall(require, inst)
		if ok then
			return mod
		end
		warn("[Hunt] failed to load", inst:GetFullName(), mod)
	end
	return nil
end

---------------------------------------------------------------------------------------------------------------------
-- Shared context
---------------------------------------------------------------------------------------------------------------------
export type Entity = {
	id: number,
	samples: { { t: number, x: number, y: number } },
	flags: number,
	tier: number,
	species: number,
	lastSeen: number, -- server time of the newest frame that included it
	x: number,
	y: number, -- interpolated (view time)
	nx: number,
	ny: number, -- newest sample (closest to the server's now)
	heading: number,
	gone: boolean,
}

local ctx: { [string]: any } = {}
ctx.Config = Config
ctx.HuntWire = HuntWire
ctx.Flag = HuntWire.Flag
ctx.player = player
ctx.entities = {} :: { [number]: Entity }
ctx.extras = {} :: { [string]: { x: number, y: number, warm: boolean, heading: number } } -- tutorial ghost/Echo prints
ctx.lanternUntil = 0
ctx.rumbleOwner = "" -- "" | "Tutorial": who drives TableClient.SetRumble right now
ctx.Layout = tryRequire(Shared:FindFirstChild("Layout"))
ctx.Theme = tryRequire(Shared:FindFirstChild("Theme"))
ctx.Content = tryRequire(Shared:FindFirstChild("Content"))

-- Models: Shared.Models (init re-exports) or, if there's no init yet, its submodules.
local modelsCache: { [string]: any } = {}
local function modelFn(name: string): any
	local cached = modelsCache[name]
	if cached ~= nil then
		return cached or nil
	end
	local found: any = false
	local m = Shared:FindFirstChild("Models")
	if m then
		local top = tryRequire(m)
		if type(top) == "table" and type(top[name]) == "function" then
			found = top[name]
		else
			for _, child in m:GetChildren() do
				local mod = tryRequire(child)
				if type(mod) == "table" and type(mod[name]) == "function" then
					found = mod[name]
					break
				end
			end
		end
	end
	modelsCache[name] = found
	return found or nil
end
ctx.modelFn = modelFn

-- Calls Models.<name>(...) in a pcall; nil on any problem.
function ctx.models(name: string, ...: any): any
	local fn = modelFn(name)
	if not fn then
		return nil
	end
	local ok, res = pcall(fn, ...)
	if ok then
		return res
	end
	return nil
end

-- Bus (WP-Table) with a minimal local fallback so Hunt keeps working without it.
local Bus = tryRequire(Client:FindFirstChild("Bus"))
if not Bus then
	local handlers: { [string]: { (any) -> () } } = {}
	local last: { [string]: any } = {}
	Bus = {
		On = function(name: string, fn: (any) -> ()): () -> ()
			handlers[name] = handlers[name] or {}
			table.insert(handlers[name], fn)
			return function()
				local l = handlers[name]
				local i = l and table.find(l, fn)
				if i then
					table.remove(l, i)
				end
			end
		end,
		Fire = function(name: string, payload: any?)
			last[name] = payload or {}
			for _, fn in table.clone(handlers[name] or {}) do
				pcall(fn, payload or {})
			end
		end,
		Last = function(name: string): any
			return last[name]
		end,
		Start = function() end,
		fallback = true,
	}
end
ctx.Bus = Bus

function ctx.on(name: string, fn: (any) -> ()): () -> ()
	local ok, disconnect = pcall(Bus.On, name, function(p)
		local ok2, err = pcall(fn, if type(p) == "table" then p else {})
		if not ok2 then
			ctx.warnOnce("on" .. name, "handler " .. name .. ": " .. tostring(err))
		end
	end)
	if ok and type(disconnect) == "function" then
		return disconnect
	end
	return function() end
end

function ctx.fire(name: string, payload: { [string]: any }?)
	pcall(Bus.Fire, name, payload or {})
end

local TableClient = tryRequire(Client:FindFirstChild("Table"))
ctx.Table = TableClient

function ctx.tableCall(method: string, ...: any): any
	local T = TableClient
	if T and type(T[method]) == "function" then
		local ok, res = pcall(T[method], ...)
		if ok then
			return res
		end
	end
	return nil
end

local warned: { [string]: number } = {}
function ctx.warnOnce(key: string, msg: string)
	local now = os.clock()
	if warned[key] and now - warned[key] < 10 then
		return
	end
	warned[key] = now
	warn("[Hunt] " .. msg)
end

function ctx.serverNow(): number
	return Workspace:GetServerTimeNow()
end

function ctx.viewTime(): number
	local vt = ctx.tableCall("GetViewTime")
	local base = if type(vt) == "number" then vt else ctx.serverNow() - Config.Net.InterpDelay
	return base - (Config.Ghost.InterpDelay - Config.Net.InterpDelay)
end

-- The own ball: { x, y, vx, vy, radius, state, inGame } or nil.
function ctx.ball(): any
	local b = ctx.tableCall("GetBall")
	if type(b) == "table" and type(b.x) == "number" and type(b.y) == "number" then
		return b
	end
	return nil
end

-- The own ball when it can interact with the hunt (in a game, state Play).
function ctx.liveBall(): any
	local b = ctx.ball()
	if b and b.inGame ~= false and (b.state == "Play" or b.state == nil) then
		return b
	end
	return nil
end

local remotes: Folder? = nil
function ctx.play(kind: string, ...: any)
	local f = remotes
	local r = f and f:FindFirstChild(Protocol.Remotes.Play)
	if r and r:IsA("RemoteEvent") then
		r:FireServer(kind, ...)
	end
end

function ctx.isGame1(): boolean
	return player:GetAttribute("Game1") == true
end

function ctx.gameState(name: string): any
	local gs = ReplicatedStorage:FindFirstChild("GameState")
	return gs and gs:GetAttribute(name)
end

function ctx.toWorld(x: number, y: number, h: number?): Vector3
	local L = ctx.Layout
	if L and L.toWorld then
		return L.toWorld(x, y, h)
	end
	local tilt = CFrame.Angles(math.rad(Config.Table.TiltDeg), 0, 0)
	return ((Config.Table :: any).Origin * tilt) * Vector3.new(x, h or 0, -y)
end

-- A CFrame on the table at (x, y, h) whose local -Z (a dino's forward) points along the table heading `deg`.
function ctx.dinoCFrame(x: number, y: number, h: number, headingRad: number): CFrame
	local L = ctx.Layout
	local deg = math.deg(headingRad)
	local base: CFrame
	if L and L.toWorldCFrame then
		base = L.toWorldCFrame(x, y, h, deg)
	else
		local tilt = CFrame.Angles(math.rad(Config.Table.TiltDeg), 0, 0)
		base = (Config.Table :: any).Origin * tilt * CFrame.new(x, h, -y) * CFrame.Angles(0, math.rad(deg), 0)
	end
	return base * CFrame.Angles(0, -math.pi / 2, 0)
end

function ctx.fxFolder(name: string): Folder
	local root = Workspace:FindFirstChild("ClientFX")
	if not root then
		root = Instance.new("Folder")
		root.Name = "ClientFX"
		root.Parent = Workspace
	end
	local f = (root :: Instance):FindFirstChild(name)
	if f and f:IsA("Folder") then
		return f
	end
	local nf = Instance.new("Folder")
	nf.Name = name
	nf.Parent = root
	return nf
end

-- Every BasePart of a client model: anchored, no collisions or queries.
function ctx.prep(model: Instance)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		end
	end
	if model:IsA("BasePart") then
		model.Anchored = true
		model.CanCollide = false
		model.CanQuery = false
		model.CanTouch = false
	end
end

-- A plain translucent stand-in when a model builder is missing.
function ctx.fallbackModel(name: string, size: Vector3, color: Color3, transparency: number?): Model
	local m = Instance.new("Model")
	m.Name = name
	local p = Instance.new("Part")
	p.Name = "Body"
	p.Size = size
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.Transparency = transparency or 0.5
	p.CFrame = CFrame.new(0, size.Y / 2, 0)
	p.Parent = m
	m.PrimaryPart = p
	ctx.prep(m)
	return m
end

function ctx.setLocalTransparency(model: Instance, t: number)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.LocalTransparencyModifier = t
		end
	end
end

function ctx.speciesName(code: number): string?
	return Config.SpeciesOrder[code]
end

function ctx.radius(): number
	local b = ctx.ball()
	if b and type(b.radius) == "number" then
		return b.radius
	end
	local size = player:GetAttribute("Size")
	if size == "Giant" then
		return Config.Ball.GiantRadius
	elseif size == "Shrink" then
		return Config.Ball.ShrinkRadius
	end
	return Config.Ball.Radius
end

---------------------------------------------------------------------------------------------------------------------
-- The ghost stream
---------------------------------------------------------------------------------------------------------------------
local MAX_SAMPLES = 12

local function onFrame(frame: any)
	if typeof(frame) ~= "buffer" then
		return
	end
	local ok, t, list = pcall(HuntWire.decode, frame)
	if not ok or type(list) ~= "table" then
		return
	end
	local ents = ctx.entities :: { [number]: Entity }
	for _, s in list do
		local e = ents[s.id]
		if not e or e.gone then
			e = {
				id = s.id,
				samples = {},
				flags = s.flags,
				tier = s.tier,
				species = s.species,
				lastSeen = t,
				x = s.x,
				y = s.y,
				nx = s.x,
				ny = s.y,
				heading = 0,
				gone = false,
			}
			ents[s.id] = e
		end
		local ent = e :: Entity
		local newest = ent.samples[#ent.samples]
		if newest == nil or t > newest.t then
			table.insert(ent.samples, { t = t, x = s.x, y = s.y })
			if #ent.samples > MAX_SAMPLES then
				table.remove(ent.samples, 1)
			end
			ent.flags = s.flags
			if s.tier > 0 then
				ent.tier = s.tier
			end
			if s.species > 0 then
				ent.species = s.species
			end
			ent.lastSeen = t
			local dx, dy = s.x - ent.nx, s.y - ent.ny
			if dx * dx + dy * dy > 0.04 then
				ent.heading = math.atan2(dy, dx)
			end
			ent.nx, ent.ny = s.x, s.y
		end
	end
end

local function interpolate(vt: number)
	local ents = ctx.entities :: { [number]: Entity }
	for id, e in ents do
		if e.gone or vt > e.lastSeen + 0.6 then
			e.gone = true
			ents[id] = nil
			continue
		end
		local s = e.samples
		local n = #s
		if n == 0 then
			continue
		end
		if vt <= s[1].t then
			e.x, e.y = s[1].x, s[1].y
		elseif vt >= s[n].t then
			e.x, e.y = s[n].x, s[n].y
		else
			for i = n - 1, 1, -1 do
				local a, b = s[i], s[i + 1]
				if vt >= a.t then
					local span = b.t - a.t
					local u = if span > 0 then (vt - a.t) / span else 1
					e.x = a.x + (b.x - a.x) * u
					e.y = a.y + (b.y - a.y) * u
					break
				end
			end
		end
	end
end

function ctx.has(e: Entity, flag: number): boolean
	return bit32.band(e.flags, flag) ~= 0
end

function ctx.removeEntity(id: number)
	local e = ctx.entities[id]
	if e then
		e.gone = true
		ctx.entities[id] = nil
	end
end

---------------------------------------------------------------------------------------------------------------------
-- Start
---------------------------------------------------------------------------------------------------------------------
local subs: { any } = {}
local started = false

function Hunt.GetVisible(): { { id: number, x: number, y: number, species: string?, tier: number?, rex: boolean } }
	local out = {}
	local lantern = ctx.serverNow() < ctx.lanternUntil
	for _, e in ctx.entities :: { [number]: Entity } do
		local rex = ctx.has(e, HuntWire.Flag.Rex)
		local revealed = ctx.has(e, HuntWire.Flag.Revealed) or (rex and ctx.has(e, HuntWire.Flag.RexVisible))
		if revealed or (lantern and ((e.tier > 0 and e.species > 0) or rex)) then
			table.insert(out, {
				id = e.id,
				x = e.x,
				y = e.y,
				species = if rex then "Rex" else ctx.speciesName(e.species),
				tier = if e.tier > 0 then e.tier else nil,
				rex = rex,
			})
		end
	end
	return out
end

local function connectRemotes()
	local deadline = os.clock() + Config.Net.RemotesTimeout
	while true do
		local f = ReplicatedStorage:WaitForChild("Remotes", 5)
		if f and f:IsA("Folder") then
			local gs = f:WaitForChild(Protocol.Remotes.GhostStream, 10)
			if gs and gs:IsA("UnreliableRemoteEvent") then
				remotes = f
				gs.OnClientEvent:Connect(onFrame)
				if (Bus :: any).fallback then
					local ev = f:FindFirstChild(Protocol.Remotes.Event)
					if ev and ev:IsA("RemoteEvent") then
						ev.OnClientEvent:Connect(function(name, payload)
							if type(name) == "string" then
								ctx.fire(name, if type(payload) == "table" then payload else {})
							end
						end)
					end
				end
				return
			end
		end
		if os.clock() > deadline then
			ctx.warnOnce("remotes", "Remotes not found yet; retrying every 5 s")
			deadline = os.clock() + 5
		end
	end
end

local function step(dt: number)
	interpolate(ctx.viewTime())
	for _, sub in subs do
		if sub.Step then
			local ok, err = pcall(sub.Step, dt)
			if not ok then
				ctx.warnOnce("step" .. tostring(sub.Name), tostring(sub.Name) .. ": " .. tostring(err))
			end
		end
	end
end

function Hunt.Start()
	if started then
		return
	end
	started = true
	task.spawn(connectRemotes)
	ctx.on("GhostGone", function(p)
		if type(p.id) == "number" then
			ctx.removeEntity(p.id)
		end
	end)
	for _, name in { "Ghosts", "Prints", "Rex", "Flasks", "Lantern", "Tutorial" } do
		local mod = tryRequire(script:FindFirstChild(name))
		if mod then
			mod.Name = name
			local ok, err = pcall(mod.Start, ctx)
			if ok then
				table.insert(subs, mod)
			else
				warn("[Hunt] " .. name .. ".Start failed:", err)
			end
		end
	end
	local bound = false
	if TableClient and type(TableClient.OnFrame) == "function" then
		bound = pcall(TableClient.OnFrame, step)
	end
	if not bound then
		RunService.RenderStepped:Connect(step)
	end
end

return Hunt
