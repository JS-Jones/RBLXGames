--!strict
--[[
	UI/Beacon (client; copied from game 005): the client error beacon (ui-engineer half; server half = gameplay-engineer). No human runs the client before players
	do, so a broken module must not fail silently.
	- ScriptContext.Error (every client script error) and Beacon.report(where, err) (every Ctx.warnOnce: each UI / View pcall failure)
	  send one short line to the server remote `ClientError` (RemoteEvent, one string <= 300 chars). The server keeps
	  the DataStore CC_ClientErrors_v1 (gameplay-engineer). Started by View.Start / UI.Start (the first client modules
	  to run); Control's errors arrive through ScriptContext.Error.
	- Rate limited on the client too: at most 5 lines per 60 s, the same line at most once per session, so an error in
	  a RenderStepped loop costs one line, not thousands. Lines queue (max 5) until the remote exists.
	- Never throws, never yields the caller.

	Beacon.Start()
	Beacon.report(where: string, err: any)
	Beacon.line(where, err): string   PURE: the one-line message that is sent ("Hud.map: <err> | <first frame>")
]]

local RunService = game:GetService("RunService")
local ScriptContext = game:GetService("ScriptContext")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Beacon = {}

local REMOTE = "ClientError"
local PER_MIN = 5
local MAX_LEN = 300

local sent: { number } = {}
local seen: { [string]: boolean } = {}
local queue: { string } = {}
local remote: RemoteEvent? = nil
local started = false

function Beacon.line(where: string, err: any): string
	local msg = tostring(err)
	msg = string.gsub(msg, "%s+", " ")
	local s = tostring(where) .. ": " .. msg
	if #s > MAX_LEN then
		s = string.sub(s, 1, MAX_LEN)
	end
	return s
end

local function findRemote(): RemoteEvent?
	if remote and remote.Parent then
		return remote
	end
	local folder = ReplicatedStorage:FindFirstChild("Remotes")
	local r = folder and folder:FindFirstChild(REMOTE)
	if r and r:IsA("RemoteEvent") then
		remote = r
		return r
	end
	return nil
end

local function allowed(): boolean
	local now = os.clock()
	while #sent > 0 and now - sent[1] > 60 do
		table.remove(sent, 1)
	end
	return #sent < PER_MIN
end

local function flush()
	if not RunService:IsClient() then
		return
	end
	local r = findRemote()
	if not r then
		return
	end
	while #queue > 0 and allowed() do
		local line = table.remove(queue, 1) :: string
		table.insert(sent, os.clock())
		pcall(function()
			(r :: RemoteEvent):FireServer(line)
		end)
	end
end

function Beacon.report(where: string, err: any)
	pcall(function()
		local line = Beacon.line(where, err)
		local key = string.sub(line, 1, 160)
		if seen[key] then
			return
		end
		seen[key] = true
		if #queue >= PER_MIN then
			return
		end
		table.insert(queue, line)
		flush()
	end)
end

function Beacon.Start()
	if started or not RunService:IsClient() then
		return -- headless tests run this on the server: no FireServer there
	end
	started = true
	ScriptContext.Error:Connect(function(message: string, trace: string, src: Instance?)
		local where = if src then src.Name else "?"
		local first = string.match(trace or "", "[^\n]+") or ""
		Beacon.report(where, tostring(message) .. " | " .. first)
	end)
	task.spawn(function()
		-- the queue drains once the remote exists and the minute window frees up
		while true do
			task.wait(5)
			if #queue > 0 then
				flush()
			end
		end
	end)
end

return Beacon
