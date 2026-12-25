--!strict
--[[
	Game/Bots: fake-player policies and the session sim (contract §11; gdd §2, §6; test 100). Bots fly REAL flight
	(Game.Test.fly: the Pilot's Flight.step, stamina, ribbons, fill slow) on fakes, use the exact remote paths (BUY,
	TakeLetter, Kit Shop Buy) and the live systems (market, Flash, Big Order on the Kit Events schedule, hawks, NPC
	Postbirds, mail). Only the last few studs onto a pad are a snap (T.perch) plus Bots.LandTime seconds. Every 0.2 s
	of flight is fed to the Guard (honest flight must never flag). Hawk dives on a bot are dodged with chance `dodge`
	(a dash `react` s before impact).

	Bots.session(T, names, seed, opts): Result     opts = { minutes, policy "trader" | "letters" | "mixed",
	    sky "low" | "high" | "auto" (low until Satchel III, then high), dodge 0..1, react s, satchel?, wings?,
	    upgrades = true, fledged?, dive = true (descend with the Dive), dt = 0.1 }
	Result = { players = { [name]: { coinsPerMin, net, minutes, tierAt = { [itemId]: minutes }, perTier = { [sat]: cpm },
	           dives, hits, dodges, cratesLost, unitsCarried, lossTrips, highTrips, trips, snatches, letters } },
	           orders = { started, joined, filledJoined, filled }, flags = { guard }, cpu }
	Bots.PLAN   the upgrade order (economy.py PLAN)
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Sky = require(ReplicatedStorage.Shared.Sky)
local M = require(ReplicatedStorage.Shared.Market)
local Cargo = require(ReplicatedStorage.Shared.Cargo)

local G = Config.Goods :: any

local Bots = {}

Bots.PLAN = { "satchel2", "satchel3", "wings2", "satchel4", "roost2", "wings3", "satchel5", "roost3", "wings4", "satchel6", "roost4", "wings5" }
Bots.LandTime = 1.0 -- s: the last few studs onto a pad (braking, settling)
Bots.TakeTime = 1.0 -- s: reading a board / tapping a card

local LOW_Y = 45 -- the low sky: rooftop height (the cruise also keeps ground + 35)
local trace = false
local function tlog(T: any, ...: any)
	if trace then
		print(string.format("[bot %.0f]", T.now()), ...)
	end
end
local HIGH_Y = 240

local LADDER = { satchel = Config.Satchel, wings = Config.Wings, roost = Config.Roost } :: { [string]: any }

local function cost(id: string): number
	local kind, n = string.match(id, "^(%a+)(%d+)$")
	return LADDER[kind :: string][tonumber(n) :: number].cost
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

type Bot = {
	h: any,
	name: string,
	key: string,
	policy: string,
	sky: string,
	dodge: number,
	react: number,
	rng: Random,
	town: string?,
	t0: number,
	coins0: number,
	spent: number,
	tierAt: { [string]: number },
	perTier: { [number]: { net0: number, t0: number } },
	tierRate: { [number]: number },
	planned: { [number]: boolean },
	pending: { number },
	stats: { [string]: number },
	lastPos: Vector3?,
	upgrades: boolean,
	dodgeAcc: number,
	dive: boolean,
	fullGood: string?,
}

local function net(T: any, b: Bot): number
	return T.state(b.h).coins - b.coins0 + b.spent
end

local function useHigh(T: any, b: Bot): boolean
	if b.sky == "high" then
		return true
	elseif b.sky == "auto" then
		return T.state(b.h).satchel >= 3
	end
	return false
end

local function Actors_vel(T: any, h: any): Vector3
	local b = T.body(h)
	return if b then b.vel else Vector3.zero
end

-- per 0.2 s of flight: Guard feed, dive bookkeeping and dodges
local function onTick(T: any, b: Bot)
	local h = b.h
	local p = T.pos(h)
	if b.lastPos then
		T.guard(h, (p - (b.lastPos :: Vector3)).Magnitude, 0.2)
	end
	b.lastPos = p
	for _, d in T.diveLog() do
		if d.target == b.key and not b.planned[d.impactAt] then
			b.planned[d.impactAt] = true
			b.stats.dives += 1
			b.dodgeAcc += b.dodge
			if b.dodgeAcc >= 1 - 1e-9 then
				b.dodgeAcc -= 1
				table.insert(b.pending, d.impactAt - b.react)
			end
		end
	end
	for i = #b.pending, 1, -1 do
		if T.now() >= b.pending[i] then
			T.dash(h, Vector3.zero)
			table.remove(b.pending, i)
		end
	end
end

-- one steering leg toward `target` (stops within 8 flat / 6 vertical); the cruise height keeps clear of the ground
local function steer(T: any, b: Bot, target: Vector3, cruise: number?, maxS: number, dt: number, tol: number?): boolean
	local tl = tol or 8
	local h = b.h
	local t = 0
	tlog(T, "steer", target, "from", T.pos(h))
	while t < maxS do
		local p = T.pos(h)
		local d = target - p
		local fd = flat(d)
		local dist = fd.Magnitude
		local wantY = target.Y
		-- the descent: hold the cruise until the Dive's path (about 1.15 studs forward per stud down) reaches the
		-- target, then dive (decision 38); without the dive (opts.dive = false) a glide path at Flight.Sink
		local above = p.Y - target.Y
		local hs = math.max(20, flat(Actors_vel(T, h)).Magnitude)
		local descent = if b.dive then math.max(0, above) * 1.15 + 25 else math.max(0, above) / Config.Flight.Sink * hs + 20
		if cruise and dist > math.max(90, descent) then
			local ahead = p + (if dist > 1e-3 then fd.Unit else Vector3.zero) * 60
			wantY = math.max(cruise, Sky.groundY(p.X, p.Z) + 35, Sky.groundY(ahead.X, ahead.Z) + 35)
		end
		if dist < tl and math.abs(target.Y - p.Y) < math.min(6, tl) then
			return true
		end
		local move = if dist > 1e-3 then fd.Unit else Vector3.zero
		local diving = b.dive and above > 10 and dist <= descent and wantY == target.Y
		if diving then
			move = move * math.clamp(dist / math.max(1, descent), 0, 1)
		else
			if dist < 30 then
				move = move * math.clamp(dist / 30, 0.15, 1) -- ease the stick near the target (no overshoot)
			end
			if dist < 25 and math.abs(target.Y - p.Y) > 6 then
				move = move * 0.3 -- hold over the target while climbing or sinking onto it
			end
		end
		local up = not diving and (p.Y < wantY - 1.5 or p.Y < Sky.groundY(p.X, p.Z) + 4)
		if diving then
			b.stats.dives2 += 1
		end
		T.fly(h, { move = move, flap = up, flapPressed = up, dive = diving }, 0.2, { dt = dt })
		t += 0.2
		onTick(T, b)
	end
	b.stats.timeouts += 1
	tlog(T, "steer TIMEOUT at", T.pos(h), "target", target)
	return false
end

local function laneFor(a: string, c: string): any
	for _, l in Sky.ribbons() do
		if l.from == a and l.to == c then
			return l
		end
	end
	return nil
end

-- flies from wherever the bot is to the pad `padId` of town `to` (high sky on a ribbon when asked) and perches
local function flyToPad(T: any, b: Bot, padId: string, dt: number, high: boolean?): boolean
	local h = b.h
	local pad = Sky.pads()[padId]
	if not pad then
		return false
	end
	local town = string.match(padId, "^([^%.]+)") :: string
	local load0 = T.state(h).load
	local leg = b.town ~= town and b.town ~= nil
	if leg then
		b.stats.trips += 1
		if load0 > 0 then
			b.stats.unitsCarried += load0
		end
	end
	if high and leg then
		if load0 > 0 then
			b.stats.highTrips += 1
		end
		local lane = laneFor(b.town :: string, town)
		if lane then
			local y = (lane.y0 + lane.y1) / 2
			steer(T, b, Vector3.new(lane.a.X, y, lane.a.Z), y, 60, dt)
			steer(T, b, Vector3.new(lane.b.X, y, lane.b.Z), y, 90, dt)
		end
		steer(T, b, pad + Vector3.new(0, 3, 0), HIGH_Y, 120, dt)
	else
		steer(T, b, pad + Vector3.new(0, 3, 0), if leg then LOW_Y else nil, 120, dt)
	end
	if leg then
		-- measured before the perch (a chute starts selling at once)
		local lost = load0 - T.state(h).load
		if lost > 0 then
			b.stats.cratesLost += lost
			b.stats.lossTrips += 1
		end
	end
	local ok = T.perch(h, padId)
	tlog(T, "perch", padId, ok)
	b.lastPos = nil
	T.run(Bots.LandTime, dt)
	b.town = town
	return ok
end

local function maybeUpgrade(T: any, b: Bot, dt: number)
	if not b.upgrades or not b.town then
		return
	end
	for _, id in Bots.PLAN do
		local kind, n = string.match(id, "^(%a+)(%d+)$")
		if T.state(b.h)[kind :: string] >= tonumber(n) :: number then
			continue
		end
		local c = cost(id)
		-- keep enough for the next load (players who spend everything live on letters until the next sale)
		local reserve = T.state(b.h).cap * 8
		if T.state(b.h).coins < c + reserve then
			return
		end
		flyToPad(T, b, (b.town :: string) .. ".Board", dt)
		local sat0 = T.state(b.h).satchel
		T.upgrade(b.h, id)
		if T.state(b.h)[kind :: string] >= tonumber(n) :: number then
			b.spent += c
			b.tierAt[id] = (T.now() - b.t0) / 60
			local sat = T.state(b.h).satchel
			if sat ~= sat0 then
				local rec = b.perTier[sat0]
				if rec then
					local mins = (T.now() - rec.t0) / 60
					b.tierRate[sat0] = if mins > 0 then (net(T, b) - rec.net0) / mins else 0
				end
				b.perTier[sat] = { net0 = net(T, b), t0 = T.now() }
			end
			T.run(Bots.TakeTime, dt)
		end
		return
	end
end

-- the best (buy town, sell town) for this bot now: (profit per second, from, to, good)
-- what one letter for town `to` adds to a trade trip that sells there: (coins, extra seconds for the sill detour)
local function letterValue(T: any, l: any, to: string, v: number): (number, number)
	if not l or l.town ~= to then
		return 0, 0
	end
	-- the trip sells wanted goods at `to`: a FULL DELIVERY (decision 42)
	local pay = l.postage * (1 + Config.Letters.TipShare) * Config.Full.Mult
	if l.parcel then
		-- the parcel's goods would otherwise sell at the chute for about the bubble price
		pay += l.parcel.qty * math.max(0, l.parcel.price - (M.sellBase(to, l.parcel.good) or 0) * 0.6)
	end
	local sill = T.sill(l.to)
	local chute = Sky.pads()[to .. ".Chute"]
	local detour = if sill and chute then 2 * (flat(sill) - flat(chute)).Magnitude / v + 3 else 10
	return pay, detour
end

-- board offers at `from` a mixed bot would take for a trip to `to` with good g: { slot }
local function routeOffers(T: any, b: Bot, from: string, to: string, g: string): { number }
	local out = {}
	for slot, l in T.offers(b.h, from .. ".Board") do
		if l and l.town == to and (l.parcel == nil or l.parcel.good == g) then
			table.insert(out, slot)
		end
	end
	return out
end

local function bestTrade(T: any, b: Bot): (string, string, string)
	local st = T.state(b.h)
	local mk = T.market()
	local order = T.order()
	local here = T.pos(b.h)
	local cap = st.cap
	local v = Config.Flight.MaxH * Config.Wings[st.wings].speed
	local high = useHigh(T, b)
	local best, bf, bt, bg = -math.huge, "", "", ""
	for _, p in M.pairs() do
		local g = p.good
		local from = G[g].town
		local to = p.town
		local units = math.floor(cap / G[g].weight)
		local k, c = M.quoteBuy(g, mk.piles[g] or 0, units, units, st.coins)
		if k < 1 then
			continue
		end
		local pre = (flat(Sky.pads()[from .. ".Stall"]) - flat(here)).Magnitude / v
		local d = (flat(Sky.pads()[from .. ".Stall"]) - flat(Sky.pads()[to .. ".Chute"])).Magnitude
		local legV = v * (1 - Config.Flight.FillSlow * (k * G[g].weight / cap)) * (if high then 1.6 else 1)
		local secs = pre + d / legV + 8 + k * 0.2
		local eta = T.now() + secs
		local pay
		if order and not order.closed and order.town == to and order.good == g and order.untilT > eta then
			pay = k * (M.sellBase(to, g) or 0) * Config.BigOrder.Mult
		else
			local f = mk.flash
			local fw = if f and f.town == to and f.good == g and f.untilT > eta then { [g] = Config.Flash.CapWeight } else nil
			local _, pp = M.quoteSell(to, { { g = g, n = k, npc = false } }, mk.bubbles[to] or {}, { [g] = math.huge }, fw)
			pay = pp
		end
		if b.policy == "mixed" then
			-- letters on this route: the tube's (replies too) and the ones waiting on from's board
			local free = 0
			for _, l in T.tube(b.h) do
				if l then
					local lp, ls = letterValue(T, l, to, v)
					pay += lp
					secs += ls
				else
					free += 1
				end
			end
			if free > 0 then
				local offers = T.offers(b.h, from .. ".Board")
				local took = 0
				for _, slot in routeOffers(T, b, from, to, g) do
					if took < free then
						local lp, ls = letterValue(T, offers[slot], to, v)
						pay += lp
						secs += ls
						took += 1
					end
				end
				if took > 0 then
					secs += 4 -- the board stop
				end
			end
		end
		local val = (pay - c) / secs
		if val > best then
			best, bf, bt, bg = val, from, to, g
		end
	end
	return bf, bt, bg
end

local function sellHere(T: any, b: Bot, town: string, dt: number, high: boolean?)
	flyToPad(T, b, town .. ".Chute", dt, high)
	local before = T.state(b.h).load
	local t = 0
	while t < 30 do
		T.run(0.5, dt)
		t += 0.5
		local now = T.state(b.h).load
		if now == before then
			break
		end
		before = now
	end
end

-- deliver every tube letter addressed to this town (fly to each sill)
local function deliverHere(T: any, b: Bot, town: string, dt: number)
	for i, l in T.tube(b.h) do
		if l and l.town == town then
			local sill = T.sill(l.to)
			if sill then
				local c0 = T.state(b.h).coins
				steer(T, b, sill, nil, 40, dt, 3)
				T.run(0.3, dt)
				b.stats.letterCoins += T.state(b.h).coins - c0
				local still = T.tube(b.h)[i]
				if not (still and still.uid == l.uid) then
					b.stats.letters += 1
				end
			end
		end
	end
	b.lastPos = nil
end

local function freeTubes(T: any, b: Bot): number
	local n = 0
	for _, l in T.tube(b.h) do
		if not l then
			n += 1
		end
	end
	return n
end

-- at a board: take letters that `want(letter)` accepts, best postage per stud first
local function takeLetters(T: any, b: Bot, town: string, dt: number, want: (any) -> boolean)
	if freeTubes(T, b) == 0 then
		return
	end
	flyToPad(T, b, town .. ".Board", dt)
	local offers = T.offers(b.h, town .. ".Board")
	local order = {}
	for slot, l in offers do
		if l and want(l) then
			-- a letter to a town that buys what this town makes can be a FULL DELIVERY (decision 42)
			local full = if b.fullGood and M.wanted(l.town, b.fullGood :: string) then Config.Full.Mult else 1
			table.insert(order, { slot = slot, v = (l.postage * full + (if l.parcel then l.parcel.qty * l.parcel.price * 0.3 else 0)) / math.max(100, l.dist) })
		end
	end
	table.sort(order, function(x, y)
		return x.v > y.v
	end)
	tlog(T, "offers", #order)
	for _, o in order do
		if freeTubes(T, b) == 0 then
			break
		end
		tlog(T, "take", o.slot, T.take(b.h, o.slot))
	end
	T.run(Bots.TakeTime, dt)
end

local lettersTrip: (any, Bot, number) -> ()

local function tradeTrip(T: any, b: Bot, dt: number)
	local from, to, g = bestTrade(T, b)
	if from == "" then
		lettersTrip(T, b, dt) -- broke: letters pay without goods
		return
	end
	local st0 = T.state(b.h)
	tlog(T, "trade", from, to, g, "coins", st0.coins, "satchel", st0.satchel, "load", st0.load)
	if b.policy == "mixed" and freeTubes(T, b) > 0 and #routeOffers(T, b, from, to, g) > 0 then
		takeLetters(T, b, from, dt, function(l: any): boolean
			return l.town == to and (l.parcel == nil or l.parcel.good == g)
		end)
	end
	flyToPad(T, b, from .. ".Stall", dt)
	T.buy(b.h, 0)
	T.run(1, dt)
	local high = useHigh(T, b)
	if b.policy == "mixed" then
		-- the letters' sills first (parcels take their goods), then the chute
		flyToPad(T, b, to .. ".Chute", dt, high)
		deliverHere(T, b, to, dt)
	end
	sellHere(T, b, to, dt, high)
	b.town = to
	if b.policy == "mixed" then
		deliverHere(T, b, to, dt)
	end
end

function lettersTrip(T: any, b: Bot, dt: number)
	local town = b.town or "Crumbsby"
	local made = M.makes(town)
	b.fullGood = made
	takeLetters(T, b, town, dt, function(l: any): boolean
		return l.parcel == nil or l.parcel.good == made
	end)
	local tube = T.tube(b.h)
	local dest = nil
	for _, l in tube do
		if l then
			dest = l.town
			break
		end
	end
	if not dest then
		-- nothing to carry: trade one load to a wanting town (when it can afford one)
		local from = bestTrade(T, b)
		if from ~= "" then
			tradeTrip(T, b, dt)
		else
			T.run(5, dt)
		end
		return
	end
	-- goods: what the parcels need, plus a full load when the destination wants this town's good
	if made then
		flyToPad(T, b, town .. ".Stall", dt)
		if M.wanted(dest, made) then
			T.buy(b.h, 0)
		else
			local need = 0
			for _, l in tube do
				if l and l.parcel and l.parcel.good == made and l.town == dest then
					need += l.parcel.qty
				end
			end
			if need > 0 then
				T.buy(b.h, need)
			end
		end
		T.run(1, dt)
	end
	if dest == "Roost" then
		flyToPad(T, b, "Roost.Board", dt, useHigh(T, b))
	else
		flyToPad(T, b, dest .. ".Board", dt, useHigh(T, b))
	end
	deliverHere(T, b, dest, dt)
	if dest ~= "Roost" and T.state(b.h).load > 0 then
		sellHere(T, b, dest, dt)
	end
	b.town = if dest == "Roost" then "Crumbsby" else dest
end

function Bots.session(T: any, names: { string }, seed: number, opts: { [string]: any }?): { [string]: any }
	local o = opts or {}
	trace = o.trace == true
	local minutes = o.minutes or 30
	local dt = o.dt or 0.1
	local clock0 = os.clock()
	T.boot(seed)
	T.enable("npcs")
	T.enable("hawks")
	T.enable("orders")
	local bots: { Bot } = {}
	local guard0 = T.stats().guard
	for i, name in names do
		local h = T.add(name, { satchel = o.satchel, wings = o.wings, fledged = o.fledged })
		local start = Sky.pads()["Crumbsby.Stall"] + Vector3.new(i * 6, 2, 0)
		T.place(h, start, Vector3.zero, Vector3.new(0, 0, -1))
		local b: Bot = {
			h = h,
			name = name,
			key = T.key(h),
			policy = o.policy or "trader",
			sky = o.sky or "low",
			dodge = o.dodge or 0.5,
			react = o.react or 0.3,
			rng = Random.new(seed * 31 + i),
			town = "Crumbsby",
			t0 = T.now(),
			coins0 = T.state(h).coins,
			spent = 0,
			tierAt = {},
			perTier = { [T.state(h).satchel] = { net0 = 0, t0 = T.now() } },
			tierRate = {},
			planned = {},
			pending = {},
			stats = { letterCoins = 0, timeouts = 0, dives2 = 0, dives = 0, trips = 0, highTrips = 0, cratesLost = 0, unitsCarried = 0, lossTrips = 0, letters = 0 },
			lastPos = nil,
			upgrades = o.upgrades ~= false,
			dodgeAcc = 0.5,
			dive = o.dive ~= false,
		}
		table.insert(bots, b)
	end
	local orders = { started = 0, joined = 0, filledJoined = 0, filled = 0 }
	local seenOrder: { [number]: boolean } = {}
	local function watchOrder()
		local od = T.order()
		if od and od.closed and not seenOrder[od.id] then
			seenOrder[od.id] = true
			orders.started += 1
			if od.filled then
				orders.filled += 1
			end
			local joined = false
			for _, b in bots do
				local e = od.entries[b.key]
				if e and e.n > 0 then
					joined = true
				end
			end
			if joined then
				orders.joined += 1
				if od.filled then
					orders.filledJoined += 1
				end
			end
		end
	end
	local endT = T.now() + minutes * 60
	-- round-robin: one decision (a whole trip) per bot in turn; the world steps while each bot flies
	while T.now() < endT do
		for _, b in bots do
			if T.now() >= endT then
				break
			end
			local ok, err = pcall(function()
				maybeUpgrade(T, b, dt)
				if b.policy == "letters" then
					lettersTrip(T, b, dt)
				else
					tradeTrip(T, b, dt)
				end
			end)
			if not ok then
				warn("[Bots] " .. b.name .. ": " .. tostring(err))
				T.run(1, dt)
			end
			watchOrder()
			task.wait() -- the sim runs on the fake Clock; yield so a long session never hits the script timeout
		end
	end
	local out = { players = {}, orders = orders, flags = { guard = T.stats().guard - guard0 }, cpu = os.clock() - clock0 }
	local log = T.diveLog()
	for _, b in bots do
		local hits, dodges = 0, 0
		for _, d in log do
			if d.target == b.key then
				if d.result == "hit" then
					hits += 1
				elseif d.result == "dodge" then
					dodges += 1
				end
			end
		end
		local mins = (T.now() - b.t0) / 60
		local sat = T.state(b.h).satchel
		local rec = b.perTier[sat]
		if rec and not b.tierRate[sat] then
			local m2 = (T.now() - rec.t0) / 60
			if m2 > 2 then
				b.tierRate[sat] = (net(T, b) - rec.net0) / m2
			end
		end
		out.players[b.name] = {
			coinsPerMin = net(T, b) / mins,
			net = net(T, b),
			minutes = mins,
			tierAt = b.tierAt,
			perTier = b.tierRate,
			dives = b.stats.dives,
			diveSeconds = b.stats.dives2 * 0.2,
			timeouts = b.stats.timeouts,
			letterCoins = b.stats.letterCoins,
			hits = hits,
			dodges = dodges,
			cratesLost = b.stats.cratesLost,
			unitsCarried = b.stats.unitsCarried,
			lossTrips = b.stats.lossTrips,
			highTrips = b.stats.highTrips,
			trips = b.stats.trips,
			letters = b.stats.letters,
			snatches = 0,
			cargo = Cargo.units(T.state(b.h).cargo),
		}
	end
	return out
end

return Bots
