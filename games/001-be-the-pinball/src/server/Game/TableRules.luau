--!strict
-- TableRules: one player's game on the server (GDD 5.6-5.10, 8, 9, 19; design/contract.md 5.3).
-- The client simulates the ball; every claim here was already type/time/position-checked by Net + Track.
-- The server decides balls, lanes, ROAR, kickback, ball save, points and the game over.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Clock = require(script.Parent.Clock)
local Registry = require(script.Parent.Registry)
local Net = require(script.Parent.Net)
local Track = require(script.Parent.Track)
local Geo = require(script.Parent.Geo)
local RateLimit = require(script.Parent.RateLimit)
local Score = require(script.Parent.Score)
local Sys = require(script.Parent.Sys)

type PState = Registry.PState
type GameRun = Registry.GameRun

local TableRules = {}

local G = Config.Game
local P = Config.Plunger
local V = Config.Validation
-- A perfect FlipHit may arrive this long after its Flip(true) (the 0.15 s rule plus network jitter between the two).
local PERFECT_PRESS_WINDOW = 0.15 + 0.1
local LANE_Y0, LANE_Y1 = 260, 300

local RD = Config.Round

-- rev 4 (gdd 26.2/26.11): server-timed ball save. 15 s on the account's first ball ever, else 8 (12 with Long Save).
local function ballSaveTime(run: GameRun): number
	if run.game1 and run.ballNumber == 1 then
		return (G :: any).BallSaveFirstBall or 15
	end
	if run.ability == "ab_longsave" then
		return Config.Abilities and Config.Abilities.LongSaveBallSave or 12
	end
	return G.BallSave
end

local function sendLanes(ps: PState, run: GameRun)
	Net.send(ps, "LaneState", { lit = table.clone(run.lit), multiplier = run.multiplier })
end

-- A kickback is live only if ROAR-armed and not stale (Validation.NoScoreDrainAfter s of play without a score).
-- rev 4: game 1's unlimited kickbacks are cut (kickbackUnlimited is always false).
local function kickbackLive(run: GameRun): boolean
	return run.kickbackArmed and not run.kickbackStale
end

local function sendKickback(ps: PState, run: GameRun)
	Net.send(ps, "KickbackArmed", {
		armed = kickbackLive(run),
		unlimited = false,
		silent = false,
	})
end

local function noScoreFor(run: GameRun, now: number): number
	return now - math.max(run.launchAt, run.lastScoreAt)
end

local function setRunAttrs(ps: PState, run: GameRun?)
	if run then
		Registry.setAttr(ps, "InGame", true)
		Registry.setAttr(ps, "Score", run.score)
		Registry.setAttr(ps, "Balls", run.ballsLeft)
		Registry.setAttr(ps, "Multiplier", run.multiplier)
	else
		Registry.setAttr(ps, "InGame", false)
		Registry.setAttr(ps, "Balls", 0)
		Registry.setAttr(ps, "Multiplier", 1)
	end
end

function TableRules.markInput(ps: PState)
	ps.lastInputAt = Clock.now()
	if ps.afk then
		ps.afk = false
		Registry.setAttr(ps, "Afk", false)
		Net.send(ps, "AfkOff", {})
	end
end

