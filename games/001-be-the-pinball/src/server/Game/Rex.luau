--!strict
-- Rex: the one shared Ghost Rex (GDD 10.6, 12.1; design/contract.md 5.3, 7.3).
-- Hidden like a ghost; revealed -> lunge; gulps decided by the server from the ball tracks; GIANT bonk pays the
-- jackpot; Rampage hunting. Game-1 players don't exist for it, and never see it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local HuntWire = require(ReplicatedStorage.Shared.HuntWire)
local Clock = require(script.Parent.Clock)
local Registry = require(script.Parent.Registry)
local Net = require(script.Parent.Net)
local Track = require(script.Parent.Track)
local Geo = require(script.Parent.Geo)
local Score = require(script.Parent.Score)
local Sys = require(script.Parent.Sys)

type PState = Registry.PState

local Rex = {}

local RC = Config.Rex
local F = HuntWire.Flag
local BONK_RANGE = Config.Ball.GiantRadius + RC.BodyRadius + RC.BonkSlack -- 24

type Mode = "Wander" | "Stalk" | "Lunge" | "Hold" | "Rampage" | "Dead"

local st = {
	id = 0,
	alive = false,
	x = 0,
	y = 0,
	from = 1,
	to = 1,
	prev = 0,
	pauseUntil = 0,
	revealed = false,
	mode = "Wander" :: Mode,
	lungeTarget = nil :: PState?,
	lungeUntil = 0,
	hideCheckAt = 0,
	lastNearAt = 0,
	holding = nil :: PState?,
	spitAt = 0,
	respawnAt = 0,
	rampage = false,
	retargetAt = 0,
	huntTarget = nil :: PState?,
	jackpot = RC.JackpotBase,
	heading = 0,
	bonkedThisLife = false,
	revealedAt = -math.huge,
	holdSaved = false, -- rev 4: the held ball was inside its ball save at gulp time
	lungeReadyAt = 0, -- rev 4: no new lunge before this (LungeCooldown)
	pinned = false, -- tests: Rex.place pins it (no movement) until the next life
}

local function eligible(ps: PState): boolean
	return ps.run ~= nil -- rev 4: first-round players meet the real Rex too
end

local function newLife(wp: number?)
	if st.id ~= 0 and Sys.Ghosts then
		Sys.Ghosts.freeId(st.id)
	end
	st.id = if Sys.Ghosts then Sys.Ghosts.newId() else Sys.rng:NextInteger(1, 65535)
	local w = wp or 1
	local p = Geo.waypoints[w]
	st.alive = true
	st.x, st.y = p.X, p.Y
	st.from, st.to, st.prev = w, w, 0
	st.pauseUntil = Clock.now() + 1
	st.revealed = true -- rev 4: always visible
	st.holdSaved = false
	st.pinned = false
	st.mode = if st.rampage then "Rampage" else "Wander"
	st.lungeTarget = nil
	st.holding = nil
	st.huntTarget = nil
	st.bonkedThisLife = false
end

-- GDD 24.3 T1: outside Rampage the Rex wanders and respawns only at waypoints with y >= MinWaypointY.
local function minWaypointY(): number
	return if st.rampage then -math.huge else RC.MinWaypointY
end

