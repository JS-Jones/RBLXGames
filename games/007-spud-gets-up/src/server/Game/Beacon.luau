--!strict
--[[
	Game/Beacon: the client error beacon, server side (owner: gameplay-engineer; copied from game 006).
	Remote ClientError (event in, one string <= 300 chars; Net rate limit 1/s burst 5) -> Beacon.report(h, line):
	at most Beacon.PerMin lines per player per 60 s, control characters stripped, capped at 300 chars. Each line goes
	into the server ring Beacon.ring (last 50; tests read it) and, on real servers, into a DataStore ring
	(Spud_ClientErrors_v1, key "ring": the last 50 { t, u, line }), written at most once per 30 s (UpdateAsync, pcall).
	Read it through Open Cloud (DataStore entries API, universe of the game's slot).
	Beacon.report(h, line): boolean    Beacon.ring: { { t, u, line } }    Beacon.step(dt)    Beacon.reset()
]]

local DataStoreService = game:GetService("DataStoreService")

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Kit = require(ReplicatedStorage:WaitForChild("Lib"):WaitForChild("Kit"):WaitForChild("Server")) :: any

-- the 006 Ctx stand-in: the kit Clock, and manual (tests) = no DataStore writes
local Ctx = {
	manual = false,
	now = function(): number
		return Kit.Clock.now()
	end,
}

local Beacon = {}

Beacon.PerMin = 5
Beacon.Max = 50
Beacon.Len = 300
Beacon.FlushEvery = 30
Beacon.Store = "Spud_ClientErrors_v1"

Beacon.ring = {} :: { { t: number, u: number, line: string } }
local pending: { any } = {}
local sent: { [number]: { number } } = {}
local acc = 0

function Beacon.report(h: any, line: any): boolean
	if type(line) ~= "string" or line == "" then
		return false
	end
	local now = Ctx.now()
	local list = sent[h.id]
	if not list then
		list = {}
		sent[h.id] = list
	end
	while #list > 0 and now - list[1] >= 60 do
		table.remove(list, 1)
	end
	if #list >= Beacon.PerMin then
		return false
	end
	table.insert(list, now)
	local clean = string.sub(string.gsub(line, "%c", " "), 1, Beacon.Len)
	local e = { t = os.time(), u = h.id, line = clean }
	table.insert(Beacon.ring, e)
	while #Beacon.ring > Beacon.Max do
		table.remove(Beacon.ring, 1)
	end
	if not h.fake then
		table.insert(pending, e)
		while #pending > Beacon.Max do
			table.remove(pending, 1)
		end
	end
	warn("[Spud client] " .. clean)
	return true
end

local function flush()
	if #pending == 0 then
		return
	end
	local batch = pending
	pending = {}
	task.spawn(function()
		pcall(function()
			local store = DataStoreService:GetDataStore(Beacon.Store)
			store:UpdateAsync("ring", function(old: any)
				local out = if type(old) == "table" then old else {}
				for _, e in batch do
					table.insert(out, e)
				end
				while #out > Beacon.Max do
					table.remove(out, 1)
				end
				return out
			end)
		end)
	end)
end

function Beacon.step(dt: number)
	acc += dt
	if acc >= Beacon.FlushEvery then
		acc = 0
		if not Ctx.manual then
			flush()
		end
	end
end

function Beacon.onLeave(h: any)
	sent[h.id] = nil
	if not Ctx.manual then
		flush()
	end
end

function Beacon.setManual(on: boolean)
	Ctx.manual = on
end

function Beacon.reset()
	table.clear(Beacon.ring)
	table.clear(pending)
	table.clear(sent)
	acc = 0
end

return Beacon
