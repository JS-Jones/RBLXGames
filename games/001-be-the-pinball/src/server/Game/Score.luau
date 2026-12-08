--!strict
-- Score: every point goes through here (GDD 9, design/contract.md 5.3). The client never sends a point value.
--   Score.add(ps, base, source, opts?) -> points   GIANT (bumpers), ROAR multiplier, Surge; table-points rate cap;
--                                                  game score + cycle points (not echo); ScoreUpdate, NewBest
--   Score.addCycle(ps, delta)                      crown steals (cycle points only)
--   Score.rollback(ps, since)                      strikes: removes the points scored since `since`
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Clock = require(script.Parent.Clock)
local Registry = require(script.Parent.Registry)
local Net = require(script.Parent.Net)
local Sys = require(script.Parent.Sys)

type PState = Registry.PState

local Score = {}

-- Table sources count toward Validation.TablePointsPerSecMax (pre-multiplier, averaged over 3 s).
local TABLE_SOURCES = { Bumper = true, Sling = true, Lane = true, LaneRelit = true, Post = true, NestSkull = true }
local CAP_WINDOW = 3

export type Opts = { giant: boolean?, noMult: boolean?, noSurge: boolean?, echo: boolean?, x: number?, y: number? }

function Score.add(ps: PState, base: number, source: string, opts: Opts?): number
	local run = ps.run
	if not run or base <= 0 then
		return 0
	end
	local o: Opts = opts or {}
	local now = Clock.now()
	if TABLE_SOURCES[source] then
		local sum = 0
		local log = run.tableLog
		while #log > 0 and now - log[1].t > CAP_WINDOW do
			table.remove(log, 1)
		end
		for _, e in log do
			sum += e.base
		end
		if sum + base > Config.Validation.TablePointsPerSecMax * CAP_WINDOW then
			return 0
		end
		table.insert(log, { t = now, base = base })
	end
	local mult = 1
	if o.giant and ps.size == "Giant" then
		mult *= Config.Bumper.GiantMult
	end
	if not o.noMult then
		mult *= run.multiplier
	end
	if not o.noSurge and not o.echo and Sys.Cycle then
		mult *= Sys.Cycle.pointsMult()
	end
	local points = math.floor(base * mult + 0.5)
	run.score += points
	if points > 0 then
		run.lastScoreAt = now
	end
	local cyclePart = 0
	if o.echo then
		run.echoPoints += points
	else
		cyclePart = points
		if Sys.Cycle then
			Sys.Cycle.addPoints(ps, points)
		end
	end
	table.insert(run.pointsLog, { t = now, points = points, cycle = cyclePart })
	while #run.pointsLog > 0 and now - run.pointsLog[1].t > Config.Validation.StrikeWindow + 1 do
		table.remove(run.pointsLog, 1)
	end
	Registry.setAttr(ps, "Score", run.score)
	Net.send(ps, "ScoreUpdate", { score = run.score, delta = points, source = source, mult = mult, x = o.x, y = o.y })
	-- rev 4: NEW BEST from the first round (best = best round score).
	local best = ps.data.bestScore or 0
	if not run.newBestFired and best > 0 and run.score > best then
		run.newBestFired = true
		ps.roundNewBest = true
		Net.send(ps, "NewBest", { score = run.score })
	end
	return points
end

function Score.addCycle(ps: PState, delta: number)
	if Sys.Cycle then
		Sys.Cycle.addPoints(ps, delta)
	end
end

function Score.rollback(ps: PState, since: number)
	local run = ps.run
	if not run then
		return
	end
	local game, cycle = 0, 0
	local keep = {}
	for _, e in run.pointsLog do
		if e.t >= since then
			game += e.points
			cycle += e.cycle
		else
			table.insert(keep, e)
		end
	end
	run.pointsLog = keep
	if game > 0 then
		run.score = math.max(0, run.score - game)
		Registry.setAttr(ps, "Score", run.score)
		if cycle > 0 then
			Score.addCycle(ps, -math.min(cycle, ps.cyclePoints))
		end
		Net.send(ps, "ScoreUpdate", { score = run.score, delta = -game, source = "Rollback", mult = 1 })
	end
end

return Score