-- A new ball in the plunger (not for ball-save relaunches).
local function newBall(ps: PState, run: GameRun)
	run.ballNumber += 1
	run.state = "Plunger"
	run.ballSaveUsed = false
	run.roarThisBall = 0
	run.relaunchNoSkill = false
	run.skillEligible = false
	local firstOfGame1 = run.game1 and run.ballNumber == 1
	local lanes = P.SkillLanes
	if firstOfGame1 then
		run.skillLane = P.SkillLaneGame1
	elseif #lanes > 0 then
		run.skillLane = lanes[Sys.rng:NextInteger(1, #lanes)]
	else
		run.skillLane = 0
	end
	local window = if firstOfGame1 then P.SkillWindowGame1 elseif run.skillLane > 0 then P.SkillWindow[run.skillLane] else nil
	Track.allowJump(ps, 2)
	setRunAttrs(ps, run)
	Net.send(ps, "BallReady", {
		ballNumber = run.ballNumber,
		ballsLeft = run.ballsLeft,
		totalBalls = G.BallsPerGame + run.extraBalls,
		litLane = run.skillLane,
		skillWindow = if window then { window[1], window[2] } else nil,
		chargeTime = if firstOfGame1 then P.ChargeTimeGame1 else P.ChargeTime,
		perfectWindow = if run.game1 then Config.Flipper.PerfectWindowGame1 else Config.Flipper.PerfectWindow,
		ballSave = ballSaveTime(run),
		game1 = run.game1,
	})
end

function TableRules.startGame(ps: PState): (boolean, string?)
	if ps.run then
		return false, "InGame"
	end
	local now = Clock.now()
	local gp = ps.data.gamesPlayed or 0
	local run: GameRun = {
		number = gp + 1,
		game1 = gp == 0,
		startedAt = now,
		score = 0,
		echoPoints = 0,
		ballNumber = 0,
		ballsLeft = G.BallsPerGame,
		extraBalls = 0,
		multiplier = 1,
		lit = { false, false, false, false },
		skillLane = 0,
		roarThisBall = 0,
		bestRoarInBall = 0,
		kickbackArmed = false,
		kickbackUnlimited = gp == 0,
		state = "Plunger",
		launchAt = -100,
		ballSaveUsed = false,
		skillEligible = false,
		lastRampAt = -100,
		flips = 0,
		perfectStreak = 0,
		catches = 0,
		catchFossils = 0,
		assists = 0,
		assistFossils = 0,
		rexBonks = 0,
		reactionFossils = 0,
		maxFriends = if Sys.Social then Sys.Social.friendCount(ps) else 0,
		maxActive = Registry.nonAfkCount(),
		bumperT = {},
		giantBumpers = 0,
		extrasPaid = {},
		firstLaunchDone = false,
		relaunchNoSkill = false,
		lastFlipDownAt = -100,
		perfectUsed = true,
		newBestFired = false,
		pointsLog = {},
		tableLog = {},
		eggsCracked = 0,
		scoredSinceLaunch = false,
		lastScoreAt = -100,
		kickbacksThisLaunch = 0,
		kickbackCapped = false,
		kickbackStale = false,
	}
	ps.run = run
	ps.nest = nil
	ps.heldUntil = 0
	table.clear(ps.track)
	table.clear(ps.strikes)
	ps.tutorial = { catchDone = false, growDone = false, growAt = 0, giantPausedFor = 0 }
	if Sys.Daily then
		Sys.Daily.refreshIfNewDay(ps)
	end
	TableRules.markInput(ps)
	Net.send(ps, "GameStart", { gameNumber = run.number, game1 = run.game1, balls = G.BallsPerGame })
	if run.kickbackUnlimited then
		sendKickback(ps, run)
	end
	sendLanes(ps, run)
	newBall(ps, run)
	return true, nil
end

function TableRules.onLaunch(ps: PState, charge: number, inWindow: boolean): (boolean, string?)
	local run = ps.run
	if not run or run.state ~= "Plunger" then
		return false, "State"
	end
	if charge < P.MinCharge or charge > 1 then
		return false, "BadArg"
	end
	local now = Clock.now()
	run.state = "Play"
	run.launchAt = now
	run.skillEligible = inWindow and not run.relaunchNoSkill and run.skillLane > 0
	run.relaunchNoSkill = false
	run.scoredSinceLaunch = false
	run.kickbacksThisLaunch = 0
	if run.kickbackCapped or run.kickbackStale then
		run.kickbackCapped = false
		run.kickbackStale = false
		sendKickback(ps, run)
	end
	Track.allowJump(ps, 0.5)
	if not run.firstLaunchDone then
		run.firstLaunchDone = true
		if Sys.Ghosts then
			Sys.Ghosts.onFirstLaunch(ps)
		end
	end
	return true, nil
end

function TableRules.onGateReturn(ps: PState): (boolean, string?)
	local run = ps.run
	if not run or run.state ~= "Play" then
		return false, "State"
	end
	-- Only a weak launch that fell straight back (<= 4 s, no scoring since) returns to the plunger.
	if Clock.now() - run.launchAt > P.SkillShotTime or run.scoredSinceLaunch then
		return false, "Late"
	end
	run.state = "Plunger"
	Track.allowJump(ps, 1)
	return true, nil
end

function TableRules.onFlip(ps: PState, down: boolean): (boolean, string?)
	TableRules.markInput(ps)
	local run = ps.run
	if run and down then
		run.flips += 1
		run.lastFlipDownAt = Clock.now()
		run.perfectUsed = false
	end
	return true, nil
end

local function touched(run: GameRun)
	run.skillEligible = false
	run.scoredSinceLaunch = true
end

function TableRules.onFlipHit(ps: PState, side: string, perfect: boolean, x: number, y: number, _t: number): (boolean, string?)
	local run = ps.run
	if not run or run.state ~= "Play" then
		return false, "State"
	end
	local pivot = Geo.flippers[side]
	if (Vector2.new(x, y) - pivot).Magnitude > 34 + math.max(0, Track.claimRadius(ps) - Config.Ball.Radius) then
		return false, "Far"
	end
	touched(run)
	ps.orbFlags = bit32.bor(ps.orbFlags, Track.OrbFlag.FlipHit)
	local now = Clock.now()
	if perfect and not run.perfectUsed and now - run.lastFlipDownAt <= PERFECT_PRESS_WINDOW then
		run.perfectUsed = true
		run.perfectStreak += 1
		Score.add(ps, Config.Flipper.PerfectPoints, "PerfectFlip", { x = x, y = y })
		if Sys.Daily then
			Sys.Daily.count(ps, "PERFECT_3", run.perfectStreak, "max")
		end
	else
		run.perfectStreak = 0
	end
	return true, nil
end

function TableRules.onBumper(ps: PState, id: string, x: number, y: number, t: number): (boolean, string?)
	local run = ps.run
	if not run or run.state ~= "Play" then
		return false, "State"
	end
	local b = Geo.bumpers[id]
	local r = Track.claimRadius(ps)
	local dx, dy = x - b.x, y - b.y
	if math.sqrt(dx * dx + dy * dy) > b.r + r + V.ElementSlack then
		return false, "Far"
	end
	-- QA-16: the per-bumper cooldown runs on the claim's own t (already inside the Track time window), like the sim,
	-- with BumperCooldownSlack for frame quantisation. Claims per bumper must move forward in t, and the arrival-time
	-- cap (BumperMaxPerSec) still bounds the total, so the slack can't be farmed.
	local lastT = run.bumperT[id]
	if lastT and t < lastT + Config.Bumper.Cooldown - V.BumperCooldownSlack then
		return false, "Rate"
	end
	if not RateLimit.window(ps, "BumperAll", V.BumperMaxPerSec, 1) then
		return false, "Rate"
	end
	run.bumperT[id] = t
	touched(run)
	local flag = if id == "L" then Track.OrbFlag.FlashBumperL elseif id == "R" then Track.OrbFlag.FlashBumperR else Track.OrbFlag.FlashNest
	ps.orbFlags = bit32.bor(ps.orbFlags, flag)
	local giant = ps.size == "Giant"
	Score.add(ps, Config.Bumper.Points, "Bumper", { giant = giant, x = x, y = y })
	if giant then
		run.giantBumpers += 1
		if Sys.Daily then
			Sys.Daily.count(ps, "GIANT_BUMPERS_15", 1)
		end
	end
	return true, nil
end

function TableRules.onSling(ps: PState, side: string, x: number, y: number, _t: number): (boolean, string?)
	local run = ps.run
	if not run or run.state ~= "Play" then
		return false, "State"
	end
	local s = Geo.slings[side]
	local extra = math.max(0, Track.claimRadius(ps) - Config.Ball.Radius)
	if Geo.segDist(Vector2.new(x, y), s.a, s.c) > 10 + extra then
		return false, "Far"
	end
	if not RateLimit.window(ps, "Sling" .. side, 1, 0.15) then
		return false, "Rate"
	end
	touched(run)
	ps.orbFlags = bit32.bor(ps.orbFlags, if side == "L" then Track.OrbFlag.FlashSlingL else Track.OrbFlag.FlashSlingR)
	Score.add(ps, Config.Sling.Points, "Sling", { x = x, y = y })
	return true, nil
end

function TableRules.onLane(ps: PState, lane: number, x: number, y: number, t: number): (boolean, string?)
	local run = ps.run
	if not run or run.state ~= "Play" then
		return false, "State"
	end
	local ln = Geo.lanes[lane]
	if not ln or x < ln.x0 - 4 or x > ln.x1 + 4 or y < LANE_Y0 or y > LANE_Y1 then
		return false, "Far"
	end
	if not RateLimit.window(ps, "Lane" .. lane, 1, 0.5) then
		return false, "Rate"
	end
	local R = Config.Roar
	-- Skill shot: the lit lane, <= 4 s after a launch released in the window, with no contact since.
	if run.skillEligible and lane == run.skillLane and math.min(t, Clock.now()) - run.launchAt <= P.SkillShotTime then
		run.skillEligible = false
		Score.add(ps, P.SkillShotPoints, "SkillShot", { x = x, y = y })
		Net.send(ps, "SkillShot", { lane = lane })
		if Sys.Daily then
			Sys.Daily.count(ps, "SKILL_SHOT", 1)
		end
	end
	touched(run)
	if run.lit[lane] then
		Score.add(ps, R.RelitPoints, "LaneRelit", { x = x, y = y })
	else
		run.lit[lane] = true
		Score.add(ps, R.LanePoints, "Lane", { x = x, y = y })
		Net.send(ps, "LaneLit", { letterIndex = lane })
		local all = run.lit[1] and run.lit[2] and run.lit[3] and run.lit[4]
		if all then
			Score.add(ps, R.CompletePoints, "Roar", { x = x, y = y })
			run.multiplier = math.min(R.MaxMultiplier, run.multiplier + 1)
			run.lit = { false, false, false, false }
			run.roarThisBall += 1
			run.bestRoarInBall = math.max(run.bestRoarInBall, run.roarThisBall)
			if not run.kickbackUnlimited then
				run.kickbackArmed = true
				sendKickback(ps, run)
			end
			Registry.setAttr(ps, "Multiplier", run.multiplier)
			Net.send(ps, "RoarComplete", { newMultiplier = run.multiplier })
			if Sys.Daily then
				Sys.Daily.count(ps, "ROAR_2", run.roarThisBall, "max")
			end
		end
	end
	sendLanes(ps, run)
	return true, nil
end

function TableRules.onRamp(ps: PState, x: number, y: number, _t: number): (boolean, string?)
	local run = ps.run
	if not run or run.state ~= "Play" then
		return false, "State"
	end
	if not Geo.inBox(x, y, Geo.rampChannel, 1) or y < 150 then
		return false, "Far"
	end
	if not RateLimit.window(ps, "Ramp", 1, Config.Ramp.RideTime) then
		return false, "Rate"
	end
	touched(run)
	local now = Clock.now()
	local combo = now - run.lastRampAt <= Config.Ramp.ComboWindow
	run.lastRampAt = now
	local base = if combo then Config.Ramp.ComboPoints else Config.Ramp.Points
	local pts = Score.add(ps, base, "Ramp", { x = x, y = y })
	Net.send(ps, "RampRun", { combo = combo, points = pts })
	Track.allowJump(ps, Config.Ramp.RideTime + 0.6)
	if Sys.Daily then
		Sys.Daily.count(ps, "RAMP_1", 1)
	end
	return true, nil
end

function TableRules.onKickback(ps: PState, side: string, x: number, y: number, _t: number): (boolean, string?)
	local run = ps.run
	if not run or run.state ~= "Play" then
		return false, "State"
	end
	if not kickbackLive(run) then
		return false, "NotArmed"
	end
	if not Geo.inBox(x, y, Geo.kickback[side], 6) then
		return false, "Far"
	end
	touched(run)
	Track.allowJump(ps, 0.5)
	run.kickbacksThisLaunch += 1
	if not run.kickbackUnlimited then
		run.kickbackArmed = false
	elseif run.game1 and run.kickbacksThisLaunch >= Config.Onboarding.Game1KickbackCap then
		run.kickbackCapped = true
	end
	-- The client was lit for this one; if the ball has gone too long without scoring, the next one is unlit.
	if noScoreFor(run, Clock.now()) >= V.NoScoreDrainAfter then
		run.kickbackStale = true
	end
	if not kickbackLive(run) then
		sendKickback(ps, run)
	end
	return true, nil
end

function TableRules.addExtraBall(ps: PState): boolean
	local run = ps.run
	if not run or run.extraBalls >= G.MaxExtraBalls then
		return false
	end
	run.extraBalls += 1
	run.ballsLeft += 1
	Registry.setAttr(ps, "Balls", run.ballsLeft)
	Net.send(ps, "ExtraBall", {})
	return true
end

-- GDD rule 355: game 1 saves every drain until the Echo bonk. Server fallback (QA-05): once the bonk is overdue
-- (EchoFallbackAfter s past the end of GROW, or EchoFallbackGameCap s into a game 1 that never reached GROW), stop the
-- infinite save so game 1 always ends normally. A late, valid EchoBonk is still accepted while the run lasts.
local function echoSavePending(ps: PState, run: GameRun): boolean
	if not run.game1 or ps.data.tutorialEchoDone then
		return false
	end
	local O = Config.Onboarding
	local now = Clock.now()
	local tut = ps.tutorial
	if tut.growDone and now > tut.growAt + O.TutorialGrowTime + tut.giantPausedFor + O.EchoFallbackAfter then
		return false
	end
	return now - run.startedAt <= O.EchoFallbackGameCap
end

-- Game 1's always-on kickbacks end at the Echo bonk (or when the Echo fallback expires); normal armed rules after.
function TableRules.endGame1Kickbacks(ps: PState)
	local run = ps.run
	if not run or not run.kickbackUnlimited then
		return
	end
	run.kickbackUnlimited = false
	run.kickbackArmed = false
	run.kickbackCapped = false
	sendKickback(ps, run)
	-- QA-13 (game 1 <= ~5 min): once game 1 stops saving drains, the current ball is its last; the next lost ball
	-- is GameOver. The HUD pips follow the Balls attribute.
	-- F11: extra balls already won (Nest "+1 BALL!") are kept on top of the last ball.
	if run.game1 and run.ballsLeft > 1 + run.extraBalls then
		run.ballsLeft = 1 + run.extraBalls
		Registry.setAttr(ps, "Balls", run.ballsLeft)
	end
end

function TableRules.onDrain(ps: PState, _x: number, _y: number, t: number): (boolean, string?)
	local run = ps.run
	if not run or run.state ~= "Play" then
		return false, "State"
	end
	if ps.nest then
		return false, "State"
	end
	Track.allowJump(ps, 2)
	local drainT = math.min(t, Clock.now())
	local echoPending = echoSavePending(ps, run)
	local inSave = not run.ballSaveUsed and drainT - run.launchAt <= ballSaveTime(run)
	if echoPending or inSave then
		if not echoPending then
			run.ballSaveUsed = true
		end
		run.state = "Plunger"
		run.relaunchNoSkill = true
		Net.send(ps, "BallSave", {})
		return true, nil
	end
	-- A lost ball.
	run.multiplier = 1
	run.perfectStreak = 0
	if not run.kickbackUnlimited and run.kickbackArmed then
		run.kickbackArmed = false
		sendKickback(ps, run)
	end
	run.ballsLeft -= 1
	if run.ballsLeft > 0 then
		sendLanes(ps, run)
		newBall(ps, run)
	else
		run.state = "Draining"
		TableRules.endGame(ps, "Over")
	end
	return true, nil
end

function TableRules.onRescue(ps: PState): (boolean, string?)
	local run = ps.run
	if not run or run.state ~= "Play" then
		return false, "State"
	end
	run.state = "Plunger"
	run.relaunchNoSkill = true
	table.clear(ps.track)
	Track.allowJump(ps, 2)
	return true, nil
end

function TableRules.resync(ps: PState)
	local run = ps.run
	Net.send(ps, "GameState", {
		inGame = run ~= nil,
		state = if run then run.state else "Hub",
		ballNumber = if run then run.ballNumber else 0,
		ballsLeft = if run then run.ballsLeft else 0,
		score = if run then run.score else 0,
		multiplier = if run then run.multiplier else 1,
		lit = if run then table.clone(run.lit) else { false, false, false, false },
		litLane = if run then run.skillLane else 0,
		kickback = if run then kickbackLive(run) else false,
		size = ps.size,
	})
end

function TableRules.wipeLanes(ps: PState)
	local run = ps.run
	if not run then
		return
	end
	run.lit = { false, false, false, false }
	sendLanes(ps, run)
end

-- Ends the running game and pays it. Returns the FossilsEarned (an empty one if there was no game).
function TableRules.endGame(ps: PState, reason: "Over" | "Afk" | "Leave" | "Shutdown"): any
	local run = ps.run
	if not run then
		return nil
	end
	ps.run = nil
	run.state = "Over"
	local data = ps.data
	local gameScore = run.score - run.echoPoints
	local prevBest = data.bestScore or 0
	-- QA-11 (GDD change 8): game 1's saved-drain score never becomes the best score (it would be unbeatable).
	local isNewBest = not run.game1 and gameScore > prevBest
	if isNewBest then
		data.bestScore = gameScore
		Registry.setAttr(ps, "Best", gameScore)
	end
	-- Game 1 counts as played if it finished normally or the Echo was bonked (a leave before the hook replays it).
	local counts = (not run.game1) or data.tutorialEchoDone or reason == "Over"
	local earned = Sys.Economy.payGame(ps, run, reason)
	local prevStage = data.gamesPlayed or 0
	if counts then
		data.gamesPlayed = prevStage + 1
	end
	local stats = data.stats
	stats.catches += run.catches
	stats.assists += run.assists
	stats.rexBonks += run.rexBonks
	-- Game 1 (saved drains, tutorial rewards) would skew the hub averages: only games 2+ are recorded.
	if not run.game1 then
		table.insert(data.recentGames, { fossils = earned.total, score = gameScore, catches = run.catches + run.assists })
	end
	while #data.recentGames > 5 do
		table.remove(data.recentGames, 1)
	end
	-- Size, nest and holds end with the game.
	ps.nest = nil
	ps.heldUntil = 0
	if ps.size ~= "Normal" then
		ps.size = "Normal"
		ps.sizeEndsAt = 0
		Registry.setAttr(ps, "Size", "Normal")
		Registry.setAttr(ps, "SizeEndsAt", 0)
		Net.broadcast("SizeEnd", { player = ps.id })
	end
	table.clear(ps.track)
	if Sys.Ghosts then
		Sys.Ghosts.onGameEnd(ps)
	end
	if Sys.Rex then
		Sys.Rex.onGameEnd(ps)
	end
	-- OTHERS_GAME (F12/D2): any finished game that had 2+ non-AFK players at some point (solo-finishable on a busy server).
	if Sys.Daily and (reason == "Over" or reason == "Afk") and run.maxActive >= 2 then
		Sys.Daily.count(ps, "OTHERS_GAME", 1)
	end
	setRunAttrs(ps, nil)
	Registry.setAttr(ps, "Score", run.score)
	if Sys.Hub then
		Sys.Hub.refreshAttrs(ps)
	end
	if reason == "Over" or reason == "Afk" then
		Net.send(ps, "GameOver", {
			score = run.score,
			best = data.bestScore,
			isNewBest = isNewBest,
			echoPoints = run.echoPoints,
			reason = reason,
		})
		Net.send(ps, "FossilsEarned", earned)
		if Sys.Onboarding then
			Sys.Onboarding.afterGame(ps, run, prevStage)
		end
		if Sys.Hub then
			Sys.Hub.sendProfile(ps)
		end
	end
	if Sys.Save then
		Sys.Save.submitBest(ps)
	end
	return earned
end

function TableRules.step(_dt: number)
	local now = Clock.now()
	local A = Config.Afk
	for _, ps in table.clone(Registry.all()) do
		local idle = now - ps.lastInputAt
		if not ps.afk and idle >= A.AfterSeconds then
			ps.afk = true
			Registry.setAttr(ps, "Afk", true)
			Net.send(ps, "AfkOn", {})
		end
		if ps.afk and ps.run and idle >= A.EndGameAfter then
			TableRules.endGame(ps, "Afk")
		end
		-- Anti-loop backstop: unlight the kickbacks after NoScoreDrainAfter s without a score; relight on the next score.
		local run = ps.run
		if run then
			run.maxActive = math.max(run.maxActive, Registry.nonAfkCount())
		end
		if run and run.kickbackUnlimited and run.game1 and not echoSavePending(ps, run) then
			TableRules.endGame1Kickbacks(ps)
		end
		if run and run.state == "Play" and (run.kickbackArmed or run.kickbackUnlimited) then
			local stale = noScoreFor(run, now) >= V.NoScoreDrainAfter
			if stale ~= run.kickbackStale then
				run.kickbackStale = stale
				sendKickback(ps, run)
			end
		end
	end
end

return TableRules
