--!strict
--[[
	Kit.Server.Net: every remote, built from a spec, with type/range validation and token-bucket rate limits.

	Net.define(name, spec)          BEFORE Start (or via Kit.Server.Start cfg.remotes); a define after Start errors.
		spec = { kind = "event" | "function" | "unreliable", dir = "in" | "out", args = { ArgSpec }, perSec, burst,
		         needsLoaded = true }
		dir "in" (default) = client -> server and validated; dir "out" = server -> client only (no handler).
		ArgSpec = "num" | "int" | "bool" | "str" | "id" | "vec3" | "scalar"   (append "?" for optional, e.g. "int?")
		        | { t = <one of those> | "enum", min?, max?, len?, values?, optional? }
		num/int: finite (NaN and +-inf rejected), within min..max.  str: <= len (default 64) chars.
		id: 1..64 chars of [A-Za-z0-9_-.].  scalar: nil, bool, finite number or str <= 64.  vec3: finite Vector3.
		Extra arguments beyond `args` are rejected.
	Net.on(name, fn(h, ...) -> ...)  handler for a game remote (or the kit's own); runs in a pcall
	Net.action(name, spec, fn(h, a?, b?) -> (ok: boolean, reasonOrData: any))   a KitAction (see Protocol)
	Net.Start()                      creates ReplicatedStorage.Remotes (every defined remote + KitAction + KitEvent)
	Net.handle(h, name, ...): (boolean, any)   THE inbound path (real remotes call it too): ok + handler result
	                                           or ok=false + a reason ("unknown"|"bad"|"loading"|"limited"|"error")
	Net.runAction(h, action, a?, b?): ActionResult   the exact KitAction path: { ok, reason?, data?, state? }
	Net.send(h, eventName, payload?)  a KitEvent to one player (fakes: appended to h.outbox)
	Net.broadcast(eventName, payload?)
	Net.fire(h, remoteName, ...) / Net.fireAll(remoteName, ...)   a game "out" remote (fakes: outbox, payload = {...})
	Net.setStateBuilder(fn(h) -> table)   what ActionResult.state carries (set by Kit.Server)
	Net.stats(): { rejected, limited, errors }   Net.resetStats()
	Net.check(argSpec, value): boolean   (pure, exposed for tests)
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Handles = require(script.Parent.Handles)
local Store = require(script.Parent.Store)
local RateLimit = require(script.Parent.RateLimit)
local Protocol = require(script.Parent.Parent.Shared.Protocol)

type Handle = Handles.Handle

local Net = {}

export type ArgSpec = string | { t: string, min: number?, max: number?, len: number?, values: { any }?, optional: boolean? }
export type Spec = {
	kind: string?,
	dir: string?,
	args: { ArgSpec }?,
	perSec: number?,
	burst: number?,
	needsLoaded: boolean?,
}
export type ActionResult = { ok: boolean, reason: string?, data: any?, state: any? }

local MAX_STR = 64
local OUTBOX_CAP = 500

local specs: { [string]: Spec } = {}
local handlers: { [string]: (Handle, ...any) -> ...any } = {}
local actions: { [string]: { spec: Spec, fn: (Handle, any, any) -> (boolean, any) } } = {}
local remotes: { [string]: Instance } = {}
local eventRemote: RemoteEvent? = nil
local started = false
local stats = { rejected = 0, limited = 0, errors = 0 }
local stateBuilder: ((Handle) -> any)? = nil

local function finite(v: number): boolean
	return v == v and v ~= math.huge and v ~= -math.huge
end

function Net.check(spec: ArgSpec, v: any): boolean
	local s: { t: string, min: number?, max: number?, len: number?, values: { any }?, optional: boolean? }
	if type(spec) == "string" then
		local opt = string.sub(spec, -1) == "?"
		s = { t = if opt then string.sub(spec, 1, -2) else spec, optional = opt }
	else
		s = spec
	end
	if v == nil then
		return s.optional == true or s.t == "scalar"
	end
	local t = s.t
	if t == "num" or t == "int" then
		if type(v) ~= "number" or not finite(v) then
			return false
		end
		if t == "int" and v % 1 ~= 0 then
			return false
		end
		if (s.min and v < s.min) or (s.max and v > s.max) then
			return false
		end
		return true
	elseif t == "bool" then
		return type(v) == "boolean"
	elseif t == "str" then
		return type(v) == "string" and #v <= (s.len or MAX_STR)
	elseif t == "id" then
		return type(v) == "string" and #v >= 1 and #v <= MAX_STR and string.match(v, "^[%w_%-%.]+$") ~= nil
	elseif t == "enum" then
		return s.values ~= nil and table.find(s.values, v) ~= nil
	elseif t == "vec3" then
		return typeof(v) == "Vector3" and finite(v.X) and finite(v.Y) and finite(v.Z)
	elseif t == "scalar" then
		local ty = type(v)
		return ty == "boolean" or (ty == "number" and finite(v)) or (ty == "string" and #v <= MAX_STR)
	end
	return false
end

local function validArgs(args: { ArgSpec }, n: number, ...: any): boolean
	if n > #args then
		return false
	end
	for i, a in args do
		if not Net.check(a, (select(i, ...))) then
			return false
		end
	end
	return true
end

function Net.define(name: string, spec: Spec)
	if started then
		error("Kit.Net.define after Start: " .. name)
	end
	if name == Protocol.Remotes.KitAction or name == Protocol.Remotes.KitEvent then
		error("Kit.Net.define: reserved remote name " .. name)
	end
	specs[name] = spec
end

function Net.on(name: string, fn: (Handle, ...any) -> ...any)
	handlers[name] = fn
end

function Net.action(name: string, spec: Spec, fn: (Handle, any, any) -> (boolean, any))
	actions[name] = { spec = spec, fn = fn }
end

function Net.setStateBuilder(fn: (Handle) -> any)
	stateBuilder = fn
end

local function reject(reason: string): (boolean, any)
	if reason == "limited" then
		stats.limited += 1
	else
		stats.rejected += 1
	end
	return false, reason
end

function Net.handle(h: Handle, name: string, ...: any): (boolean, any)
	local spec = specs[name]
	if not spec or spec.dir == "out" or not h.present then
		return reject("unknown")
	end
	if not validArgs(spec.args or {}, select("#", ...), ...) then
		return reject("bad")
	end
	if spec.needsLoaded ~= false and not Store.isLoaded(h) then
		return reject("loading")
	end
	if spec.perSec and not RateLimit.allow(h.id, "R:" .. name, spec.perSec, spec.burst) then
		return reject("limited")
	end
	local fn = handlers[name]
	if not fn then
		return reject("unknown")
	end
	local ok, result = pcall(fn, h, ...)
	if not ok then
		stats.errors += 1
		warn("[Kit.Net] " .. name .. " handler error: " .. tostring(result))
		return false, "error"
	end
	return true, result
end

local function withState(h: Handle, r: ActionResult): ActionResult
	local sb = stateBuilder
	if sb and h.present then
		local ok, st = pcall(sb, h)
		if ok then
			r.state = st
		end
	end
	return r
end

function Net.runAction(h: Handle, action: any, a: any, b: any): ActionResult
	local ok, res = Net.handle(h, Protocol.Remotes.KitAction, action, a, b)
	if not ok then
		return withState(h, { ok = false, reason = res })
	end
	return res
end

-- The KitAction remote's own handler: per-action validation, rate limit and a pcall. Never yields.
specs[Protocol.Remotes.KitAction] = { kind = "function", args = { "id", "scalar", "scalar" }, perSec = 12, burst = 24 }
handlers[Protocol.Remotes.KitAction] = function(h: Handle, action: string, a: any, b: any): ActionResult
	local act = actions[action]
	if not act then
		stats.rejected += 1
		return withState(h, { ok = false, reason = "unknown" })
	end
	local spec = act.spec
	local n = if b ~= nil then 2 elseif a ~= nil then 1 else 0
	if not validArgs(spec.args or {}, n, a, b) then
		stats.rejected += 1
		return withState(h, { ok = false, reason = "bad" })
	end
	if not RateLimit.allow(h.id, "A:" .. action, spec.perSec or 4, spec.burst or 8) then
		stats.limited += 1
		return withState(h, { ok = false, reason = "limited" })
	end
	local pok, r1, r2 = pcall(act.fn, h, a, b)
	if not pok then
		stats.errors += 1
		warn("[Kit.Net] action " .. action .. " error: " .. tostring(r1))
		return withState(h, { ok = false, reason = "error" })
	end
	if r1 == true then
		return withState(h, { ok = true, data = r2 })
	end
	return withState(h, { ok = false, reason = if type(r2) == "string" then r2 else "bad" })
end

function Net.Start()
	if started then
		return
	end
	started = true
	local folder = ReplicatedStorage:FindFirstChild("Remotes")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "Remotes"
		folder.Parent = ReplicatedStorage
	end
	assert(folder, "Remotes folder")
	local ev = Instance.new("RemoteEvent")
	ev.Name = Protocol.Remotes.KitEvent
	ev.Parent = folder
	eventRemote = ev
	for name, spec in specs do
		local kind = spec.kind or "event"
		local inst: Instance
		if kind == "function" then
			local rf = Instance.new("RemoteFunction")
			rf.OnServerInvoke = function(player: Player, ...: any): any
				local h = Handles.of(player)
				if not h then
					stats.rejected += 1
					return if name == Protocol.Remotes.KitAction then { ok = false, reason = "loading" } else nil
				end
				local ok, res = Net.handle(h, name, ...)
				if name == Protocol.Remotes.KitAction and not ok then
					return withState(h, { ok = false, reason = res })
				end
				return if ok then res else nil
			end
			inst = rf
		elseif kind == "unreliable" then
			local ure = Instance.new("UnreliableRemoteEvent")
			if spec.dir ~= "out" then
				ure.OnServerEvent:Connect(function(player: Player, ...: any)
					local h = Handles.of(player)
					if h then
						Net.handle(h, name, ...)
					else
						stats.rejected += 1
					end
				end)
			end
			inst = ure
		else
			local re = Instance.new("RemoteEvent")
			if spec.dir ~= "out" then
				re.OnServerEvent:Connect(function(player: Player, ...: any)
					local h = Handles.of(player)
					if h then
						Net.handle(h, name, ...)
					else
						stats.rejected += 1
					end
				end)
			end
			inst = re
		end
		inst.Name = name
		inst.Parent = folder
		remotes[name] = inst
	end
end

local function toOutbox(h: Handle, name: string, payload: any)
	table.insert(h.outbox, { name = name, payload = payload })
	if #h.outbox > OUTBOX_CAP then
		table.remove(h.outbox, 1)
	end
end

function Net.send(h: Handle, name: string, payload: any?)
	if not h.present then
		return
	end
	if h.fake then
		toOutbox(h, name, payload)
		return
	end
	local ev = eventRemote
	local p = h.player
	if ev and p and p.Parent then
		ev:FireClient(p, name, payload)
	end
end

function Net.broadcast(name: string, payload: any?)
	for _, h in Handles.all() do
		Net.send(h, name, payload)
	end
end

function Net.fire(h: Handle, remoteName: string, ...: any)
	if not h.present then
		return
	end
	if h.fake then
		toOutbox(h, remoteName, { ... })
		return
	end
	local r = remotes[remoteName]
	local p = h.player
	if r and p and p.Parent then
		if r:IsA("RemoteEvent") or r:IsA("UnreliableRemoteEvent") then
			(r :: any):FireClient(p, ...)
		end
	end
end

function Net.fireAll(remoteName: string, ...: any)
	for _, h in Handles.all() do
		Net.fire(h, remoteName, ...)
	end
end

function Net.isStarted(): boolean
	return started
end

function Net.stats(): { rejected: number, limited: number, errors: number }
	return table.clone(stats)
end

function Net.resetStats()
	stats.rejected = 0
	stats.limited = 0
	stats.errors = 0
end

return Net
