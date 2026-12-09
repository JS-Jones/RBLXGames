--!strict
--[[
	Game/Training rev 4: climb XP, Strength / Speed / Jump levels and floor unlocks (owner: gameplay-engineer; gdd §6,
	contract §1.6-§1.8). Unlimited levels. XP need from L: floor(20 L^1.15). All XP x Formula.bonus(Supersize).
	Climbing while carrying: per stud of NEW max height this trip, 1 Speed XP and strengthXp(studs, N) Strength XP.
	Strength = balls(L); Speed = WalkSpeed + floor unlocks (Config.Floors[k].Speed); Jump unlocks at Speed 6.

	Training.climb(P, studs)          climb XP (Trips.sample)
	Training.addXp(P, stat, xp)       stat "strength" | "speed" | "jump"; LevelUp { stat, level, effect }
	Training.setLevel(P, stat, level) (tests)
	Training.topFloor(P): number      highest unlocked floor
	On a Speed change: FloorUnlocked { floor } to the player + Fx FloorReached { userId, name, floor } to everyone,
	attribute TopFloor, the Floor leaderstat; JumpUnlocked when Speed reaches Config.Jump.UnlockSpeed.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ctx = require(script.Parent.Ctx)
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Formula = require(Shared.Formula)

local Training = {}

local function effectOf(stat: string, level: number): number
	if stat == "strength" then
		return Formula.balls(level)
	elseif stat == "speed" then
		return Formula.walkSpeed(level)
	end
	return Formula.jumpFloors(level)
end

local function onSpeedChanged(p: any, old: number, new: number)
	Ctx.sys.Players.applyWalk(p)
	local before, after = Formula.topFloor(old), Formula.topFloor(new)
	for f = before + 1, after do
		Ctx.event(p.h, "FloorUnlocked", { floor = f })
		Ctx.fxAll("FloorReached", { userId = p.h.id, name = p.h.name, floor = f })
	end
	if after ~= before then
		Ctx.sys.Boards.update(p)
		Ctx.sys.Players.setAttr(p, "TopFloor", after)
		Ctx.sys.Stats.refresh(p.h)
	end
	local J = Config.Jump.UnlockSpeed
	if old < J and new >= J then
		Ctx.event(p.h, "JumpUnlocked", {})
	end
end

function Training.addXp(p: any, stat: string, xp: number)
	local d = Ctx.data(p.h)
	if not d or xp <= 0 then
		return
	end
	local s = d[stat]
	if type(s) ~= "table" then
		return
	end
	local old = s.level
	s.xp += xp
	local guard = 0
	while s.xp >= Formula.xpNeed(s.level) and guard < 1000 do
		guard += 1
		s.xp -= Formula.xpNeed(s.level)
		s.level += 1
		Ctx.event(p.h, "LevelUp", { stat = stat, level = s.level, effect = effectOf(stat, s.level) })
	end
	if stat == "speed" and s.level ~= old then
		onSpeedChanged(p, old, s.level)
	end
	Ctx.dirty(p)
end

function Training.climb(p: any, studs: number)
	if studs <= 0 then
		return
	end
	local mult = Formula.bonus((Ctx.data(p.h) or {}).supersize or 0)
	Training.addXp(p, "strength", Formula.strengthXp(studs, p.carry) * mult)
	Training.addXp(p, "speed", studs * mult)
end

function Training.setLevel(p: any, stat: string, level: number)
	local d = Ctx.data(p.h)
	if not d or type(d[stat]) ~= "table" then
		return
	end
	local s = d[stat]
	local old = s.level
	s.level = math.max(1, math.floor(level))
	s.xp = 0
	if stat == "speed" then
		onSpeedChanged(p, old, s.level)
	end
	Ctx.dirty(p)
end

function Training.topFloor(p: any): number
	local _, speed = Ctx.sys.Players.levels(p)
	return Formula.topFloor(speed)
end

return Training
