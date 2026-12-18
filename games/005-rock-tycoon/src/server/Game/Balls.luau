--!strict
--[[
	Game/Balls: the pour, weighted representatives, the Balls stream and the slam (owner: gameplay-engineer; contract
	§2.6, §4.3). Forked from game 002's Balls (cup dash, jackpot roll, rings and the rail cut). Solo: one drop at a time.

	Balls.pour(P, on)        Pour remote: on = hold DROP (must be on the ledge with balls); off = pause
	Balls.step(dt)           opens a drop from the carried stack (N balls -> M = min(N, Pour.Reps) reps, oldest first,
	                         each with w balls and vSum = their summed value), releases one rep every Pour.Gap s at the
	                         server's HRP x, simulates it (and its Splitter child) at once, streams BallMsgs (first at
	                         once, then batched every Net.Batch s), and SLAMS when every released ball has landed:
	                         credit Σ pay (Ctx.credit), stats, Best, GameEvent Slam
	Balls.returnUnreleased(P) unreleased reps -> the platform (death / fall / leave)
	Balls.onLeave(P)         SYNCHRONOUS: credits every released rep (already simulated), returns the rest
	Balls.simulate(layout, x, seed, rep, ctx): (BallMsg, child?)   pure; ctx = { pegRate, binBoost, boost, bins, t0 }
	Balls.liveCount(): number   Balls.seed(s)   Balls.reset()   Balls.stats = { sent, bytes, packets, sims }
	Balls.lastSlam: payload?  (tests)
	First drop ever (stats.drops 0): the first rep searches <= Pour.FirstSearch seeds for the top centre bin.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ctx = require(script.Parent.Ctx)

local Kit = Ctx.Kit
local Config = Ctx.Config
local Formula = Ctx.Formula
local Layout = Ctx.Layout
local Sim = require(ReplicatedStorage.Shared.Sim) :: any
local Wire = require(ReplicatedStorage.Shared.Wire) :: any

local Balls = {}

Balls.stats = { sent = 0, bytes = 0, packets = 0, sims = 0 }
Balls.lastSlam = nil :: any

local rng = Random.new(os.clock() * 1e6 // 1)
local outbox: { any } = {}
local flushAt = 0
local nextBall = 0
local nextDrop = 0
local live = 0

function Balls.seed(s: number)
	rng = Random.new(s)
end

function Balls.liveCount(): number
	return live
end

local function payOf(layout: any, path: any, rep: any, ctx: any): number
	return Formula.repPay({
		vSum = rep.vSum,
		pegRate = ctx.pegRate,
		pts = path.pts,
		bin = layout.Bins[path.bin].value,
		binBoost = ctx.binBoost,
		comet = path.comet,
		portal = path.portal,
		vortex = path.vortex,
		jackpot = path.jackpot,
		goldHour = ctx.goldHour,
		boost = ctx.boost,
	})
end

local function toMsg(layout: any, path: any, rep: any, ctx: any, child: boolean): any
	nextBall += 1
	return {
		t0 = ctx.t0,
		ballId = nextBall,
		dropId = ctx.dropId,
		child = child,
		comet = path.comet,
		jackpot = path.jackpot == true,
		portal = path.portal == true,
		vortex = path.vortex == true,
		auto = ctx.auto == true,
		kind = Formula.kindIndex(rep.kind),
		bin = path.bin,
		bins = layout.bins,
		landT = path.landT,
		pay = payOf(layout, path, rep, ctx),
		pegPop = Formula.pegPop(rep.vSum, ctx.pegRate, ctx.boost),
		w = rep.w,
		trail = 0,
		events = path.events,
		pts = path.pts,
		hits = path.hits,
	}
end

function Balls.simulate(layout: any, x: number, seed: number, rep: any, ctx: any): (any, any)
	local path = Sim.drop(layout, Config, { x = x, t0 = ctx.t0, seed = seed })
	Balls.stats.sims += 1
	local msg = toMsg(layout, path, rep, ctx, false)
	local child = nil
	if path.split and (ctx.children or 0) < Config.Pour.ChildCap then
		local cp = Sim.drop(layout, Config, { x = x, t0 = ctx.t0, seed = seed + 7919, from = path.split })
		Balls.stats.sims += 1
		child = toMsg(layout, cp, rep, ctx, true)
	end
	return msg, child
end

local function ctxFor(P: any, d: any): any
	return {
		t0 = Ctx.now(),
		dropId = d.id,
		pegRate = P.d.pegRate,
		binBoost = P.d.binBoost,
		boost = Kit.boost(P.h),
		goldHour = workspace:GetAttribute("KitEventKind") == "GoldHour" and workspace:GetAttribute("KitEventActive") == true,
		children = d.children,
	}
end

local function send(P: any, msgs: { any })
	if #msgs == 0 then
		return
	end
	local buf = Wire.encode(msgs)
	Balls.stats.packets += 1
	Balls.stats.sent += #msgs
	Balls.stats.bytes += buffer.len(buf)
	Kit.Net.fire(P.h, "Balls", buf)
end

local function publishCarry(P: any)
	local d = P.drop
	if d then
		local left, value = 0, 0
		for i = d.next, #d.reps do
			left += d.reps[i].w
			value += d.reps[i].vSum
		end
		d.left, d.leftValue = left, value
	end
	Ctx.sys.Players.publish(P)
end

local function openDrop(P: any): any
	local N = Formula.runsCount(P.carry)
	if N <= 0 then
		return nil
	end
	local runs = P.carry
	P.carry = {}
	local reps = {}
	for _, w in Formula.weights(N, Config.Pour.Reps) do
		local part = Formula.takeRuns(runs, w)
		local best = 1
		for _, r in part do
			best = math.max(best, Formula.kindIndex(r.k))
		end
		table.insert(reps, { w = w, vSum = Formula.runsValue(part), kind = Config.BallKinds[best], runs = part })
	end
	nextDrop += 1
	local g = Ctx.data(P.h)
	local d = {
		id = nextDrop,
		reps = reps,
		next = 1,
		nextAt = Ctx.now(),
		balls = N,
		msgs = {},
		landAt = 0,
		lastRelease = 0,
		children = 0,
		first = g ~= nil and g.stats.drops == 0,
		left = N,
		leftValue = 0,
		layout = Layout.build(Ctx.sys.Board.current(P)),
	}
	P.drop = d
	return d
end

local function release(P: any, d: any)
	local rep = d.reps[d.next]
	d.next += 1
	local p = Ctx.pos(P)
	local x = math.clamp(if p then p.X else 0, Config.Drop.XMin, Config.Drop.XMax)
	local ctx = ctxFor(P, d)
	local layout = d.layout
	local seed = rng:NextInteger(1, 2 ^ 30)
	local msg, child = Balls.simulate(layout, x, seed, rep, ctx)
	if d.first and d.next == 2 then
		-- the opening: the first ball looks for the top bin (the 3 starter balls pay >= $30 anyway: bins >= x1)
		local top = 0
		for _, b in layout.Bins do
			top = math.max(top, b.value)
		end
		for _ = 1, Config.Pour.FirstSearch do
			if layout.Bins[msg.bin].value >= top then
				break
			end
			seed = rng:NextInteger(1, 2 ^ 30)
			msg, child = Balls.simulate(layout, x, seed, rep, ctx)
		end
	end
	table.insert(d.msgs, msg)
	live += 1
	d.landAt = math.max(d.landAt, ctx.t0 + msg.landT)
	local out = { msg }
	if child then
		d.children += 1
		table.insert(d.msgs, child)
		live += 1
		d.landAt = math.max(d.landAt, ctx.t0 + child.landT)
		table.insert(out, child)
	end
	d.lastRelease = Ctx.now()
	if d.next == 2 then
		send(P, out) -- the first ball of a pour goes at once
	else
		for _, m in out do
			table.insert(outbox, m)
		end
	end
	publishCarry(P)
end

local function slam(P: any, d: any)
	P.drop = nil
	local total, hits = 0, 0
	for _, m in d.msgs do
		total += m.pay
		hits += m.hits or 0
	end
	live = math.max(0, live - #d.msgs)
	local g = Ctx.data(P.h)
	local h = P.h
	local balance = Ctx.credit(h, total, "drop")
	local newBest = false
	if g then
		g.lifetime += total
		g.stats.drops += 1
		table.insert(g.last10, total)
		while #g.last10 > 10 do
			table.remove(g.last10, 1)
		end
		local store = Kit.Store.get(h)
		if store and total > (store.best or 0) then
			store.best = math.min(total, 2 ^ 53)
			newBest = true
			pcall(Kit.Score.commitBest, h, true)
		end
	end
	Kit.count(h, "drops", 1)
	local payload = {
		dropId = d.id,
		total = total,
		balls = d.balls,
		reps = #d.reps,
		hits = hits,
		newBest = newBest,
		lines = { { key = "Drop", amount = total } },
		balance = balance,
	}
	Balls.lastSlam = payload
	Ctx.event(h, "Slam", payload)
	Ctx.sys.Pads.refresh(P)
	Ctx.saveSoon(P)
	Ctx.dirty(P)
end

-- unreleased reps go back to the stack (a paused pour) or to the platform (death / fall / leave)
local function unrelease(P: any, toPlatform: boolean)
	local d = P.drop
	if not d then
		return
	end
	local g = Ctx.data(P.h)
	for i = d.next, #d.reps do
		for _, r in d.reps[i].runs do
			if toPlatform then
				if g then
					Formula.addRun(g.platform, r.k, r.v, r.n)
				end
			else
				Formula.addRun(P.carry, r.k, r.v, r.n)
			end
		end
	end
	d.reps = { table.unpack(d.reps, 1, d.next - 1) }
	d.left, d.leftValue = 0, 0
	if #d.reps == 0 then
		P.drop = nil
	end
end

function Balls.pour(P: any, on: boolean)
	if on then
		if not Ctx.sys.Carry.onLedge(P) then
			return
		end
		if Formula.runsCount(P.carry) <= 0 and not (P.drop and P.drop.next <= #P.drop.reps) then
			return
		end
	end
	P.pouring = on == true
	Ctx.attr(P, "Pouring", P.pouring)
	if not on and P.drop then
		unrelease(P, false) -- release pauses: the rest stays on your head; the released balls slam as usual
		Ctx.sys.Players.publish(P)
	end
end

function Balls.returnUnreleased(P: any)
	unrelease(P, true)
	P.pouring = false
	Ctx.attr(P, "Pouring", false)
end

function Balls.onLeave(P: any)
	local d = P.drop
	if not d then
		return
	end
	Balls.returnUnreleased(P)
	if P.drop then
		-- every released rep was simulated at release: credit its result now (nothing lost)
		slam(P, P.drop)
	end
end

function Balls.step(_dt: number)
	local P = Ctx.owner
	if not P or not P.ready then
		return
	end
	local now = Ctx.now()
	if P.pouring and not Ctx.sys.Carry.onLedge(P) then
		Balls.pour(P, false)
	end
	if P.pouring then
		local d = P.drop
		if d == nil and Formula.runsCount(P.carry) > 0 then
			d = openDrop(P)
		end
		if d and d.next <= #d.reps and now >= d.nextAt and live < Config.Pour.LiveMax then
			release(P, d)
			d.nextAt = now + Config.Pour.Gap
		end
		if d and d.next > #d.reps and Formula.runsCount(P.carry) == 0 then
			P.pouring = false
			Ctx.attr(P, "Pouring", false)
		end
		if d == nil and Formula.runsCount(P.carry) == 0 then
			P.pouring = false
			Ctx.attr(P, "Pouring", false)
		end
	end
	local d = P.drop
	if d and d.next > #d.reps and (now >= d.landAt or now - d.lastRelease > Config.Slam.MaxWait) then
		slam(P, d)
	end
	if #outbox > 0 and (now >= flushAt or Ctx.manual) then
		flushAt = now + Config.Net.Batch
		send(P, outbox)
		table.clear(outbox)
	end
end

function Balls.reset()
	table.clear(outbox)
	flushAt = 0
	nextBall = 0
	nextDrop = 0
	live = 0
	Balls.lastSlam = nil
	Balls.stats = { sent = 0, bytes = 0, packets = 0, sims = 0 }
end

return Balls
