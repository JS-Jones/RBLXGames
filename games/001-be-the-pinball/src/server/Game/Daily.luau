--!strict
-- Daily: the 7-day login streak and the 3 daily challenges (GDD 17.1-17.2; design/contract.md 5.3).
-- Days are UTC day numbers (os.time() // 86400). Challenges count from game 1 (hidden until stage 3).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Registry = require(script.Parent.Registry)
local Net = require(script.Parent.Net)
local Sys = require(script.Parent.Sys)

type PState = Registry.PState

local Daily = {}

local CH = Config.Challenges
local POOL: { [string]: { id: string, target: number, diff: string } } = {}
for _, c in CH.Pool do
	POOL[c.id] = { id = c.id, target = c.target, diff = c.diff }
end

function Daily.today(): number
	return math.floor(os.time() / 86400) + (Sys.dayOffset or 0)
end

-- Unix time of the next challenge refresh (00:00 UTC), comparable with workspace:GetServerTimeNow().
function Daily.resetAt(): number
	return (Daily.today() + 1 - (Sys.dayOffset or 0)) * 86400 + CH.ResetHourUtc * 3600
end

-- Pure: the claimable streak day given the last claimed day number, today, and the last claimed streak day (1..7).
function Daily.streakAdvance(lastDay: number, today: number, day: number): number
	if lastDay == today then
		return day
	elseif lastDay == today - 1 then
		return (day % 7) + 1
	end
	return 1
end

-- Pure: the day's set, 1 Easy + 1 Medium + 1 Hard, seeded with userId + day.
function Daily.pick(userId: number, day: number): { string }
	local rng = Random.new(math.abs(math.floor(userId)) + day)
	local out = {}
	for _, diff in { "Easy", "Medium", "Hard" } do
		local opts = {}
		for _, c in CH.Pool do
			if c.diff == diff then
				table.insert(opts, c.id)
			end
		end
		if #opts > 0 then
			table.insert(out, opts[rng:NextInteger(1, #opts)])
		end
	end
	return out
end

function Daily.streakView(data: { [string]: any }): { day: number, total: number, claimable: boolean, nextDay: number, nextReward: { fossils: number, lanterns: number?, rareLure: boolean? } }
	local today = Daily.today()
	local claimable = data.streakLastDay ~= today and (data.gamesPlayed or 0) >= Config.Onboarding.StreakStage
	local claimDay = Daily.streakAdvance(data.streakLastDay or 0, today, data.streakDay or 0)
	local shownDay = if data.streakLastDay == today then data.streakDay else claimDay
	local nextDay = if data.streakLastDay == today then (data.streakDay % 7) + 1 else claimDay
	local r = Config.Streak.Rewards[nextDay] or Config.Streak.Rewards[1]
	return {
		day = shownDay,
		total = data.streakTotal or 0,
		claimable = claimable,
		nextDay = nextDay,
		nextReward = { fossils = r.fossils, lanterns = (r :: any).lanterns, rareLure = (r :: any).rareLure },
	}
end

local function newSet(ps: PState, day: number)
	local data = ps.data
	local ids = Daily.pick(ps.id, day)
	local list = {}
	for _, id in ids do
		table.insert(list, { id = id, progress = 0, done = false })
	end
	data.challenges = list
	data.challengeDay = day
	data.challengesAllPaid = false
end

-- A new UTC day starts a new set, but never in the middle of a game (GDD 23).
function Daily.refreshIfNewDay(ps: PState)
	local today = Daily.today()
	if ps.data.challengeDay ~= today and (not ps.run or #ps.data.challenges == 0) then
		newSet(ps, today)
		return
	end
	-- A saved set with a retired id (RAMP_3, FRIEND_GAME before rev 3) is re-rolled for today, outside a game.
	if not ps.run then
		for _, c in ps.data.challenges do
			if type(c) ~= "table" or not POOL[c.id] then
				newSet(ps, today)
				return
			end
		end
	end
end

function Daily.onJoin(ps: PState)
	Daily.refreshIfNewDay(ps)
end

function Daily.claimStreak(ps: PState): (boolean, string?)
	local data = ps.data
	if (data.gamesPlayed or 0) < Config.Onboarding.StreakStage then
		return false, "Locked"
	end
	local today = Daily.today()
	if data.streakLastDay == today then
		return false, "NotClaimable"
	end
	local day = Daily.streakAdvance(data.streakLastDay or 0, today, data.streakDay or 0)
	local r = Config.Streak.Rewards[day] :: any
	data.streakDay = day
	data.streakLastDay = today
	data.streakTotal = (data.streakTotal or 0) + 1
	Sys.Economy.credit(ps, r.fossils, "Streak")
	if r.lanterns then
		Sys.Lantern.give(ps, r.lanterns, "Streak")
	end
	if r.rareLure and (data.lurePending == "" or data.lurePending == nil) then
		data.lurePending = "Rare"
	end
	Net.send(ps, "StreakClaim", { day = day, fossils = r.fossils, lanterns = r.lanterns, rareLure = r.rareLure })
	return true, nil
end

function Daily.count(ps: PState, id: string, amount: number, mode: ("add" | "max")?)
	local data = ps.data
	if #data.challenges == 0 then
		Daily.refreshIfNewDay(ps)
	end
	for _, c in data.challenges do
		if c.id == id and not c.done then
			local def = POOL[id]
			if not def then
				return
			end
			local before = c.progress
			if mode == "max" then
				c.progress = math.max(c.progress, amount)
			else
				c.progress += amount
			end
			c.progress = math.min(c.progress, def.target)
			if c.progress == before then
				return
			end
			Net.send(ps, "ChallengeTick", { id = id, progress = c.progress, target = def.target })
			if c.progress >= def.target then
				c.done = true
				local reward = CH.Rewards[def.diff] or 0
				Sys.Economy.credit(ps, reward, "Challenges")
				Net.send(ps, "ChallengeDone", { id = id, fossils = reward })
				local all = #data.challenges > 0
				for _, other in data.challenges do
					if not other.done then
						all = false
					end
				end
				if all and not data.challengesAllPaid then
					data.challengesAllPaid = true
					Sys.Economy.credit(ps, CH.AllDoneFossils, "Challenges")
					Sys.Lantern.give(ps, CH.AllDoneLanterns, "Challenges")
					Net.send(ps, "ChallengesAllDone", {})
				end
			end
			return
		end
	end
end

function Daily.views(data: { [string]: any }): { { id: string, progress: number, target: number, done: boolean, reward: number, diff: string } }
	local out = {}
	for _, c in data.challenges do
		local def = POOL[c.id]
		if def then
			table.insert(out, { id = c.id, progress = c.progress, target = def.target, done = c.done, reward = CH.Rewards[def.diff] or 0, diff = def.diff })
		end
	end
	return out
end

return Daily
