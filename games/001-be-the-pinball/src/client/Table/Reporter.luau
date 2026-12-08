--!strict
--[[
	Table/Reporter: publishes the local sim (design/contract.md 4.3). Owner: gameplay-engineer (WP-Table).
	For every SimEvent, in order, in the same frame: first Bus.Fire (instant local juice), then the Play remote
	(Wire.playFromEvent) with t converted to server time: the server clock at the start of the frame minus the sim time
	elapsed since the event. BallReport goes out at Config.Net.BallReportHz while the ball is not Off (plus one final
	Off report).

	Reporter.init()
	Reporter.process(events, frameServerNow)   -- frameServerNow = workspace:GetServerTimeNow() taken before Sim.advance
	Reporter.update(dt)                        -- the BallReport clock
	Reporter.busFromEvent(ev): (string?, payload?)   -- the Bus side of the 4.3 table (reads Ctx for streak etc.)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Sim = require(Shared:WaitForChild("Sim"))
local Wire = require(Shared:WaitForChild("Wire"))

local Ctx = require(script.Parent.Ctx)

local Reporter = {}

local seq = 0
local reportClock = 0
local lastSentState = "Off"

function Reporter.init() end

function Reporter.busFromEvent(ev: Sim.SimEvent): (string?, { [string]: any }?)
	local kind = ev.kind
	local sim = Ctx.sim
	if kind == "ChargeStart" then
		return "ChargeStart", {}
	elseif kind == "ChargeInWindow" then
		return "ChargeInWindow", { charge = ev.charge or sim.charge }
	elseif kind == "Launch" then
		return "Launch", { charge = ev.charge or 0, inWindow = ev.inWindow == true }
	elseif kind == "AutoLaunch" then
		return "Launch", { charge = ev.charge or 0, inWindow = false, auto = true }
	elseif kind == "GateReturn" then
		return "GateReturn", {}
	elseif kind == "PlungerReady" then
		return "PlungerReady", {}
	elseif kind == "Flip" then
		return "Flip", {}
	elseif kind == "FlipRelease" then
		return "FlipRelease", {}
	elseif kind == "FlipHit" then
		return "FlipHit", { side = ev.side, perfect = ev.perfect == true }
	elseif kind == "BumperHit" then
		return "BumperHit", { bumperId = ev.id, giant = Sim.isGiant(sim), tiny = Sim.isTiny(sim) }
	elseif kind == "PostHit" then
		return "PostHit", { postId = ev.id, giant = Sim.isGiant(sim), tiny = Sim.isTiny(sim) }
	elseif kind == "RivalBump" then
		return "RivalBump", { slot = ev.slot, speed = ev.speed or 0, giant = Sim.isGiant(sim) }
	elseif kind == "SlingHit" then
		return "SlingHit", { side = ev.side }
	elseif kind == "LaneRoll" then
		return "LaneRoll", { lane = ev.lane }
	elseif kind == "RampEnter" then
		return "RampEnter", {}
	elseif kind == "RampExit" then
		return "RampExit", {}
	elseif kind == "KickbackFire" then
		return "KickbackFire", { side = ev.side, silent = Ctx.kickbackSilent }
	elseif kind == "EyeEnter" then
		return "EyeEnter", { eye = ev.eye }
	elseif kind == "Drain" then
		-- the player's Balls attribute (balls left including this one) is the server's truth; the server can cut game 1
		-- to its last ball mid-ball, so the last BallReady is only the fallback
		local balls = if Ctx.player then Ctx.player:GetAttribute("Balls") else nil
		local br = Ctx.lastBallReady
		local left = if type(balls) == "number" then balls
			elseif br and type(br.ballsLeft) == "number" then br.ballsLeft
			else 1
		return "Drain", { ballsLeft = math.max(0, left - 1) }
	elseif kind == "StuckKick" then
		return "StuckKick", {}
	elseif kind == "BallRescue" then
		return "BallRescue", {}
	elseif kind == "SizeApplied" then
		return "SizeApplied", { radius = ev.radius or sim.radius }
	end
	return nil, nil
end

local function localEffects(ev: Sim.SimEvent)
	local kind = ev.kind
	if kind == "Drain" then
		Ctx.drainAt = os.clock()
	elseif kind == "BumperHit" then
		Ctx.flash("Bumper" .. tostring(ev.id))
	elseif kind == "SlingHit" then
		Ctx.flash("Sling" .. tostring(ev.side))
	elseif kind == "FlipHit" then
		Ctx.flash("FlipHit")
	elseif kind == "Launch" or kind == "AutoLaunch" then
		Ctx.flash("Launch")
	elseif kind == "RampEnter" then
		Ctx.flash("Ramp")
	end
end

function Reporter.process(events: { Sim.SimEvent }, frameServerNow: number)
	if #events == 0 then
		return
	end
	local bus = Ctx.bus
	local simT = Ctx.sim.t
	for _, ev in events do
		localEffects(ev)
		local name, payload = Reporter.busFromEvent(ev)
		if name and bus then
			bus.Fire(name, payload)
			if ev.kind == "FlipHit" then
				if ev.perfect == true then
					Ctx.perfectStreak += 1
					bus.Fire("PerfectFlip", { streak = Ctx.perfectStreak })
				else
					Ctx.perfectStreak = 0
				end
			end
		end
		local serverT = frameServerNow - math.max(0, simT - ev.t)
		if ev.kind == "RivalBump" then
			-- the rival was drawn (and collided) at view time: server time - InterpDelay - the slow-motion lag
			ev.vt = serverT - Config.Net.InterpDelay - Ctx.viewLag
		end
		local kind, args = Wire.playFromEvent(ev :: any, serverT)
		if kind then
			Ctx.play(kind, table.unpack(args))
		end
	end
end

function Reporter.update(dt: number)
	local sim = Ctx.sim
	local st = sim.state
	if st == "Off" and lastSentState == "Off" then
		reportClock = 0
		return
	end
	reportClock += dt
	local interval = 1 / Config.Net.BallReportHz
	if reportClock < interval and not (st == "Off" and lastSentState ~= "Off") then
		return
	end
	reportClock = math.min(reportClock - interval, interval)
	if reportClock < 0 then
		reportClock = 0
	end
	local r = Ctx.remote("BallReport")
	if not r or not r:IsA("BaseRemoteEvent") then
		return
	end
	seq += 1
	lastSentState = st
	local flags = Wire.reportFlags(sim.flipHeld, sim.nudging, sim.touchingFlipper, sim.charging)
	local ok, err = pcall(function()
		(r :: any):FireServer(
			seq,
			Ctx.serverNow(),
			sim.x,
			sim.y,
			sim.vx,
			sim.vy,
			sim.radius,
			(Wire.State :: any)[st] or 0,
			flags
		)
	end)
	if not ok then
		Ctx.warnOnce("report", "BallReport failed: " .. tostring(err))
	end
end

return Reporter
