--!strict
--[[
	Net: the client side of design/contract.md section 4 (ui-engineer). Every remote is optional: until the server
	(package S2) creates it, calls are no-ops and GameEvents can be STUBBED locally (Net.emit), so the whole client
	runs and is tested before the server exists.

	Net.Start(opts?)                  opts { wait: number? (seconds to look for Remotes, default 20) }
	Net.ready(): boolean              the Remotes folder was found
	Net.has(name): boolean
	Net.on(kind, fn): () -> ()        GameEvent { kind, ... } from the server, or a local Net.emit; returns disconnect
	Net.emit(kind, data?)             a local (stub) GameEvent through the same hub
	Net.onState(fn)                   ForkState verdicts
	Net.segment(startBlock, xs, ys, hs, claim)   ForkSegment
	Net.sync(digest, timeout?): answer?   GameSync (yields, at most timeout s, default 12); nil = no server answer
	Net.fire(name, ...)               ResetClimb ("confirm"), Wiggle, SetSetting (id, scalar), HintSeen (id), ClientError
	Net.action(name, ...): any        KitAction (RemoteFunction), e.g. Net.action("Prestige"); nil when missing
	Net.stub: boolean                 true while no GameSync exists (the client then plays locally)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = {}

Net.stub = true
local folder: Instance? = nil
local hub: { [string]: { (any) -> () } } = {}
local stateFns: { (any) -> () } = {}

function Net.on(kind: string, fn: (any) -> ()): () -> ()
	local list = hub[kind]
	if not list then
		list = {}
		hub[kind] = list
	end
	table.insert(list, fn)
	return function()
		local i = table.find(list :: { (any) -> () }, fn)
		if i then
			table.remove(list :: { (any) -> () }, i)
		end
	end
end

function Net.emit(kind: string, data: any?)
	local d = if type(data) == "table" then data else {}
	d.kind = kind
	for _, fn in table.clone(hub[kind] or {}) do
		local ok, err = pcall(fn, d)
		if not ok then
			warn("[Net] " .. kind .. ": " .. tostring(err))
		end
	end
end

function Net.onState(fn: (any) -> ())
	table.insert(stateFns, fn)
end

local function remote(name: string): Instance?
	local f = folder
	return if f then f:FindFirstChild(name) else nil
end

function Net.ready(): boolean
	return folder ~= nil
end

function Net.has(name: string): boolean
	return remote(name) ~= nil
end

function Net.segment(startBlock: number, xs: { number }, ys: { number }, hs: { number }, claim: { number })
	local r = remote("ForkSegment")
	if r and r:IsA("RemoteEvent") then
		r:FireServer(startBlock, xs, ys, hs, claim)
	end
end

function Net.fire(name: string, ...: any)
	local r = remote(name)
	if r and r:IsA("RemoteEvent") then
		r:FireServer(...)
	end
end

function Net.action(name: string, ...: any): any
	local r = remote("KitAction")
	if r and r:IsA("RemoteFunction") then
		local args = { ... }
		local ok, res = pcall(function()
			return (r :: RemoteFunction):InvokeServer(name, table.unpack(args))
		end)
		return if ok then res else nil
	end
	return nil
end

function Net.sync(digest: number, timeout: number?): any
	local r = remote("GameSync")
	if not (r and r:IsA("RemoteFunction")) then
		return nil
	end
	Net.stub = false
	local done, answer = false, nil
	task.spawn(function()
		local ok, res = pcall(function()
			return (r :: RemoteFunction):InvokeServer(digest)
		end)
		if ok and type(res) == "table" then
			answer = res
		end
		done = true
	end)
	local t0 = os.clock()
	while not done and os.clock() - t0 < (timeout or 12) do
		task.wait(0.05)
	end
	return answer
end

function Net.Start(opts: { wait: number? }?)
	local f = ReplicatedStorage:FindFirstChild("Remotes") or ReplicatedStorage:WaitForChild("Remotes", (opts and opts.wait) or 20)
	if not f then
		return
	end
	folder = f
	local function hook(child: Instance)
		if child.Name == "GameEvent" and child:IsA("RemoteEvent") then
			child.OnClientEvent:Connect(function(data)
				if type(data) == "table" and type(data.kind) == "string" then
					Net.emit(data.kind, data)
				end
			end)
		elseif child.Name == "ForkState" and child:IsA("RemoteEvent") then
			child.OnClientEvent:Connect(function(v)
				for _, fn in stateFns do
					local ok, err = pcall(fn, v)
					if not ok then
						warn("[Net] ForkState: " .. tostring(err))
					end
				end
			end)
		elseif child.Name == "GameSync" then
			Net.stub = false
		end
	end
	for _, c in f:GetChildren() do
		hook(c)
	end
	f.ChildAdded:Connect(hook)
end

-- tests: forget the remotes and listeners
function Net.reset()
	folder = nil
	table.clear(hub)
	table.clear(stateFns)
	Net.stub = true
end

return Net
