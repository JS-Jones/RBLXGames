--!strict
--[[
	Game/Guide (patch 4, owner 2026-12-13; owner: gameplay-engineer; contract §8.1). The saved tutorial CHAIN after the
	scripted trips 1-2 (Game/Tutorial keeps `tutorial` 0/1/2). Derived, never stored as a step:
	| guide       | when                                                                                         |
	| "pile"      | tutorial == 0 (before drop 1; the client also uses GameState.firstPickup for the first pick-up) |
	| "train"     | drop 1 done, Strength level < Tutorial.GuideStrength (5), the post-training drop not done    |
	| "taste"     | Strength >= 5, the free top-floor ride not used yet (saved topTaste; Tools.taste)  (2026-12-17) |
	| "pile2"     | Strength >= 5, the taste used but the post-training drop not done (saved guidePile)         |
	| "upgrades"  | guidePile, saved upgradesOpened not set (GuideSeen "upgrades")                              |
	| "shape"     | upgradesOpened, no shape bought yet (owner 2026-12-13: "ask the player to buy the next shape")  |
	| "goals"     | a shape bought, no GOALS milestone claimed yet and one is claimable (owner 2026-12-14)          |
	| "supersize" | the goals step done, Supersize tier 0 (the client shows arrows only while supersizeReady)    |
	| "done"      | after the first Supersize (any tier > 0), for good                                          |
	Saved (data.game): guidePile (bool; the first drop that ends with tutorial >= 1 and Strength >= 5), upgradesOpened
	(bool). Saves from before patch 4 (no guidePile key) with tutorial == Done and >= 2 drops start at "upgrades".

	Guide.of(h): string               the guide step (GameState.guide)
	Guide.ready(h): boolean           the player can pay their next Supersize now (GameState.supersizeReady)
	Guide.onJoin(P)                   the pre-patch-4 migration (before the first State)
	Guide.onDrop(P, tutBefore)        Balls, at every slam (after the tutorial advance)
	Guide.seen(P, what): boolean      the GuideSeen remote: "upgrades" sets upgradesOpened; anything else is ignored
	Guide.step(dt)                    4 Hz: a State push only when guide or supersizeReady CHANGES (Ctx.dirty)
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ctx = require(script.Parent.Ctx)
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Formula = require(Shared.Formula)

local Guide = {}

local function strengthOf(d: any): number
	return if type(d.strength) == "table" then tonumber(d.strength.level) or 1 else 1
end

-- owner 2026-12-13: the tutorial's "buy the next shape" step is done once you own any shape beyond the plain ball
function Guide.hasShape(h: any): boolean
	local Shop = Ctx.Kit and Ctx.Kit.Shop
	if not (Shop and Shop.enabled()) then
		return true -- no shop, no step
	end
	for i, id in Config.Cosmetics.Shapes or {} do
		if i > 1 and Shop.owns(h, id) then
			return true
		end
	end
	return false
end

-- owner 2026-12-14: "show players to go to milestones and get the first reward". Done once any milestone was claimed;
-- skipped when nothing is claimable (so the step can never block)
function Guide.goalsDone(h: any): boolean
	local d = Ctx.data(h)
	if d and type(d.milestones) == "table" then
		for _, v in d.milestones do
			if (tonumber(v) or 0) > 0 then
				return true
			end
		end
	end
	local M = Ctx.sys.Milestones
	return not M or M.claimable(h) <= 0
end

function Guide.of(h: any): string
	local d = Ctx.data(h)
	if not d then
		return "pile"
	end
	if (tonumber(d.supersize) or 0) > 0 then
		return "done"
	end
	if (tonumber(d.tutorial) or 0) <= 0 then
		return "pile"
	end
	if d.guidePile ~= true then
		if strengthOf(d) < Config.Tutorial.GuideStrength then
			return "train"
		end
		-- owner 2026-12-17: the free ride to the top (one drop from the top floor) before UPGRADES
		return if d.topTaste ~= true then "taste" else "pile2"
	end
	if d.upgradesOpened ~= true then
		return "upgrades"
	end
	if not Guide.hasShape(h) then
		return "shape"
	end
	if not Guide.goalsDone(h) then
		return "goals"
	end
	return "supersize"
end

function Guide.ready(h: any): boolean
	local d = Ctx.data(h)
	if not d then
		return false
	end
	local S = tonumber(d.supersize) or 0
	if Formula.supersizeMaxed(S) then
		return false
	end
	return Ctx.Kit.Currency.balance(h) >= Formula.supersizeCost(S)
end

function Guide.onJoin(p: any)
	local d = Ctx.data(p.h)
	if d and d.guidePile == nil then
		local drops = if type(d.stats) == "table" then tonumber(d.stats.drops) or 0 else 0
		d.guidePile = (tonumber(d.tutorial) or 0) >= Config.Tutorial.Done and drops >= 2
	end
	p.guide = Guide.of(p.h)
	p.ssReady = Guide.ready(p.h)
end

function Guide.onDrop(p: any, tutBefore: number)
	local d = Ctx.data(p.h)
	if d and d.guidePile ~= true and tutBefore >= 1 and strengthOf(d) >= Config.Tutorial.GuideStrength then
		d.guidePile = true
		Ctx.dirty(p)
	end
end

function Guide.seen(p: any, what: string): boolean
	local d = p.ready and Ctx.data(p.h)
	if not d or what ~= "upgrades" then
		return false
	end
	if d.upgradesOpened ~= true then
		d.upgradesOpened = true
		Ctx.dirty(p)
	end
	return true
end

local acc = 0
function Guide.step(dt: number)
	acc += dt
	if acc < 0.25 then
		return
	end
	acc = 0
	for _, p in Ctx.order do
		if p.ready then
			local g, r = Guide.of(p.h), Guide.ready(p.h)
			if g ~= p.guide or r ~= p.ssReady then
				p.guide, p.ssReady = g, r
				Ctx.dirty(p)
			end
		end
	end
end

return Guide
