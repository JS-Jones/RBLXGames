--!strict
--[[
	Game/Scoring: every Crumb (score 1:1, GDD §9 / Config.Points), saved stats and the match result (contract §9).

	Scoring.award(h, key, n?, pos?)   Score.add + own GameEvent points { n, key, pos }; n defaults to Config.Points[key]
	Scoring.stat(h, key, n?)          data.game.stats[key] += n (real saves; fakes in memory)
	Scoring.endLines(reason, ctx)     finish +10 / wipe +50 / fullFlight +100 / turretFled +25 and the winners;
	                                  ctx = { turret, pigeons = { h }, afkTurret: boolean }
	Scoring.won(h): boolean           K1 hook: was h a winner of the match that just finished
	Scoring.result(): { reason, side, winners }?      Scoring.clear()
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(ReplicatedStorage.Lib.Kit.Server) :: any
local Config = require(ReplicatedStorage.Shared.Config)

local Ctx = require(script.Parent.Ctx)

local Scoring = {}

local winners: { [number]: boolean } = {}
local result: { [string]: any }? = nil

function Scoring.award(h: any, key: string, n: number?, pos: Vector3?)
	local amount = n or (Config.Points :: any)[key] or 0
	if amount <= 0 or not h.present then
		return
	end
	Kit.Score.add(h, amount, key)
	Ctx.emit(h, "points", { n = amount, key = key, pos = pos })
end

function Scoring.stat(h: any, key: string, n: number?)
	if not Kit.Store.isLoaded(h) then
		return
	end
	Kit.Store.update(h, function(d: any)
		local st = d.game and d.game.stats
		if st then
			st[key] = (st[key] or 0) + (n or 1)
		end
	end)
	Kit.count(h, key, n or 1)
end

function Scoring.endLines(reason: string, ctx: { turret: any?, pigeons: { any }, afkTurret: boolean? })
	table.clear(winners)
	local P = Ctx.S.Pigeons
	local turret = ctx.turret
	local side = "none"
	if reason == "survived" then
		side = "pigeons"
	elseif reason == "wipe" then
		side = "turret"
	elseif reason == "turretLeft" then
		side = "pigeons"
	end
	for _, h in ctx.pigeons do
		if not h.present then
			continue
		end
		local r = P.rec(h)
		local alive = P.alive(h)
		if reason == "survived" and r.crossedRound >= Config.Match.Rounds then
			winners[h.id] = true
			Scoring.award(h, "fullFlight")
			Scoring.stat(h, "fullFlights")
		elseif reason == "turretLeft" and alive then
			winners[h.id] = true
			Scoring.award(h, "turretFled")
		end
		if r.cause ~= "sweep" and reason ~= "short" and reason ~= "error" then
			Scoring.award(h, "finish")
		end
		Scoring.stat(h, "matches")
	end
	if turret and turret.present then
		if reason == "wipe" then
			winners[turret.id] = true
			Scoring.award(turret, "wipe")
			Scoring.stat(turret, "turretWipes")
		end
		if not ctx.afkTurret and reason ~= "short" and reason ~= "error" and reason ~= "turretLeft" then
			Scoring.award(turret, "finish")
		end
		Scoring.stat(turret, "matches")
	end
	result = { reason = reason, side = side, winners = table.clone(winners) }
end

function Scoring.won(h: any): boolean
	return winners[h.id] == true
end

function Scoring.result(): { [string]: any }?
	return result
end

function Scoring.clear()
	table.clear(winners)
end

return Scoring
