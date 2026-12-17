--!strict
--[[
	Game/Balls rev 4: the pour scheduler, weighted representatives, caps, sim jobs, the Balls stream, slams and leaving
	(owner: gameplay-engineer; contract §1.1, §1.4, §1.5, §4.3).

	Balls.step(dt)              releases balls from pouring players (owner patch 3: Formula.gapAfter, 0.2 s then
	                            compressed to <= 6 s for 75; M = Balls.repsFor (the dynamic cap); PerPlayer 80 live per
	                            player, PerServer 200 per server incl. Splitter children, round robin), runs queued sims within FrameBudgetMs (all of them in tests), lands
	                            balls, flushes the Balls batch every 0.1 s, slams finished drops
	Balls.simulate(params, owner?, up?, supersize?): BallMsg   pure (Sim.drop + Formula), for SimulateDrop
	Balls.toMsg(path, job, owner, dropId, ballId, up, supersize): BallMsg
	Balls.closeDrop(P)          no more balls join the player's open drop
	Balls.hasPending(P): boolean   queued sim jobs of that player
	Balls.onLeave(P)            credits the landed balls of open drops, removes the rest
	Balls.sendLive(P)           every live BallMsg to one player (joiners)
	Balls.liveCount(): number   Balls.reset()   Balls.seed(s)   Balls.stats: { sent, bytes, packets, simMs, sims, dashes,
	                            dashFails, held }
	Balls.dashLog               the last 64 committed dashes (tests)
	Balls.rescoreLive(): number Ring Slow: re-tests RingPass on live balls crossing after SlowFrom, re-sends the changed
	                            ones by ballId (the jackpot ball keeps its result); returns how many changed
	Balls.rollWins(d, S)        the drop's ONE roll: u < Formula.jackpotP(S, pMult) and the drop hasn't won yet; rev 9:
	                            S = d.S, the running sum of Formula.ringCount over the drop's delivered balls
	Jackpot (step 4, contract §1.5): each drop draws u at open (tutorial trip 2: u = 0); a won roll adds a held jackpot
	(P.pendingJackpot, not saved, <= PendingMax). A gold ball with a held jackpot (one per drop) plans a cup dash
	(Motion.planDash, wall time, T0 >= now + SearchLead + DashDelay, arriving DashLead before the rim) and searches
	<= Jackpot.MaxSearch re-sims with the cup (unsteered first, then SteerGains in the bottom SteerRows) for a catch
	with rings >= n. Success commits the dash; a busy cup, a late plan or a failed search keeps the jackpot held.
	Tutorial (step 5, contract §8): the trip's first ball on trip 1 is searched (<= Tutorial.MaxSearch) to thread Golden
	into a x6 bin; on trip 2 to thread Golden near the cup, with the roll forced. Searches run over frames within
	FrameBudgetMs (all at once in tests).
	A drop opens at its first ball with weights = Formula.weights(Carry, Balls.repsFor): M = min(N, 75) balls, fewer
	when the live / sim / bandwidth budgets are tight (never below Pour.RepsMin 16); each Carry -= w.
	Slam: when the drop is closed, nothing is queued and every ball has landed (or Slam.Grace s after 90% have):
	credit floor(sum of pay) + a FirstVisit line (first drop from that floor, lifetime), Best, stats, then
	GameEvent Slam { dropId, total, balls (N), reps (M), hits, rings, gold, jackpot, newBest, mega, balance, lines, at }
	and Trips.onSlam (teleport home).
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ctx = require(script.Parent.Ctx)
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Layout = require(Shared.Layout)
local Formula = require(Shared.Formula)
local Sim = require(Shared.Sim)
local Wire = require(Shared.Wire)
local Motion = require(Shared.Motion)

local Balls = {}

Balls.jackpotOn = true
-- load test (tests only): release -> send latency per ball on the fake clock, with the sim budget enforced
Balls.recordLag = false
Balls.budgeted = false
Balls.lag = {} :: { number }
Balls.lagAt = {} :: { [any]: number }

type Live = { msg: any, drop: any, p: any, endAt: number, child: boolean? }

local queue: { any } = {}
local live: { Live } = {}
local batch: { any } = {}
local batchAcc = 0
local liveAttrAcc = 0
local rr = 0
local nextBallId = 0
local nextDropId = 0
local rng = Random.new()
local searches: { any } = {}

local function newStats()
	return { sent = 0, bytes = 0, packets = 0, simMs = 0, sims = 0, dashes = 0, dashFails = 0, held = 0, rolls = 0 }
end
Balls.stats = newStats()
Balls.dashLog = {} :: { any } -- committed dashes (tests): { at, plan, t0, rimT, landT, rings, n, floor, user }

local DEFAULT_UP = { ballValue = 1, pegBonus = 1, binPower = 1, ringReach = 1 }

-- owner patch 3, the dynamic cap: measured costs (EMAs) and the reps a new drop gets
Balls.load = { msPerBall = 2.5, bytesPerBall = 900, lastM = 0, hist = {} :: { string }, byFloor = {} :: { [number]: number } }

local function pourers(except: any?): number
	local n = 0
	for _, q in Ctx.order do
		if q ~= except and (q.drop ~= nil or (q.pouring and q.deck > 0 and q.carry > 0)) then
			n += 1
		end
	end
	return n
end

-- the largest M in RepsMin..min(N, Reps) whose ball rate fits every budget, shared with the drops pouring now
function Balls.repsFor(p: any, N: number): number
	local P = Config.Pour
	local top = math.min(N, P.Reps)
	if top <= P.RepsMin then
		return top
	end
	local k = pourers(p) + 1
	local L = Balls.load
	-- bytes per ball measured on THIS floor (EMA per floor; until measured: 300 + 70 x floor, ~1 KB on floor 10)
	local bpb = L.byFloor[p.deck] or (300 + 70 * math.max(1, p.deck))
	local bw = P.BytesPerClient / math.max(100, bpb) / k -- balls/s for this drop (every client gets all)
	local sim = P.SimMsPerFrame * 60 / math.max(0.05, L.msPerBall) / k
	local rate = math.min(bw, sim)
	local room = (P.PerServer - Balls.liveCount()) / k
	for M = top, P.RepsMin + 1, -1 do
		local T = Formula.releaseT(M, M) + P.Gap
		if M <= room and M / T <= rate then
			return M
		end
	end
	return math.min(top, P.RepsMin)
end

-- rev 8: the equipped skin / trail as a Wire index (Config.Cosmetics; 0 = default / none), so everyone sees them
function Balls.cosmetic(h: any, kind: string): number
	local Shop = Ctx.Kit.Shop
	if not (Shop and Shop.enabled()) then
		return 0
	end
	local id = Shop.equipped(h, kind)
	local list = if kind == "skin" then Config.Cosmetics.Skins
		elseif kind == "shape" then Config.Cosmetics.Shapes or {}
		else Config.Cosmetics.Trails
	return if id then table.find(list, id) or 0 else 0
end

local function upgradesOf(h: any): { [string]: number }
	local d = Ctx.data(h)
	return if d then d.upgrades else DEFAULT_UP
end

function Balls.toMsg(path: any, job: any, owner: number, dropId: number, ballId: number, up: { [string]: number }, supersize: number): any
	local c: Formula.PayCtx = {
		ballValue = up.ballValue,
		pegValue = up.pegBonus,
		hits = path.hits,
		bin = path.bin,
		binPower = up.binPower,
		floor = job.floor,
		rings = path.rings,
		weight = job.weight or 1,
		split = job.split == true,
		supersize = supersize,
		fever = job.fever or 1,
		friendPct = job.friendPct or 0,
		boost = job.boost or 1,
		pts = path.pts,
		home = path.home,
		comet = path.comet,
	}
	local pay = if path.jackpot then Formula.jackpotPay(c) else Formula.ballPay(c)
	return {
		t0 = job.t0,
		ballId = ballId,
		owner = owner,
		dropId = dropId,
		floor = job.floor,
		gold = path.gold,
		jackpot = path.jackpot,
		nearMiss = path.nearMiss,
		split = job.split == true,
		child = path.child == true,
		comet = path.comet == true,
		home = path.home == true,
		skin = job.skin or 0,
		trail = job.trail or 0,
		shape = job.shape or 0,
		bin = path.bin,
		landT = path.landT,
		pay = pay,
		pegPts = Formula.pegPts(c),
		rings = path.rings,
		ringMask = path.ringMask,
		weight = job.weight or 1,
		events = path.events,
		-- server-only extras (not on the wire)
		hits = path.hits,
		ctx = c,
		landX = path.landX,
		rimT = path.rimT,
		reach = job.reach,
		nudges = path.nudges,
		settled = path.settled,
		out = path.out,
	}
end

function Balls.simulate(params: any, owner: number?, up: { [string]: number }?, supersize: number?): any
	local u = up or params.upgrades or DEFAULT_UP
	local path = Sim.drop(Layout, Config, {
		floor = params.floor or 1,
		x = params.x or 0,
		t0 = params.t0 or 0,
		seed = params.seed or 1,
		reach = params.reach or Formula.ringReach(u.ringReach or 1),
		machine = params.machine or Ctx.sys.Machine.attrs,
		jackpot = params.jackpot,
		steer = params.steer,
	})
	nextBallId += 1
	return Balls.toMsg(path, params, owner or 0, 0, nextBallId, u, supersize or 0)
end

local function send(msgs: { any }, to: any?)
	if #msgs == 0 then
		return
	end
	local buf = Wire.encode(msgs)
	local n = buffer.len(buf)
	local L = Balls.load
	L.bytesPerBall = L.bytesPerBall * 0.9 + (n / #msgs) * 0.1
	for _, m in msgs do
		local f = m.floor or 1
		local b = Wire.Header + Wire.Event * #m.events
		L.byFloor[f] = if L.byFloor[f] then L.byFloor[f] * 0.95 + b * 0.05 else b
	end
	local K = Ctx.Kit
	if to then
		K.Net.fire(to, "Balls", buf)
		Balls.stats.bytes += n
	else
		K.Net.fireAll("Balls", buf)
		Balls.stats.bytes += n * #K.Handles.all()
	end
	Balls.stats.packets += 1
	Balls.stats.sent += #msgs
end

function Balls.sendLive(p: any)
	local now = Ctx.now()
	local list = {}
	for _, l in live do
		if l.endAt > now then
			table.insert(list, l.msg)
			if #list >= Config.Net.JoinChunk then
				send(list, p.h)
				list = {}
			end
		end
	end
	send(list, p.h)
end

function Balls.liveCount(): number
	return #live + #queue + #searches
end

function Balls.hasPending(p: any): boolean
	for _, j in queue do
		if j.p == p then
			return true
		end
	end
	for _, sr in searches do
		if sr.job.p == p then
			return true
		end
	end
	return false
end

local function newDrop(p: any): any
	nextDropId += 1
	local now = Ctx.now()
	local gd = Ctx.data(p.h)
	local tut = if gd and p.tutTrip and (gd.tutorial or 0) < Config.Tutorial.Done then gd.tutorial or 0 else nil
	p.tutTrip = false
	local pMult = 1
	if Motion.golden(Ctx.sys.Machine.attrs, now) then
		pMult *= Config.Jackpot.Golden
	end
	if (p.lucky or 0) > 0 then
		p.lucky -= 1
		pMult *= Config.Jackpot.Lucky
		if p.lucky <= 0 then
			Ctx.sys.Players.setAttr(p, "Lucky", false)
		end
	end
	local split = p.split == true
	p.split = false
	local u = rng:NextNumber()
	if tut == 1 then
		-- tutorial trip 2: the roll is forced (unless a jackpot is already held: that one gets delivered)
		u = if (p.pendingJackpot or 0) > 0 then 1 else 0
	end
	Balls.stats.rolls += 1
	-- owner 2026-12-17: the free taste-of-the-top drop never rolls a jackpot and is not a tutorial trip
	local taste = p.tasteFloor ~= nil and p.tasteFloor == p.deck
	if taste then
		u = 1
		tut = nil
	end
	local d = {
		taste = taste,
		u = u,
		pMult = pMult,
		split = split,
		won = false,
		dashing = false,
		tutorial = tut,
		id = nextDropId,
		p = p,
		h = p.h,
		floor = p.deck,
		N = p.carry,
		weights = Formula.weights(p.carry, Balls.repsFor(p, p.carry)),
		msgs = {},
		released = 0,
		pending = 0,
		landed = 0,
		hits = 0,
		rings = 0,
		S = 0,
		gold = false,
		jackpot = false,
		nearMiss = false,
		closed = false,
		t90 = nil,
		slammed = false,
	}
	table.insert(p.drops, d)
	Balls.load.lastM = #d.weights
	table.insert(Balls.load.hist, ("%d/k%d"):format(#d.weights, pourers(p) + 1))
	if #Balls.load.hist > 32 then
		table.remove(Balls.load.hist, 1)
	end
	return d
end

function Balls.closeDrop(p: any)
	local d = p.drop
	if d then
		d.closed = true
		p.drop = nil
	end
end

local function release(p: any, now: number)
	local d = p.drop
	if not d then
		d = newDrop(p)
		p.drop = d
	end
	local i = d.released + 1
	local w = d.weights[i] or p.carry
	w = math.min(w, p.carry)
	Ctx.sys.Trips.setCarry(p, p.carry - w)
	p.pourAcc -= 1
	p.lastRelease = now
	local gd = Ctx.data(p.h)
	local job = {
		p = p,
		drop = d,
		floor = d.floor,
		x = Ctx.sys.Trips.railX(p, now),
		t0 = now,
		seed = rng:NextInteger(1, 1073741823),
		weight = w,
		reach = Formula.ringReach(upgradesOf(p.h).ringReach or 1),
		supersize = if gd then gd.supersize or 0 else 0,
		first = p.sendNow,
		tutorial = if d.tutorial ~= nil and i == 1 then d.tutorial else nil,
		split = d.split,
		fever = Ctx.sys.Events.fever(now),
		friendPct = if Ctx.Kit.Social.enabled() then Ctx.Kit.Social.bonusPercent(p.h) else 0,
		boost = Ctx.sys.Robux.boost(p),
		skin = Balls.cosmetic(p.h, "skin"),
		trail = Balls.cosmetic(p.h, "trail"),
		shape = Balls.cosmetic(p.h, "shape"),
	}
	p.sendNow = false
	d.released += 1
	d.pending += 1
	p.live += 1
	table.insert(queue, job)
	if p.carry <= 0 or d.released >= #d.weights then
		Balls.closeDrop(p)
	end
end

local function pourStep(dt: number, now: number)
	local P = Config.Pour
	local wanting = {}
	for _, p in Ctx.order do
		if p.ready and p.pouring and p.carry > 0 and p.deck > 0 then
			-- owner patch 3: the drop's schedule (0.2 s for the first 16, then compressed to <= 6 s); never a burst
			local d = p.drop
			local gap = if d then Formula.gapAfter(#d.weights, d.released) else P.Gap
			p.pourAcc = math.min(p.pourAcc + dt / gap, math.max(1, dt / gap)) -- a step longer than the gap may release 2+
			if p.pourAcc >= 1 then
				table.insert(wanting, p)
			end
		elseif p.busy then
			Ctx.sys.Trips.setBusy(p, false)
			p.blockedSince = nil
		end
	end
	local n = #wanting
	if n == 0 then
		return
	end
	rr = (rr % n) + 1
	local served: { [any]: boolean } = {}
	local any = true
	while any do
		any = false
		for k = 0, n - 1 do
			local p = wanting[((rr - 1 + k) % n) + 1]
			if p.pourAcc >= 1 and p.carry > 0 and p.live < P.PerPlayer and Balls.liveCount() < P.PerServer then
				release(p, now)
				served[p] = true
				any = true
			end
		end
	end
	for _, p in wanting do
		if served[p] then
			p.blockedSince = nil
			Ctx.sys.Trips.setBusy(p, false)
		elseif p.carry > 0 then
			p.blockedSince = p.blockedSince or now
			if now - p.blockedSince >= P.BusyAfter then
				Ctx.sys.Trips.setBusy(p, true)
			end
		end
	end
end

local function finishJob(job: any, path: any)
	local p = job.p
	local d = job.drop
	-- rev 8 Splitter (Config.Split): the child is simulated now, from the parent's state at the split, on its own
	-- allowance (Split.ChildCap live per player) and within the server cap; at a cap the parent's weight doubles instead
	local split = path.split
	local childPath: any = nil
	if split and Config.Split.Enabled and not path.child and not path.jackpot then
		if (p.childLive or 0) < Config.Split.ChildCap and Balls.liveCount() + 1 < Config.Pour.PerServer then -- + 1: the parent (off the queue, not yet live)
			childPath = Sim.drop(Layout, Config, {
				floor = job.floor, x = split.x, t0 = job.t0, seed = (job.seed * 31 + 7) % 1073741823 + 1, reach = job.reach,
				machine = Ctx.sys.Machine.attrs, from = split,
			})
			Balls.stats.children = (Balls.stats.children or 0) + 1
		else
			job = table.clone(job)
			job.weight = (job.weight or 1) * 2
			Balls.stats.splitDoubles = (Balls.stats.splitDoubles or 0) + 1
		end
	end
	nextBallId += 1
	local msg = Balls.toMsg(path, job, p.h.id, d.id, nextBallId, upgradesOf(p.h), job.supersize)
	d.pending -= 1
	table.insert(d.msgs, msg)
	d.jackpot = d.jackpot or msg.jackpot
	table.insert(live, { msg = msg, drop = d, p = p, endAt = msg.t0 + msg.landT })
	local out = { msg }
	if childPath then
		nextBallId += 1
		local cmsg = Balls.toMsg(childPath, job, p.h.id, d.id, nextBallId, upgradesOf(p.h), job.supersize)
		d.kids = (d.kids or 0) + 1 -- children never count toward the drop's reps (released), only toward landing
		table.insert(d.msgs, cmsg)
		p.childLive = (p.childLive or 0) + 1
		table.insert(live, { msg = cmsg, drop = d, p = p, endAt = cmsg.t0 + cmsg.landT, child = true })
		table.insert(out, cmsg)
	end
	if job.first or msg.jackpot then
		send(out)
		if Balls.recordLag then
			for _ in out do
				table.insert(Balls.lag, Ctx.now() - job.t0)
			end
		end
	else
		for _, m in out do
			table.insert(batch, m)
			if Balls.recordLag then
				Balls.lagAt[m] = job.t0
			end
		end
	end
end

local function failJob(job: any, err: string)
	local p = job.p
	local d = job.drop
	d.pending -= 1
	d.released -= 1
	p.live = math.max(0, p.live - 1)
	Ctx.err("sim job: " .. err)
	-- the weight that wasn't paid returns to the stack (if the player is still on the rail)
	if p.ready and p.deck > 0 and Ctx.players[p.h] == p then
		-- carry stays exact; a later release takes min(weight, carry), and a closed drop leaves the rest for a new one
		Ctx.sys.Trips.setCarry(p, p.carry + job.weight)
		if p.drop == nil and not d.slammed and d.released < #d.weights then
			d.closed = false
			p.drop = d
		end
		p.intent = false
	end
end

local function params(job: any, machine: any, steer: any?, jackpot: boolean?, seed: number?): any
	return {
		floor = job.floor,
		x = job.x,
		t0 = job.t0,
		seed = seed or job.seed,
		reach = job.reach,
		machine = machine,
		jackpot = jackpot == true,
		steer = steer,
	}
end

-- A search: sims `variants` in order (over frames) until `accept`; then done(found?, best?)
local function addSearch(job: any, variants: { any }, accept: (any) -> boolean, score: (any) -> number, done: (any?, any?) -> ())
	table.insert(searches, { job = job, variants = variants, i = 0, accept = accept, score = score, done = done, best = nil, bestScore = -math.huge })
end

function Balls.rollWins(d: any, S: number): boolean
	return not d.won and S > 0 and d.u < Formula.jackpotP(S, d.pMult)
end

local function deliver(job: any, path: any)
	local p = job.p
	local d = job.drop
	-- rev 9 (QA-26): the roll is against the running SUM of rings over the drop's delivered balls (home = HomeRing.Count)
	d.S = (d.S or 0) + Formula.ringCount(path.rings, path.home)
	if path.rings > 0 and Balls.rollWins(d, d.S) then
		d.won = true
		p.pendingJackpot = math.min(Config.Jackpot.PendingMax, (p.pendingJackpot or 0) + 1)
		Balls.stats.held += 1
	end
	if path.rings <= 0 or (p.pendingJackpot or 0) <= 0 or d.jackpot or d.dashing or d.taste then
		finishJob(job, path)
		return
	end
	local M = Ctx.sys.Machine
	local J = Config.Jackpot
	local now = Ctx.now()
	if not M.cupFree(now) then
		finishJob(job, path) -- busy cup: the jackpot stays held for the next gold ball
		return
	end
	local plan = Motion.planDash(M.attrs, now + J.SearchLead, path.landX, job.t0 + path.rimT, job.t0 + path.landT)
	if not plan then
		Balls.stats.dashFails += 1
		finishJob(job, path) -- the cup can't get there DashLead before the rim: held
		return
	end
	local dashPlan = plan :: { [string]: number }
	M.reserve(true)
	d.dashing = true
	local m = table.clone(M.attrs)
	for k, v in dashPlan do
		m[k] = v
	end
	local n = path.rings
	local base = job.steer
	local below = Layout.RowY[J.SteerRows] + 4
	local variants = { params(job, m, base, true) }
	for _, g in J.SteerGains do
		if #variants >= J.MaxSearch then
			break
		end
		local st = { ring = if base then base.ring else nil, targetCup = true, below = if base and base.ring then nil else below, accel = g }
		table.insert(variants, params(job, m, st, true))
	end
	addSearch(job, variants, function(r: any): boolean
		return r.jackpot and r.rings >= n
	end, function(r: any): number
		return if r.jackpot then r.rings else -1
	end, function(found: any?)
		M.reserve(false)
		d.dashing = false
		local t = Ctx.now()
		if found and t <= dashPlan.CupDashT0 - Config.Cup.DashDelay + 1e-6 and Ctx.players[p.h] == p then
			local hold = job.t0 + found.landT + Config.Cup.DashHold
			dashPlan.CupDashHold = hold
			dashPlan.CupDashBack = hold + Config.Cup.DashBack
			M.commitDash(dashPlan)
			table.insert(Balls.dashLog, { at = t, plan = table.clone(dashPlan), t0 = job.t0, rimT = found.rimT,
				landT = found.landT, rings = found.rings, n = n, floor = job.floor, user = p.h.id })
			if #Balls.dashLog > 64 then
				table.remove(Balls.dashLog, 1)
			end
			p.pendingJackpot = math.max(0, (p.pendingJackpot or 0) - 1)
			Balls.stats.dashes += 1
			finishJob(job, found)
		else
			Balls.stats.dashFails += 1
			finishJob(job, path)
		end
	end)
end

local function runJob(job: any)
	local machine = Ctx.sys.Machine.attrs
	local p = job.p
	if job.tutorial == 1 and p.preDash then
		-- the cup is already on its way to this lane (Tutorial pre-dash): search a Golden thread into it
		local pre = p.preDash
		p.preDash = nil
		local M = Ctx.sys.Machine
		local d = job.drop
		local variants = {}
		local T = Config.Tutorial
		for i = 1, T.MaxSearch do
			local g = T.Gains[((i - 1) % #T.Gains) + 1]
			table.insert(variants, params(job, machine, { ring = 1, targetCup = true, accel = g }, true, job.seed + (i - 1) // #T.Gains))
		end
		d.dashing = true
		addSearch(job, variants, function(r: any): boolean
			return r.jackpot and r.rings >= 1
		end, function(_r: any): number
			return 0
		end, function(found: any?)
			d.dashing = false
			local a = M.attrs
			if found then
				local hold = job.t0 + found.landT + Config.Cup.DashHold
				local plan = { CupDashT0 = a.CupDashT0, CupDashT1 = a.CupDashT1, CupDashX = a.CupDashX, CupDashHold = hold,
					CupDashBack = hold + Config.Cup.DashBack }
				M.commitDash(plan)
				d.won = true
				if (p.pendingJackpot or 0) > 0 then
					p.pendingJackpot -= 1
				end
				Balls.stats.dashes += 1
				table.insert(Balls.dashLog, { at = Ctx.now(), plan = plan, t0 = job.t0, rimT = found.rimT, landT = found.landT,
					rings = found.rings, n = 1, floor = job.floor, user = p.h.id, pre = pre })
				finishJob(job, found)
				return
			end
			-- no catch: the cup glides back; the ball falls normally (the forced roll holds the jackpot)
			local now = Ctx.now()
			M.commitDash({ CupDashT0 = a.CupDashT0, CupDashT1 = a.CupDashT1, CupDashX = a.CupDashX,
				CupDashHold = math.max(now, a.CupDashT1 or now), CupDashBack = math.max(now, a.CupDashT1 or now) + Config.Cup.DashBack })
			Balls.stats.dashFails += 1
			local ok, res = pcall(Sim.drop, Layout, Config, params(job, machine, { ring = 1, accel = 36 }, false))
			if ok then
				deliver(job, res)
			else
				failJob(job, tostring(res))
			end
		end)
		return
	end
	if job.tutorial == 0 or job.tutorial == 1 then
		-- the tutorial ball: thread Golden (trip 1: into a x6 bin; trip 2: land near the cup)
		local T = Config.Tutorial
		local variants = {}
		local i = 0
		while #variants < T.MaxSearch do
			i += 1
			local g = T.Gains[((i - 1) % #T.Gains) + 1]
			local round = (i - 1) // #T.Gains
			local st: any
			if job.tutorial == 0 then
				local bin = T.Trip1Bins[(round % #T.Trip1Bins) + 1]
				st = { ring = 1, targetX = Layout.Bins[bin].x, accel = g }
			else
				st = { ring = 1, targetCup = true, accel = g }
			end
			table.insert(variants, params(job, machine, st, false, job.seed + (round // 2)))
		end
		local want = if job.tutorial == 0 then T.Trip1Bins else nil
		-- trip 2: the cup must be able to dash under it (Motion.planDash), so the catch can't miss on time
		local function dashable(r: any): boolean
			return Motion.planDash(machine, Ctx.now() + Config.Jackpot.SearchLead, r.landX, job.t0 + r.rimT, job.t0 + r.landT) ~= nil
		end
		addSearch(job, variants, function(r: any): boolean
			if r.rings < 1 then
				return false
			end
			if want then
				return table.find(want, r.bin) ~= nil
			end
			return dashable(r)
		end, function(r: any): number
			if want then
				return r.rings * 10 + Config.Bins.Mult[r.bin]
			end
			return (if r.rings >= 1 then 100 else 0) - math.abs(r.landX - Motion.cupBase(machine, job.t0 + r.landT))
		end, function(found: any?, best: any?)
			local path = found or best
			if path then
				job.steer = path.steer
				job.seed = path.seed
			end
			if path then
				deliver(job, path)
			else
				failJob(job, "tutorial search")
			end
		end)
		return
	end
	local ok, res = pcall(Sim.drop, Layout, Config, params(job, machine, nil, false))
	if not ok then
		failJob(job, tostring(res))
		return
	end
	local ok2, err = pcall(deliver, job, res)
	if not ok2 then
		failJob(job, tostring(err))
	end
end

-- one sim of the oldest search; true when that search finished
local function searchOne(): boolean
	local sr = searches[1]
	sr.i += 1
	local v = sr.variants[sr.i]
	local found = nil
	if v then
		local t = os.clock()
		local ok, res = pcall(Sim.drop, Layout, Config, v)
		Balls.stats.simMs += (os.clock() - t) * 1000
		Balls.stats.sims += 1
		if ok then
			res.steer = v.steer
			res.seed = v.seed
			if sr.accept(res) then
				found = res
			else
				local sc = sr.score(res)
				if sc > sr.bestScore then
					sr.best, sr.bestScore = res, sc
				end
			end
		end
	end
	if found or sr.i >= #sr.variants then
		table.remove(searches, 1)
		local ok, err = pcall(sr.done, found, sr.best)
		if not ok then
			Ctx.sys.Machine.reserve(false)
			sr.job.drop.dashing = false
			failJob(sr.job, "search: " .. tostring(err))
		end
		return true
	end
	return false
end

local function simStep()
	-- rev 8 (advisor #6): a bigger budget while the queue is long, so dense-floor sims keep up with the pour
	local budget = (if #queue > Config.Sim.BusyQueue then Config.Sim.BusyBudgetMs else Config.Sim.FrameBudgetMs) / 1000
	local start = os.clock()
	local runs = 0
	-- searches first (a dash deadline is waiting on them); at least one sim per frame
	while #searches > 0 do
		if (not Ctx.manual or Balls.budgeted) and runs > 0 and os.clock() - start >= budget then
			break
		end
		searchOne()
		runs += 1
	end
	while #queue > 0 do
		if (not Ctx.manual or Balls.budgeted) and os.clock() - start >= budget then
			break
		end
		if (not Ctx.manual or Balls.budgeted) and runs >= Config.Sim.MaxJobsPerStep then
			break
		end
		local job = table.remove(queue, 1)
		local t = os.clock()
		runJob(job)
		local ms = (os.clock() - t) * 1000
		Balls.load.msPerBall = Balls.load.msPerBall * 0.95 + ms * 0.05
		Balls.stats.simMs += ms
		Balls.stats.sims += 1
		runs += 1
	end
	-- tests: every queue is drained by one step (the searches a job just opened included)
	while Ctx.manual and not Balls.budgeted and #searches > 0 do
		searchOne()
	end
end

local function slam(d: any, now: number)
	d.slammed = true
	local p = d.p
	local h = d.h
	local i = table.find(p.drops, d)
	if i then
		table.remove(p.drops, i)
	end
	if #d.msgs == 0 or Ctx.players[h] ~= p then
		return
	end
	local total = 0
	d.hits, d.rings, d.gold, d.nearMiss = 0, 0, false, false
	for _, m in d.msgs do
		total += m.pay
		d.hits += m.hits
		d.rings += m.rings
		d.gold = d.gold or m.gold
		d.nearMiss = d.nearMiss or m.nearMiss
	end
	total = math.floor(total)
	if d.taste then
		total = math.min(total, Config.Tutorial.TasteCap) -- the free top-floor drop pays at most TasteCap
	end
	local lines = { { key = "Drop", amount = total } }
	local gd = Ctx.data(h)
	local credit = total
	local tutBefore = if gd then tonumber(gd.tutorial) or 0 else 0
	if gd and d.tutorial == 0 then
		-- tutorial trip 1: the steered Golden thread pays at least Trip1Pay
		local T = Config.Tutorial
		if total < T.Trip1Pay then
			table.insert(lines, { key = "Tutorial", amount = T.Trip1Pay - total })
			credit += T.Trip1Pay - total
		end
		gd.tutorial = 1
		Ctx.event(h, "Tutorial", { step = 1 })
	elseif gd and d.tutorial == 1 then
		-- tutorial trip 2: done once its jackpot landed; a busy cup repeats the trip-2 flow (<= Trip2Tries trips)
		p.trip2Tries = (p.trip2Tries or 0) + 1
		if not d.jackpot and (p.pendingJackpot or 0) <= 0 then
			p.pendingJackpot = 1
		end
		if d.jackpot or p.trip2Tries >= Config.Tutorial.Trip2Tries then
			gd.tutorial = Config.Tutorial.Done
			Ctx.event(h, "Tutorial", { step = Config.Tutorial.Done })
		end
	end
	if gd and d.taste then
		-- the free taste of the top: no first-visit bonus (that floor stays unvisited until it is bought)
		gd.topTaste = true
		p.tasteFloor = nil
		Ctx.event(h, "TasteDone", { floor = d.floor, total = total })
	elseif gd then
		local bit = bit32.lshift(1, d.floor - 1)
		if not bit32.btest(gd.visited, bit) then
			gd.visited = bit32.bor(gd.visited, bit)
			local reward = math.floor(Formula.floorReward(d.floor) * Ctx.sys.Robux.boost(p))
			if reward > 0 then
				credit += reward
				table.insert(lines, { key = "FirstVisit", amount = reward })
			end
		end
	end
	local K = Ctx.Kit
	local balance = K.Currency.balance(h)
	if credit > 0 then
		balance = Ctx.credit(h, credit, "drop")
	end
	local mega = false
	if gd then
		gd.stats.drops += 1
		Ctx.sys.Guide.onDrop(p, tutBefore)
		gd.stats.balls += d.N
		gd.stats.rings += d.rings
		if d.jackpot then
			gd.stats.jackpots += 1
		end
		local last = gd.last10
		if #last >= Config.Slam.MegaMin then
			local sum = 0
			for _, v in last do
				sum += v
			end
			mega = total > 0 and total >= Config.Slam.MegaMult * (sum / #last)
		end
		if not d.taste then -- the free taste drop never sets the average that scales quest / milestone rewards
			table.insert(last, total)
			while #last > Config.Slam.Last do
				table.remove(last, 1)
			end
		end
	end
	-- the free taste-of-the-top drop doesn't count for Best Drop, quests or goals (only its capped payout)
	local newBest = if d.taste then false else Ctx.sys.Stats.onDrop(p, total)
	Ctx.sys.Events.onSlam(#d.msgs, d.N, d.rings)
	if not d.taste then
		Ctx.sys.Goals.onSlam(p, d)
	end
	Ctx.event(h, "Slam", {
		dropId = d.id,
		total = credit,
		balls = d.N,
		reps = #d.msgs,
		hits = d.hits,
		rings = d.rings,
		gold = d.gold,
		jackpot = d.jackpot,
		newBest = newBest,
		mega = mega,
		balance = balance,
		lines = lines,
		at = now,
	})
	Ctx.dirty(p)
	Ctx.sys.Trips.onSlam(p)
end

local function landStep(now: number)
	local i = 1
	while i <= #live do
		local l = live[i]
		if l.endAt <= now then
			table.remove(live, i)
			local d = l.drop
			d.landed += 1
			if l.child then
				l.p.childLive = math.max(0, (l.p.childLive or 0) - 1)
			else
				l.p.live = math.max(0, l.p.live - 1)
			end
			if l.msg.jackpot and Ctx.players[l.p.h] == l.p then
				Ctx.fxAll("Jackpot", { userId = l.p.h.id, name = l.p.h.name, amount = l.msg.pay, floor = d.floor })
				Ctx.sys.Events.onJackpot()
			end
		else
			i += 1
		end
	end
	for _, p in Ctx.order do
		local k = 1
		while k <= #p.drops do
			local d = p.drops[k]
			if d.closed and d.pending == 0 and d.released > 0 then
				local total = d.released + (d.kids or 0)
				if d.t90 == nil and d.landed >= Config.Slam.Frac * total then
					d.t90 = now
				end
				if d.landed >= total or (d.t90 and now - d.t90 >= Config.Slam.Grace) then
					slam(d, now)
					continue
				end
			elseif d.closed and d.released == 0 then
				table.remove(p.drops, k)
				continue
			end
			k += 1
		end
	end
end

function Balls.onLeave(p: any)
	local now = Ctx.now()
	-- queued jobs and in-flight balls are dropped; balls that already landed are credited
	local i = 1
	while i <= #queue do
		if queue[i].p == p then
			table.remove(queue, i)
		else
			i += 1
		end
	end
	local s = 1
	while s <= #searches do
		local sr = searches[s]
		if sr.job.p == p then
			if sr.job.drop.dashing then
				sr.job.drop.dashing = false
				Ctx.sys.Machine.reserve(false)
			end
			table.remove(searches, s)
		else
			s += 1
		end
	end
	local j = 1
	while j <= #live do
		if live[j].p == p then
			table.remove(live, j)
		else
			j += 1
		end
	end
	local credit = 0
	for _, d in p.drops do
		if not d.slammed then
			d.slammed = true
			for _, m in d.msgs do
				if m.t0 + m.landT <= now then
					credit += m.pay
				end
			end
		end
	end
	credit = math.floor(credit)
	table.clear(p.drops)
	p.drop = nil
	p.live = 0
	p.childLive = 0
	if credit > 0 then
		Ctx.credit(p.h, credit, "drop")
		Ctx.sys.Stats.onDrop(p, credit)
	end
end

function Balls.step(dt: number)
	local now = Ctx.now()
	pourStep(dt, now)
	simStep()
	landStep(now)
	batchAcc += dt
	if batchAcc >= Config.Net.BatchEvery then
		batchAcc = 0
		if #batch > 0 then
			local list = batch
			batch = {}
			send(list)
			if Balls.recordLag then
				for _, m in list do
					local t0 = Balls.lagAt[m]
					if t0 then
						table.insert(Balls.lag, now - t0)
						Balls.lagAt[m] = nil
					end
				end
			end
		end
	end
	liveAttrAcc += dt
	if liveAttrAcc >= Config.Fx.LiveBallsEvery then
		liveAttrAcc = 0
		workspace:SetAttribute("LiveBalls", #live)
	end
end

-- Ring Slow (contract §1.2): live balls whose ring crossings fall after SlowFrom are re-tested against the warped
-- rings; their pay is recomputed in place (the slam sums msg.pay) and the changed ones are re-sent by ballId.
function Balls.rescoreLive(fromT: number?): number
	local now = Ctx.now()
	local m = Ctx.sys.Machine.attrs
	local from = fromT or m.SlowFrom
	if type(from) ~= "number" then
		return 0
	end
	local changed = {}
	for _, l in live do
		local msg = l.msg
		if l.endAt <= now or msg.jackpot then
			continue
		end
		local after = false
		for _, e in msg.events do
			if e.kind == Sim.Kinds.RingPass and msg.t0 + e.t >= from then
				after = true
				break
			end
		end
		if not after then
			continue
		end
		local r = Sim.rescore(msg, msg.t0, m, msg.reach)
		if r.ringMask ~= msg.ringMask then
			msg.events = r.events
			msg.rings = r.rings
			msg.ringMask = r.ringMask
			msg.gold = r.gold
			msg.ctx.rings = r.rings
			msg.ctx.home = r.home
			msg.home = r.home == true
			msg.pay = Formula.ballPay(msg.ctx)
			msg.nearMiss = msg.gold and math.abs(msg.landX - Motion.cupX(m, msg.t0 + msg.landT)) <= Config.Cup.NearMiss
			table.insert(changed, msg)
		end
	end
	if #changed > 0 then
		for i = 1, #changed, Config.Net.JoinChunk do
			send(table.move(changed, i, math.min(#changed, i + Config.Net.JoinChunk - 1), 1, {}))
		end
	end
	return #changed
end

function Balls.reset()
	Balls.recordLag = false
	Balls.budgeted = false
	table.clear(Balls.lag)
	table.clear(Balls.lagAt)
	table.clear(searches)
	table.clear(queue)
	table.clear(live)
	table.clear(batch)
	batchAcc = 0
	liveAttrAcc = 0
	rr = 0
	Balls.stats = newStats()
	table.clear(Balls.dashLog)
end

function Balls.seed(s: number)
	rng = Random.new(s)
end

return Balls
