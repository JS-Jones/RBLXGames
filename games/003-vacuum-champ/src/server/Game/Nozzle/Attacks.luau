--!strict
--[[
	Game/Nozzle/Attacks: tells, hit resolution, Slip and suction (contract 7, adv. 6). Server-authoritative.
	Hit  = inside the area at impact AND at impact - HitGrace (the grace favours the dodger), plus a clear ray from
	       the glove / floor head to the target through Solid.
	Slip = inside at impact - SlipWindow and not hit (punches only).

	Attacks.resolve(name, pivot: CFrame): { hit: { Actor }, slipped: { Actor } }
	Attacks.suctionStep(pivot, ignoreWalls: boolean, coneDeg?)   pulls everyone in the cone, captures at 3 studs
	Attacks.punchOrigin(pivot): CFrame   Attacks.mouth(pivot): CFrame
	Attacks.inArea(name, pivot, p, size): boolean
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Rules = require(ReplicatedStorage.Shared.Rules)
local Ctx = require(script.Parent.Parent.Ctx)
local Nav = require(script.Parent.Nav)

local Attacks = {}

local function flatCF(pivot: CFrame, offset: CFrame): CFrame
	local p = (pivot * offset).Position
	local look = Rules.flat(pivot.LookVector)
	if look.Magnitude < 1e-3 then
		look = Vector3.new(0, 0, -1)
	end
	return CFrame.lookAt(p, p + look.Unit)
end

function Attacks.punchOrigin(pivot: CFrame): CFrame
	return flatCF(pivot, Rules.nozzleGeometry().gloves)
end

function Attacks.mouth(pivot: CFrame): CFrame
	return flatCF(pivot, Rules.nozzleGeometry().floorHead)
end

local function suctionRange(size: string): number
	return Rules.suctionRange(size, Ctx.S.Bells.scaling().suction)
end

function Attacks.inArea(name: string, pivot: CFrame, p: Vector3, size: string): boolean
	if name == "Suction" then
		local m = Attacks.mouth(pivot)
		return Rules.inCone(m, p, suctionRange(size), Config.Attacks.Suction.cone) and Nav.lineClear(m.Position, p, Ctx.floorY + 1.5)
	end
	local spec = (Config.Attacks :: any)[name]
	if not spec then
		return false
	end
	local o = Attacks.punchOrigin(pivot)
	return Rules.inCone(o, p, spec.reach, spec.cone) and Nav.lineClear(o.Position, p, Ctx.floorY + 2)
end

local function targetable(a: any): boolean
	return Ctx.S.Actors.isFree(a) and not Ctx.S.Actors.isProtected(a)
end

function Attacks.resolve(name: string, pivot: CFrame): { hit: { any }, slipped: { any } }
	local res = { hit = {}, slipped = {} }
	if name == "Suction" then
		return res
	end
	local spec = (Config.Attacks :: any)[name]
	if not spec then
		return res
	end
	local now = Ctx.now()
	local A = Ctx.S.Actors
	local origin = Attacks.punchOrigin(pivot)
	for _, a in A.all() do
		if targetable(a) then
			local p0 = A.posAt(a, now)
			local p1 = A.posAt(a, now - Config.HitGrace)
			local p3 = A.posAt(a, now - Config.SlipWindow)
			local in0 = p0 ~= nil and Attacks.inArea(name, pivot, p0, a.size)
			local in1 = p1 ~= nil and Attacks.inArea(name, pivot, p1, a.size)
			if in0 and in1 and p0 then
				local away = Rules.flat(p0 - origin.Position)
				local dir = if away.Magnitude > 0.1 then away.Unit else Rules.flat(origin.LookVector).Unit
				local knock = dir * spec.knock * Rules.knockMult(a.size) + Vector3.new(0, spec.knock * 0.4, 0)
				Ctx.S.Ragdoll.bonk(a, spec.ragdoll, knock)
				Ctx.emit(a.h, "hit", { attack = name })
				table.insert(res.hit, a)
			elseif p3 and Attacks.inArea(name, pivot, p3, a.size) then
				Ctx.S.Scoring.slip(a)
				table.insert(res.slipped, a)
			end
		end
	end
	return res
end

function Attacks.suctionStep(pivot: CFrame, ignoreWalls: boolean, coneDeg: number?): number
	local m = Attacks.mouth(pivot)
	local pulled = 0
	for _, a in Ctx.S.Actors.all() do
		if targetable(a) then
			local p = Ctx.S.Actors.pos(a)
			if p then
				local range = suctionRange(a.size)
				local inside = Rules.inCone(m, p, range, coneDeg or Config.Attacks.Suction.cone)
				if inside and not ignoreWalls then
					inside = Nav.lineClear(m.Position, p, Ctx.floorY + 1.5)
				end
				if inside then
					pulled += 1
					Ctx.S.Ragdoll.pull(a, m.Position, Rules.pullSpeed(a.size), 0.25)
					if Rules.flat(p - m.Position).Magnitude <= Config.CaptureDist then
						Ctx.S.Bin.capture(a)
					end
				end
			end
		end
	end
	return pulled
end

return Attacks
