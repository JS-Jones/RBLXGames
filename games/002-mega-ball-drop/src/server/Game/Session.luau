--!strict
--[[
	Game/Session: the headless pacing bot behind Test.session (owner: gameplay-engineer; contract §10, §11 test 12).
	TESTS ONLY. One fresh fake plays a first run on the fake Clock: pick up -> walk (simulated time) -> deck -> pour ->
	slam -> buy the next floor when affordable (saving for it once it's within SaveDrops drops) -> else upgrades (cheapest
	first, BUY MAX) -> repeat, from its top OWNED floor. Optional AFK training (Run / Lift only). rev 8: no Jump.
	Wall clock stays under o.wallMax (default 50 s; must-fix: < 60 s): it stops early and sets `truncated`.

	Session.run(Test, o) -> { unlockAt = { [floor]: min }, upgradeAt = { min }, supersizeAt = nil,
		trips = { [floor]: n }, tripSec = { [floor]: avg s }, jackpots, levelUps = { min }, newEvery (max gap s),
		minutes (simulated), wall (s), truncated }
	o = { minutes, seed?, walk = "anchors" | number (studs/s override)?, afkShare? (0..0.9), policy?, wallMax?,
	      ride? (default true: ride the slide down, the default way home; false = SKIP),
	      supersize? (default true: stop upgrading once Supersize is within SaveDrops drops' income, then prestige),
	      claim? (default true, rev 9: claim GOALS milestones after each trip; each claim is "something new"),
	      guide? (patch 4: follow the Game/Guide chain like a new player: after drop 1 train Strength at a Lift
	      station until Tutorial.GuideStrength, open UPGRADES when told) }
	patch 4 extra results: guideAt = { [step]: min first seen }, trainSec (s spent following "train")
	upgradeAt has one entry per LEVEL bought; supersizeAt = minutes at the first Supersize.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ctx = require(script.Parent.Ctx)
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Formula = require(Shared.Formula)
local Layout = require(Shared.Layout)

local Session = {}

Session.SaveDrops = 25
Session.FloorSaveDrops = 4 -- save for the next floor only when it's this many drops away (upgrades first otherwise)

local function walkSeconds(p: any, floor: number, o: any): number
	local _, speed = Ctx.sys.Players.levels(p)
	local ws = if type(o.walk) == "number" then o.walk else Formula.walkSpeed(speed)
	local studs = Config.Floors[floor].Y * 2.1
	if Layout.walk and Layout.route then
		local ok, w = pcall(Layout.walk, -1, floor)
		local ok2, route = pcall(Layout.route, -1, floor)
		if ok and ok2 and type(w) == "number" and type(route) == "table" and route[1] then
			local c = Layout.Pile.Center
			studs = w + Vector3.new(route[1].X - c.X, 0, route[1].Z - c.Z).Magnitude
		end
	end
	return studs / ws
end

function Session.run(T: any, o: { [string]: any }): { [string]: any }
	local wall0 = os.clock()
	local wallMax = o.wallMax or 50
	local minutes = o.minutes or 10
	T.start()
	local Balls = Ctx.sys.Balls
	if o.seed then
		Balls.seed(o.seed)
	end
	local h = T.addFake("Pacer")
	local p = T.P(h)
	local K = Ctx.Kit
	local t0 = Ctx.now()
	local res: { [string]: any } = { unlockAt = { [1] = 0 }, upgradeAt = {}, supersizeAt = nil, trips = {},
		tripSec = {}, jackpots = 0, levelUps = {}, newEvery = 0, truncated = false }
	local lastNew = 0
	local function mark(at: number)
		res.newEvery = math.max(res.newEvery, at - lastNew)
		lastNew = at
	end
	local lastYield = os.clock()
	local station = 0
	res.guideAt, res.trainSec = {}, 0
	local function noteGuide()
		local g = Ctx.sys.Guide.of(h)
		res.guideAt[g] = res.guideAt[g] or (Ctx.now() - t0) / 60
		return g
	end
	local lift = 0
	for i, st in Layout.Stations do
		if st.kind == "Lift" and lift == 0 then
			lift = i
		end
	end
	while Ctx.now() - t0 < minutes * 60 do
		if os.clock() - wall0 >= wallMax then
			res.truncated = true
			break
		end
		if os.clock() - lastYield > 2 then
			task.wait() -- the engine's no-yield script timeout (tests only)
			lastYield = os.clock()
		end
		local floor = Ctx.sys.Floors.owned(p)
		local tripStart = Ctx.now()
		K.Test.clearOutbox(h)
		T.pickUp(h)
		T.run(walkSeconds(p, floor, o), 0.5)
		local r = T.runTrip(h, floor, { policy = o.policy or "line", ride = o.ride ~= false })
		if r.error then
			T.run(1)
			continue
		end
		local sec = Ctx.now() - tripStart
		local n = res.trips[floor] or 0
		res.tripSec[floor] = ((res.tripSec[floor] or 0) * n + sec) / (n + 1)
		res.trips[floor] = n + 1
		if r.jackpot then
			res.jackpots += 1
		end
		local now = (Ctx.now() - t0)
		for _ in T.outbox(h, "LevelUp") do
			table.insert(res.levelUps, now / 60)
			mark(now)
		end
		-- patch 4: follow the guide chain (train Strength to 5 after drop 1; open UPGRADES when the arrow says so)
		if o.guide then
			local g = noteGuide()
			local guard2 = 0
			while g == "train" and lift > 0 and guard2 < 60 do
				guard2 += 1
				local tr = T.train(h, lift, 10)
				res.trainSec += 10
				if tr.stopped then
					break
				end
				g = noteGuide()
			end
			K.Test.remote(h, "Train", 0)
			if g == "upgrades" then
				T.guideSeen(h, "upgrades")
			end
			noteGuide()
			now = (Ctx.now() - t0)
		end
		-- rev 9 (GDD §2: a milestone counts as "something new"): claim every claimable GOALS milestone
		if o.claim ~= false then
			local Ms = Ctx.sys.Milestones
			for _ = 1, 8 do
				local claimed = false
				for _, row in Ms.rows(h) do
					if row.claimable and Ms.claim(p, row.track).ok then
						claimed = true
						res.claims = (res.claims or 0) + 1
						mark(now)
					end
				end
				if not claimed then
					break
				end
			end
		end
		-- floors: buy the next one when affordable; save for it once it's within SaveDrops drops of income
		local nextCost = Formula.floorCost(Ctx.sys.Floors.owned(p) + 1)
		local saving = false
		if nextCost then
			if K.Currency.balance(h) >= nextCost then
				local fr = T.buyFloor(h, Ctx.sys.Floors.owned(p) + 1)
				if fr.ok then
					res.unlockAt[fr.floor] = res.unlockAt[fr.floor] or now / 60
					mark(now)
				end
			end
			nextCost = Formula.floorCost(Ctx.sys.Floors.owned(p) + 1)
			saving = nextCost ~= nil and (nextCost - K.Currency.balance(h)) <= Session.FloorSaveDrops * math.max(1, r.total or 0)
		end
		-- Supersize: save once it's within SaveDrops drops of income, then prestige as soon as it's affordable
		local gd = Ctx.data(h)
		local ssCost = Formula.supersizeCost(gd.supersize or 0)
		saving = saving or (o.supersize ~= false and (ssCost - K.Currency.balance(h)) <= Session.SaveDrops * math.max(1, r.total or 0))
		if o.supersize ~= false and K.Currency.balance(h) >= ssCost then
			local sr = T.supersize(h, true)
			if sr.ok then
				res.supersizeAt = res.supersizeAt or now / 60
				res.supersizes = (res.supersizes or 0) + 1
				mark(now)
				if o.guide then
					noteGuide()
				end
			end
		end
		-- spend: the cheapest affordable upgrade first, BUY MAX, until nothing fits
		local guard = 0
		while guard < 20 and not saving do
			guard += 1
			local d = Ctx.data(h)
			local best, cost = nil, math.huge
			for _, id in Config.Upgrades.Order do
				local c = Formula.cost(id, d.upgrades[id] or 1)
				if c and c <= K.Currency.balance(h) and c < cost then
					best, cost = id, c
				end
			end
			if not best then
				break
			end
			local u = T.upgrade(h, best, 1000)
			if not u.ok then
				break
			end
			for _ = 1, math.max(1, u.bought or 1) do
				table.insert(res.upgradeAt, now / 60)
			end
			mark(now)
		end
		-- AFK share: rest at a station for afkShare of the play time
		local share = math.clamp(o.afkShare or 0, 0, 0.9)
		if share > 0 then
			local rest = sec * share / (1 - share)
			station = (station % #Layout.Stations) + 1
			if Layout.Stations[station].kind ~= "Run" and Layout.Stations[station].kind ~= "Lift" then
				station = 1
			end
			T.train(h, station, rest)
			K.Test.remote(h, "Train", 0)
		end
	end
	res.minutes = (Ctx.now() - t0) / 60
	res.wall = os.clock() - wall0
	return res
end

return Session
