--!strict
-- 21_seam: the real client sim drives the real server rules through Wire.playFromEvent.
-- A Sim ball with a simple flip policy plays whole games; every SimEvent goes through the Play path
-- (Wire.playFromEvent), ball reports go in at 15 Hz with
-- the movement check on, and server events feed back into the sim (BallReady/BallSave/GameOver verdicts, rules).
-- Expect: 0 rejected claims, 0 strikes, score > 0, Out after 3 lost balls (or the round timeout).
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local Config = require(RS.Shared.Config)
local Sim = require(RS.Shared.Sim)
local Wire = require(RS.Shared.Wire) :: any
local Game = require(SSS.Server.Game)
local T = Game.Test
local Sys = T.Sys
local Clock = Sys.Clock

local FRAME = 1 / 60

local function mapEvent(ev: any, st: number): (string?, { any })
	return Wire.playFromEvent(ev, st)
end

export type SeamReport = {
	games: number,
	score: number,
	sent: number,
	rejected: { string },
	strikes: number,
	ballResets: number,
	gameOver: boolean,
	ballReady: number,
	simTime: number,
	kinds: { [string]: number },
	gulps: number,
	reason: string?,
	ballsLost: number,
}

local function playOneGame(seed: number, gamesPlayed: number, capSeconds: number): SeamReport
	T.Init({ seed = seed, ambient = false })
	local ps = T.AddFake({ name = "Seam", gamesPlayed = gamesPlayed })
	local rep: SeamReport = {
		games = 0, score = 0, sent = 0, rejected = {}, strikes = 0, ballResets = 0, gameOver = false, ballReady = 0,
		simTime = 0, kinds = {}, gulps = 0, ballsLost = 0,
	}
	local okEnter, whyEnter = T.EnterRound(ps)
	expect(okEnter, "EnterRound: " .. tostring(whyEnter))
	local sim = Sim.new({ seed = seed })
	local rng = Random.new(seed)
	local outIdx = 0
	local releaseAt = math.huge
	local launchAt = math.huge
	local frame = 0

	local function applyServerEvents()
		local box = T.Outbox(ps)
		while outIdx < #box do
			outIdx += 1
			local e = box[outIdx]
			local p = e.payload
			if e.name == "BallReady" then
				rep.ballReady += 1
				Sim.setRules(sim, {
					skillLane = p.litLane or 0,
					skillWindow = p.skillWindow,
					chargeTime = p.chargeTime,
					perfectWindow = p.perfectWindow,
				})
				if sim.state == "Draining" then
					Sim.setVerdict(sim, "Next")
				else
					Sim.placeInPlunger(sim)
				end
			elseif e.name == "BallSave" then
				Sim.setVerdict(sim, "Save")
			elseif e.name == "GameOver" then
				rep.gameOver = true
				rep.score = p.score
				rep.reason = p.reason
				Sim.setVerdict(sim, "Over")
			elseif e.name == "BallReset" then
				rep.ballResets += 1
				Sim.placeInPlunger(sim)
			elseif e.name == "Gulp" and p.victim == ps.id then
				rep.gulps += 1
				Sim.hold(sim, "Held", p.x, p.y)
			elseif e.name == "GulpSpit" and p.victim == ps.id then
				Sim.release(sim, p.x, p.y, p.vx, p.vy)
			elseif e.name == "RexRescue" and p.rescued == ps.id then
				Sim.release(sim, p.x, p.y, p.vx, p.vy)
			elseif (e.name == "PotionGrow" or e.name == "PotionMegaGrow") and p.player == ps.id then
				Sim.setRadius(sim, Config.Ball.GiantRadius)
			elseif e.name == "PotionShrink" and p.player == ps.id then
				Sim.setRadius(sim, Config.Ball.ShrinkRadius)
			elseif e.name == "SizeEnd" and p.player == ps.id then
				Sim.setRadius(sim, Config.Ball.Radius)
			elseif e.name == "BallLost" then
				rep.ballsLost += 1
			elseif e.name == "Impulse" then
				Sim.impulse(sim, p.vx, p.vy, p.mode)
			elseif e.name == "KickbackArmed" then
				Sim.setRules(sim, { kickbackL = p.armed, kickbackR = p.armed, kickbackUnlimited = p.unlimited })
			end
		end
	end

	applyServerEvents()
	while not rep.gameOver and sim.t < capSeconds do
		frame += 1
		-- a simple flip policy: press when the ball falls into the flipper zone, release after 0.2 s
		if sim.state == "Play" then
			if not sim.flipHeld and sim.y < 62 and sim.vy < 0 and math.abs(sim.x) < 48 and rng:NextNumber() < 0.5 then
				Sim.setFlip(sim, true)
				releaseAt = sim.t + 0.2
			elseif sim.flipHeld and sim.t >= releaseAt then
				Sim.setFlip(sim, false)
			end
		elseif sim.state == "Plunger" and not sim.charging then
			if launchAt == math.huge then
				launchAt = sim.t + 0.5
			elseif sim.t >= launchAt then
				launchAt = math.huge
				Sim.launch(sim, rng:NextNumber(0.5, 1))
			end
		end
		if frame % 600 == 0 then
			T.Play(ps, "Input") -- a real player touches the screen at least every 10 s
		end
		Sim.advance(sim, FRAME)
		T.Advance(FRAME, FRAME)
		local now = Clock.now()
		for _, ev in Sim.takeEvents(sim) do
			local kind, args = mapEvent(ev, now - (sim.t - ev.t))
			if kind then
				rep.sent += 1
				rep.kinds[kind] = (rep.kinds[kind] or 0) + 1
				local ok, why = T.Play(ps, kind, table.unpack(args))
				if not ok and kind ~= "Flip" then
					table.insert(rep.rejected, string.format("%s(%s) %s at t=%.2f state=%s", kind, ev.id or ev.side or ev.lane or "",
						tostring(why), sim.t, sim.state))
				end
			end
		end
		if frame % 4 == 0 then
			local strikes0 = #ps.strikes
			local pv = ps.track[#ps.track]
			local pre = string.format("pre: prev %s lastSeq %s jumpUntil %.2f heldUntil %s", if pv then string.format("(%.1f,%.1f) st %s t %.3f recv %.3f", pv.x, pv.y, tostring(pv.state), pv.t, pv.recvAt) else "nil", tostring(ps.lastSeq), ps.jumpUntil, tostring(ps.heldUntil))
			T.Report(ps, sim.x, sim.y, sim.vx, sim.vy, sim.state, true)
			if #ps.strikes > strikes0 then
				rep.strikes += 1
				if rep.strikes <= 4 then
					local prev = ps.track[#ps.track]
					local speed = math.sqrt(sim.vx * sim.vx + sim.vy * sim.vy)
					print(string.format("[seam]   strike %d: state %s pos (%.1f, %.1f) speed %.0f inBounds4 %s prev %s jumpUntil %.2f now %.2f",
						rep.strikes, sim.state, sim.x, sim.y, speed, tostring(Sys.Geo.inBounds(sim.x, sim.y, 4)),
						if prev then string.format("(%.1f, %.1f) st %d t %.2f", prev.x, prev.y, prev.state, prev.t) else "nil",
						ps.jumpUntil, now))
					print("[seam]     " .. pre)
					print(string.format("[seam]     heldUntil %s heldAt %s radius %s", tostring(ps.heldUntil), tostring(ps.heldAt), tostring(Sys.Potions.radiusOf(ps))))
				end
			end
		end
		applyServerEvents()
	end
	rep.simTime = sim.t
	if ps.run then
		rep.score = ps.run.score
	end
	return rep
end

local function show(name: string, r: SeamReport)
	local kinds = {}
	for k, v in r.kinds do
		table.insert(kinds, k .. "=" .. v)
	end
	table.sort(kinds)
	print(string.format("[seam] %s (%s): simTime %.1f score %d sent %d rejected %d strikes %d resets %d ballReady %d gulps %d gameOver %s (%s) | %s",
		name, "Wire.playFromEvent", r.simTime, r.score, r.sent,
		#r.rejected, r.strikes, r.ballResets, r.ballReady, r.gulps, tostring(r.gameOver), tostring(r.reason), table.concat(kinds, " ")))
	for i, s in r.rejected do
		if i > 12 then
			print("[seam]   ...")
			break
		end
		print("[seam]   rejected " .. s)
	end
end

-- Rev 4: a seam game is one player's round: 3 balls (Balls 3 -> 0 -> Out, early round end) or the 300 s timeout.
for _, seed in { 1, 2, 3 } do
	test("seam round (seed " .. seed .. "): 0 rejections, 0 strikes, score > 0, Out after 3 lost balls or RoundEnd", function()
		local r = playOneGame(seed, 5, Config.Cycle.RoundLength + 30)
		show("seed" .. seed, r)
		T.Advance(0.3, 0.1) -- let the round loop tick once after the last event
		local rs = T.RoundState()
		print(string.format("[seam]   balls lost %d, round state after: %s", r.ballsLost, rs.state))
		expect(r.gameOver, "no GameOver within the round")
		expect(r.reason == "Out" or r.reason == "RoundEnd", "ended by " .. tostring(r.reason))
		if r.reason == "Out" then
			expect(r.ballsLost == 3 and r.ballReady == 3, "Out after " .. r.ballsLost .. " lost balls / " .. r.ballReady .. " BallReady")
			expect(rs.state == "Results", "solo Out did not end the round early: " .. rs.state)
		end
		expect(r.score > 0, "score 0")
		expect(r.strikes == 0 and r.ballResets == 0, "strikes " .. r.strikes .. " resets " .. r.ballResets)
		expect(#r.rejected == 0, #r.rejected .. " rejected claims")
		expect(#Sys.errors == 0, "Sys.errors: " .. table.concat(Sys.errors, " | "))
	end)
end

test("Wire.playFromEvent: local-only events map to nil; junk is safe", function()
	for _, k in { "ChargeStart", "ChargeInWindow", "PlungerReady", "RampExit", "StuckKick", "SizeApplied" } do
		local kind = Wire.playFromEvent({ kind = k, t = 0, x = 0, y = 0 }, 0)
		expect(kind == nil, k .. " mapped to " .. tostring(kind))
	end
	expect(Wire.playFromEvent(nil :: any, 0) == nil, "nil event mapped")
	expect(Wire.playFromEvent({ kind = "BumperHit", id = "Z", x = 0, y = 0, t = 0 }, 0) == nil, "bad bumper id mapped")
	local k, a = Wire.playFromEvent({ kind = "FlipHit", side = "R", perfect = true, x = 1, y = 2, t = 0 }, 5)
	expect(k == "FlipHit" and a[1] == "R" and a[2] == true and a[3] == 1 and a[4] == 2 and a[5] == 5, "FlipHit args wrong")
	expect(type(Wire.reportFlags(true, false, true, false)) == "number", "reportFlags not a number")
end)
