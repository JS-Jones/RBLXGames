--!strict
--[[
	Game/Shove: light PvP (GDD 7). F / SHOVE pushes one player within 6 studs in front of you (25 studs/s for 0.3 s,
	x1.5 when you're bigger). Cooldown 12 s, off in the first 10 s and on protected players. No points.
	Shove.try(h): (boolean, string?)   reasons "notFree" | "early" | "cooldown" | "none"
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(ReplicatedStorage.Lib.Kit.Server)
local Config = require(ReplicatedStorage.Shared.Config)
local Rules = require(ReplicatedStorage.Shared.Rules)
local Ctx = require(script.Parent.Ctx)

local C = Config.Shove

local Shove = {}

local function lookOf(a: any): Vector3
	local r = Ctx.S.Actors.root(a)
	if r then
		return Rules.flat(r.CFrame.LookVector)
	end
	return a.look
end

function Shove.try(h: any): (boolean, string?)
	local A = Ctx.S.Actors
	local a = A.get(h)
	if not a or not Kit.Rounds.inRound(h) or not A.isFree(a) or Ctx.S.Ragdoll.isDown(a) then
		return false, "notFree"
	end
	if Kit.Rounds.elapsed() < C.OffFirst then
		Ctx.emit(h, "toast", { id = "ShoveTooSoon" })
		return false, "early"
	end
	local now = Ctx.now()
	if now < a.shoveReadyAt then
		Ctx.emit(h, "toast", { id = "ShoveCooldown" })
		return false, "cooldown"
	end
	local p = A.pos(a)
	if not p then
		return false, "notFree"
	end
	local look = lookOf(a)
	if look.Magnitude < 1e-3 then
		look = Vector3.new(0, 0, -1)
	end
	local origin = CFrame.lookAt(p, p + look.Unit)
	local best, bd = nil, math.huge
	for _, b in A.all() do
		if b ~= a and A.isFree(b) then
			local q = A.pos(b)
			if q and Rules.inCone(origin, q, C.Range, C.Cone) then
				local d = Rules.flat(q - p).Magnitude
				if d < bd then
					best, bd = b, d
				end
			end
		end
	end
	if not best then
		return false, "none"
	end
	if A.isProtected(best) then
		Ctx.emit(h, "toast", { id = "ShoveProtected" })
		return false, "none"
	end
	local q = A.pos(best) :: Vector3
	local dir = Rules.flat(q - p)
	dir = if dir.Magnitude > 0.1 then dir.Unit else look.Unit
	local mult = if Rules.sizeScale(a.size) > Rules.sizeScale(best.size) then C.BigMult else 1
	Ctx.S.Ragdoll.shove(best, dir * C.Speed * mult, C.Time)
	a.shoveReadyAt = now + C.Cooldown
	Kit.Handles.setAttr(h, "ShoveReadyAt", a.shoveReadyAt)
	Ctx.emit(h, "bump", { other = best.h.name })
	Ctx.emit(best.h, "bumped", { by = h.name })
	return true, nil
end

return Shove
