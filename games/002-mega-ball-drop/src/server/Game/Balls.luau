--!strict
--[[
	Game/Balls rev 4: the pour scheduler, weighted representatives, caps, sim jobs, the Balls stream, slams and leaving
	(owner: gameplay-engineer; contract §1.1, §1.4, §1.5, §4.3).

	Balls.step(dt)              releases balls from pouring players (Config.Pour.Rate/s; 24 live per player, 120 per
	                            server, round robin), runs queued sims within FrameBudgetMs (all of them in tests), lands
	                            balls, flushes the Balls batch every 0.1 s, slams finished drops
	Balls.simulate(params, owner?, up?, supersize?): BallMsg   pure (Sim.drop + Formula), for SimulateDrop
	Balls.toMsg(path, job, owner, dropId, ballId, up, supersize): BallMsg
	Balls.closeDrop(P)          no more balls join the player's open drop
	Balls.hasPending(P): boolean   queued sim jobs of that player
	Balls.onLeave(P)            credits the landed balls of open drops, removes the rest
	Balls.sendLive(P)           every live BallMsg to one player (joiners)
	Balls.liveCount(): number   Balls.reset()   Balls.seed(s)   Balls.stats: { sent, bytes, packets, simMs, sims }
	Balls.jackpotOn             false in 4B-1 step 3 (p = 0); the roll + dash arrive in step 4
	A drop opens at its first ball with weights = Formula.weights(Carry): M = min(N, 24) balls, each Carry -= w.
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

local Balls = {}

Balls.jackpotOn = false

type Live = { msg: any, drop: any, p: any, endAt: number }

local queue: { any } = {}
local live: { Live } = {}
local batch: { any } = {}
local batchAcc = 0
local liveAttrAcc = 0
local rr = 0
local nextBallId = 0
local nextDropId = 0
local rng = Random.new()

Balls.stats = { sent = 0, bytes = 0, packets = 0, simMs = 0, sims = 0 }

local DEFAULT_UP = { ballValue = 1, pegBonus = 1, binPower = 1, ringReach = 1 }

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
	return #live + #queue
end

function Balls.hasPending(p: any): boolean
	for _, j in queue do
		if j.p == p then
			return true
		end
	end
	return false
end

local function newDrop(p: any): any
	nextDropId += 1
	local d = {
		id = nextDropId,
		p = p,
		h = p.h,
		floor = p.deck,
		N = p.carry,
		weights = Formula.weights(p.carry),
		msgs = {},
		released = 0,
		pending = 0,
		landed = 0,
		hits = 0,
		rings = 0,
		gold = false,
		jackpot = false,
		nearMiss = false,
		closed = false,
		t90 = nil,
		slammed = false,
	}
	table.insert(p.drops, d)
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
			p.pourAcc = math.min(p.pourAcc + dt * P.Rate, 3)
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
	nextBallId += 1
	local msg = Balls.toMsg(path, job, p.h.id, d.id, nextBallId, upgradesOf(p.h), job.supersize)
	d.pending -= 1
	table.insert(d.msgs, msg)
	d.hits += msg.hits
	d.rings += msg.rings
	d.gold = d.gold or msg.gold
	d.jackpot = d.jackpot or msg.jackpot
	d.nearMiss = d.nearMiss or msg.nearMiss
	table.insert(live, { msg = msg, drop = d, p = p, endAt = msg.t0 + msg.landT })
	if job.first then
		send({ msg })
	else
		table.insert(batch, msg)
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

local function runJob(job: any)
	local ok, res = pcall(Sim.drop, Layout, Config, {
		floor = job.floor,
		x = job.x,
		t0 = job.t0,
		seed = job.seed,
		reach = job.reach,
		machine = Ctx.sys.Machine.attrs,
		jackpot = false,
	})
	if not ok then
		failJob(job, tostring(res))
		return
	end
	local ok2, err = pcall(finishJob, job, res)
	if not ok2 then
		failJob(job, tostring(err))
	end
end

local function simStep()
	local budget = Config.Sim.FrameBudgetMs / 1000
	local start = os.clock()
	local runs = 0
	while #queue > 0 do
		if not Ctx.manual and os.clock() - start >= budget then
			break
		end
		if runs >= Config.Sim.MaxJobsPerStep then
			break
		end
		local job = table.remove(queue, 1)
		local t = os.clock()
		runJob(job)
		Balls.stats.simMs += (os.clock() - t) * 1000
		Balls.stats.sims += 1
		runs += 1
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
	for _, m in d.msgs do
		total += m.pay
	end
	total = math.floor(total)
	local lines = { { key = "Drop", amount = total } }
	local gd = Ctx.data(h)
	local credit = total
	if gd then
		local bit = bit32.lshift(1, d.floor - 1)
		if not bit32.btest(gd.visited, bit) then
			gd.visited = bit32.bor(gd.visited, bit)
			local reward = Formula.floorReward(d.floor)
			if reward > 0 then
				credit += reward
				table.insert(lines, { key = "FirstVisit", amount = reward })
			end
		end
	end
	local K = Ctx.Kit
	local balance = K.Currency.balance(h)
	if credit > 0 then
		balance = K.Currency.credit(h, credit, "drop")
	end
	local mega = false
	if gd then
		gd.stats.drops += 1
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
		table.insert(last, total)
		while #last > Config.Slam.Last do
			table.remove(last, 1)
		end
	end
	local newBest = Ctx.sys.Stats.onDrop(p, total)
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
			l.p.live = math.max(0, l.p.live - 1)
			if l.msg.jackpot and Ctx.players[l.p.h] == l.p then
				Ctx.fxAll("Jackpot", { userId = l.p.h.id, name = l.p.h.name, amount = l.msg.pay, floor = d.floor })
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
				if d.t90 == nil and d.landed >= Config.Slam.Frac * d.released then
					d.t90 = now
				end
				if d.landed >= d.released or (d.t90 and now - d.t90 >= Config.Slam.Grace) then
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
	if credit > 0 then
		Ctx.Kit.Currency.credit(p.h, credit, "drop")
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
		end
	end
	liveAttrAcc += dt
	if liveAttrAcc >= Config.Fx.LiveBallsEvery then
		liveAttrAcc = 0
		workspace:SetAttribute("LiveBalls", #live)
	end
end

function Balls.reset()
	table.clear(queue)
	table.clear(live)
	table.clear(batch)
	batchAcc = 0
	liveAttrAcc = 0
	rr = 0
	Balls.stats = { sent = 0, bytes = 0, packets = 0, simMs = 0, sims = 0 }
end

function Balls.seed(s: number)
	rng = Random.new(s)
end

return Balls
