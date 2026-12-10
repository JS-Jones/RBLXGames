--!strict
--[[
	Game/Training rev 8: climb XP, Strength / Speed levels (owner: gameplay-engineer; gdd rev 8 §6, contract §1.6).
	Jump is removed; floors are bought (Game/Floors). Unlimited levels. XP need from L: floor(20 L^1.15). All XP x
	Formula.bonus(Supersize). Climbing while carrying: per stud of NEW max height this trip, 1 Speed XP and
	strengthXp(studs, baseCarry) Strength XP. Strength = balls(L); Speed = WalkSpeed (Formula.walkSpeed, visible).

	Training.climb(P, studs)          climb XP (Trips.sample)
	Training.addXp(P, stat, xp)       stat "strength" | "speed"; LevelUp { stat, level, effect, milestoneReady? }
	                                  (rev 8: every 5th level is a claimable GOALS milestone, Game/Milestones)
	Training.setLevel(P, stat, level) (tests)
	Training.topFloor(P): number      the highest OWNED floor (Floors.owned)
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
	end
	return Formula.walkSpeed(level)
end

local function onSpeedChanged(p: any, _old: number, _new: number)
	Ctx.sys.Players.applyWalk(p)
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
		local ev: { [string]: any } = { stat = stat, level = s.level, effect = effectOf(stat, s.level) }
		-- rev 8: level milestones are CLAIMED on the GOALS board (Game/Milestones); LevelUp says one is ready
		if s.level % Config.Goals[if stat == "strength" then "Strength" else "Speed"].Every == 0 then
			ev.milestoneReady = true
		end
		Ctx.event(p.h, "LevelUp", ev)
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
	Training.addXp(p, "strength", Formula.strengthXp(studs, p.baseCarry or p.carry) * mult)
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
	return Ctx.sys.Floors.owned(p)
end

return Training
