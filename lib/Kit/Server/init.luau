--!strict
--[[
	Lib.Kit.Server: the Standard Game Kit, server side. Configure it, don't rebuild it.

	local Kit = require(ReplicatedStorage.Lib.Kit.Server)
	Kit.Start(cfg)          idempotent. Order: Handles -> Store -> Net -> features -> Rounds -> player hooks.
	cfg = {
		storeName = "MyGame_v1", saveDefaults = { ... }?        -- ONE saved blob (see Store); game keys under data.game
		saveOptions = { sessionLock = true, loadFail = "kick" }?  -- opt-in Lib.Data session lock + parallel shutdown
		remotes = { Click = { kind = "event", args = { "id" }, perSec = 8, burst = 12 } }?   -- see Net
		rounds = { lobby, countdown, roundTime, results, minPlayers, entry, earlyEnd, lateJoin, lateJoinUntil } | false?
		  false (K7): no round loop, no KitPhase attributes, no payouts or podium from rounds (persistent worlds)
		lives = { perRound = 3, loseOnDeath = false }?
		score = { leaderstats = { "Score", "Lives", "Best" }, labels = { Coins = "Crumbs" }?,
		          top = { store, size, refresh, writeEvery } | false }?   -- leaderstats may also list "Wins" (d.wins)
		currency = { name, perPoint, minimum, winBonus, maxPerRound,
		             won = fn(h, reason, entry) -> boolean?, qualifies = fn(h) -> boolean? }?
		  won (K1): decides the Winner line, d.wins and the "wins" count (nil = rank 1 with score > 0);
		  qualifies: false skips the Minimum line. Both run in the payout loop BEFORE hooks.onRoundEnd.
		  boost (K5): fn(h) -> number (e.g. Kit.boost): a "Boost" line after the cap; nil = no line.
		shop = { items, starter, onEquip?, onAbility?, abilityNeedsRound? }?          -- nil = no shop
		collection = { tiers, items, slots, onEquip? }?                               -- nil = off
		podium = { anchor, spacing, heights, avatars } | false                        -- default on ("PodiumAnchor")
		daily = { streak, perDay, pool }?                                             -- nil = off
		social = { percentPerFriend, cap }?                                           -- nil = off
		nextGoal = { sources }?
		-- Kit v2 (each nil = off; full settings in each module's header):
		robux = { products, passes, receiptStore, ledger, passRetry, quoteTtl }?    -- Kit.Robux
		offers = { starter?, deal?, afford? }?                                       -- Kit.Offers (needs robux)
		milestones = { tracks }?   prestige = { base, growth, bonus, reset, busy }?
		stations = { kinds, reach, canStart }?   events = { order, length, gap, hype }?
		invites = { gift, reward, stay, acts, actStat, ... }?   boards = { boards, size, refresh, writeEvery }?
		hooks = { onJoin(h), onLeave(h), onCharacter(h, char), onRoundStart(handles), onEnter(h, late),
		          onRoundTick(dt, elapsed), onRoundEnd(ranking, reason), onOut(h) }?
		manual = false          -- true: no Heartbeat stepping and no live loops (Kit.Test.start sets it)
	}
	Modules (each has its own API header): Kit.Clock, Kit.Hooks, Kit.Handles, Kit.Store, Kit.Net, Kit.RateLimit,
	Kit.Rounds, Kit.Lives, Kit.Score, Kit.Currency, Kit.Shop, Kit.Collection, Kit.Rarity, Kit.Podium, Kit.Daily,
	Kit.Social, Kit.NextGoal; Kit.Protocol (Lib.Kit.Shared.Protocol, the wire format).
	Kit v2 modules: Kit.Robux, Kit.Offers, Kit.Milestones, Kit.Prestige, Kit.Stations, Kit.Events, Kit.Invites,
	Kit.Boards, Kit.Announce (always on; needs no settings).
	Kit.count(h, stat, amount, mode?)   one call feeds Daily challenges AND lifetime counters (Milestones, Invites).
	                        The kit counts "rounds", "wins", "score" (max) and "coins" itself.
	Kit.boost(h): number    the stacked earn multiplier: Prestige.mult x Robux.passMult x Offers.boostMult x
	                        (1 + Social.bonusPercent / 100) (friends + invites) x Events.feverMult(feverMult)
	                        when cfg.events.feverMult is set. Games multiply their own payouts by it.
	Kit.state(h): State     the per-player State payload (also pushed as KitEvent State when it changes)
	Kit.catalog(): Catalog  what the Sync action returns as data
	Kit.started(): boolean
	Kit.bindEntryPad(part)  touching it (a real player's character) runs the Enter action (rate limited); a
	                        ProximityPrompt with attribute KitAction = "Play" | "Enter" | "PlayAgain" | "ClaimDaily"
	                        | "SitOut" anywhere runs that action automatically (other KitAction values are UI-only)

	Kit.Test (headless QA; NO players and NO task.wait needed):
		Test.start(cfg)                    Kit.Start with manual = true and a fake Clock
		Test.reset()                       drops every fake, the memory saves, the round, boards, stats, podium
		Test.addFake(name?, id?): Handle   a loaded, joined fake (id < 0; reuse an id to "rejoin" with its saves)
		Test.removeFake(h)                 leave path: commits best, saves to the memory backend, forgets it
		Test.step(dt = 0.1)                advances the Clock and the rounds once (also flushes State pushes)
		Test.run(seconds, dt = 0.1)        Test.toPhase(phase, maxSeconds = 120): boolean
		Test.simulateRound(maxSeconds = 900, dt = 0.25): ({ [id]: Results }, reason)  runs until one round ends
		Test.endRound(reason?)             ends the running round on the next step (then steps once)
		Test.action(h, action, a?, b?): ActionResult   the exact KitAction path
		Test.remote(h, name, ...): (boolean, any)      the exact inbound path of any remote
		Test.outbox(h, eventName?): { payload }        Test.clearOutbox(h)
		Test.results(h): Results?          Test.lastReason(): string?    Test.flush()    Test.state(h)
]]
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")

assert(RunService:IsServer(), "Lib.Kit.Server is server-only")

local Clock = require(script.Clock)
local Hooks = require(script.Hooks)
local Handles = require(script.Handles)
local Store = require(script.Store)
local RateLimit = require(script.RateLimit)
local Net = require(script.Net)
local Rounds = require(script.Rounds)
local Lives = require(script.Lives)
local Score = require(script.Score)
local Currency = require(script.Currency)
local Shop = require(script.Shop)
local Rarity = require(script.Rarity)
local Collection = require(script.Collection)
local Podium = require(script.Podium)
local Daily = require(script.Daily)
local Social = require(script.Social)
local NextGoal = require(script.NextGoal)
local Robux = require(script.Robux)
local Offers = require(script.Offers)
local Milestones = require(script.Milestones)
local Prestige = require(script.Prestige)
local Stations = require(script.Stations)
local Events = require(script.Events)
local Invites = require(script.Invites)
local Boards = require(script.Boards)
local Announce = require(script.Announce)
local Protocol = require(script.Parent.Shared.Protocol)

export type Handle = Handles.Handle
export type ShopItem = Shop.Item
export type ActionResult = Net.ActionResult

local Kit = {}
Kit.Clock = Clock
Kit.Hooks = Hooks
Kit.Handles = Handles
Kit.Store = Store
Kit.RateLimit = RateLimit
Kit.Net = Net
Kit.Rounds = Rounds
Kit.Lives = Lives
Kit.Score = Score
Kit.Currency = Currency
Kit.Shop = Shop
Kit.Rarity = Rarity
Kit.Collection = Collection
Kit.Podium = Podium
Kit.Daily = Daily
Kit.Social = Social
Kit.NextGoal = NextGoal
Kit.Robux = Robux
Kit.Offers = Offers
Kit.Milestones = Milestones
Kit.Prestige = Prestige
Kit.Stations = Stations
Kit.Events = Events
Kit.Invites = Invites
Kit.Boards = Boards
Kit.Announce = Announce
Kit.Protocol = Protocol

local A = Protocol.Attr
local E = Protocol.Events
local ACT = Protocol.Actions

local started = false
local cfg: { [string]: any } = {}
local userHooks: { [string]: any } = {}
local dirty: { [Handle]: boolean } = {}
local lastResults: { [number]: any } = {}
local lastReason: string? = nil
local boardAcc = 0

local function callHook(name: string, ...: any)
	local fn = userHooks[name]
	if fn then
		local ok, err = pcall(fn, ...)
		if not ok then
			warn("[Kit] hook " .. name .. " error: " .. tostring(err))
		end
	end
end

function Kit.started(): boolean
	return started
end

function Kit.count(h: Handle, stat: string, amount: number, mode: string?)
	Daily.count(h, stat, amount, mode)
	Milestones.count(h, stat, amount, mode)
end

function Kit.boost(h: Handle): number
	local b = Prestige.mult(h) * Robux.passMult(h) * Offers.boostMult(h) * (1 + Social.bonusPercent(h) / 100)
	local ev = cfg.events
	if ev and ev.feverMult then
		b *= Events.feverMult(ev.feverMult)
	end
	return b
end

function Kit.state(h: Handle): { [string]: any }
	local d = Store.get(h)
	return {
		robux = if Robux.enabled() then Robux.view(h) else nil,
		offers = if Offers.enabled() then Offers.view(h) else nil,
		miles = if Milestones.enabled() then Milestones.view(h) else nil,
		prestige = if Prestige.enabled() then Prestige.preview(h) else nil,
		coins = Currency.balance(h),
		best = Score.best(h),
		rounds = if d then d.rounds or 0 else 0,
		wins = if d then d.wins or 0 else 0,
		shop = if Shop.enabled() then Shop.view(h) else nil,
		coll = if Collection.enabled() then Collection.view(h) else nil,
		daily = if Daily.enabled() then Daily.view(h) else nil,
		inRound = Rounds.inRound(h),
		queued = h.attrs[A.Queued] == true,
	}
end

function Kit.catalog(): { [string]: any }
	local r = cfg.rounds or {}
	return {
		currency = Currency.name(),
		shop = Shop.catalog(),
		collection = Collection.catalog(),
		lives = Lives.perRound(),
		roundTime = r.roundTime or 300,
		countdown = r.countdown or 5,
		entry = r.entry or "auto",
		daily = if Daily.enabled() then { streak = Daily.rewards() } else nil,
		robux = if Robux.enabled() then Robux.catalog() else nil,
	}
end

local function flushDirty()
	for h in dirty do
		dirty[h] = nil
		if h.present and Store.isLoaded(h) then
			Net.send(h, E.State, Kit.state(h))
		end
	end
end

local function step(dt: number)
	Rounds.Step(dt)
	if Robux.enabled() then
		Robux.step(dt)
	end
	if Offers.enabled() then
		Offers.step(dt)
	end
	if Stations.enabled() then
		Stations.step(dt)
	end
	Events.step(dt)
	Invites.step(dt)
	Boards.step(dt)
	boardAcc += dt
	if boardAcc >= 0.5 then
		boardAcc = 0
		Score.flush()
	end
	flushDirty()
end

local function roundStartPayload(late: boolean): { [string]: any }
	local r = cfg.rounds or {}
	return { round = Rounds.number(), lives = Lives.perRound(), roundTime = r.roundTime or 300, late = late }
end

local function onRoundStart(list: { Handle })
	Score.beginRound()
	Lives.resetRound()
	for _, h in list do
		Lives.enter(h)
		Score.enter(h)
		Net.send(h, E.RoundStart, roundStartPayload(false))
	end
	callHook("onRoundStart", list)
end

local function onEnter(h: Handle, late: boolean)
	Lives.enter(h)
	Score.enter(h)
	Net.send(h, E.RoundStart, roundStartPayload(late))
	callHook("onEnter", h, late)
end

local function onRoundEnd(reason: string, entered: { Handle })
	lastReason = reason
	table.clear(lastResults)
	local bestBefore: { [number]: number } = {}
	for _, h in entered do
		bestBefore[h.id] = Score.best(h)
	end
	local ranking = Score.endRound()
	local top: { any } = {}
	for i = 1, math.min(10, #ranking) do
		local e = ranking[i]
		table.insert(top, { id = e.id, name = e.name, score = e.score, rank = e.rank })
	end
	local first = ranking[1]
	local winner = if first and first.score > 0 then { id = first.id, name = first.name, score = first.score } else nil
	if cfg.podium ~= false and #ranking > 0 then
		local podiumList = {}
		for i = 1, math.min(3, #ranking) do
			table.insert(podiumList, ranking[i])
		end
		Podium.show(podiumList)
	end
	local rankOf: { [number]: any } = {}
	for _, e in ranking do
		rankOf[e.id] = e
	end
	for _, h in Handles.all() do
		local e = rankOf[h.id]
		local payload: { [string]: any } = {
			round = Rounds.number(),
			reason = reason,
			ranking = top,
			winner = winner,
		}
		if e and Store.isLoaded(h) then
			-- K1: an optional game-decided win (team games); nil keeps the default "rank 1 with score > 0"
			local cur = cfg.currency or {}
			local wonFn = cur.won
			local won = winner ~= nil and winner.id == h.id
			local wonCtx: boolean? = nil
			if type(wonFn) == "function" then
				local okW, w = pcall(wonFn, h, reason, e)
				won = okW and w == true
				wonCtx = won
			end
			local qualifies: boolean? = nil
			if type(cur.qualifies) == "function" then
				local okQ, q = pcall(cur.qualifies, h)
				qualifies = not okQ or q ~= false
			end
			local boost: number? = nil
			if type(cur.boost) == "function" then
				local okB, b = pcall(cur.boost, h)
				boost = if okB and type(b) == "number" then b else nil
			end
			local lines, total = Currency.payout({
				score = e.score,
				rank = e.rank,
				players = #ranking,
				friendPct = Social.bonusPercent(h),
				won = wonCtx,
				qualifies = qualifies,
				boost = boost,
			})
			Currency.credit(h, total, "Round")
			Store.update(h, function(d)
				d.rounds = (d.rounds or 0) + 1
				if won then
					d.wins = (d.wins or 0) + 1
				end
			end)
			Handles.setStat(h, "Wins", (Store.get(h) or {}).wins or 0)
			Kit.count(h, "rounds", 1)
			Kit.count(h, "score", e.score, "max")
			Kit.count(h, "coins", total)
			if won then
				Kit.count(h, "wins", 1)
			end
			local best = Score.best(h)
			payload.you = {
				rank = e.rank,
				score = e.score,
				best = best,
				newBest = best > (bestBefore[h.id] or 0) and e.score == best,
				won = won,
			}
			payload.coins = { lines = lines, total = total, balance = Currency.balance(h) }
			payload.nextGoal = NextGoal.pick(h, { score = e.score })
			Store.save(h)
			dirty[h] = true
		else
			payload.nextGoal = NextGoal.pick(h, { score = 0 })
		end
		lastResults[h.id] = payload
		Net.send(h, E.Results, payload)
	end
	Score.flush()
	callHook("onRoundEnd", ranking, reason)
	Hooks.fire("RoundEnd", ranking, reason)
end

local function join(h: Handle)
	Currency.publish(h)
	Handles.setStat(h, "Wins", (Store.get(h) or {}).wins or 0)
	Score.publish(h)
	Lives.publish(h)
	Shop.onJoin(h)
	Collection.publish(h)
	Daily.onJoin(h)
	Social.onJoin(h)
	if h.attrs[A.Queued] == nil then
		Handles.setAttr(h, A.Queued, (cfg.rounds or {}).entry ~= "queue")
	end
	Handles.setAttr(h, A.InRound, false)
	Handles.setAttr(h, A.Loaded, true)
	if Rounds.wasEntered(h) or (Rounds.isPlaying() and h.attrs[A.Queued] == true) then
		Rounds.enter(h)
	end
	if not h.fake then
		Shop.apply(h)
	end
	dirty[h] = true
	callHook("onJoin", h)
	Hooks.fire("Join", h)
end

local function leave(h: Handle)
	Score.commitBest(h, true)
	callHook("onLeave", h)
	Hooks.fire("Leave", h)
	Handles.remove(h)
	dirty[h] = nil
	Social.onLeave(h)
	Score.markBoardDirty()
	Rounds.checkEarlyEnd()
end

local function onCharacter(h: Handle, char: Model)
	Hooks.fire("Character", h, char)
	callHook("onCharacter", h, char)
	task.spawn(function()
		local root = char:WaitForChild("HumanoidRootPart", 10)
		if root and h.present and Store.isLoaded(h) then
			Shop.apply(h)
		end
		local lv = cfg.lives or {}
		if lv.loseOnDeath then
			local hum = char:WaitForChild("Humanoid", 10)
			if hum and hum:IsA("Humanoid") then
				hum.Died:Connect(function()
					if Rounds.inRound(h) then
						Lives.lose(h, "death:" .. tostring(char:GetDebugId()))
					end
				end)
			end
		end
	end)
end

local function onPlayerAdded(p: Player)
	local h = Handles.fromPlayer(p)
	p.CharacterAdded:Connect(function(char)
		local cur = Handles.of(p)
		if cur then
			onCharacter(cur, char)
		end
	end)
	if p.Character then
		onCharacter(h, p.Character)
	end
end

local function defineActions()
	Net.action(ACT.Sync, { args = {}, perSec = 1, burst = 3 }, function(_h)
		return true, Kit.catalog()
	end)
	Net.action(ACT.Buy, { args = { "id" }, perSec = 3, burst = 6 }, function(h, id)
		local ok, reason = Shop.buy(h, id)
		if not ok and reason == "funds" and Offers.enabled() then
			-- the player's own Buy click: Offers applies every guardrail, then may offer the smallest covering pack
			local o = Offers.cantAfford(h, "shop:" .. tostring(id))
			if o.ok then
				Net.send(h, "Offer", o)
			end
		end
		return ok, reason
	end)
	Net.action(ACT.Equip, { args = { "id" }, perSec = 4, burst = 8 }, function(h, id)
		return Shop.equip(h, id)
	end)
	-- the kind is checked by Shop.unequip (skin / trail / ability + any game kinds from shop.kinds)
	Net.action(ACT.Unequip, { args = { { t = "str", len = 16 } }, perSec = 4, burst = 8 }, function(h, kind)
		return Shop.unequip(h, kind)
	end)
	Net.action(ACT.CollectEquip, { args = { { t = "int", min = 1, max = 16 }, { t = "str", len = 64 } }, perSec = 4, burst = 8 }, function(h, slot, id)
		return Collection.equip(h, slot, id)
	end)
	Net.action(ACT.ClaimDaily, { args = {}, perSec = 1, burst = 3 }, function(h)
		local ok, reason, reward = Daily.claim(h)
		if ok then
			return true, { reward = reward }
		end
		return false, reason
	end)
	local function enter(h: Handle)
		local ok, info = Rounds.enter(h)
		if not ok then
			return false, info
		end
		return true, { next = info == "next" }
	end
	Net.action(ACT.Enter, { args = {}, perSec = 2, burst = 4 }, enter)
	Net.action(ACT.PlayAgain, { args = {}, perSec = 2, burst = 4 }, enter)
	Net.action(ACT.SitOut, { args = {}, perSec = 2, burst = 4 }, function(h)
		Rounds.setQueued(h, false)
		return true, nil
	end)
	Net.action(ACT.UseAbility, { args = {}, perSec = 2, burst = 3 }, function(h)
		if Lives.isOut(h) then
			return false, "out"
		end
		local ok, reason, readyAt = Shop.useAbility(h, Rounds.inRound(h))
		if ok then
			Net.send(h, E.Ability, { id = Shop.equipped(h, "ability"), readyAt = readyAt })
			return true, { readyAt = readyAt }
		end
		return false, reason
	end)
end

function Kit.Start(config: { [string]: any })
	if started then
		return
	end
	started = true
	cfg = config
	userHooks = config.hooks or {}
	-- Handles + Store
	Score.Start({
		leaderstats = (config.score or {}).leaderstats,
		labels = (config.score or {}).labels,
		top = (config.score or {}).top,
		live = not config.manual,
	})
	Store.Start(config.storeName or "KitGame_v1", config.saveDefaults, config.saveOptions)
	Store.onLoaded(function(h)
		join(h)
	end)
	Store.onLeaving(function(h)
		leave(h)
	end)
	-- Net
	for name, spec in config.remotes or {} do
		Net.define(name, spec)
	end
	defineActions()
	Net.setStateBuilder(Kit.state)
	Net.Start()
	-- Features
	Lives.Start(config.lives)
	Currency.Start(config.currency)
	if config.shop then
		Shop.Start(config.shop)
	end
	if config.collection then
		Collection.Start(config.collection)
	end
	if config.podium ~= false then
		Podium.Start(config.podium)
	end
	if config.daily then
		Daily.Start(config.daily)
	end
	if config.social then
		Social.Start(config.social)
	end
	NextGoal.Start(config.nextGoal)
	-- Kit v2 (Net.action works after Net.Start; only Net.define must come before it)
	local v2opts = { manual = config.manual == true }
	if config.robux then
		Robux.Start(config.robux, v2opts)
	end
	if config.offers then
		Offers.Start(config.offers, v2opts)
	end
	if config.milestones then
		Milestones.Start(config.milestones)
	end
	if config.prestige then
		Prestige.Start(config.prestige)
	end
	if config.stations then
		Stations.Start(config.stations, v2opts)
	end
	if config.events then
		Events.Start(config.events)
	end
	if config.invites then
		Invites.Start(config.invites, v2opts)
	end
	if config.boards then
		Boards.Start(config.boards, v2opts)
	end
	Hooks.on("Dirty", function(h: Handle)
		dirty[h] = true
	end)
	Hooks.on("LifeLost", function()
		Score.markBoardDirty()
	end)
	Hooks.on("Out", function(h: Handle)
		callHook("onOut", h)
	end)
	Hooks.on("RoundTick", function(dt: number, elapsed: number)
		callHook("onRoundTick", dt, elapsed)
	end)
	-- Rounds (K7: rounds = false runs no round loop at all: persistent-world games)
	if config.rounds ~= false then
		Rounds.Start(config.rounds or {}, {
			onStart = onRoundStart,
			onEnter = onEnter,
			onEnd = onRoundEnd,
			isOut = Lives.isOut,
		})
	end
	-- Player hooks
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, p in Players:GetPlayers() do
		onPlayerAdded(p)
	end
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, player: Player)
		local action = prompt:GetAttribute("KitAction")
		local h = Handles.of(player)
		if action == "Play" then
			action = ACT.Enter
		end
		if h and (action == ACT.Enter or action == ACT.PlayAgain or action == ACT.ClaimDaily or action == ACT.SitOut) then
			Net.runAction(h, action, nil, nil)
		end
	end)
	if not config.manual then
		RunService.Heartbeat:Connect(step)
	end
end

function Kit.bindEntryPad(pad: BasePart)
	pad.Touched:Connect(function(hit: BasePart)
		local char = hit:FindFirstAncestorOfClass("Model")
		local p = if char then Players:GetPlayerFromCharacter(char) else nil
		local h = if p then Handles.of(p) else nil
		local wants = h ~= nil and (h.attrs[A.Queued] ~= true or (Rounds.isPlaying() and not Rounds.inRound(h)))
		if h and wants and RateLimit.allow(h.id, "pad", 1, 1) then
			Net.runAction(h, ACT.Enter, nil, nil)
		end
	end)
end

-- Test hooks -------------------------------------------------------------------------------------------------
local Test = {}
Kit.Test = Test

function Test.start(config: { [string]: any })
	if not Clock.isFake() then
		Clock.useFake()
	end
	local c = table.clone(config)
	c.manual = true
	Kit.Start(c)
end

function Test.addFake(name: string?, id: number?): Handle
	local h = Handles.fake(name, id)
	h.present = true
	Store.loadFake(h)
	return h
end

function Test.removeFake(h: Handle)
	Store.releaseFake(h)
	Handles.remove(h)
end

function Test.reset()
	for _, h in Handles.all() do
		if h.fake then
			Test.removeFake(h)
		end
	end
	Handles.removeFakes()
	Store.resetMemory()
	Clock.useFake()
	Rounds.reset()
	Lives.resetRound()
	Score.resetAll()
	RateLimit.reset()
	Net.resetStats()
	Podium.clear()
	Social.reset()
	Robux.reset()
	Offers.reset()
	Stations.reset()
	Events.reset()
	Invites.reset()
	Boards.reset()
	Announce.reset()
	table.clear(dirty)
	table.clear(lastResults)
	lastReason = nil
	boardAcc = 0
end

function Test.step(dt: number?)
	local d = dt or 0.1
	Clock.advance(d)
	step(d)
end

function Test.run(seconds: number, dt: number?)
	local d = dt or 0.1
	local t = 0
	while t < seconds - 1e-9 do
		Test.step(d)
		t += d
	end
end

function Test.toPhase(phase: string, maxSeconds: number?, dt: number?): boolean
	local d = dt or 0.1
	local t = 0
	local limit = maxSeconds or 120
	while Rounds.phase() ~= phase and t < limit do
		Test.step(d)
		t += d
	end
	return Rounds.phase() == phase
end

function Test.simulateRound(maxSeconds: number?, dt: number?): ({ [number]: any }?, string?)
	local d = dt or 0.25
	local limit = maxSeconds or 900
	local target = Rounds.finished() + 1
	local t = 0
	while Rounds.finished() < target and t < limit do
		Test.step(d)
		t += d
	end
	if Rounds.finished() < target then
		return nil, "simulation-timeout"
	end
	return table.clone(lastResults), lastReason
end

function Test.endRound(reason: string?)
	Rounds.endNow(reason)
	Test.step(0.1)
end

function Test.action(h: Handle, action: any, a: any?, b: any?): Net.ActionResult
	return Net.runAction(h, action, a, b)
end

function Test.remote(h: Handle, name: string, ...: any): (boolean, any)
	return Net.handle(h, name, ...)
end

function Test.outbox(h: Handle, eventName: string?): { any }
	local out = {}
	for _, m in h.outbox do
		if eventName == nil or m.name == eventName then
			table.insert(out, m.payload)
		end
	end
	return out
end

function Test.clearOutbox(h: Handle)
	table.clear(h.outbox)
end

function Test.results(h: Handle): any?
	return lastResults[h.id]
end

function Test.lastReason(): string?
	return lastReason
end

function Test.flush()
	Score.flush()
	flushDirty()
end

function Test.state(h: Handle): { [string]: any }
	return Kit.state(h)
end

return Kit
