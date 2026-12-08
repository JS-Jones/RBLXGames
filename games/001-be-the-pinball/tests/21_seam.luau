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
	bumps: number,
	knockouts: number,
}

type Player = { ps: any, sim: any, rng: Random, rep: SeamReport, outIdx: number, releaseAt: number, launchAt: number }

local function newReport(): SeamReport
	return {
		games = 0, score = 0, sent = 0, rejected = {}, strikes = 0, ballResets = 0, gameOver = false, ballReady = 0,
		simTime = 0, kinds = {}, gulps = 0, ballsLost = 0, bumps = 0, knockouts = 0,
	}
end

local function applyServerEvents(pl: Player)
	local ps, sim, rep = pl.ps, pl.sim, pl.rep
	local box = T.Outbox(ps)
	while pl.outIdx < #box do
		pl.outIdx += 1
		local e = box[pl.outIdx]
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
			Sim.setRadius(sim, if e.name == "PotionMegaGrow" then Config.Ball.MegaGiantRadius else Config.Ball.GiantRadius)
		elseif e.name == "PotionShrink" and p.player == ps.id then
			Sim.setRadius(sim, Config.Ball.ShrinkRadius)
		elseif e.name == "SizeEnd" and p.player == ps.id then
			Sim.setRadius(sim, Config.Ball.Radius)
		elseif e.name == "BallLost" then
			rep.ballsLost += 1
		elseif e.name == "Knockout" and p.bumper == ps.id then
			rep.knockouts += 1
		elseif e.name == "Impulse" then
			Sim.impulse(sim, p.vx, p.vy, p.mode)
		elseif e.name == "KickbackArmed" then
			Sim.setRules(sim, { kickbackL = p.armed, kickbackR = p.armed, kickbackUnlimited = p.unlimited })
		end
	end
end

