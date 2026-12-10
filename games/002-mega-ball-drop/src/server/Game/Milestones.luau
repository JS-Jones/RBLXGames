--!strict
--[[
	Game/Milestones rev 9: the GOALS board data and claims (owner: gameplay-engineer; gdd rev 8 §13.1, contract §1.13).
	Saved: data.game.milestones[track] = the last CLAIMED step (levels: the level; counts: the step's total).

	Milestones.avg(h): number            max(Goals.AvgMin, the last-10 average drop)
	Milestones.rows(h): { Row }          one row per track in Config.Goals.Order, showing the NEXT step:
	        Row = { track, step (target), progress, reward (Tickets now; 0 for info rows), claimable, info?, done? }
	        tracks: strength / speed (rev 9: every 3 levels, 3 x avg), floors (2..10 owned, info: the first drop there
	        pays 25% of the cost), bestdrop (rev 9: Kit Score best >= 1K, 10K, ... 5 x avg), drops / rings / jackpots
	        (Config.Goals steps x avg), supersize (info: the tier)
	Milestones.claim(P, track): { ok, reason?, reward, row }   the ClaimMilestone remote: one step at a time,
	        reward = Mult x avg x Robux.boost (x2 Tickets / VIP / invites), credited; reasons "loading" "info" "notyet" "bad"
	Milestones.claimable(h): number      the badge count (also GameState.goals.claimable)
	Milestones.daily(h): table?          Kit Daily.view + each challenge's game top-up (Goals.topUp) + streakTotal
	Milestones.onDirty(h)                after a Kit ClaimDaily (daily.lastClaim = today, once per day): tops the streak
	                                     reward up to max(fixed_d, Goals.Streak[d] x avg) (GameEvent StreakTopUp)
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ctx = require(script.Parent.Ctx)
local Config = require(ReplicatedStorage.Shared.Config)

local Milestones = {}

local G = Config.Goals

function Milestones.avg(h: any): number
	local d = Ctx.data(h)
	local sum, n = 0, 0
	for _, v in (if d then d.last10 else nil) or {} do
		if type(v) == "number" and v == v and v < math.huge then
			sum += v
			n += 1
		end
	end
	return math.max(G.AvgMin, if n > 0 then sum / n else 0)
end

local COUNT = { drops = "Drops", rings = "Rings", jackpots = "Jackpots", bestdrop = "Bestdrop" }
local LEVEL = { strength = "Strength", speed = "Speed" }

local function row(h: any, track: string): { [string]: any }?
	local d = Ctx.data(h)
	if not d then
		return nil
	end
	local claimed = if type(d.milestones) == "table" then tonumber(d.milestones[track]) or 0 else 0
	local avg = Milestones.avg(h)
	if LEVEL[track] then
		local def = G[LEVEL[track]]
		local level = if type(d[track]) == "table" then d[track].level else 1
		local step = (claimed // def.Every + 1) * def.Every
		return { track = track, step = step, progress = level, reward = math.floor(def.Mult * avg),
			claimable = level >= step }
	elseif COUNT[track] then
		local def = G[COUNT[track]]
		local total = if track == "bestdrop" then tonumber(Ctx.Kit.Score.best(h)) or 0
			elseif type(d.stats) == "table" then tonumber(d.stats[track]) or 0
			else 0
		for i, st in def.Steps do
			if st > claimed then
				return { track = track, step = st, progress = total, reward = math.floor(def.Mults[i] * avg),
					claimable = total >= st }
			end
		end
		local last = def.Steps[#def.Steps]
		return { track = track, step = last, progress = total, reward = 0, claimable = false, done = true }
	elseif track == "floors" then
		local owned = Ctx.sys.Floors.owned(h)
		local nextK = math.min(owned + 1, Config.FloorCount)
		return { track = track, step = nextK, progress = owned, reward = 0, claimable = false, info = true,
			done = owned >= Config.FloorCount, firstVisit = math.floor(Config.FirstVisit.Share * Config.Floors[nextK].Cost) }
	elseif track == "supersize" then
		local S = d.supersize or 0
		return { track = track, step = S + 1, progress = S, reward = 0, claimable = false, info = true }
	end
	return nil
end

function Milestones.rows(h: any): { any }
	local out = {}
	for _, track in G.Order do
		local r = row(h, track)
		if r then
			table.insert(out, r)
		end
	end
	return out
end

function Milestones.claimable(h: any): number
	local n = 0
	for _, r in Milestones.rows(h) do
		if r.claimable then
			n += 1
		end
	end
	return n
end

function Milestones.claim(p: any, track: string): { [string]: any }
	local d = Ctx.data(p.h)
	if not p.ready or not d then
		return { ok = false, reason = "loading", reward = 0 }
	end
	local r = row(p.h, track)
	if not r then
		return { ok = false, reason = "bad", reward = 0 }
	end
	if r.info then
		return { ok = false, reason = "info", reward = 0, row = r }
	end
	if not r.claimable then
		return { ok = false, reason = "notyet", reward = 0, row = r }
	end
	if type(d.milestones) ~= "table" then
		d.milestones = {}
	end
	d.milestones[track] = r.step
	local reward = math.floor(r.reward * Ctx.sys.Robux.boost(p))
	Ctx.credit(p.h, reward, "milestone")
	Ctx.event(p.h, "Milestone", { track = track, step = r.step, reward = reward })
	Ctx.dirty(p)
	return { ok = true, reward = reward, row = row(p.h, track) }
end

function Milestones.onDirty(h: any)
	local D = Ctx.Kit.Daily
	local gd = Ctx.data(h)
	local blob = Ctx.Kit.Store.get(h)
	if not (D.enabled() and gd and blob and type(blob.daily) == "table") then
		return
	end
	local today = D.today()
	if blob.daily.lastClaim ~= today or gd.streakTop == today then
		return
	end
	gd.streakTop = today
	local day = math.clamp(tonumber(blob.daily.streak) or 1, 1, #G.Streak)
	local fixed = D.rewards()[day] or 0
	local total = math.max(fixed, math.floor(G.Streak[day] * Milestones.avg(h)))
	if total > fixed then
		Ctx.credit(h, total - fixed, "streak")
		Ctx.event(h, "StreakTopUp", { day = day, amount = total - fixed, total = total })
	end
end

function Milestones.daily(h: any): { [string]: any }?
	local D = Ctx.Kit.Daily
	if not D.enabled() then
		return nil
	end
	local v = D.view(h)
	local avg = Milestones.avg(h)
	for _, c in v.challenges or {} do
		local k = G.Quest[c.stat]
		c.total = if k then math.max(c.reward, math.floor(k * avg)) else c.reward
	end
	local day = math.clamp(tonumber(v.streakDay) or 1, 1, #G.Streak)
	v.streakTotal = math.max(tonumber(v.nextReward) or 0, math.floor(G.Streak[day] * avg))
	return v
end

return Milestones
