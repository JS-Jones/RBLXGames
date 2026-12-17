--!strict
--[[
	Game/Carry: the platform pick-up and the ledge zone (owner: gameplay-engineer; contract §2.4, §2.6).
	Carry.grab(P): number        every platform ball -> your overhead stack (cap Carry.Max); GameEvent Grabbed { n, value }
	Carry.onPlatform(P): boolean Carry.onLedge(P): boolean
	Carry.step(dt)               10 Hz: walking into the dais grabs; OnLedge attribute
	The stack (P.carry, runs oldest first) is runtime-only: death, falls and leaving put it back on the platform.
]]

local Ctx = require(script.Parent.Ctx)

local Config = Ctx.Config
local Formula = Ctx.Formula
local Anchors = Ctx.Anchors
local Layout = Ctx.Layout

local Carry = {}

local acc = 0

function Carry.onPlatform(P: any): boolean
	local p = Ctx.pos(P)
	if not p then
		return false
	end
	local c = Anchors.Platform.center
	local flat = Vector3.new(p.X - c.X, 0, p.Z - c.Z).Magnitude
	return flat <= Config.Platform.Reach and p.Y - c.Y <= Config.Platform.MaxY and p.Y - c.Y >= -2
end

function Carry.onLedge(P: any): boolean
	local p = Ctx.pos(P)
	return p ~= nil and Layout.onLedge(p)
end

function Carry.grab(P: any): number
	local g = Ctx.data(P.h)
	if not g then
		return 0
	end
	local have = Formula.runsCount(P.carry) + (if P.drop then P.drop.left else 0)
	local room = Config.Carry.Max - have
	local n = math.min(room, Formula.runsCount(g.platform))
	if n <= 0 then
		return 0
	end
	local got = Formula.takeRuns(g.platform, n)
	local value = Formula.runsValue(got)
	for _, r in got do
		Formula.addRun(P.carry, r.k, r.v, r.n)
	end
	Ctx.event(P.h, "Grabbed", { n = n, value = value })
	Ctx.sys.Players.publish(P)
	Ctx.saveSoon(P)
	Ctx.dirty(P)
	return n
end

function Carry.step(dt: number)
	acc += dt
	if acc < 0.1 then
		return
	end
	acc = 0
	local P = Ctx.owner
	if not P or not P.ready then
		return
	end
	if Carry.onPlatform(P) and not Ctx.sys.Players.paused(P) then
		local g = Ctx.data(P.h)
		if g and #g.platform > 0 then
			Carry.grab(P)
		end
	end
	Ctx.attr(P, "OnLedge", Carry.onLedge(P))
end

function Carry.reset()
	acc = 0
end

return Carry
