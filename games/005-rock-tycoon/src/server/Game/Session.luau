--!strict
--[[
	Game/Session: the headless pacing bot behind Test.session (owner: gameplay-engineer; contract §9). TESTS ONLY.
	One fresh fake plays on the fake Clock like GDD §12's model: buy affordable visible pads (model: cheapest first;
	careless: a random affordable one), drop everything it carries or finds on the platform (aim = the best lane;
	careless never aims), load the tank, and mine the most valuable rock it can reach (the newest area first) until the
	backpack is full, then trek home. Walking takes Layout.walk / WalkSpeed (areas: Anchors.Areas[area].walk), spent as
	real game time (the factory keeps working). The real sim runs every drop.

	Session.run(Test, o) -> { lifetimeAt = { [threshold]: min }, padAt = { [id]: min }, areaAt = { [area]: min },
		gaps = { median, longest } (s between purchases), nets, rocks = { [area]: { mined, total } }, drops, minutes,
		wall, truncated, pads }
	o = { minutes, seed?, policy = "model" | "careless" | "worst" (M1 gate #1: every Gear/Factory pad before any
	      income pad, never aims), aim? (default: model aims), wallMax? (s, default 110),
	      stopAt? (pad id: stop once bought), auto? (default true: turn the Cliff Belt's AUTO on once bought, as the
	      economy model-aim bot does; the game's default is OFF; false = keep hand-pouring) }
]]

local Ctx = require(script.Parent.Ctx)

local Kit = Ctx.Kit
local Config = Ctx.Config
local Formula = Ctx.Formula
local Layout = Ctx.Layout
local Anchors = Ctx.Anchors

local Session = {}

local THRESH = { 1e3, 1e6, 1e9, 1e12 }
local NON_INCOME = { Gear = true, Factory = true }

function Session.run(Test: any, o: any): any
	Test.reset()
	local h = Test.addFake("Bot", -777)
	local P = Test.P(h)
	local g = Test.data(h)
	local rng = Random.new(o.seed or 1)
	local careless = o.policy == "careless" or o.policy == "worst"
	local worst = o.policy == "worst"
	local aim = if o.aim ~= nil then o.aim else not careless
	local t0 = Ctx.now()
	local wall0 = os.clock()
	local wallMax = o.wallMax or 110
	local res: any = { lifetimeAt = {}, padAt = {}, areaAt = {}, nets = 0, rocks = {}, drops = 0, truncated = false, pads = 0 }
	local buyTimes = {}
	local where = "core"

	local yieldAt = os.clock()
	local function breathe()
		-- the Luau execution sandbox kills a script that never yields
		if os.clock() - yieldAt > 0.5 then
			task.wait()
			yieldAt = os.clock()
		end
	end

	local function minutes(): number
		return (Ctx.now() - t0) / 60
	end

	local function note()
		for _, th in THRESH do
			if res.lifetimeAt[th] == nil and g.lifetime >= th then
				res.lifetimeAt[th] = minutes()
			end
		end
	end

	local function spend(seconds: number)
		if seconds > 0 then
			Test.run(seconds, 0.5)
		end
		note() -- QA m-3: Cliff Belt and elemental income count too, not only hand pours
		breathe()
	end

	-- QA m-5: the real trek home = from this vein back to the area's first vein, then the route to the tank
	local function homeWalk(): number
		local first = Anchors.Veins[where] and Anchors.Veins[where][1]
		local extra = if first and P.vpos then Layout.walk(P.vpos, first.pos) else 0
		return Layout.areaWalk(where) + extra
	end

	local function walkCore(spot: Vector3)
		local from = P.vpos
		if where ~= "core" then
			spend(homeWalk() / P.d.walk)
			where = "core"
			from = Anchors.Tank
		end
		spend(Layout.walk(from, spot) / P.d.walk)
		Test.moveTo(h, spot)
	end

	local function buyAll(): boolean
		local any = false
		for _ = 1, 40 do
			local bal = Kit.Currency.balance(h)
			local can = {}
			local vis = Test.sys.Pads.visible(P)
			local holdIncome = false
			if worst then
				-- M1 gate #1: every non-income pad (Gear, Factory) before ANY income pad, even if it must save for it
				for _, id in vis do
					if NON_INCOME[Config.PadById[id].chain] then
						holdIncome = true
					end
				end
			end
			for _, id in vis do
				local def = Config.PadById[id]
				if def.price <= bal and not (holdIncome and not NON_INCOME[def.chain]) then
					table.insert(can, id)
				end
			end
			if #can == 0 then
				break
			end
			local pick = can[1]
			if careless and not worst then
				pick = can[rng:NextInteger(1, #can)]
			else
				for _, id in can do
					if Config.PadById[id].price < Config.PadById[pick].price then
						pick = id
					end
				end
			end
			walkCore(Test.spot("pad:" .. pick))
			local ok = Test.buy(h, pick)
			if not ok then
				Test.run(1, 0.5) -- the 2/s rate limit
				ok = Test.buy(h, pick)
			end
			if ok then
				any = true
				res.padAt[pick] = minutes()
				table.insert(buyTimes, Ctx.now())
				local e = Config.PadById[pick].effect
				if e.area then
					res.areaAt[e.area] = minutes()
				end
				if e.autobelt and o.auto ~= false then
					Test.sys.AutoDrop.set(P, true) -- the Cliff Belt starts OFF; the model player turns AUTO on
				end
				if o.stopAt == pick then
					return true
				end
			end
		end
		return any
	end

	local function dropAll()
		local count = Formula.runsCount(g.platform)
		if count > 0 then
			walkCore(Test.spot("platform"))
			Test.grab(h)
		end
		if Formula.runsCount(P.carry) <= 0 then
			return
		end
		local x = 0
		if aim then
			local r = Test.measure(Test.sys.Board.current(P))
			x = r.bestX
		else
			x = rng:NextNumber(Config.Drop.XMin, Config.Drop.XMax)
		end
		walkCore(Vector3.new(x, Anchors.Ledge.y + 3, 3))
		Test.pour(h, x, 90)
		res.drops += 1
		note()
	end

	-- the best vein: the most valuable tier you can mine with rocks left; then the nearest area
	local function bestVein(): (string?, string?)
		local bestId, bestArea, bestV, bestWalk = nil, nil, -1, math.huge
		for area, open in P.d.areas do
			if not open then
				continue
			end
			for _, e in (Anchors.Veins[area] or {}) do
				local spec = Test.sys.Mining.spec(e.id)
				if spec and Test.sys.Mining.left(e.id) > 0 and Formula.canMine(spec.tier, P.d.pickaxe) then
					local v = Config.Rocks[spec.tier].value
					local w = Layout.areaWalk(area)
					if v > bestV or (v == bestV and w < bestWalk) then
						bestId, bestArea, bestV, bestWalk = e.id, area, v, w
					end
				end
			end
		end
		return bestId, bestArea
	end

	local function mineTrip(): boolean
		local id, area = bestVein()
		if not (id and area) then
			return false
		end
		if where ~= area then
			if where ~= "core" then
				spend(homeWalk() / P.d.walk)
			end
			spend(Layout.areaWalk(area) / P.d.walk)
			where = area
		end
		local guard = 0
		while #g.pack < P.d.pack and guard < 60 do
			guard += 1
			local vid = bestVein()
			if not vid then
				break
			end
			local e = Anchors.vein(vid)
			if P.vpos then
				spend(Layout.walk(P.vpos, e.pos) / P.d.walk)
			end
			local spec = Test.sys.Mining.spec(vid)
			local need = (P.d.pack - #g.pack) * Formula.hits(spec.tier, P.d.pickaxe) * P.d.swing + 1
			Test.mine(h, vid, need)
		end
		walkCore(Test.spot("tank"))
		Test.load(h)
		return true
	end

	while minutes() < o.minutes do
		breathe()
		if os.clock() - wall0 > wallMax then
			res.truncated = true
			break
		end
		if buyAll() and o.stopAt and g.pads[o.stopAt] then
			break
		end
		if Formula.runsCount(g.platform) > 0 or Formula.runsCount(P.carry) > 0 then
			dropAll()
		elseif #g.pack > 0 and P.d.tank > #g.tank then
			walkCore(Test.spot("tank"))
			Test.load(h)
		elseif not (#g.pack < P.d.pack and mineTrip()) then
			-- wait for the factory (the safety net fires on its own when everything is empty)
			spend(3)
		end
	end
	table.sort(buyTimes)
	local gaps = {}
	local prev = t0
	for _, t in buyTimes do
		table.insert(gaps, t - prev)
		prev = t
	end
	table.sort(gaps)
	res.gaps = { median = if #gaps > 0 then gaps[math.max(1, #gaps // 2)] else 0, longest = if #gaps > 0 then gaps[#gaps] else 0 }
	res.nets = g.stats.nets
	for area, list in Anchors.Veins do
		local total = 0
		for i in list do
			local spec = Config.Areas[area].veins[i]
			total += if spec then spec.rocks else 0
		end
		res.rocks[area] = { mined = total - Test.sys.Mining.areaLeft(area), total = total }
	end
	res.minutes = minutes()
	res.wall = os.clock() - wall0
	res.pads = g.stats.pads
	res.lifetime = g.lifetime
	return res
end

return Session
