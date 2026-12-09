--!strict
--[[
	Lib.Kit.UI.Client: the kit's Protocol client (Lib.Kit.Shared.Protocol). One per client; every UI module reads
	through it. The client only sends intents; the server decides.

	Client.Start(settings?)       idempotent. Finds ReplicatedStorage.Remotes.KitAction / KitEvent, listens to KitEvent,
	                              then calls Sync (retrying on "loading"/"limited") until the Catalog arrives.
		settings = { syncRetry = 1.5 (s between Sync tries), onFail = function(action, reason)? }
	Client.ready(): boolean       the Catalog has arrived
	Client.onReady(fn)            runs fn(catalog) now if ready, else once when it arrives
	Client.catalog(): Catalog?    Client.state(): State?     (the cached payloads, see Protocol)
	Client.on(name, fn): () -> () subscribe to a KitEvent by name (Protocol.Events). Returns disconnect.
	                              "State" fires after the cache updates (also for states returned by actions).
	Client.act(action, a?, b?, opts?): ActionResult
		Yields. Calls KitAction in a pcall; result.state (when present) updates the cache and fires "State".
		A failure calls settings.onFail(action, reason) unless opts.quiet. While the same action is still in flight,
		a repeat call returns { ok = false, reason = "busy" } without sending (double taps).
	Client.actAsync(action, a?, b?, onDone?)   the same in a new thread; onDone(result) when it returns
	Client.board(): { row }        KitState.Board decoded (the live round board, sorted by the server)
	Client.top(): { row }          KitState.Top decoded (the all-time top 10)
	Client.onBoard(fn) / Client.onTop(fn): () -> ()   fn(rows) whenever that value changes
	Client.phase(): string         workspace KitPhase ("Lobby" by default)
	Client.phaseEndsAt(): number   Client.now(): number (workspace:GetServerTimeNow())
	Client.attr(name): any         a LocalPlayer attribute (Protocol.Attr value)
	Client.Protocol                the Protocol table
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Protocol = require(script.Parent.Parent.Shared.Protocol)

local Client = {}
Client.Protocol = Protocol

type Map = { [string]: any }
type Listener = (...any) -> ()

local started = false
local settings: Map = { syncRetry = 1.5 }
local actionRemote: RemoteFunction? = nil
local catalog: Map? = nil
local state: Map? = nil
local listeners: { [string]: { Listener } } = {}
local readyWaiters: { (Map) -> () } = {}
local inFlight: { [string]: boolean } = {}
local boardRows: { Map } = {}
local topRows: { Map } = {}

local function emit(name: string, ...: any)
	local list = listeners[name]
	if not list then
		return
	end
	for _, fn in table.clone(list) do
		task.spawn(fn, ...)
	end
end

function Client.on(name: string, fn: Listener): () -> ()
	local list = listeners[name]
	if not list then
		list = {}
		listeners[name] = list
	end
	table.insert(list, fn)
	return function()
		local l = listeners[name]
		if l then
			local i = table.find(l, fn)
			if i then
				table.remove(l, i)
			end
		end
	end
end

local function setState(s: any)
	if type(s) == "table" then
		state = s
		emit(Protocol.Events.State, s)
	end
end

function Client.ready(): boolean
	return catalog ~= nil
end

function Client.onReady(fn: (Map) -> ())
	local c = catalog
	if c then
		task.spawn(fn, c)
	else
		table.insert(readyWaiters, fn)
	end
end

function Client.catalog(): Map?
	return catalog
end

function Client.state(): Map?
	return state
end

function Client.now(): number
	return workspace:GetServerTimeNow()
end

function Client.phase(): string
	local p = workspace:GetAttribute(Protocol.Attr.Phase)
	return if type(p) == "string" then p else "Lobby"
end

function Client.phaseEndsAt(): number
	return tonumber(workspace:GetAttribute(Protocol.Attr.PhaseEndsAt)) or 0
end

function Client.attr(name: string): any
	return Players.LocalPlayer:GetAttribute(name)
end

function Client.act(action: string, a: any?, b: any?, opts: Map?): Map
	local quiet = opts ~= nil and opts.quiet == true
	local remote = actionRemote
	if not remote then
		return { ok = false, reason = "loading" }
	end
	if inFlight[action] then
		return { ok = false, reason = "busy" }
	end
	inFlight[action] = true
	local ok, res = pcall(function()
		return remote:InvokeServer(action, a, b)
	end)
	inFlight[action] = nil
	local result: Map
	if ok and type(res) == "table" then
		result = res
	else
		result = { ok = false, reason = "error" }
	end
	if result.state then
		setState(result.state)
	end
	if not result.ok and not quiet then
		local onFail = settings.onFail
		if onFail then
			task.spawn(onFail, action, tostring(result.reason or "error"))
		end
	end
	return result
end

function Client.actAsync(action: string, a: any?, b: any?, onDone: ((Map) -> ())?)
	task.spawn(function()
		local r = Client.act(action, a, b)
		if onDone then
			onDone(r)
		end
	end)
end

local function decode(v: StringValue): { Map }
	local ok, data = pcall(HttpService.JSONDecode, HttpService, v.Value)
	if ok and type(data) == "table" then
		return data
	end
	return {}
end

function Client.board(): { Map }
	return boardRows
end

function Client.top(): { Map }
	return topRows
end

function Client.onBoard(fn: ({ Map }) -> ()): () -> ()
	return Client.on("_Board", fn)
end

function Client.onTop(fn: ({ Map }) -> ()): () -> ()
	return Client.on("_Top", fn)
end

local function watchState()
	local folder = ReplicatedStorage:WaitForChild(Protocol.StateFolder)
	local function bind(name: string, set: ({ Map }) -> (), event: string)
		task.spawn(function()
			local v = folder:WaitForChild(name)
			if not v:IsA("StringValue") then
				return
			end
			local sv = v :: StringValue
			local function update()
				local rows = decode(sv)
				set(rows)
				emit(event, rows)
			end
			sv.Changed:Connect(update)
			update()
		end)
	end
	bind(Protocol.State.Board, function(r)
		boardRows = r
	end, "_Board")
	bind(Protocol.State.Top, function(r)
		topRows = r
	end, "_Top")
end

local function sync()
	while catalog == nil do
		local r = Client.act(Protocol.Actions.Sync, nil, nil, { quiet = true })
		if r.ok and type(r.data) == "table" then
			catalog = r.data
			local waiters = readyWaiters
			readyWaiters = {}
			for _, fn in waiters do
				task.spawn(fn, r.data)
			end
			break
		end
		task.wait(settings.syncRetry or 1.5)
	end
end

function Client.Start(opts: Map?)
	if opts then
		for k, v in opts do
			settings[k] = v
		end
	end
	if started then
		return
	end
	started = true
	task.spawn(function()
		local remotes = ReplicatedStorage:WaitForChild(Protocol.RemotesFolder)
		local ev = remotes:WaitForChild(Protocol.Remotes.KitEvent) :: RemoteEvent
		ev.OnClientEvent:Connect(function(name: any, payload: any)
			if type(name) ~= "string" then
				return
			end
			if name == Protocol.Events.State then
				setState(payload)
			else
				emit(name, if type(payload) == "table" then payload else {})
			end
		end)
		actionRemote = remotes:WaitForChild(Protocol.Remotes.KitAction) :: RemoteFunction
		sync()
	end)
	task.spawn(watchState)
end

return Client
