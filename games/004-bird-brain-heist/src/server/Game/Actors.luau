--!strict
--[[
	Game/Actors: one position/velocity source per handle (contract §2): a real player's HumanoidRootPart, or a
	virtual Flight body for fakes and bots (headless tests). Every system reads positions only through here.

	Actors.ensure(h): Actor       Actors.get(h): Actor?     Actors.remove(h)     Actors.reset()     Actors.all()
	Actors.root(h): BasePart?     a real player's root (nil for fakes or while respawning)
	Actors.pos(h): Vector3?       Actors.vel(h): Vector3
	Actors.setPos(h, pos, vel?, look?)   teleport (real: PivotTo the character; fake: the virtual body)
	Actors.lag(h): number         one-way owner lag estimate (s): GetNetworkPing (halved if Config.Hit.PingIsRTT); fakes 0
	Actors.body(h): Flight.Body?  the virtual body (fakes)      Actors.setBody(h, body)
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(ReplicatedStorage.Lib.Kit.Server) :: any
local Config = require(ReplicatedStorage.Shared.Config)
local Flight = require(ReplicatedStorage.Shared.Flight)

local Ctx = require(script.Parent.Ctx)

export type Actor = { h: any, body: Flight.Body? }

local Actors = {}

local byId: { [number]: Actor } = {}

function Actors.ensure(h: any): Actor
	local a = byId[h.id]
	if a then
		a.h = h
		return a
	end
	a = { h = h, body = nil }
	if h.fake then
		a.body = Flight.body(Ctx.anchors.lobbySpawn + Vector3.new(0, Config.Flight.RootSize / 2, 0))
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
		char:PivotTo(CFrame.lookAt(pos, pos + Vector3.new(dir.X, 0, dir.Z)))
		local r = Actors.root(h)
		if r then
			r.AssemblyLinearVelocity = vel or Vector3.zero
		end
	end
end

function Actors.lag(h: any): number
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
	return if Config.Hit.PingIsRTT then ping / 2 else ping
end

return Actors
