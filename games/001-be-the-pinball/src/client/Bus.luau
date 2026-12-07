--!strict
--[[
	Bus: the one client event bus (design/contract.md 4.1). Owner: gameplay-engineer (WP-Table).
	It carries the client-sim events (fired by Table/Reporter) and every server Event, under the GDD 20 names.
	UI, audio, Hunt and juice subscribe; nothing on the bus touches the sim.

	Bus.On(name, fn): () -> ()        -- returns a disconnect function
	Bus.Fire(name, payload?)          -- synchronous; each handler is pcall-wrapped (a failing handler warns, at most
	                                     once per 10 s per event name, and never stops the others)
	Bus.Last(name): { [string]: any }? -- the last payload fired under that name (late subscribers)
	Bus.Start()                        -- connects ReplicatedStorage.Remotes.Event (waits in a task, never blocks)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

type Payload = { [string]: any }
type Handler = (Payload) -> ()

local Bus = {}

local handlers: { [string]: { Handler } } = {}
local last: { [string]: Payload } = {}
local warnedAt: { [string]: number } = {}
local started = false

local function warnOnce(key: string, msg: string)
	local now = os.clock()
	local at = warnedAt[key]
	if at and now - at < 10 then
		return
	end
	warnedAt[key] = now
	warn("[Bus] " .. msg)
end

function Bus.On(name: string, fn: Handler): () -> ()
	local list = handlers[name]
	if not list then
		list = {}
		handlers[name] = list
	end
	table.insert(list, fn)
	local connected = true
	return function()
		if not connected then
			return
		end
		connected = false
		local l = handlers[name]
		if l then
			local i = table.find(l, fn)
			if i then
				table.remove(l, i)
			end
		end
	end
end

function Bus.Fire(name: string, payload: Payload?)
	local p: Payload = if type(payload) == "table" then payload else {}
	last[name] = p
	local list = handlers[name]
	if not list then
		return
	end
	-- a snapshot, so handlers may disconnect (or connect) while we iterate
	for _, fn in table.clone(list) do
		local ok, err = pcall(fn, p)
		if not ok then
			warnOnce(name, "handler for " .. name .. " failed: " .. tostring(err))
		end
	end
end

function Bus.Last(name: string): Payload?
	return last[name]
end

function Bus.Start()
	if started then
		return
	end
	started = true
	task.spawn(function()
		local timeout = 30
		local okConfig, Config = pcall(function()
			return require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")) :: any
		end)
		if okConfig and Config and Config.Net then
			timeout = Config.Net.RemotesTimeout
		end
		local remote: Instance? = nil
		while not remote do
			local folder = ReplicatedStorage:WaitForChild("Remotes", timeout)
			local ev = folder and folder:WaitForChild("Event", 5)
			if ev and ev:IsA("RemoteEvent") then
				remote = ev
			else
				warnOnce("remotes", "ReplicatedStorage.Remotes.Event not found yet; retrying every 5 s")
				task.wait(5)
			end
		end
		(remote :: RemoteEvent).OnClientEvent:Connect(function(name: any, payload: any)
			if type(name) ~= "string" then
				return
			end
			Bus.Fire(name, if type(payload) == "table" then payload else {})
		end)
	end)
end

return Bus
