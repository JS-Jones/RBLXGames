--!strict
-- 20_server: server table rules through Game.Test (contract 12.4): bumper validation, ball flow, ball save, ROAR,
-- kickback, Play again, game-1 save rule. Fake clock, fake players, no Heartbeat.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local Config = require(RS.Shared.Config)
local Game = require(SSS.Server.Game)
local T = Game.Test
local Sys = T.Sys

local function fresh(gamesPlayed: number?): any
	T.Init({ seed = 1, ambient = false })
	local ps = T.AddFake({ name = "QA", gamesPlayed = gamesPlayed or 5 })
	T.StartGame(ps)
	return ps
end

local function count(ps: any, name: string): number
	return #T.Outbox(ps, name)
end

local function lastScore(ps: any): any
	local list = T.Outbox(ps, "ScoreUpdate")
	return list[#list]
end

local function expectNoErrors()
	expect(#Sys.errors == 0, "Sys.errors: " .. table.concat(Sys.errors, " | "))
end

-- Puts the ball next to bumper `id` (below it, touching) and claims the hit.
local function hitBumper(ps: any, id: string): (boolean, string?)
	local b = Sys.Geo.bumpers[id]
	local x, y = b.x, b.y - b.r - Config.Ball.Radius
	T.Report(ps, x, y, 0, -40, "Play")
	return T.Play(ps, "BumperHit", id, x, y)
end

local function drain(ps: any): (boolean, string?)
	T.Report(ps, 0, 8, 0, -100, "Play")
	return T.Play(ps, "Drain", 0, 8)
end

local function relaunch(ps: any)
	local ok, why = T.Play(ps, "Launch", 0.6, false)
	expect(ok, "Launch rejected: " .. tostring(why))
	table.clear(ps.track)
	T.Report(ps, 0, 150, 0, 0, "Play")
end

test("StartGame: GameStart + BallReady 1, run in Play", function()
	local ps = fresh()
	expect(count(ps, "GameStart") == 1, "GameStart count " .. count(ps, "GameStart"))
	local br = T.Outbox(ps, "BallReady")
	expect(#br == 1 and br[1].payload.ballNumber == 1, "BallReady 1 missing")
	expect(br[1].payload.totalBalls == 3, "totalBalls " .. tostring(br[1].payload.totalBalls))
	expect(ps.run and ps.run.state == "Play", "run state " .. tostring(ps.run and ps.run.state))
	expectNoErrors()
end)

test("BumperHit at the wrong place is rejected and scores nothing", function()
	local ps = fresh()
	T.Report(ps, 0, 100, 0, 0, "Play")
	local ok, why = T.Play(ps, "BumperHit", "L", 0, 100)
	expect(not ok and why == "Far", "far claim: " .. tostring(ok) .. " " .. tostring(why))
	-- a claim far from the reported ball track: inconsistent
	local b = Sys.Geo.bumpers.L
	local ok2, why2 = T.Play(ps, "BumperHit", "L", b.x, b.y - b.r - 4)
	expect(not ok2 and why2 == "Inconsistent", "inconsistent claim: " .. tostring(ok2) .. " " .. tostring(why2))
	-- bad args
	expect(not (T.Play(ps, "BumperHit", "X", 0, 100)), "bad bumper id accepted")
	expect(not (T.Play(ps, "BumperHit", "L", 0 / 0, 100)), "NaN accepted")
	expect(not (T.Play(ps, "BumperHit", "L", b.x, b.y - 13, T.Sys.Clock.now() + 5)), "future t accepted")
	expect(ps.run.score == 0, "score " .. ps.run.score)
	expect(count(ps, "ScoreUpdate") == 0, "ScoreUpdate sent for a rejected claim")
	expectNoErrors()
end)

test("BumperHit at the right place scores 100 x multiplier", function()
	local ps = fresh()
	local ok, why = hitBumper(ps, "L")
	expect(ok, "rejected: " .. tostring(why))
	local su = lastScore(ps)
	local want = Config.Bumper.Points * ps.run.multiplier * Sys.Cycle.pointsMult()
	expect(su and su.payload.delta == want, "delta " .. tostring(su and su.payload.delta) .. " want " .. want)
	expect(ps.run.score == want, "score " .. ps.run.score)
	-- with multiplier 3
	T.Advance(0.2)
	ps.run.multiplier = 3
	ok, why = hitBumper(ps, "R")
	expect(ok, "R rejected: " .. tostring(why))
	su = lastScore(ps)
	want = Config.Bumper.Points * 3 * Sys.Cycle.pointsMult()
	expect(su.payload.delta == want, "x3 delta " .. tostring(su.payload.delta) .. " want " .. want)
	-- same bumper inside its cooldown is dropped
	ok = hitBumper(ps, "R")
	expect(not ok, "R accepted again inside Bumper.Cooldown")
	expectNoErrors()
end)

test("the 13th bumper hit in one second is dropped", function()
	local ps = fresh()
	local ids = { "L", "R", "Nest" }
	local accepted = 0
	local results = {}
	for i = 1, 13 do
		local ok, why = hitBumper(ps, ids[(i - 1) % 3 + 1])
		table.insert(results, if ok then "ok" else tostring(why))
		if ok then
			accepted += 1
		end
		if i < 13 then
			T.Advance(0.05)
		end
	end
	expect(accepted == 12, "accepted " .. accepted .. " of 13: " .. table.concat(results, ","))
	expect(results[13] ~= "ok", "13th accepted")
	expectNoErrors()
end)

test("3 drains: BallReady 2 and 3, then GameOver + FossilsEarned", function()
	local ps = fresh(5)
	T.Advance(Config.Game.BallSave + 1) -- past ball save
	T.ClearOutbox(ps)
	local ok, why = drain(ps)
	expect(ok, "drain 1: " .. tostring(why))
	local br = T.Outbox(ps, "BallReady")
	expect(#br == 1 and br[1].payload.ballNumber == 2 and br[1].payload.ballsLeft == 2, "BallReady 2 wrong")
	expect(count(ps, "BallSave") == 0, "ball save outside the save window")
	relaunch(ps)
	T.Advance(Config.Game.BallSave + 1)
	ok, why = drain(ps)
	expect(ok, "drain 2: " .. tostring(why))
	br = T.Outbox(ps, "BallReady")
	expect(#br == 2 and br[2].payload.ballNumber == 3 and br[2].payload.ballsLeft == 1, "BallReady 3 wrong")
	relaunch(ps)
	hitBumper(ps, "L")
	local score = ps.run.score
	T.Advance(Config.Game.BallSave + 1)
	ok, why = drain(ps)
	expect(ok, "drain 3: " .. tostring(why))
	expect(ps.run == nil, "run still exists after the last drain")
	local go = T.Outbox(ps, "GameOver")
	expect(#go == 1, "GameOver count " .. #go)
	expect(go[1].payload.score == score, "GameOver score " .. tostring(go[1].payload.score) .. " want " .. score)
	expect(count(ps, "FossilsEarned") == 1, "FossilsEarned missing")
	expect(#T.Outbox(ps, "BallReady") == 2, "extra BallReady after the last ball")
	expect(ps.data.gamesPlayed == 6, "gamesPlayed " .. tostring(ps.data.gamesPlayed))
	-- a drain claim after game over is rejected, not an error
	local ok4 = T.Play(ps, "Drain", 0, 8)
	expect(not ok4, "drain accepted with no game")
	expectNoErrors()
end)

test("ball save: a drain within BallSave relaunches without losing a ball, once per ball", function()
	local ps = fresh(5)
	T.Advance(2)
	T.ClearOutbox(ps)
	local ok, why = drain(ps)
	expect(ok, "drain: " .. tostring(why))
	expect(count(ps, "BallSave") == 1, "no BallSave")
	expect(count(ps, "BallReady") == 0, "BallReady after a saved drain")
	expect(ps.run.ballsLeft == 3 and ps.run.state == "Plunger", "balls " .. ps.run.ballsLeft .. " state " .. ps.run.state)
	relaunch(ps)
	T.Advance(1)
	ok = drain(ps)
	expect(ok, "second drain rejected")
	expect(count(ps, "BallSave") == 1, "second ball save in the same ball")
	expect(ps.run.ballsLeft == 2, "ballsLeft " .. ps.run.ballsLeft)
	expectNoErrors()
end)

test("R-O-A-R: four lanes raise the multiplier and arm the kickback", function()
	local ps = fresh(5)
	expect(ps.run.multiplier == 1, "start multiplier")
	for lane = 1, 4 do
		local ln = Sys.Geo.lanes[lane]
		T.Report(ps, ln.cx, 280, 0, 50, "Play")
		local ok, why = T.Play(ps, "LaneRoll", lane, ln.cx, 280)
		expect(ok, "lane " .. lane .. ": " .. tostring(why))
		T.Advance(0.1)
	end
	expect(ps.run.multiplier == 2, "multiplier " .. ps.run.multiplier)
	expect(count(ps, "RoarComplete") == 1, "RoarComplete missing")
	expect(count(ps, "LaneLit") == 4, "LaneLit count " .. count(ps, "LaneLit"))
	local lit = ps.run.lit
	expect(not (lit[1] or lit[2] or lit[3] or lit[4]), "lanes not reset after ROAR")
	expect(ps.run.kickbackArmed, "kickback not armed after ROAR")
	-- lane claim outside the lane band
	T.Report(ps, 0, 150, 0, 0, "Play")
	expect(not (T.Play(ps, "LaneRoll", 1, 0, 150)), "lane claim at y 150 accepted")
	-- the multiplier resets on a lost ball
	T.Advance(Config.Game.BallSave + 1)
	drain(ps)
	expect(ps.run.multiplier == 1, "multiplier not reset after drain: " .. ps.run.multiplier)
	expect(not ps.run.kickbackArmed, "kickback still armed after a lost ball")
	expectNoErrors()
end)

test("kickback: rejected unarmed, fires once when armed", function()
	local ps = fresh(5)
	local kb = Sys.Geo.kickback.L
	local kx, ky = (kb.x0 + kb.x1) / 2, (kb.y0 + kb.y1) / 2
	T.Report(ps, kx, ky, 0, -60, "Play")
	local ok, why = T.Play(ps, "KickbackFire", "L", kx, ky)
	expect(not ok and why == "NotArmed", "unarmed: " .. tostring(ok) .. " " .. tostring(why))
	ps.run.kickbackArmed = true
	T.ClearOutbox(ps)
	ok, why = T.Play(ps, "KickbackFire", "L", kx, ky)
	expect(ok, "armed fire rejected: " .. tostring(why))
	local ev = T.Outbox(ps, "KickbackArmed")
	expect(#ev == 1 and ev[1].payload.armed == false, "KickbackArmed(false) not sent")
	T.Advance(0.3)
	T.Report(ps, kx, ky, 0, -60, "Play")
	ok = T.Play(ps, "KickbackFire", "L", kx, ky)
	expect(not ok, "kickback fired twice from one arming")
	-- far from the box
	ps.run.kickbackArmed = true
	T.Report(ps, 0, 60, 0, 0, "Play")
	ok = T.Play(ps, "KickbackFire", "L", 0, 60)
	expect(not ok, "kickback accepted far from its box")
	expectNoErrors()
end)

test("Play again after GameOver starts a fresh game", function()
	local ps = fresh(5)
	ps.run.ballsLeft = 1
	T.Advance(Config.Game.BallSave + 1)
	drain(ps)
	expect(ps.run == nil, "game did not end")
	T.ClearOutbox(ps)
	local res = T.Hub(ps, "Play")
	expect(res.ok, "Hub Play rejected: " .. tostring(res.reason))
	expect(ps.run ~= nil and ps.run.score == 0 and ps.run.ballsLeft == 3 and ps.run.multiplier == 1, "new run not fresh")
	local br = T.Outbox(ps, "BallReady")
	expect(#br == 1 and br[1].payload.ballNumber == 1, "BallReady 1 for the new game missing")
	-- Play while in a game is refused
	local res2 = T.Hub(ps, "Play")
	expect(not res2.ok, "second Play accepted while in game")
	-- launch and score in game 2
	relaunch(ps)
	local ok = hitBumper(ps, "L")
	expect(ok, "bumper rejected in the second game")
	expectNoErrors()
end)

test("game 1: drains are saved until the Echo bonk, then count", function()
	T.Init({ seed = 1, ambient = false })
	local ps = T.AddFake({ name = "New", gamesPlayed = 0 })
	expect(ps.attrs.Game1 == true, "Game1 attribute not set for a new player")
	T.StartGame(ps)
	expect(ps.run and ps.run.game1, "run not game1")
	for i = 1, 4 do
		T.Advance(Config.Game.BallSaveGame1 + 1)
		local ok, why = drain(ps)
		expect(ok, "game1 drain " .. i .. ": " .. tostring(why))
		expect(ps.run.ballsLeft == 3, "game1 lost a ball before the Echo (drain " .. i .. ")")
		relaunch(ps)
	end
	-- the Echo bonk: needs Giant
	T.Report(ps, 0, 150, 0, 0, "Play")
	local ok, why = T.Play(ps, "EchoBonk", 0, 160, 0, 150)
	expect(not ok and why == "Size", "EchoBonk accepted while Normal: " .. tostring(why))
	T.SetSize(ps, "Giant", 10)
	T.Report(ps, 0, 150, 0, 0, "Play")
	ok, why = T.Play(ps, "EchoBonk", 0, 160, 0, 150)
	expect(ok, "EchoBonk rejected: " .. tostring(why))
	expect(ps.run.echoPoints == Config.Rex.EchoPoints, "echoPoints " .. ps.run.echoPoints)
	T.Report(ps, 0, 150, 0, 0, "Play")
	ok = T.Play(ps, "EchoBonk", 0, 160, 0, 150)
	expect(not ok, "EchoBonk accepted twice")
	for i = 1, 3 do
		T.Advance(Config.Game.BallSaveGame1 + 1)
		drain(ps)
		if ps.run then
			relaunch(ps)
		end
	end
	expect(ps.run == nil, "game 1 did not end after 3 drains post-Echo")
	local go = T.Outbox(ps, "GameOver")
	expect(#go == 1, "GameOver count " .. #go)
	expect(go[1].payload.isNewBest == false, "game 1 flagged NEW BEST")
	expect(ps.data.gamesPlayed == 1, "gamesPlayed " .. tostring(ps.data.gamesPlayed))
	expect((ps.data.bestScore or 0) == 0, "game 1 set bestScore " .. tostring(ps.data.bestScore))
	expect((ps.attrs.Best or 0) == 0, "game 1 set the Best attribute " .. tostring(ps.attrs.Best))
	expect(#ps.data.recentGames == 0, "game 1 recorded in recentGames")
	expect(not ps.run, "run still open")
	-- game 2: the first real best
	local res = T.Hub(ps, "Play")
	expect(res.ok and not ps.run.game1, "game 2 did not start as a normal game")
	relaunch(ps)
	hitBumper(ps, "L")
	ps.run.ballsLeft = 1
	T.Advance(Config.Game.BallSave + 1)
	T.ClearOutbox(ps)
	drain(ps)
	local go2 = T.Outbox(ps, "GameOver")
	expect(#go2 == 1 and go2[1].payload.isNewBest == true, "game 2 GameOver isNewBest ~= true")
	expect(ps.data.bestScore > 0 and ps.attrs.Best == ps.data.bestScore, "game 2 best not stored")
	expect(#ps.data.recentGames == 1, "game 2 not in recentGames")
	expectNoErrors()
end)

test("spam: 200 Play calls in one tick are rate-limited, no errors", function()
	local ps = fresh(5)
	local accepted = 0
	for _ = 1, 200 do
		if T.Play(ps, "Flip", true) then
			accepted += 1
		end
	end
	expect(accepted <= Config.Validation.FlipMaxPerSec, "Flip accepted " .. accepted .. " times in one tick")
	-- garbage kinds and args
	expect(not (T.Play(ps, "NotAKind")), "unknown kind accepted")
	expect(not (T.Play(ps, "Launch", "x", false)), "string charge accepted")
	expectNoErrors()
end)

test("Remove mid-game: no errors, ends the run", function()
	local ps = fresh(5)
	hitBumper(ps, "L")
	T.Remove(ps, "Leave")
	T.Advance(1)
	expect(ps.removed == true, "not removed")
	expectNoErrors()
end)

test("QA-01: a Spine Ramp ride (reports out on the ramp path) gives no strikes; Play out there still does", function()
	local ps = fresh(5)
	local L = require(RS.Shared.Layout) :: any
	T.Report(ps, -66, 190, 0, 100, "Play")
	local ok, why = T.Play(ps, "RampEnter", -66, 190)
	expect(ok, "RampEnter rejected: " .. tostring(why))
	local strikes0 = #ps.strikes
	for i, p in L.Default.rampPath do
		T.Advance(Config.Ramp.RideTime / #L.Default.rampPath)
		local acc = T.Report(ps, p.X, p.Y, 0, 0, "Ramp", true)
		expect(acc, string.format("ramp report %d at (%.0f, %.0f) rejected", i, p.X, p.Y))
	end
	expect(#ps.strikes == strikes0, "strikes during the ride: " .. (#ps.strikes - strikes0))
	expect(#T.Outbox(ps, "BallReset") == 0, "BallReset during a ramp ride")
	-- the same far-out position reported as Play is still out of bounds
	T.Advance(3)
	local acc = T.Report(ps, -106, 250, 0, 0, "Play", true)
	expect(not acc, "Play report at x -106 accepted")
	expectNoErrors()
end)

local function keepActive(ps: any, seconds: number)
	local t = 0
	while t < seconds do
		T.Play(ps, "Input")
		T.Report(ps, 0, 150, 0, 0, "Play")
		T.Advance(math.min(5, seconds - t))
		t += 5
	end
end

test("QA-05: game 1 without GROW ends normally after EchoFallbackGameCap", function()
	T.Init({ seed = 1, ambient = false })
	local ps = T.AddFake({ name = "New", gamesPlayed = 0 })
	T.StartGame(ps)
	local O = Config.Onboarding
	keepActive(ps, 60)
	drain(ps)
	expect(ps.run and ps.run.ballsLeft == 3, "a game-1 drain before the cap lost a ball")
	relaunch(ps)
	keepActive(ps, O.EchoFallbackGameCap)
	expect(ps.run ~= nil, "game 1 ended by AFK despite input")
	for _ = 1, 3 do
		T.Advance(Config.Game.BallSaveGame1 + 1)
		T.Play(ps, "Input")
		drain(ps)
		if ps.run then
			relaunch(ps)
		end
	end
	expect(ps.run == nil, "game 1 did not end after 3 drains past the cap")
	expect(#T.Outbox(ps, "GameOver") == 1, "GameOver missing")
	expect(ps.data.gamesPlayed == 1, "gamesPlayed " .. tostring(ps.data.gamesPlayed))
	expectNoErrors()
end)

test("QA-05: game 1 with GROW but no Echo bonk ends after EchoFallbackAfter", function()
	T.Init({ seed = 1, ambient = false })
	local ps = T.AddFake({ name = "New2", gamesPlayed = 0 })
	T.StartGame(ps)
	T.Report(ps, 0, 150, 0, 0, "Play")
	local ok, why = T.Play(ps, "TutorialCatch", 0, 152, 0, 150)
	expect(ok, "TutorialCatch: " .. tostring(why))
	T.Report(ps, 0, 150, 0, 0, "Play")
	ok, why = T.Play(ps, "TutorialGrow", 0, 150)
	expect(ok, "TutorialGrow: " .. tostring(why))
	local O = Config.Onboarding
	keepActive(ps, O.TutorialGrowTime + O.EchoFallbackAfter + 35)
	expect(ps.run ~= nil, "run gone early")
	for _ = 1, 3 do
		T.Advance(Config.Game.BallSaveGame1 + 1)
		T.Play(ps, "Input")
		drain(ps)
		if ps.run then
			relaunch(ps)
		end
	end
	expect(ps.run == nil, "game 1 did not end after GROW + fallback")
	expect(ps.data.gamesPlayed == 1, "gamesPlayed " .. tostring(ps.data.gamesPlayed))
	expectNoErrors()
end)

test("QA-06: a Play handler error lands in Sys.errors", function()
	local ps = fresh(5)
	local TR = Sys.TableRules
	local orig = TR.onFlip
	TR.onFlip = function()
		error("qa injected")
	end
	local n0 = #Sys.errors
	local ok = T.Play(ps, "Flip", true)
	TR.onFlip = orig
	expect(not ok, "errored handler returned ok")
	expect(#Sys.errors > n0, "handler error not recorded in Sys.errors")
	table.clear(Sys.errors)
end)

local function fireKickback(ps: any, side: string): (boolean, string?)
	local kb = Sys.Geo.kickback[side]
	local kx, ky = (kb.x0 + kb.x1) / 2, (kb.y0 + kb.y1) / 2
	T.Report(ps, kx, ky, 0, -60, "Play")
	return T.Play(ps, "KickbackFire", side, kx, ky)
end

test("round 2: game-1 kickback cap per launch, reset on the next launch", function()
	T.Init({ seed = 1, ambient = false })
	local ps = T.AddFake({ name = "New", gamesPlayed = 0 })
	T.StartGame(ps)
	expect(ps.run.kickbackUnlimited, "game 1 kickback not unlimited")
	local cap = Config.Onboarding.Game1KickbackCap
	T.ClearOutbox(ps)
	for i = 1, cap do
		T.Advance(0.6)
		T.Play(ps, "Input")
		local ok, why = fireKickback(ps, if i % 2 == 0 then "L" else "R")
		expect(ok, "kickback " .. i .. " rejected: " .. tostring(why))
	end
	T.Advance(0.6)
	local ok, why = fireKickback(ps, "L")
	expect(not ok and why == "NotArmed", "kickback " .. (cap + 1) .. ": " .. tostring(ok) .. " " .. tostring(why))
	local ev = T.Outbox(ps, "KickbackArmed")
	expect(#ev >= 1 and ev[#ev].payload.armed == false, "KickbackArmed(false) not sent at the cap")
	-- a game-1 drain is saved; the next launch relights
	drain(ps)
	expect(ps.run.state == "Plunger", "game-1 drain not saved")
	T.ClearOutbox(ps)
	relaunch(ps)
	ev = T.Outbox(ps, "KickbackArmed")
	expect(#ev >= 1 and ev[#ev].payload.armed == true, "kickback not relit after the launch")
	ok, why = fireKickback(ps, "L")
	expect(ok, "kickback after relaunch rejected: " .. tostring(why))
	expectNoErrors()
end)

test("round 2: kickbacks unlight after NoScoreDrainAfter s without score, relight on the next score", function()
	local ps = fresh(5)
	-- arm by ROAR (this scores)
	for lane = 1, 4 do
		local ln = Sys.Geo.lanes[lane]
		T.Report(ps, ln.cx, 280, 0, 50, "Play")
		T.Play(ps, "LaneRoll", lane, ln.cx, 280)
		T.Advance(0.1)
	end
	expect(ps.run.kickbackArmed, "not armed after ROAR")
	T.ClearOutbox(ps)
	local wait = Config.Validation.NoScoreDrainAfter
	local t = 0
	while t < wait - 5 do
		T.Play(ps, "Input")
		T.Report(ps, 0, 150, 0, 0, "Play")
		T.Advance(5)
		t += 5
	end
	expect(#T.Outbox(ps, "KickbackArmed") == 0, "unlit too early")
	T.Advance(6)
	local ev = T.Outbox(ps, "KickbackArmed")
	expect(#ev == 1 and ev[1].payload.armed == false, "KickbackArmed(false) not sent after " .. wait .. " s without score")
	local ok, why = fireKickback(ps, "L")
	expect(not ok and why == "NotArmed", "stale kickback fired: " .. tostring(why))
	T.ClearOutbox(ps)
	T.Advance(0.3)
	ok = hitBumper(ps, "L")
	expect(ok, "bumper rejected")
	T.Advance(0.2)
	ev = T.Outbox(ps, "KickbackArmed")
	expect(#ev >= 1 and ev[#ev].payload.armed == true, "kickback not relit after a score")
	ok, why = fireKickback(ps, "L")
	expect(ok, "relit kickback rejected: " .. tostring(why))
	expectNoErrors()
end)

test("round 3: game-1 unlimited kickbacks end at the Echo bonk", function()
	T.Init({ seed = 1, ambient = false })
	local ps = T.AddFake({ name = "New", gamesPlayed = 0 })
	T.StartGame(ps)
	expect(ps.run.kickbackUnlimited, "game 1 kickback not unlimited")
	T.SetSize(ps, "Giant", 10)
	T.Report(ps, 0, 150, 0, 0, "Play")
	T.ClearOutbox(ps)
	local ok, why = T.Play(ps, "EchoBonk", 0, 160, 0, 150)
	expect(ok, "EchoBonk: " .. tostring(why))
	expect(not ps.run.kickbackUnlimited, "still unlimited after the Echo")
	local ev = T.Outbox(ps, "KickbackArmed")
	expect(#ev >= 1 and ev[#ev].payload.armed == false, "KickbackArmed(false) not sent at the Echo")
	T.Advance(0.6)
	ok, why = fireKickback(ps, "L")
	expect(not ok and why == "NotArmed", "kickback after the Echo: " .. tostring(why))
	expectNoErrors()
end)

test("round 3: a refused tutorial beat sends TutorialAck{ok=false}", function()
	T.Init({ seed = 1, ambient = false })
	local ps = T.AddFake({ name = "New", gamesPlayed = 0 })
	T.StartGame(ps)
	T.Report(ps, 0, 150, 0, 0, "Play")
	T.ClearOutbox(ps)
	local ok = T.Play(ps, "TutorialCatch", 0, 200, 0, 150) -- 50 studs away: Far
	expect(not ok, "far TutorialCatch accepted")
	local ack = T.Outbox(ps, "TutorialAck")
	expect(#ack == 1 and ack[1].payload.ok == false and ack[1].payload.step == "Catch", "no TutorialAck{ok=false, step=Catch}")
	-- re-armed: a valid catch now succeeds
	T.Advance(0.5)
	T.Report(ps, 0, 150, 0, 0, "Play")
	ok = T.Play(ps, "TutorialCatch", 0, 154, 0, 150)
	expect(ok, "valid TutorialCatch after a refusal rejected")
	-- a Grow claim from outside the table is refused with an ack; a valid one then succeeds
	T.ClearOutbox(ps)
	ok = T.Play(ps, "TutorialGrow", 500, 150)
	expect(not ok, "out-of-bounds TutorialGrow accepted")
	ack = T.Outbox(ps, "TutorialAck")
	expect(#ack == 1 and ack[1].payload.ok == false and ack[1].payload.step == "Grow", "no TutorialAck{ok=false, step=Grow}")
	T.Report(ps, 0, 150, 0, 0, "Play")
	ok = T.Play(ps, "TutorialGrow", 0, 150)
	expect(ok, "valid TutorialGrow after a refusal rejected")
	-- out-of-order / already-done beats answer "Done" with no ack (no retry needed)
	T.ClearOutbox(ps)
	ok = T.Play(ps, "TutorialCatch", 0, 154, 0, 150)
	expect(not ok and #T.Outbox(ps, "TutorialAck") == 0, "a repeated Catch was acked or accepted")
	expectNoErrors()
end)

local function endGameNow(ps: any)
	ps.run.ballsLeft = 1
	T.Advance(Config.Game.BallSave + 1)
	T.Play(ps, "Input")
	drain(ps)
end

local function giveChallenge(ps: any, id: string)
	ps.data.challengeDay = Sys.Daily.today()
	ps.data.challenges = { { id = id, progress = 0, done = false } }
end

test("round 4: OTHERS_GAME counts a finished game with 2+ non-AFK players, not a solo game", function()
	-- solo
	T.Init({ seed = 1, ambient = false })
	local solo = T.AddFake({ name = "Solo", gamesPlayed = 5 })
	giveChallenge(solo, "OTHERS_GAME")
	T.StartGame(solo)
	T.ClearOutbox(solo)
	endGameNow(solo)
	expect(solo.run == nil, "solo game did not end")
	expect(solo.data.challenges[1].progress == 0, "OTHERS_GAME counted a solo game")
	-- two players
	T.Init({ seed = 1, ambient = false })
	local a = T.AddFake({ name = "A", gamesPlayed = 5 })
	local b = T.AddFake({ name = "B", gamesPlayed = 5 })
	giveChallenge(a, "OTHERS_GAME")
	T.StartGame(a)
	T.StartGame(b)
	T.ClearOutbox(a)
	endGameNow(a)
	expect(a.run == nil, "A's game did not end")
	local c = a.data.challenges[1]
	expect(c.progress == 1 and c.done, "OTHERS_GAME not counted with 2 players: progress " .. tostring(c.progress))
	expect(#T.Outbox(a, "ChallengeTick") >= 1, "no ChallengeTick")
	-- a left game doesn't count
	T.Init({ seed = 1, ambient = false })
	local d = T.AddFake({ name = "D", gamesPlayed = 5 })
	local e = T.AddFake({ name = "E", gamesPlayed = 5 })
	giveChallenge(d, "OTHERS_GAME")
	T.StartGame(d)
	T.StartGame(e)
	T.Remove(d, "Leave")
	expect(d.data.challenges[1].progress == 0, "OTHERS_GAME counted a leave")
	expectNoErrors()
end)

test("round 4: retired challenge ids (RAMP_3, FRIEND_GAME) re-roll the day's set outside a game", function()
	T.Init({ seed = 1, ambient = false })
	local ps = T.AddFake({ name = "Old", gamesPlayed = 5 })
	ps.data.challengeDay = Sys.Daily.today()
	ps.data.challenges = { { id = "RAMP_3", progress = 1, done = false }, { id = "FRIEND_GAME", progress = 0, done = false } }
	Sys.Daily.refreshIfNewDay(ps)
	for _, c in ps.data.challenges do
		expect(c.id ~= "RAMP_3" and c.id ~= "FRIEND_GAME", "retired id kept: " .. tostring(c.id))
	end
	expect(#ps.data.challenges == 3, "re-rolled set has " .. #ps.data.challenges .. " entries")
	expectNoErrors()
end)

test("round 4: the warm flag is not sent out of tint range (ghosts and Rex), is sent near or after reveal", function()
	T.Init({ seed = 1, ambient = false })
	local ps = T.AddFake({ name = "W", gamesPlayed = 5 })
	T.StartGame(ps)
	local warmTier = 0
	for i, r in Config.Rarity do
		if r.warm then
			warmTier = i
			break
		end
	end
	expect(warmTier > 0, "no warm tier in Config.Rarity")
	local W = 1 -- HuntWire.Flag.Warm
	local gx, gy = 40, 240
	local id = T.SpawnGhost({ species = "Raptor", tier = warmTier, x = gx, y = gy })
	T.PlaceRex(-60, 240, false)
	local rexId = Sys.Rex.state().id
	local range = Config.Ghost.TintRange + Config.Validation.PosSlack
	local function flagsOf(eid: number): number?
		for _, smp in T.Frame(ps) do
			if smp.id == eid then
				return smp.flags
			end
		end
		return nil
	end
	-- far from both
	T.Report(ps, 40, 20, 0, 0, "Play")
	local gf = flagsOf(id)
	expect(gf ~= nil, "ghost missing from the frame")
	expect(bit32.band(gf :: number, W) == 0, "warm ghost flag sent at range " .. (gy - 20))
	local rf = flagsOf(rexId)
	expect(rf == nil or bit32.band(rf, W) == 0, "Rex warm flag sent out of range")
	-- just inside the range of the ghost
	T.Report(ps, gx, gy - (range + 4 - 1), 0, 0, "Play")
	gf = flagsOf(id)
	expect(gf ~= nil and bit32.band(gf, W) ~= 0, "warm ghost flag missing inside tint range")
	-- revealed: warm at any range
	Sys.Ghosts.reveal(id, nil)
	T.Report(ps, 40, 20, 0, 0, "Play")
	gf = flagsOf(id)
	expect(gf ~= nil and bit32.band(gf, W) ~= 0, "revealed warm ghost lost its warm flag out of range")
	-- Rex near: warm
	T.Report(ps, -60, 240 - 30, 0, 0, "Play")
	rf = flagsOf(rexId)
	expect(rf ~= nil and bit32.band(rf, W) ~= 0, "Rex warm flag missing inside tint range")
	expectNoErrors()
end)

test("R4b: per-bumper cooldown on claim t: back-dated or inside cooldown - slack rejected; within slack accepted", function()
	local ps = fresh(5)
	local b = Sys.Geo.bumpers.L
	local x, y = b.x, b.y - b.r - Config.Ball.Radius
	local cd, slack = Config.Bumper.Cooldown, Config.Validation.BumperCooldownSlack
	local now = Sys.Clock.now()
	T.Report(ps, x, y, 0, -40, "Play")
	local ok, why = T.Play(ps, "BumperHit", "L", x, y, now)
	expect(ok, "first hit rejected: " .. tostring(why))
	local t0 = now
	-- back-dated
	ok, why = T.Play(ps, "BumperHit", "L", x, y, t0 - 0.5)
	expect(not ok and why == "Rate", "back-dated claim: " .. tostring(ok) .. " " .. tostring(why))
	-- inside cooldown - slack
	ok, why = T.Play(ps, "BumperHit", "L", x, y, t0 + cd - slack - 0.01)
	expect(not ok and why == "Rate", "claim inside cooldown-slack: " .. tostring(ok) .. " " .. tostring(why))
	-- within the slack (the frame-quantisation case): accepted
	ok, why = T.Play(ps, "BumperHit", "L", x, y, t0 + cd - slack + 0.005)
	expect(ok, "claim within slack rejected: " .. tostring(why))
	-- the other bumper is independent
	local r = Sys.Geo.bumpers.R
	local rx, ry = r.x, r.y - r.r - Config.Ball.Radius
	T.Report(ps, rx, ry, 0, -40, "Play")
	ok, why = T.Play(ps, "BumperHit", "R", rx, ry, Sys.Clock.now())
	expect(ok, "R rejected after an L hit: " .. tostring(why))
	-- the arrival-time cap still holds: alternating claims spaced in t can't exceed BumperMaxPerSec in one second
	local accepted = 0
	local tL = t0 + 1
	for i = 1, 30 do
		local id = if i % 2 == 0 then "L" else "R"
		local bb = Sys.Geo.bumpers[id]
		local px, py = bb.x, bb.y - bb.r - Config.Ball.Radius
		T.Report(ps, px, py, 0, -40, "Play")
		if T.Play(ps, "BumperHit", id, px, py, math.min(Sys.Clock.now() + 0.25, tL + i * 0.2)) then
			accepted += 1
		end
	end
	expect(accepted <= Config.Validation.BumperMaxPerSec, "accepted " .. accepted .. " bumper hits in one tick")
	expectNoErrors()
end)
