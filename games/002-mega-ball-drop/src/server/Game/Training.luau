--!strict
--[[
	Game/Training: climb XP, Strength / Speed levels and deck unlocks (owner: gameplay-engineer; gdd §6, contract §6).
	M1: climbing while carrying. Each stud of NEW max height this trip (Trips.sample caps each 0.1 s sample) gives
	1 Speed XP and 1 + 0.05 * (balls - 1) Strength XP. XP need from level L: floor(40 * L^1.25).
	Strength = balls carried (max 40); Speed = WalkSpeed 16 + 0.6 * (L - 1) (max level 41); Speed 5 / 12 unlock
	the Mid / Top decks. (M2: training stations and PUMPED.)

	Training.climb(P, studs)          adds XP; sends GameEvent LevelUp { stat, level, effect } and DeckUnlocked { deck }
	Training.addXp(P, stat, xp)       Training.setLevel(P, stat, level)   (tests)
	Training.unlocked(P): { boolean } per deck
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ctx = require(script.Parent.Ctx)
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Formula = require(Shared.Formula)

local Training = {}

local function maxLevel(stat: string): number
	return if stat == "strength" then Config.Training.StrengthMax else Config.Training.SpeedMax
end

local function onSpeedChanged(p: any, old: number, new: number)
	Ctx.sys.Players.applyWalk(p)
	for d, deck in Config.Decks do
		if d > 1 and old < deck.Speed and new >= deck.Speed then
			Ctx.event(p.h, "DeckUnlocked", { deck = d })
		end
	end
end

function Training.addXp(p: any, stat: string, xp: number)
	local d = Ctx.data(p.h)
	if not d or xp <= 0 then
		return
	end
	local s = d[stat]
	local top = maxLevel(stat)
	if s.level >= top then
		s.xp = 0
		return
	end
	local old = s.level
	s.xp += xp
	while s.level < top and s.xp >= Formula.xpNeed(s.level) do
		s.xp -= Formula.xpNeed(s.level)
		s.level += 1
		local effect = if stat == "strength" then Formula.carryCap(s.level) else Formula.walkSpeed(s.level)
		Ctx.event(p.h, "LevelUp", { stat = stat, level = s.level, effect = effect })
	end
	if s.level >= top then
		s.xp = 0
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
	local mult = 1 + Config.Pay.Supersize * ((Ctx.data(p.h) or {}).supersize or 0)
	Training.addXp(p, "strength", Formula.strengthXp(studs, p.carry) * mult)
	Training.addXp(p, "speed", studs * mult)
end

function Training.setLevel(p: any, stat: string, level: number)
	local d = Ctx.data(p.h)
	if not d then
		return
	end
	local s = d[stat]
	local old = s.level
	s.level = math.clamp(math.floor(level), 1, maxLevel(stat))
	s.xp = 0
	if stat == "speed" then
		onSpeedChanged(p, old, s.level)
	end
	Ctx.dirty(p)
end

function Training.unlocked(p: any): { boolean }
	local _, speed = Ctx.sys.Players.levels(p)
	local out = {}
	for i, deck in Config.Decks do
		out[i] = speed >= deck.Speed
	end
	return out
end

return Training
