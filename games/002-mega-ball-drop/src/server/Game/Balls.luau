--!strict
--[[
	Game/Balls: the pour scheduler, caps, sim jobs, the Balls stream, slams and leaving (owner: gameplay-engineer;
	contract §1.1, §4.2, §9).

	Balls.step(dt)              releases balls from pouring players (8/s, 40 live per player, 120 per server, shared
	                            round robin), runs queued sims within Config.Sim.FrameBudgetMs (all of them in tests),
	                            lands balls, flushes the Balls batch every 0.1 s, slams finished drops
	Balls.simulate(p: DropParams, owner?, upgrades?): BallMsg     pure (Sim.drop + Formula), used by SimulateDrop(s)
	Balls.closeDrop(P)          no more balls join the player's open drop (stack empty / returned)
	Balls.hasPending(P): boolean   queued sim jobs of that player
	Balls.onLeave(P)            credits the landed balls of open drops, removes the rest
	Balls.sendLive(P)           every live BallMsg to one player (joiners)
	Balls.liveCount(): number   Balls.reset()   Balls.stats: { sent, bytes, packets, simMs, sims }
	Slam: when the drop is closed, nothing is queued and every ball has landed (or 1.2 s after 90% have):
	Currency.credit(floor(sum of pay)), Best, stats, GameEvent Slam { dropId, total, balls, hits, gold, jackpot,
	newBest, mega, balance, bonus }. A jackpot ball fires Fx Jackpot { userId, name, amount } to everyone when it lands.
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

type Live = { msg: any, drop: any, p: any, endAt: number }

local queue: { any } = {}
local searchQueue: { any } = {} -- tutorial steering searches (QA-08: never block other players' balls)
local live: { Live } = {}
local batch: { any } = {}
local batchAcc = 0
local liveAttrAcc = 0
local rr = 0
local nextBallId = 0
local nextDropId = 0
local rng = Random.new()

Balls.stats = { sent = 0, bytes = 0, packets = 0, simMs = 0, sims = 0 }

-- the cup's open chance for a deck (Golden Hour x1.5, cap 1; tutorial balls pass 1 themselves)
function Balls.openChance(deck: number): number
	local c = Config.Cup.OpenChance[deck] or 1
	if workspace:GetAttribute("GoldenHour") == true then
		c *= Config.Cup.GoldenHourMult
	end
	return math.min(1, c)
end

local function upgradesOf(h: any): { [string]: number }
	local d = Ctx.data(h)
	if d then
		return d.upgrades
	end
	return { ballValue = 1, pegBonus = 1, binPower = 1, goldRing = 1 }
end

local function payCtx(path: any, deck: number, up: { [string]: number }, supersize: number, stack: number?): Formula.PayCtx
	return {
		ballValue = up.ballValue,
		pegValue = up.pegBonus,
		hits = path.hits,
		bin = path.bin,
		binPower = up.binPower,
		deck = deck,
		gold = path.gold,
		supersize = supersize,
		fever = 1,
		friendPct = 0,
		stack = stack,
	}
end

function Balls.toMsg(path: any, p: any, owner: number, dropId: number, ballId: number, up: { [string]: number }, supersize: number): any
	local c = payCtx(path, p.deck, up, supersize, p.stack)
	local pay = if path.jackpot then Formula.jackpotPay(c) else Formula.ballPay(c)
	return {
		t0 = p.t0,
		ballId = ballId,
		owner = owner,
		dropId = dropId,
		deck = p.deck,
		gold = path.gold,
		jackpot = path.jackpot,
		nearMiss = path.nearMiss,
		kicked = path.kicked,
		bin = path.bin,
		landT = path.landT,
		pay = pay,
		pegPts = Formula.pegPts(c),
		events = path.events,
		hits = path.hits,
		nudges = path.nudges,
		settled = path.settled,
		out = path.out,
	}
end

function Balls.simulate(params: any, owner: number?, upgrades: { [string]: number }?): any
	local path = Sim.drop(Layout, Config, params)
	nextBallId += 1
	return Balls.toMsg(path, params, owner or 0, 0, nextBallId, upgrades or params.upgrades or { ballValue = 1, pegBonus = 1, binPower = 1 }, 0)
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
	return #live + #queue + #searchQueue
end

function Balls.hasPending(p: any): boolean
	for _, list in { queue, searchQueue } do
		for _, j in list do
			if j.p == p then
				return true
			end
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
		deck = p.deck,
		msgs = {},
		released = 0,
		pending = 0,
		landed = 0,
		total = 0,
		hits = 0,
		gold = false,
		jackpot = false,
		nearMiss = false,
		closed = false,
		t90 = nil,
		tutorialStep = if p.tut then p.tut.step else nil,
		stack = math.max(1, p.carry), -- balls in this drop (the jackpot Stack Bonus)
		shot = false, -- the drop's one gold shot has been used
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
	p.carry -= 1
	Ctx.sys.Players.setAttr(p, "Carry", p.carry)
	p.pourAcc -= 1
	local job = {
		p = p,
		drop = d,
		deck = p.deck,
		x = Ctx.sys.Trips.railX(p, now),
		t0 = now,
		seed = rng:NextInteger(1, 1073741823),
		stack = d.stack,
		gold = false,
		first = p.sendNow,
		search = nil,
	}
	p.sendNow = false
	-- one gold shot per drop: only the FIRST ball released while LINED UP (+ grace) may turn gold
	if not d.shot and Ctx.sys.Machine.goldWindow(now) then
		d.shot = true
		job.gold = true
	end
	d.released += 1
	d.pending += 1
	p.live += 1
	Ctx.sys.Tutorial.onRelease(p, job)
	table.insert(if job.search then searchQueue else queue, job)
	if p.carry <= 0 then
		Balls.closeDrop(p)
	end
end

local function pourStep(dt: number, now: number)
	local P = Config.Pour
	local wanting = {}
	for _, p in Ctx.order do
		if p.ready and p.pouring and p.carry > 0 and p.deck > 0 then
			p.pourAcc = math.min(p.pourAcc + dt * P.Rate, 2)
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
	local up = upgradesOf(p.h)
	local gd = Ctx.data(p.h)
	nextBallId += 1
	local msg = Balls.toMsg(path, job, p.h.id, d.id, nextBallId, up, if gd then gd.supersize or 0 else 0)
	d.pending -= 1
	table.insert(d.msgs, msg)
	d.total += msg.pay
	d.hits += msg.hits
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
	-- the ball that wasn't paid returns to the stack (if the player is still on the rail)
	if p.ready and p.deck > 0 and Ctx.players[p.h] == p then
		p.carry += 1
		Ctx.sys.Players.setAttr(p, "Carry", p.carry)
		if p.drop == nil and not d.slammed then
			d.closed = false
			p.drop = d
		end
		p.intent = false
	end
end

local function runJob(job: any): boolean
	-- returns true when the job is finished (or failed)
	local ok, res = pcall(function()
		if job.search then
			return Ctx.sys.Tutorial.searchStep(job)
		end
		return Sim.drop(Layout, Config, {
			deck = job.deck,
			x = job.x,
			t0 = job.t0,
			seed = job.seed,
			goldEligible = job.gold and not job.drop.gold,
			ring = Ctx.sys.Machine.attrs,
			cup = Ctx.sys.Machine.attrs,
			jackpotChance = Balls.openChance(job.deck),
		})
	end)
	if not ok then
		failJob(job, tostring(res))
		return true
	end
	if res == nil then
		return false
	end
	finishJob(job, res)
	return true
end

-- Runs one job from `list` (the head); true if something ran.
local function runHead(list: { any }): boolean
	local job = list[1]
	if not job then
		return false
	end
	local t = os.clock()
	local finished = runJob(job)
	Balls.stats.simMs += (os.clock() - t) * 1000
	Balls.stats.sims += 1
	if finished then
		table.remove(list, 1)
	end
	return true
end

local function simStep()
	-- round robin: one normal ball, then one search attempt, until the frame budget runs out
	local budget = Config.Sim.FrameBudgetMs / 1000
	local start = os.clock()
	local runs = 0
	while #queue > 0 or #searchQueue > 0 do
		if not Ctx.manual and os.clock() - start >= budget then
			break
		end
		if runs >= Config.Sim.MaxJobsPerStep * 2 then
			break
		end
		runHead(queue)
		runHead(searchQueue)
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
	local bonus = Ctx.sys.Tutorial.bonus(d, total)
	local K = Ctx.Kit
	local credit = total + bonus
	local balance = K.Currency.balance(h)
	if credit > 0 then
		balance = K.Currency.credit(h, credit, "drop")
	end
	local gd = Ctx.data(h)
	local mega = false
	if gd then
		gd.stats.drops += 1
		gd.stats.balls += #d.msgs
		if d.jackpot then
			gd.stats.jackpots += 1
		end
		local last = gd.last10
		if #last >= Config.Slam.MegaMin then
			local sum = 0
			for _, v in last do
				sum += v
			end
			mega = total >= Config.Slam.MegaMult * (sum / #last) and total > 0
		end
		table.insert(last, total)
		while #last > Config.Slam.Last do
			table.remove(last, 1)
		end
	end
	local newBest = Ctx.sys.Stats.onDrop(p, credit)
	Ctx.sys.Tutorial.onSlam(p, d)
	Ctx.event(h, "Slam", {
		dropId = d.id,
		total = credit,
		balls = #d.msgs,
		hits = d.hits,
		gold = d.gold,
		jackpot = d.jackpot,
		newBest = newBest,
		mega = mega,
		balance = balance,
		bonus = bonus,
		at = now,
	})
	Ctx.dirty(p)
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
				Ctx.fxAll("Jackpot", { userId = l.p.h.id, name = l.p.h.name, amount = l.msg.pay })
			end
			if d.t90 == nil and d.closed and d.landed >= Config.Slam.Frac * d.released then
				d.t90 = now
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
	for _, list in { queue, searchQueue } do
		local i = 1
		while i <= #list do
			if list[i].p == p then
				table.remove(list, i)
			else
				i += 1
			end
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
	table.clear(searchQueue)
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
