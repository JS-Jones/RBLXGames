--!strict
--[[
	Game/Actors: one position/velocity source per handle (contract §1.2, §3): a real player's HumanoidRootPart, or a
	virtual Flight body for fakes (headless tests). Every system reads positions only through here. Keeps a ring of
	(t, pos) samples (Config.Actors.RingSeconds) for swept tests and lag rewind.

	Actors.ensure(h): Actor    Actors.get(h)    Actors.remove(h)    Actors.reset()    Actors.all(): { Actor }
	Actors.root(h): BasePart?  a real player's root (nil for fakes or while respawning)
	Actors.pos(h): Vector3?    Actors.vel(h): Vector3
	Actors.setPos(h, pos, vel?, look?)   teleport (real: PivotTo the character; fake: the virtual body)
	Actors.sample(now)         record every actor's position (Game.tick, every Heartbeat)
	Actors.at(h, t): Vector3?  the position at time t (linear between samples; clamped to the ring)
	Actors.since(h, t): { { t, pos } }   samples newer than t (oldest first), for swept segments
	Actors.lag(h): number      one-way owner lag estimate (s): GetNetworkPing (halved when PingIsRTT); fakes 0 or the
	                           simulated lag set with Actors.setLag(h, seconds) (tests: 50 / 150 / 250 ms)
	Actors.body(h): Flight.Body?   Actors.setBody(h, body)
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(ReplicatedStorage.Lib.Kit.Server) :: any
local Config = require(ReplicatedStorage.Shared.Config)
local Flight = require(ReplicatedStorage.Shared.Flight)
local Sky = require(ReplicatedStorage.Shared.Sky)

export type Sample = { t: number, pos: Vector3 }
export type Actor = { h: any, body: Flight.Body?, ring: { Sample } }

local Actors = {}

local byId: { [number]: Actor } = {}
local fakeLag: { [number]: number } = {}

function Actors.ensure(h: any): Actor
	local a = byId[h.id]
	if a then
		a.h = h
		return a
	end
	a = { h = h, body = nil, ring = {} }
	if h.fake then
		local cf = Sky.spawn()
		a.body = Flight.body(cf.Position + Vector3.new(0, Config.Birds.SpawnUp, 0), cf.LookVector)
	end
	byId[h.id] = a
	return a
end

function Actors.get(h: any): Actor?
	return byId[h.id]
end

function Actors.remove(h: any)
	byId[h.id] = nil
end

function Actors.reset()
	table.clear(fakeLag)
	table.clear(byId)
end

function Actors.all(): { Actor }
	local out = {}
	for _, a in byId do
		table.insert(out, a)
	end
	return out
end

function Actors.root(h: any): BasePart?
	if h.fake then
		return nil
	end
	local char = Kit.Handles.character(h)
	local r = char and char:FindFirstChild("HumanoidRootPart")
	return if r and r:IsA("BasePart") then r else nil
end

function Actors.body(h: any): Flight.Body?
	local a = byId[h.id]
	return a and a.body
end

function Actors.setBody(h: any, b: Flight.Body)
	local a = Actors.ensure(h)
	a.body = b
end

function Actors.pos(h: any): Vector3?
	local a = byId[h.id]
	if a and a.body then
		return a.body.pos
	end
	local r = Actors.root(h)
	return r and r.Position
end

function Actors.vel(h: any): Vector3
	local a = byId[h.id]
	if a and a.body then
		return a.body.vel
	end
	local r = Actors.root(h)
	return if r then r.AssemblyLinearVelocity else Vector3.zero
end

function Actors.setPos(h: any, pos: Vector3, vel: Vector3?, look: Vector3?)
	local a = Actors.ensure(h)
	table.clear(a.ring)
	if a.body then
		local b = table.clone(a.body)
		b.pos = pos
		b.vel = vel or Vector3.zero
		b.dashT = 0
		a.body = b
		return
	end
	local char = Kit.Handles.character(h)
	if char then
		local dir = look or Vector3.new(0, 0, -1)
		local flat = Vector3.new(dir.X, 0, dir.Z)
		if flat.Magnitude < 1e-3 then
			flat = Vector3.new(0, 0, -1)
		end
		char:PivotTo(CFrame.lookAt(pos, pos + flat))
		local r = Actors.root(h)
		if r then
			r.AssemblyLinearVelocity = vel or Vector3.zero
		end
	end
end

function Actors.sample(now: number)
	local keep = Config.Actors.RingSeconds
	for _, a in byId do
		local p = Actors.pos(a.h)
		if p then
			local ring = a.ring
			table.insert(ring, { t = now, pos = p })
			while #ring > 2 and ring[1].t < now - keep do
				table.remove(ring, 1)
			end
		end
	end
end

function Actors.at(h: any, t: number): Vector3?
	local a = byId[h.id]
	if not a or #a.ring == 0 then
		return Actors.pos(h)
	end
	local ring = a.ring
	if t <= ring[1].t then
		return ring[1].pos
	end
	for i = #ring, 2, -1 do
		local s0, s1 = ring[i - 1], ring[i]
		if t >= s0.t then
			if t >= s1.t then
				return s1.pos
			end
			local k = (t - s0.t) / math.max(1e-6, s1.t - s0.t)
			return s0.pos:Lerp(s1.pos, k)
		end
	end
	return ring[#ring].pos
end

function Actors.since(h: any, t: number): { Sample }
	local a = byId[h.id]
	local out = {}
	if a then
		for _, s in a.ring do
			if s.t > t then
				table.insert(out, s)
			end
		end
	end
	return out
end

function Actors.setLag(h: any, seconds: number?)
	fakeLag[h.id] = seconds
end

function Actors.lag(h: any): number
	local fl = fakeLag[h.id]
	if fl then
		return fl
	end
	local p = h.player
	if not p then
		return 0
	end
	local ok, ping = pcall(function()
		return (p :: Player):GetNetworkPing()
	end)
	if not ok or type(ping) ~= "number" then
		return 0
	end
	return if Config.Actors.PingIsRTT then ping / 2 else ping
end

return Actors