-- Plays one round with `n` fakes, each driving its own Sim; with n >= 2 every sim sees the others as rivals
-- (exact positions at the same frame, view time = now) and RivalBump events go to the server as Bump claims.
local function playRound(seed: number, n: number, capSeconds: number): { SeamReport }
	T.Init({ seed = seed, ambient = false })
	local players: { Player } = {}
	for i = 1, n do
		local ps = T.AddFake({ name = "Seam" .. i, gamesPlayed = 5 })
		local okEnter, whyEnter = T.EnterRound(ps)
		expect(okEnter, "EnterRound: " .. tostring(whyEnter))
		players[i] = {
			ps = ps, sim = Sim.new({ seed = seed * 10 + i }), rng = Random.new(seed * 10 + i), rep = newReport(),
			outIdx = 0, releaseAt = math.huge, launchAt = math.huge,
		}
	end
	for _, pl in players do
		applyServerEvents(pl)
	end
	local frame = 0
	local t = 0
	local function allOver(): boolean
		for _, pl in players do
			if not pl.rep.gameOver then
				return false
			end
		end
		return true
	end
	while not allOver() and t < capSeconds do
		frame += 1
		t += FRAME
		for _, pl in players do
			local sim = pl.sim
			if pl.rep.gameOver then
				continue
			end
			if sim.state == "Play" then
				if not sim.flipHeld and sim.y < 62 and sim.vy < 0 and math.abs(sim.x) < 48 and pl.rng:NextNumber() < 0.5 then
					Sim.setFlip(sim, true)
					pl.releaseAt = sim.t + 0.2
				elseif sim.flipHeld and sim.t >= pl.releaseAt then
					Sim.setFlip(sim, false)
				end
			elseif sim.state == "Plunger" and not sim.charging then
				if pl.launchAt == math.huge then
					pl.launchAt = sim.t + 0.5 + pl.rng:NextNumber() * 0.5
				elseif sim.t >= pl.launchAt then
					pl.launchAt = math.huge
					Sim.launch(sim, pl.rng:NextNumber(0.5, 1))
				end
			end
			if frame % 600 == 0 then
				T.Play(pl.ps, "Input") -- a real player touches the screen at least every 10 s
			end
			if n >= 2 then
				local rivals = {}
				for _, o in players do
					if o ~= pl and not o.rep.gameOver and o.sim.state == "Play" then
						table.insert(rivals, { slot = o.ps.slot, x = o.sim.x, y = o.sim.y, vx = o.sim.vx, vy = o.sim.vy, r = o.sim.radius })
					end
				end
				Sim.setRivals(sim, rivals)
			end
			Sim.advance(sim, FRAME)
		end
		T.Advance(FRAME, FRAME)
		local now = Clock.now()
		for _, pl in players do
			local ps, sim, rep = pl.ps, pl.sim, pl.rep
			if rep.gameOver then
				continue
			end
			for _, ev in Sim.takeEvents(sim) do
				if ev.kind == "RivalBump" then
					ev.vt = now - (sim.t - ev.t)
					rep.bumps += 1
				end
				local kind, args = mapEvent(ev, now - (sim.t - ev.t))
				if kind then
					rep.sent += 1
					rep.kinds[kind] = (rep.kinds[kind] or 0) + 1
					local ok, why = T.Play(ps, kind, table.unpack(args))
					if not ok and kind ~= "Flip" then
						table.insert(rep.rejected, string.format("%s(%s) %s at t=%.2f state=%s", kind,
							tostring(ev.id or ev.side or ev.lane or ev.slot or ""), tostring(why), sim.t, sim.state))
					end
				end
			end
			if frame % 4 == 0 then
				local strikes0 = #ps.strikes
				T.Report(ps, sim.x, sim.y, sim.vx, sim.vy, sim.state, true)
				if #ps.strikes > strikes0 then
					rep.strikes += 1
					if rep.strikes <= 4 then
						local prev = ps.track[#ps.track]
						print(string.format("[seam]   %s strike %d: state %s pos (%.1f, %.1f) v (%.0f, %.0f) prev %s heldUntil %.2f now %.2f",
							ps.name, rep.strikes, sim.state, sim.x, sim.y, sim.vx, sim.vy,
							if prev then string.format("(%.1f, %.1f) st %d", prev.x, prev.y, prev.state) else "nil", ps.heldUntil, now))
					end
				end
			end
		end
		for _, pl in players do
			applyServerEvents(pl)
		end
	end
	local out = {}
	for i, pl in players do
		pl.rep.simTime = pl.sim.t
		if pl.ps.run then
			pl.rep.score = pl.ps.run.score
		end
		out[i] = pl.rep
	end
	return out
end

local function playOneGame(seed: number, _gamesPlayed: number, capSeconds: number): SeamReport
	return playRound(seed, 1, capSeconds)[1]
end

local function show(name: string, r: SeamReport)
	local kinds = {}
	for k, v in r.kinds do
		table.insert(kinds, k .. "=" .. v)
	end
	table.sort(kinds)
	print(string.format("[seam] %s (%s): simTime %.1f score %d sent %d rejected %d strikes %d resets %d ballReady %d gulps %d bumps %d KO %d gameOver %s (%s) | %s",
		name, "Wire.playFromEvent", r.simTime, r.score, r.sent,
		#r.rejected, r.strikes, r.ballResets, r.ballReady, r.gulps, r.bumps, r.knockouts, tostring(r.gameOver), tostring(r.reason), table.concat(kinds, " ")))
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

for _, seed in { 4, 5 } do
	test("seam round, 2 players with rival collisions (seed " .. seed .. "): 0 rejections, 0 strikes, both Out or RoundEnd, Results", function()
		local reps = playRound(seed, 2, Config.Cycle.RoundLength + 30)
		local bumps = 0
		for i, r in reps do
			show("2p seed" .. seed .. " P" .. i, r)
			bumps += r.bumps
		end
		T.Advance(0.3, 0.1)
		local rs = T.RoundState()
		print(string.format("[seam]   2p: bumps %d, round state after: %s", bumps, rs.state))
		for i, r in reps do
			expect(r.gameOver and (r.reason == "Out" or r.reason == "RoundEnd"), "P" .. i .. " ended by " .. tostring(r.reason))
			expect(r.strikes == 0 and r.ballResets == 0, "P" .. i .. " strikes " .. r.strikes .. " resets " .. r.ballResets)
			expect(#r.rejected == 0, "P" .. i .. " " .. #r.rejected .. " rejected claims")
		end
		expect(rs.state == "Results", "round not in Results after both ended: " .. rs.state)
		expect(#Sys.errors == 0, "Sys.errors: " .. table.concat(Sys.errors, " | "))
	end)
end

test("2-player sweep, seeds 6-15: every Bump accepted, no strikes; KOs counted (QA-17)", function()
	local bumps, kos, rejected, strikes = 0, 0, 0, 0
	for seed = 6, 15 do
		local reps = playRound(seed, 2, Config.Cycle.RoundLength + 30)
		for _, r in reps do
			bumps += r.bumps
			kos += r.knockouts
			strikes += r.strikes
			for _, line in r.rejected do
				rejected += 1
				print("[seam]   sweep seed " .. seed .. " rejected " .. line)
			end
		end
	end
	print(string.format("[seam] 2p sweep: bumps %d, knockouts %d, rejected %d, strikes %d", bumps, kos, rejected, strikes))
	expect(rejected == 0 and strikes == 0, rejected .. " rejected, " .. strikes .. " strikes")
	expect(#Sys.errors == 0, "Sys.errors: " .. table.concat(Sys.errors, " | "))
end)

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
