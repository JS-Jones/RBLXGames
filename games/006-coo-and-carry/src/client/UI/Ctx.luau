--!strict
--[[
	UI/Ctx: shared client helpers for UI/* and View/* (ui-engineer). Every module requires this instead of reaching
	into services itself, so a missing remote or a missing Control module never errors.

	Ctx.Theme, Ctx.Content, Ctx.Config, Ctx.Shared, Ctx.Lib
	Ctx.layout(): table?                Shared.Layout (world-builder data; never world instances: streaming)
	Ctx.control(name): table?           Control.<name> (Pilot, Input, Cam, Buttons) when it loaded, else nil
	Ctx.ctl(name, fn, ...): any         call Control.<name>.<fn> under pcall (nil on any error)
	Ctx.now(): number                   workspace:GetServerTimeNow()
	Ctx.attr(key, player?): any         a player attribute (LocalPlayer by default)
	Ctx.num(key, default, player?)      a numeric player attribute (NaN-safe)
	Ctx.str(key, player?): string       a string attribute, "" when missing (a "" attr is NOT truthy: learnings 002)
	Ctx.wattr(key): any                 a workspace attribute
	Ctx.on(kind, fn): () -> ()          GameEvent of that kind (server -> client); fn(data). A listener added in the
	                                    first 30 s also gets that kind's events that arrived before it (startup order)
	Ctx.emit(kind, data)                a local event for other client modules (same hub as Ctx.on)
	Ctx.warnOnce(key, err)              one warn per key per session
	Ctx.fmt(template, params)           Kit Content.format ({key} templates)

	Engine seams (so the headless smoke test, tests/120, can really run every module; no change on a real client):
	Ctx.Players      drop-in for game:GetService("Players"): LocalPlayer, GetPlayers, GetPlayerByUserId,
	                 PlayerAdded, PlayerRemoving (+ every other member forwarded to the real service)
	Ctx.RunService   drop-in for game:GetService("RunService"): RenderStepped (+ everything else forwarded)
	Ctx.Test         test mode only: enable(opts) installs a stand-in local player (attributes, PlayerGui, Character,
	                 CharacterAdded), step(dt) fires the stand-in RenderStepped, addPlayer(name, id) / removePlayer(p),
	                 character(p) builds a pigeon character, errors / warnings = everything reported. Never used live.
]]
local RealPlayers = game:GetService("Players")
local RealRun = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ctx = {}

---------------------------------------------------------------- engine seams (test mode only changes anything)
type Sig = { Connect: (any, (...any) -> ()) -> any, Fire: (any, ...any) -> (), list: { (...any) -> () } }
local fake: any = nil

local function signal(): Sig
	local sig: any = { list = {} }
	function sig.Connect(self: any, fn: (...any) -> ())
		table.insert(self.list, fn)
		local c = { Connected = true }
		function c.Disconnect()
			c.Connected = false
			local i = table.find(self.list, fn)
			if i then
				table.remove(self.list, i)
			end
		end
		return c
	end
	function sig.Once(self: any, fn: (...any) -> ())
		local c: any = nil
		c = self:Connect(function(...)
			c.Disconnect()
			fn(...)
		end)
		return c
	end
	function sig.Wait(self: any): ...any
		local co = coroutine.running()
		local c: any = nil
		c = self:Connect(function(...)
			c.Disconnect()
			task.spawn(co, ...)
		end)
		return coroutine.yield()
	end
	function sig.Fire(self: any, ...: any)
		for _, fn in table.clone(self.list) do
			local ok, err = pcall(fn, ...)
			if not ok and fake then
				table.insert(fake.errors, tostring(err))
			end
		end
	end
	return sig
end

local function forward(real: Instance, k: string): any
	local v = (real :: any)[k]
	if type(v) == "function" then
		return function(_: any, ...: any)
			return v(real, ...)
		end
	end
	return v
end

Ctx.Players = setmetatable({}, {
	__index = function(_, k: string): any
		local f = fake
		if f then
			if k == "LocalPlayer" then
				return f.lp
			elseif k == "PlayerAdded" then
				return f.added
			elseif k == "PlayerRemoving" then
				return f.removing
			elseif k == "GetPlayers" then
				return function()
					return table.clone(f.list)
				end
			elseif k == "GetPlayerByUserId" then
				return function(_: any, id: number)
					for _, p in f.list do
						if p.UserId == id then
							return p
						end
					end
					return nil
				end
			end
		end
		return forward(RealPlayers, k)
	end,
}) :: any

Ctx.RunService = setmetatable({}, {
	__index = function(_, k: string): any
		if fake and k == "RenderStepped" then
			return fake.render
		end
		return forward(RealRun, k)
	end,
}) :: any

Ctx.Test = {}
function Ctx.Test.active(): boolean
	return fake ~= nil
end

local function fakePlayer(name: string, id: number): any
	local root = fake.root :: Folder
	local store = Instance.new("Folder")
	store.Name = "P" .. id
	store.Parent = root
	local pg = Instance.new("Folder")
	pg.Name = "PlayerGui"
	pg.Parent = store
	local p: any = { UserId = id, Name = name, DisplayName = name, Character = nil, Parent = RealPlayers, store = store, gui = pg }
	p.CharacterAdded = signal()
	p.CharacterRemoving = signal()
	function p.GetAttribute(_: any, k: string): any
		return store:GetAttribute(k)
	end
	function p.SetAttribute(_: any, k: string, v: any)
		store:SetAttribute(k, v)
	end
	function p.GetAttributes(_: any): any
		return store:GetAttributes()
	end
	function p.GetAttributeChangedSignal(_: any, k: string): any
		return store:GetAttributeChangedSignal(k)
	end
	function p.FindFirstChildOfClass(_: any, c: string): any
		return if c == "PlayerGui" then pg else nil
	end
	function p.FindFirstChild(_: any, n: string): any
		return if n == "PlayerGui" then pg else nil
	end
	function p.WaitForChild(_: any, n: string): any
		return if n == "PlayerGui" then pg else nil
	end
	function p.IsA(_: any, c: string): boolean
		return c == "Player" or c == "Instance"
	end
	return p
end

-- a pigeon character like Game/Character's: Model with HumanoidRootPart + the Look rig (Models.Pigeon)
function Ctx.Test.character(p: any, pos: Vector3?): Model
	local old = p.Character
	if old then
		p.CharacterRemoving:Fire(old)
		old:Destroy()
	end
	local m = Instance.new("Model")
	m.Name = p.Name
	local r = Instance.new("Part")
	r.Name = "HumanoidRootPart"
	r.Size = Vector3.new(2, 2, 2)
	r.Transparency = 1
	r.Anchored = true
	r.CFrame = CFrame.new(pos or Vector3.new(0, 120, 600))
	r.Parent = m
	m.PrimaryPart = r
	local ok, Models = pcall(require, Ctx.Shared:WaitForChild("Models") :: any)
	if ok and type(Models) == "table" and Models.Pigeon then
		local look = (Models :: any).Pigeon.build({ anchored = false })
		look.Name = "Look"
		local body = look:FindFirstChild("Body")
		if body and body:IsA("BasePart") then
			look:PivotTo(r.CFrame * CFrame.new(0, -1, 0))
			local w = Instance.new("WeldConstraint")
			w.Part0 = r
			w.Part1 = body
			w.Parent = r
		end
		look.Parent = m
	end
	m.Parent = fake.root
	p.Character = m
	p.CharacterAdded:Fire(m)
	return m
end

function Ctx.Test.enable(opts: { [string]: any }?): any
	if fake then
		return fake.lp
	end
	local o = opts or {}
	local root = Instance.new("Folder")
	root.Name = "CooClientSmoke"
	root.Parent = workspace
	fake = { root = root, list = {}, added = signal(), removing = signal(), render = signal(), errors = {}, warnings = {} }
	local lp = fakePlayer(o.name or "Smoke", o.userId or 1)
	fake.lp = lp
	table.insert(fake.list, lp)
	Ctx.Test.character(lp, o.pos)
	return lp
end

function Ctx.Test.addPlayer(name: string, id: number, pos: Vector3?): any
	local p = fakePlayer(name, id)
	table.insert(fake.list, p)
	Ctx.Test.character(p, pos)
	fake.added:Fire(p)
	return p
end

function Ctx.Test.removePlayer(p: any)
	fake.removing:Fire(p)
	local i = table.find(fake.list, p)
	if i then
		table.remove(fake.list, i)
	end
	p.Parent = nil
	if p.Character then
		p.Character:Destroy()
		p.Character = nil
	end
	p.store:Destroy()
end

function Ctx.Test.step(dt: number)
	fake.render:Fire(dt)
end

function Ctx.Test.report(): ({ string }, { string })
	return fake.errors, fake.warnings
end

Ctx.Shared = ReplicatedStorage:WaitForChild("Shared")
Ctx.Lib = ReplicatedStorage:WaitForChild("Lib")
Ctx.Theme = require(Ctx.Shared:WaitForChild("Theme") :: any) :: any
Ctx.Content = require(Ctx.Shared:WaitForChild("Content") :: any) :: any
Ctx.Config = require(Ctx.Shared:WaitForChild("Config") :: any) :: any
-- Theme.Colors has no White token (the palette has P.White): every client module uses Colors.White, so fill it in
-- here until the art-director adds it (REQUEST sent). Without it, any white UI or effect errors on assignment.
if Ctx.Theme.Colors and Ctx.Theme.Colors.White == nil then
	Ctx.Theme.Colors.White = Color3.fromRGB(255, 255, 255)
end

type Map = { [string]: any }

local layoutMod: any = false
function Ctx.layout(): any
	if layoutMod == false then
		layoutMod = nil
		local m = Ctx.Shared:FindFirstChild("Layout")
		if m and m:IsA("ModuleScript") then
			local ok, res = pcall(require, m)
			if ok and type(res) == "table" then
				layoutMod = res
			end
		end
	end
	return layoutMod
end

local controlMod: any = false
function Ctx.control(name: string): any
	if controlMod == false then
		local ctl = script.Parent.Parent:FindFirstChild("Control")
		if ctl and ctl:IsA("ModuleScript") then
			local ok, res = pcall(require, ctl)
			controlMod = if ok and type(res) == "table" then res else nil
		else
			return nil -- not built yet; retry next call
		end
	end
	local c = controlMod
	return if type(c) == "table" then c[name] else nil
end

-- call a Control function safely: Ctx.ctl("Pilot", "speed") -> its result, or nil if Control isn't there or errors
-- (a Control error must never stop a UI / View frame loop)
function Ctx.ctl(name: string, fn: string, ...: any): any
	local m = Ctx.control(name)
	local f = m and m[fn]
	if type(f) ~= "function" then
		return nil
	end
	local ok, v = pcall(f, ...)
	return if ok then v else nil
end

function Ctx.now(): number
	return workspace:GetServerTimeNow()
end

function Ctx.attr(key: string, p: Player?): any
	local pl = p or Ctx.Players.LocalPlayer
	return pl and pl:GetAttribute(key)
end

function Ctx.num(key: string, default: number, p: Player?): number
	local v = Ctx.attr(key, p)
	return if type(v) == "number" and v == v then v else default
end

function Ctx.str(key: string, p: Player?): string
	local v = Ctx.attr(key, p)
	return if type(v) == "string" then v else ""
end

function Ctx.wattr(key: string): any
	return workspace:GetAttribute(key)
end

local warned: { [string]: boolean } = {}
local BeaconMod: any = false
function Ctx.warnOnce(key: string, err: any)
	if fake then
		table.insert(fake.warnings, key .. ": " .. tostring(err))
	end
	if warned[key] then
		return
	end
	warned[key] = true
	warn("[CooCarry] " .. key .. ": " .. tostring(err))
	-- the client error beacon: every caught client error reaches the server's error store (UI/Beacon)
	if BeaconMod == false then
		local ok, m = pcall(require, script.Parent:WaitForChild("Beacon", 1) :: any)
		BeaconMod = if ok and type(m) == "table" then m else nil
	end
	if BeaconMod then
		pcall(BeaconMod.report, key, err)
	end
end

-- the event hub: server GameEvents + local events share one listener table
local listeners: { [string]: { (any) -> () } } = {}
local hooked = false
-- server events from the first EARLY_SECS after the hook: a module that starts listening a little later (the queue
-- of a RemoteEvent flushes into the FIRST connection, which may be another module's) still gets "intro", "mail" ...
local EARLY_SECS, EARLY_MAX = 30, 64
local early: { { kind: string, data: any } } = {}
local hookAt = 0

function Ctx.emit(kind: string, data: any)
	local list = listeners[kind]
	if not list then
		return
	end
	for _, fn in table.clone(list) do
		local ok, err = pcall(fn, data)
		if not ok then
			Ctx.warnOnce("on:" .. kind, err)
		end
	end
end

local function hook()
	if hooked or fake or not RealRun:IsClient() then
		return -- test mode feeds events with Ctx.emit; the server can't listen to OnClientEvent
	end
	hooked = true
	task.spawn(function()
		local remotes = ReplicatedStorage:WaitForChild("Remotes", 60)
		local ev = remotes and remotes:WaitForChild("GameEvent", 60)
		if ev and ev:IsA("RemoteEvent") then
			hookAt = os.clock()
			ev.OnClientEvent:Connect(function(kind: any, data: any)
				if type(kind) == "string" then
					local d = if type(data) == "table" then data else {}
					if os.clock() - hookAt < EARLY_SECS and #early < EARLY_MAX then
						table.insert(early, { kind = kind, data = d })
					end
					Ctx.emit(kind, d)
				end
			end)
		end
	end)
end

function Ctx.on(kind: string, fn: (any) -> ()): () -> ()
	hook()
	local list = listeners[kind]
	if not list then
		list = {}
		listeners[kind] = list
	end
	table.insert(list, fn)
	-- replay what this listener missed in the first seconds (only events that arrived BEFORE it registered)
	local missed = {}
	for _, e in (if os.clock() - hookAt < EARLY_SECS then early else {}) do
		if e.kind == kind then
			table.insert(missed, e.data)
		end
	end
	if #missed > 0 then
		task.defer(function()
			for _, d in missed do
				local ok, err = pcall(fn, d)
				if not ok then
					Ctx.warnOnce("on:" .. kind, err)
				end
			end
		end)
	end
	return function()
		local l = listeners[kind]
		local i = l and table.find(l, fn)
		if l and i then
			table.remove(l, i)
		end
	end
end

local formatter: any = false
function Ctx.fmt(template: string, params: Map?): string
	if formatter == false then
		formatter = nil
		local ok, m = pcall(function()
			return require(Ctx.Lib:WaitForChild("Kit"):WaitForChild("Shared"):WaitForChild("Content") :: any)
		end)
		if ok and type(m) == "table" and type(m.format) == "function" then
			formatter = m.format
		end
	end
	if formatter then
		local ok, s = pcall(formatter, template, params or {})
		if ok and type(s) == "string" then
			return s
		end
	end
	return (string.gsub(template, "{(%w+)}", function(k)
		local v = params and params[k]
		return if v ~= nil then tostring(v) else ""
	end))
end

return Ctx
