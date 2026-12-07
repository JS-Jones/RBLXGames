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

type Mode = "Wander" | "Lunge" | "Hold" | "Rampage" | "Dead"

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
	revealedAt = -math.huge, -- GDD 24.3 T1: no gulp for Rex.GulpArmDelay s after a reveal (Calm/Rising)
}

local function eligible(ps: PState): boolean
	return ps.attrs.Game1 ~= true and ps.run ~= nil and not ps.run.game1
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
	st.revealed = false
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
	if revealed then
		st.revealed = true
		st.lastNearAt = Clock.now()
	end
end

local function rumbleRange(): number
	return if Sys.Cycle then Sys.Cycle.rumbleRange() else RC.RumbleCalm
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

local function reveal(by: PState?)
	if st.revealed then
		return
	end
	st.revealed = true
	st.revealedAt = Clock.now()
	st.lastNearAt = Clock.now()
	Net.broadcastNotGame1("RexReveal", { x = st.x, y = st.y })
	-- Lunge at the nearest non-GIANT revealing ball (not in Rampage, which hunts on its own).
	if not st.rampage and by and by.size ~= "Giant" then
		st.mode = "Lunge"
		st.lungeTarget = by
		-- T1 step 5: Calm lunges are short (LungeTimeCalm); Rising keeps LungeTime.
		local calm = Sys.Cycle == nil or Sys.Cycle.phase() == "Calm"
		st.lungeUntil = Clock.now() + (if calm then RC.LungeTimeCalm else RC.LungeTime)
		Net.broadcastNotGame1("RexLunge", { x = st.x, y = st.y })
	end
end

local function gulp(ps: PState)
	local now = Clock.now()
	st.holding = ps
	st.mode = "Hold"
	st.spitAt = now + RC.GulpHold
	ps.heldUntil = now + RC.GulpHold + 0.5
	ps.heldAt = now
	Sys.TableRules.wipeLanes(ps)
	Net.broadcastNotGame1("Gulp", { victim = ps.id, x = st.x, y = st.y })
end

local function release(ps: PState, vx: number, vy: number, rescuer: PState?)
	local now = Clock.now()
	ps.heldUntil = 0
	ps.gulpImmuneUntil = now + RC.GulpImmunity
	Track.allowJump(ps, 1.5)
	table.clear(ps.track)
	if rescuer then
		Net.broadcastNotGame1("RexRescue", { rescuer = rescuer.id, rescued = ps.id, x = st.x, y = st.y, vx = vx, vy = vy })
	else
		Net.broadcastNotGame1("GulpSpit", { victim = ps.id, x = st.x, y = st.y, vx = vx, vy = vy })
	end
end

local function spit()
	local ps = st.holding
	st.holding = nil
	resumeWander()
	if not ps or ps.removed then
		return
	end
	local tx = if st.x < 0 then -RC.SpitTargetX else RC.SpitTargetX
	local dx, dy = tx - st.x, RC.SpitTargetY - st.y
	local d = math.max(1e-3, math.sqrt(dx * dx + dy * dy))
	release(ps, dx / d * RC.SpitSpeed, dy / d * RC.SpitSpeed, nil)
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
	Net.broadcastNotGame1("RexBonk", { player = ps.id, jackpot = amount, rampage = st.rampage })
	Net.broadcastNotGame1("ServerBanner", { kind = "RexBonk", playerName = ps.name, amount = amount })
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
		return false, "Game1"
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
			st.revealed = false
			resumeWander()
		end
	end
end

function Rex.onGameEnd(ps: PState)
	if st.holding == ps then
		st.holding = nil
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
	-- Jackpot growth: while at least one non-AFK, non-game-1 player has a ball in play.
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
			Net.broadcastNotGame1("RexRespawn", { x = st.x, y = st.y })
		end
		return
	end
	-- Holding a gulped ball: chew, then spit.
	if st.mode == "Hold" then
		local h = st.holding
		if not h or h.removed or not h.run then
			st.holding = nil
			resumeWander()
		elseif now >= st.spitAt then
			spit()
		end
	end
	-- The balls the Rex can interact with.
	local targets = {}
	for _, ps in Registry.all() do
		if eligible(ps) and st.holding ~= ps then
			local s = Track.inPlay(ps)
			if s then
				table.insert(targets, { ps = ps, s = s, d = math.sqrt((s.x - st.x) ^ 2 + (s.y - st.y) ^ 2) })
			end
		end
	end
	-- Reveal, bonk, gulp.
	for _, t in targets do
		local r = Track.radius(t.ps)
		if t.d - r <= Config.Ghost.RevealRange then
			st.lastNearAt = now
			if not st.revealed then
				reveal(t.ps)
			end
		end
		if t.ps.size == "Giant" then
			if t.d <= BONK_RANGE then
				bonk(t.ps)
				return
			end
		elseif
			(st.revealed or st.rampage)
			and st.holding == nil
			and now >= t.ps.gulpImmuneUntil
			and t.ps.nest == nil
			and (st.rampage or now >= st.revealedAt + (RC.GulpArmDelay or 0))
		then
			if t.d <= r + RC.BodyRadius then
				gulp(t.ps)
			end
		end
	end
	-- Movement.
	if st.mode == "Hold" then
		return
	elseif st.rampage then
		st.mode = "Rampage"
		st.revealed = true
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
		if s and now < st.lungeUntil then
			moveToward(s.x, s.y, RC.LungeSpeed, dt)
			clampArea()
		else
			st.mode = "Wander"
			st.lungeTarget = nil
			local wp = Geo.nearestWaypoint(st.x, st.y, minWaypointY())
			st.from, st.to = wp, wp
			st.pauseUntil = now + 0.5
		end
	else
		if st.revealed and now - st.lastNearAt >= RC.HideAfter then
			st.revealed = false
		end
		wander(dt, now)
	end
end

-- The Rex entry in one viewer's ghost frame (never for game-1 viewers).
function Rex.sampleFor(ps: PState): any
	if not st.alive or ps.attrs.Game1 == true then
		return nil
	end
	local flags = 0
	local flagged = st.revealed or st.rampage
	local warm = flagged
	local s = Track.latest(ps)
	if s then
		local d = math.sqrt((s.x - st.x) ^ 2 + (s.y - st.y) ^ 2) - Track.radius(ps)
		-- F12/D3: warm only within tint range of the viewer's ball (or revealed / Rampage).
		warm = warm or d <= Config.Ghost.TintRange + Config.Validation.PosSlack
		flagged = flagged or d <= rumbleRange() + Config.Ghost.RexFlagExtraRange
	end
	if warm then
		flags += F.Warm
	end
	if flagged then
		flags += F.Rex
		if st.revealed then
			flags += F.Revealed
		end
		if st.rampage then
			flags += F.RexVisible
		end
	end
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