local function respawnWaypoint(): number
	local list = {}
	for _, ps in Registry.all() do
		local s = Track.inPlay(ps)
		if s then
			table.insert(list, s)
		end
	end
	local cands, far, farD = {}, Geo.nearestWaypoint(0, 320, minWaypointY()), -1
	local floorY = minWaypointY()
	for i, w in Geo.waypoints do
		if w.Y < floorY then
			continue
		end
		local d = math.huge
		for _, s in list do
			d = math.min(d, math.sqrt((s.x - w.X) ^ 2 + (s.y - w.Y) ^ 2))
		end
		if d >= RC.RespawnMinDist then
			table.insert(cands, i)
		end
		if d > farD then
			far, farD = i, d
		end
	end
	if #cands > 0 then
		return cands[Sys.rng:NextInteger(1, #cands)]
	end
	return far
end

function Rex.jackpot(): number
	return math.floor(st.jackpot)
end

function Rex.state(): { x: number, y: number, mode: string, visible: boolean, holding: number?, alive: boolean, id: number, revealed: boolean }
	return {
		x = st.x,
		y = st.y,
		mode = st.mode,
		visible = st.alive and (st.revealed or st.rampage),
		holding = if st.holding then st.holding.id else nil,
		alive = st.alive,
		id = st.id,
		revealed = st.revealed,
	}
end

function Rex.place(x: number, y: number, revealed: boolean?)
	if not st.alive then
		newLife(Geo.nearestWaypoint(x, y))
	end
	st.x, st.y = x, y
	local wp = Geo.nearestWaypoint(x, y)
	st.from, st.to = wp, wp
	st.pauseUntil = Clock.now() + 1000
	st.pinned = true
	if revealed then
		st.revealed = true
		st.lastNearAt = Clock.now()
	end
end


local function wanderSpeed(): number
	if Sys.Cycle then
		local ph = Sys.Cycle.phase()
		if ph == "Rising" or ph == "Rampage" then
			return RC.WanderRising
		end
	end
	return RC.WanderCalm
end

local function moveToward(tx: number, ty: number, speed: number, dt: number): boolean
	local dx, dy = tx - st.x, ty - st.y
	local d = math.sqrt(dx * dx + dy * dy)
	local step = speed * dt
	if d > 1e-3 then
		st.heading = math.atan2(dy, dx)
	end
	if d <= step then
		st.x, st.y = tx, ty
		return true
	end
	st.x += dx / d * step
	st.y += dy / d * step
	return false
end

local function wander(dt: number, now: number)
	if st.to == st.from then
		if now < st.pauseUntil then
			return
		end
		local adj = Geo.adjacency[st.from] or {}
		local floorY = minWaypointY()
		local allowed = {}
		for _, n in adj do
			if Geo.waypoints[n].Y >= floorY then
				table.insert(allowed, n)
			end
		end
		if #allowed == 0 then
			allowed = adj -- below the floor (after Rampage): any neighbour, the next steps climb back
		end
		local choices = {}
		for _, n in allowed do
			if n ~= st.prev then
				table.insert(choices, n)
			end
		end
		if #choices == 0 then
			choices = allowed
		end
		if #choices == 0 then
			return
		end
		st.prev = st.from
		st.to = choices[Sys.rng:NextInteger(1, #choices)]
	end
	local w = Geo.waypoints[st.to]
	if moveToward(w.X, w.Y, wanderSpeed(), dt) then
		st.from = st.to
		st.pauseUntil = now + Sys.rng:NextNumber(Config.Ghost.PauseMin, Config.Ghost.PauseMax)
	end
end

local function resumeWander()
	local wp = Geo.nearestWaypoint(st.x, st.y, minWaypointY())
	st.from, st.to, st.prev = wp, wp, 0
	st.pauseUntil = 0
	st.mode = if st.rampage then "Rampage" else "Wander"
end

-- GDD 10.7: the flipper zone is safe from the Rex except in Rampage (the Rex area goes down to y = 60 only then).
local function clampArea()
	local a = Geo.rexArea
	local minY = if st.rampage then a.y0 else math.max(a.y0, Config.Rex.CalmMinY)
	st.x = math.clamp(st.x, a.x0, a.x1)
	st.y = math.clamp(st.y, minY, a.y1)
end

-- rev 4 (gdd 26.6): the Rex is always visible; "reveal" only remains as the lunge trigger.
local function lunge(target: PState)
	st.mode = "Lunge"
	st.lungeTarget = target
	local calm = Sys.Cycle == nil or Sys.Cycle.phase() == "Calm"
	st.lungeUntil = Clock.now() + (if calm then RC.LungeTimeCalm else RC.LungeTime)
	Net.broadcast("RexLunge", { x = st.x, y = st.y })
end

local function gulp(ps: PState)
	local now = Clock.now()
	st.holding = ps
	st.mode = "Hold"
	st.spitAt = now + RC.GulpHold
	-- the ball save is checked at gulp time: a saved gulp spits to the flipper and uses up the save
	local saved = Sys.TableRules.saveActive(ps)
	st.holdSaved = saved
	if saved and ps.run then
		ps.run.ballSaveUsed = true
	end
	ps.heldUntil = now + RC.GulpHold + 0.5
	ps.heldAt = now
	Sys.TableRules.wipeLanes(ps)
	Net.broadcast("Gulp", { victim = ps.id, x = st.x, y = st.y, saved = saved })
end

local function release(ps: PState, vx: number, vy: number, rescuer: PState?)
	local now = Clock.now()
	ps.heldUntil = 0
	ps.gulpImmuneUntil = now + RC.GulpImmunity
	Track.allowJump(ps, 1.5)
	table.clear(ps.track)
	if rescuer then
		Net.broadcast("RexRescue", { rescuer = rescuer.id, rescued = ps.id, x = st.x, y = st.y, vx = vx, vy = vy })
	else
		Net.broadcast("GulpSpit", { victim = ps.id, x = st.x, y = st.y, vx = vx, vy = vy })
	end
end

local function spit()
	local ps = st.holding
	local saved = st.holdSaved
	st.holding = nil
	st.holdSaved = false
	resumeWander()
	st.lungeReadyAt = Clock.now() + RC.LungeCooldown
	if not ps or ps.removed or not ps.run then
		return
	end
	if saved then
		local tx = if st.x < 0 then -RC.SpitTargetX else RC.SpitTargetX
		local dx, dy = tx - st.x, RC.SpitTargetY - st.y
		local d = math.max(1e-3, math.sqrt(dx * dx + dy * dy))
		release(ps, dx / d * RC.SpitSpeed, dy / d * RC.SpitSpeed, nil)
		return
	end
	-- not saved: the ball is lost into the Tar Pit (one loss per ball, through the same path as a drain)
	local now = Clock.now()
	ps.heldUntil = 0
	Track.allowJump(ps, 2)
	table.clear(ps.track)
	Net.broadcast("RexLoss", { victim = ps.id, x = st.x, y = st.y })
	Sys.TableRules.loseBall(ps, "Rex", now, true)
	ps.gulpImmuneUntil = now + RC.GulpImmunity
end

local function bonk(ps: PState)
	if not st.alive or st.bonkedThisLife then
		return
	end
	st.bonkedThisLife = true
	local mult = if st.rampage then RC.RampageJackpotMult else 1
	local amount = math.floor(st.jackpot) * mult
	Score.add(ps, amount, "RexBonk", { noMult = true, noSurge = true, x = st.x, y = st.y })
	local run = ps.run
	if run then
		run.rexBonks += 1
	end
	Net.broadcast("RexBonk", { player = ps.id, jackpot = amount, rampage = st.rampage })
	Net.broadcast("ServerBanner", { kind = "RexBonk", playerName = ps.name, amount = amount })
	if Sys.Daily then
		Sys.Daily.count(ps, "REX_BONK", 1)
	end
	local held = st.holding
	st.holding = nil
	if held and not held.removed then
		release(held, 0, 80, ps)
	end
	st.jackpot = RC.JackpotBase
	st.alive = false
	st.revealed = false
	st.mode = "Dead"
	st.respawnAt = Clock.now() + (if st.rampage then RC.RespawnTimeRampage else RC.RespawnTime)
end

function Rex.tryBonk(ps: PState, x: number, y: number, _t: number): (boolean, string?)
	if not eligible(ps) then
		return false, "State"
	end
	if ps.size ~= "Giant" then
		return false, "Size"
	end
	if not st.alive or st.bonkedThisLife then
		return false, "Gone"
	end
	local d = math.sqrt((x - st.x) ^ 2 + (y - st.y) ^ 2)
	if d > BONK_RANGE + Config.Validation.PosSlack then
		return false, "Far"
	end
	bonk(ps)
	return true, nil
end

function Rex.setRampage(on: boolean)
	st.rampage = on
	if on then
		if not st.alive then
			st.respawnAt = math.min(st.respawnAt, Clock.now())
		elseif st.mode ~= "Hold" then
			st.mode = "Rampage"
			st.retargetAt = 0
		end
	else
		st.huntTarget = nil
		if st.alive and st.mode == "Rampage" then
			resumeWander()
		end
	end
end

function Rex.onGameEnd(ps: PState)
	if st.holding == ps then
		st.holding = nil
		st.holdSaved = false
		resumeWander()
	end
	if st.lungeTarget == ps then
		st.lungeTarget = nil
	end
	if st.huntTarget == ps then
		st.huntTarget = nil
	end
end

function Rex.onLeave(ps: PState)
	Rex.onGameEnd(ps)
end

function Rex.step(dt: number)
	local now = Clock.now()
	-- Jackpot growth: while at least one non-AFK player has a ball in play.
	local anyPlaying = false
	for _, ps in Registry.all() do
		if not ps.afk and eligible(ps) and ps.run and ps.run.state == "Play" then
			anyPlaying = true
			break
		end
	end
	if anyPlaying then
		st.jackpot = math.min(RC.JackpotMax, st.jackpot + RC.JackpotPerSec * dt)
	end
	if not st.alive then
		if now >= st.respawnAt then
			newLife(respawnWaypoint())
			Net.broadcast("RexRespawn", { x = st.x, y = st.y })
		end
		return
	end
	-- Holding a gulped ball: chew, then spit (saved) or lose it (RexLoss).
	if st.mode == "Hold" then
		local h = st.holding
		if not h or h.removed or not h.run then
			st.holding = nil
			st.holdSaved = false
			resumeWander()
		elseif now >= st.spitAt then
			spit()
		end
	end
	-- The balls the Rex can interact with (in Play).
	local targets = {}
	for _, ps in Registry.all() do
		if eligible(ps) and st.holding ~= ps then
			local s = Track.inPlay(ps)
			if s then
				table.insert(targets, { ps = ps, s = s, d = math.sqrt((s.x - st.x) ^ 2 + (s.y - st.y) ^ 2) })
			end
		end
	end
	-- Bonk and gulp: any contact by a non-GIANT, non-immune ball gulps it (gdd 26.6).
	for _, t in targets do
		local r = Track.radius(t.ps)
		if t.ps.size == "Giant" then
			if t.d <= BONK_RANGE then
				bonk(t.ps)
				return
			end
		elseif st.holding == nil and now >= t.ps.gulpImmuneUntil and t.ps.nest == nil and now >= t.ps.heldUntil then
			if t.d <= r + RC.BodyRadius then
				gulp(t.ps)
			end
		end
	end
	-- Movement.
	if st.mode == "Hold" or st.pinned then
		return
	elseif st.rampage then
		st.mode = "Rampage"
		if now >= st.retargetAt then
			st.retargetAt = now + RC.RampageRetarget
			local best, bestD = nil, math.huge
			for _, t in targets do
				if t.ps.size ~= "Giant" and now >= t.ps.gulpImmuneUntil and t.d < bestD then
					best, bestD = t.ps, t.d
				end
			end
			st.huntTarget = best
		end
		local tgt = st.huntTarget
		local s = tgt and Track.inPlay(tgt)
		if s then
			moveToward(s.x, s.y, RC.RampageSpeed, dt)
			clampArea()
		else
			wander(dt, now)
		end
	elseif st.mode == "Lunge" then
		local tgt = st.lungeTarget
		local s = tgt and Track.inPlay(tgt)
		if s and now < st.lungeUntil and now >= tgt.gulpImmuneUntil then
			moveToward(s.x, s.y, RC.LungeSpeed, dt)
			clampArea()
		else
			st.mode = "Wander"
			st.lungeTarget = nil
			st.lungeReadyAt = now + RC.LungeCooldown
			local wp = Geo.nearestWaypoint(st.x, st.y, minWaypointY())
			st.from, st.to = wp, wp
			st.pauseUntil = 0
		end
	else
		-- Stalk the nearest non-GIANT, non-immune ball in Play within StalkRange; lunge when close.
		local best, bestD = nil, math.huge
		for _, t in targets do
			if t.ps.size ~= "Giant" and now >= t.ps.gulpImmuneUntil and t.d <= RC.StalkRange and t.d < bestD then
				best, bestD = t, t.d
			end
		end
		if best then
			st.mode = "Stalk"
			local surface = best.d - Track.radius(best.ps)
			if surface <= RC.LungeRange and now >= st.lungeReadyAt then
				lunge(best.ps)
			else
				moveToward(best.s.x, best.s.y, wanderSpeed(), dt)
				clampArea()
			end
		else
			if st.mode == "Stalk" then
				st.mode = "Wander"
				local wp = Geo.nearestWaypoint(st.x, st.y, minWaypointY())
				st.from, st.to, st.prev = wp, wp, 0
				st.pauseUntil = 0
			end
			wander(dt, now)
		end
	end
end

-- The Rex entry in one viewer's ghost frame: rev 4, always present and visible (no prints, no reveal).
function Rex.sampleFor(_ps: PState): any
	if not st.alive then
		return nil
	end
	local flags = F.Rex + F.Revealed + F.RexVisible
	return { id = st.id, x = st.x, y = st.y, flags = flags, tier = 0, species = 0 }
end

function Rex.heading(): number
	return st.heading
end

function Rex.reset()
	st.rampage = false
	st.jackpot = RC.JackpotBase
	st.id = 0
	st.holding = nil
	newLife(respawnWaypoint())
end

function Rex.setJackpot(v: number)
	st.jackpot = v
end

return Rex
