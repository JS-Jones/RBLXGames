--!strict
-- 88_qa_longrun (qa-playtester, round 3, M2): the model pacing bot toward $1B / $1T in wall-limited SEGMENTS.
-- One task has 300 s, and a full run is far longer, so each segment restores a checkpoint (pads, veins, pack, tank,
-- platform, Cash, lifetime, stats, Kit goal counters / claims / daily), plays Game/Session's model policy (aims; the
-- real sim, mining, factory and walks on the fake Clock) through a proxy Test table that does not reset, claims every
-- claimable GOAL after each pour (a player taps the badge) and the Daily streak once, and prints
-- "LONGRUN {json}" (times are minutes since spawn) and "CHECKPOINT {json}" (the next segment's start).
-- SNAP = "" starts from a fresh spawn; on v46 one 200 s segment covers the whole run (spawn -> all 81 pads ->
-- $1T in hand, ~170 game minutes), so the chaining is only needed if the server gets slower. PRESTIGE > 0 starts a
-- fresh run at that rebirth level (run 2 = PRESTIGE 1: the rebirth costs $3T and every payout is x2).
-- QA band (GDD §2 + decisions.md 2026-12-18): Rebirth ($1T in hand) 110-140 min for the model bot; the Producer
-- retunes if a real run reaches $1T in under 100 min. 0 safety nets.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local HttpService = game:GetService("HttpService")
local World = require(SSS.Server.World) :: any
local Game = require(SSS.Server.Game) :: any
local Kit = require(RS.Lib.Kit.Server) :: any
local Session = require(SSS.Server.Game.Session) :: any
local Config = require(RS.Shared.Config) :: any
local Anchors = require(RS.Shared.Anchors) :: any
local T = Game.Test

local SNAP = [==[]==]
local WALL = 200
local PRESTIGE = 0

World.Build()
T.start()

local function setOf(list: { string }): { [string]: boolean }
	local t = {}
	for _, id in list do
		t[id] = true
	end
	return t
end

test("longrun segment: the model bot from the checkpoint, wall-limited", function()
	T.reset()
	local h = T.addFake("Bot", -777)
	local snap: any = if SNAP ~= "" then HttpService:JSONDecode(SNAP) else nil
	local m0 = 0
	if PRESTIGE > 0 then
		local store = Kit.Store.get(h)
		store.prestige = PRESTIGE
		store.game.tutorial = { intro = true, done = true, filled = true }
		h = T.rejoin(h)
		T.run(0.5)
	end
	if snap then
		local store = Kit.Store.get(h)
		local g = store.game
		g.pads = setOf(snap.pads)
		g.veins = snap.veins
		g.pack = snap.pack
		g.tank = snap.tank
		g.platform = snap.platform
		g.lifetime = snap.lifetime
		g.total = snap.total
		g.stats = snap.stats
		g.last10 = snap.last10
		g.tutorial = { intro = true, done = true, filled = true }
		store.coins = snap.balance
		store.best = snap.best
		store.counters = snap.counters
		store.miles = snap.miles
		if snap.daily then
			store.daily = snap.daily
		end
		m0 = snap.minutes
		h = T.rejoin(h)
		T.run(0.5)
	end
	local P = T.P(h)
	local g = T.data(h)
	local goalCash, dailyCash = 0, 0
	local GATE_OF = { area1 = "edge", area2 = "quarry", area3 = "cave", area4 = "magma", area5 = "diamond" }
	local atGate: { [string]: any } = {}
	local t0 = T.Ctx.now()
	local rebirthAt: number? = nil
	local goalAtRebirth = 0
	local function minutes(): number
		return m0 + (T.Ctx.now() - t0) / 60
	end
	-- Session notes the lifetime thresholds only after a manual pour; once the Cliff Belt pours for you the bot stops
	-- pouring by hand, so the thresholds (and the rebirth point) are sampled on every clock step instead
	local life0 = g.lifetime
	local at: { [string]: number } = {}
	local function sample()
		for _, th in { 1e3, 1e6, 1e9, 1e12 } do
			if th > life0 and at[tostring(th)] == nil and g.lifetime >= th then
				at[tostring(th)] = minutes()
			end
		end
		if rebirthAt == nil and g.pads.area5 and Kit.Currency.balance(h) >= Kit.Prestige.cost(Kit.Prestige.level(h)) then
			rebirthAt = minutes()
			goalAtRebirth = goalCash
		end
	end
	local function claimAll()
		for _, r in Kit.Milestones.rows(h) do
			if r.claimable then
				local ok, _, reward = Kit.Milestones.claim(h, r.id)
				if ok then
					goalCash += reward or 0
				end
			end
		end
		sample()
	end
	if not snap then
		local ok, _, reward = Kit.Daily.claim(h)
		if ok then
			dailyCash += reward or 0
		end
	end
	local proxy = setmetatable({
		reset = function() end,
		addFake = function()
			return h
		end,
		pour = function(hh: any, x: number?, maxSeconds: number?): any
			local s = T.pour(hh, x, maxSeconds)
			claimAll()
			return s
		end,
		buy = function(hh: any, id: string): (boolean, string?)
			local ok, why = T.buy(hh, id)
			local prev = GATE_OF[id]
			if ok and prev then
				-- round 4 (F4): rocks of the previous area used when its next gate is bought
				local total = 0
				for i in Anchors.Veins[prev] do
					local spec = Config.Areas[prev].veins[i]
					total += if spec then spec.rocks else 0
				end
				local used = total - T.sys.Mining.areaLeft(prev)
				atGate[prev] = { used = used, total = total, pct = math.floor(100 * used / math.max(1, total) + 0.5), min = math.floor(minutes() * 10) / 10 }
			end
			return ok, why
		end,
		run = function(seconds: number, dt: number?)
			T.run(seconds, dt)
			sample()
		end,
		load = function(hh: any): number
			local n = T.load(hh)
			claimAll()
			return n
		end,
	}, { __index = T })
	local r = Session.run(proxy, { minutes = if PRESTIGE > 0 then 120 else 140, seed = 5, policy = "model", wallMax = WALL })
	claimAll()
	local areas = {}
	for a, m in r.areaAt do
		areas[a] = m0 + m
	end
	local pads = {}
	for id, m in r.padAt do
		pads[id] = math.floor((m0 + m) * 10) / 10
	end
	local store = Kit.Store.get(h)
	local out = { from = m0, to = minutes(), wall = r.wall, truncated = r.truncated, lifetime = g.lifetime,
		balance = Kit.Currency.balance(h), lifetimeAt = at, areaAt = areas, rebirthAt = rebirthAt, nets = r.nets,
		drops = r.drops, rocksAtGate = atGate, goalCash = goalCash, goalAtRebirth = goalAtRebirth, dailyCash = dailyCash, gaps = r.gaps, rocks = r.rocks, pads = pads,
		owned = g.stats.pads }
	print("LONGRUN " .. HttpService:JSONEncode(out))
	local list = {}
	for id in g.pads do
		table.insert(list, id)
	end
	local cp = { minutes = minutes(), pads = list, veins = g.veins, pack = g.pack, tank = g.tank, platform = g.platform,
		lifetime = g.lifetime, total = g.total, stats = g.stats, last10 = g.last10, balance = Kit.Currency.balance(h),
		best = store.best, counters = store.counters, miles = store.miles, daily = store.daily }
	print("CHECKPOINT " .. HttpService:JSONEncode(cp))
	expect(r.nets == 0, "safety nets " .. r.nets)
	-- QA m-3 (round 4 regression): Session's own lifetime thresholds are sampled every step, so they match ours
	for th, m in r.lifetimeAt do
		local mine = at[tostring(th)]
		if mine then
			expect(math.abs((m0 + m) - mine) <= 1, ("Session lifetimeAt[%s] %.1f vs sampled %.1f"):format(tostring(th), m0 + m, mine))
		end
	end
	if not snap and PRESTIGE == 0 then
		expect(rebirthAt ~= nil, "the model bot reaches Rebirth")
		expect(rebirthAt and rebirthAt >= 100 and rebirthAt <= 140, ("Rebirth at %s min (band 110-140; < 100 = retune)"):format(tostring(rebirthAt)))
	end
	expect(#T.Ctx.errors == 0, "errors: " .. table.concat(T.Ctx.errors, " | "))
end)
