--!strict
--[[
	Game/Snatch: the Snatch (contract §5.7; gdd §10; decisions 4, 18, 19; advice 2 and 3). Crates, or a letter from a crate-less bird (decision 44), high
	sky only, outside Safe Roofs. Pure eligibility: Rules.canSnatch.

	Button (advice 3): the server pushes only the NON-geometric eligibility, every 0.25 s and on change:
	GameEvent "snatchable" { ids } to a (birds within Snatch.PushRange a may snatch) and "eyes" { ids } to b (eligible
	snatchers within EyeRange: the shifty eye). The client shows SNATCH from rendered positions (LockRange, LockCone)
	and starts the lunge locally. The Snatch(target) remote re-checks: Rules.canSnatch, the dash (a lunge spends it),
	range LockRange + RangeSlack + min(relSpeed x SlackPerSpeed, SlackCap) and cone LockCone + ConeSlack, with the
	target rewound to what a saw (now - 2 x lag(a) - Snatch.Interp). A refusal sends "snatchEnd" { a, b, result =
	"refused", reason } to a (the Pilot aborts the lunge).
	Accept: "lunge" { a, b, t0 } to everyone, attrs LungeAt / LungeTarget on a, "glint" { from, t0 } to b, a's Ruffled
	ends. Counter (decision 18): b's Dash received in [t0, t0 + CounterWindow + min(2 x lag(b), Snatch.LagCap)]
	counts even on cooldown (Birds.counterOpen): a is Dizzy, a's top crate pops (b has the head start), "countered".
	Postbirds counter when their seeded reaction (Npc.React) falls inside the window. Otherwise resolved at the
	window end (and not before Lunge): min distance a-b over the lunge <= HitRange + min(relSpeed x SlackPerSpeed,
	SlackCap) = "hit" (b's top crate pops away from a, a has the head start; a crate-less b with a letter loses one
	letter instead (Mail.knock, decision 44; snatchEnd letter = true); b Ruffled; pair lock a -> b, or the
	per-player NPC lock; stats snatches), else "miss" (a's next dash cooldown x MissCooldownMult), "late" when someone
	else got b first. "snatchEnd" { a, b, result } to a and b. Guard-flagged snatchers can't hit.

	Snatch.Start()  Snatch.reset()  Snatch.step(now, dt)  Snatch.forget(h)
	Snatch.request(h, targetKey): (ok, reason?)   the Snatch remote
	Snatch.lunges(): { Lunge }    Snatch.pairUntil(aKey, bKey): number
	Snatch.targeted(key, now): boolean   a lunge at this bird is still open (the glint): Unstuck is refused
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Rules = require(ReplicatedStorage.Shared.Rules)

local Ctx = require(script.Parent.Ctx)
local Actors = require(script.Parent.Actors)
local Guard = require(script.Parent.Guard)
local Birds = require(script.Parent.Birds)
local Who = require(script.Parent.Who)

local S = Config.Snatch

type Lunge = { a: string, b: string, t0: number, until_: number, countered: boolean, npcReact: number? }

local Snatch = {}

local lunges: { Lunge } = {}
local pair: { [string]: number } = {} -- "aKey>bKey" -> until (players and Postbirds share it: one lock per pair)
local pushed: { [string]: { snatchable: string, eyes: string } } = {}
local pushAcc = 0

function Snatch.lunges(): { any }
	return lunges
end

function Snatch.pairUntil(aKey: string, bKey: string): number
	return pair[aKey .. ">" .. bKey] or 0
end

local function ctxFor(a: any, b: any, now: number): { [string]: any }
	local lock = Snatch.pairUntil(Who.key(a), Who.key(b))
	return { now = now, pairUntil = lock, npcUntil = lock }
end

local function check(a: any, b: any, now: number): (boolean, string?)
	return Rules.canSnatch(Who.snap(a, now), Who.snap(b, now), ctxFor(a, b, now))
end

function Snatch.targeted(key: string, now: number): boolean
	for _, l in lunges do
		if l.b == key and now <= l.until_ then
			return true
		end
	end
	return false
end

local function inLunge(key: string): boolean
	for _, l in lunges do
		if l.a == key then
			return true
		end
	end
	return false
end

local function windowEnd(l: Lunge, b: any?): number
	local lag = if b then Who.lag(b) else 0
	return l.t0 + S.CounterWindow + math.min(2 * lag, S.LagCap)
end

local function refuse(h: any, bKey: string, reason: string): (boolean, string?)
	Ctx.emit(h, "snatchEnd", { a = Who.key(h), b = bKey, result = "refused", reason = reason })
	return false, reason
end

function Snatch.request(h: any, targetKey: string): (boolean, string?)
	local now = Ctx.now()
	local aKey = Who.key(h)
	local b = Who.find(targetKey)
	if not b then
		return refuse(h, tostring(targetKey), "target")
	end
	if inLunge(aKey) then
		return refuse(h, targetKey, "busy")
	end
	local ok, why = check(h, b, now)
	if not ok then
		return refuse(h, targetKey, why or "no")
	end
	-- geometry, re-checked with the target rewound to what a's client rendered (advice 3)
	local ap = Who.pos(h)
	local lagA = math.min(Who.lag(h), S.LagCap)
	local bp = Who.at(b, now - 2 * lagA - S.Interp)
	if not ap or not bp then
		return refuse(h, targetKey, "target")
	end
	local rel = (Who.vel(h) - Who.vel(b)).Magnitude
	local range = S.LockRange + S.RangeSlack + math.min(rel * S.SlackPerSpeed, S.SlackCap)
	local d = bp - ap
	if d.Magnitude > range then
		return refuse(h, targetKey, "range")
	end
	local flat = Vector3.new(d.X, 0, d.Z)
	if flat.Magnitude > 2 then
		local f = Who.heading(h)
		local ang = math.deg(math.acos(math.clamp(f:Dot(flat.Unit), -1, 1)))
		if ang > S.LockCone + S.ConeSlack then
			return refuse(h, targetKey, "cone")
		end
	end
	if not Birds.useDash(h) then
		return refuse(h, targetKey, "cooldown")
	end
	local l: Lunge = { a = aKey, b = targetKey, t0 = now, until_ = 0, countered = false, npcReact = nil }
	l.until_ = math.max(now + S.Lunge, windowEnd(l, b))
	if b.npc then
		local r = S.NpcReact or Config.Npc.React
		l.npcReact = r[1] + Ctx.rng("npcreact"):NextNumber() * (r[2] - r[1])
	end
	table.insert(lunges, l)
	Who.set(h, "RuffledUntil", 0) -- a Ruffled bird that snatches loses it
	Who.set(h, "LungeAt", now)
	Who.set(h, "LungeTarget", targetKey)
	Who.cancelHoming(h)
	Who.cancelHoming(b)
	Ctx.emitAll("lunge", { a = aKey, b = targetKey, t0 = now })
	Who.emit(b, "glint", { from = aKey, t0 = now })
	if not b.npc and Ctx.S.Intro then
		pcall(Ctx.S.Intro.hint, b, "Glint")
	end
	return true, nil
end

local function counter(l: Lunge, now: number)
	l.countered = true
	local a, b = Who.find(l.a), Who.find(l.b)
	if a then
		Who.set(a, "DizzyUntil", now + S.Dizzy)
		Who.popTop(a, 1, "counter", { from = if b then Who.pos(b) else nil, head = l.b })
		Who.set(a, "LungeTarget", "")
	end
	if b then
		Who.stat(b, "snatchDodges", 1)
	end
	local ev = { a = l.a, b = l.b, result = "countered" }
	if a then
		Who.emit(a, "snatchEnd", ev)
	end
	if b then
		Who.emit(b, "snatchEnd", ev)
	end
end

-- decision 18: a dash inside an open counter window passes even on cooldown
local function counterOpen(h: any, now: number): boolean
	local key = Who.key(h)
	for _, l in lunges do
		if l.b == key and not l.countered and now >= l.t0 and now <= windowEnd(l, h) then
			return true
		end
	end
	return false
end

local function onDash(h: any, now: number)
	local key = Who.key(h)
	for _, l in lunges do
		if l.b == key and not l.countered and now >= l.t0 and now <= windowEnd(l, h) then
			counter(l, now)
		end
	end
end

local function minDist(a: any, b: any, t0: number, t1: number): (number, number)
	local best = math.huge
	local rel = 0
	local pts = Actors.since(a, t0 - 1e-6)
	for _, s in pts do
		if s.t <= t1 + 1e-6 then
			local bp = Who.at(b, s.t)
			if bp then
				best = math.min(best, (s.pos - bp).Magnitude)
			end
		end
	end
	local ap, bp = Who.pos(a), Who.pos(b)
	if ap and bp then
		best = math.min(best, (ap - bp).Magnitude)
		rel = (Who.vel(a) - Who.vel(b)).Magnitude
	end
	return best, rel
end

local function resolve(l: Lunge, now: number)
	local a, b = Who.find(l.a), Who.find(l.b)
	if not a then
		return
	end
	Who.set(a, "LungeTarget", "")
	local result
	local letter = false
	if not b then
		result = "miss"
	elseif (tonumber(b.attrs.RuffledUntil) or 0) > now then
		result = "late" -- someone else snatched b first
	else
		local d, rel = minDist(a, b, l.t0, now)
		local reach = S.HitRange + math.min(rel * S.SlackPerSpeed, S.SlackCap)
		local crates = Who.load(b) > 0
		if d <= reach and not (not a.npc and Guard.suspect(a, now)) and (crates or Who.letters(b) > 0) then
			result = "hit"
			if crates then
				Who.popTop(b, 1, "snatch", { from = Who.pos(a), head = l.a })
			elseif Ctx.S.Mail then
				-- decision 44: no crates -> one letter flutters out (the victim has the head start)
				letter = Ctx.S.Mail.knock(b, { from = Who.pos(a), by = l.a })
			end
			Who.set(b, "RuffledUntil", now + S.Ruffled)
			pair[l.a .. ">" .. l.b] = now + S.PairCooldown
			Who.stat(a, "snatches", 1)
		else
			result = "miss"
			Birds.penalise(a, S.MissCooldownMult)
		end
	end
	local ev = { a = l.a, b = l.b, result = result, letter = if letter then true else nil }
	Who.emit(a, "snatchEnd", ev)
	if b then
		Who.emit(b, "snatchEnd", ev)
	end
end

local function listStr(t: { string }): string
	table.sort(t)
	return table.concat(t, ",")
end

local function pushEligibility(now: number)
	local all = Who.all()
	for _, a in all do
		if a.npc then
			continue
		end
		local ap = Who.pos(a)
		if not ap then
			continue
		end
		local can, eyes = {}, {}
		for _, b in all do
			if b ~= a then
				local bp = Who.pos(b)
				if bp then
					local dist = (bp - ap).Magnitude
					if dist <= S.PushRange and check(a, b, now) then
						table.insert(can, Who.key(b))
					end
					if not b.npc and dist <= S.EyeRange and check(b, a, now) then
						table.insert(eyes, Who.key(b))
					end
				end
			end
		end
		local key = Who.key(a)
		local prev = pushed[key] or { snatchable = "", eyes = "" }
		local cs, es = listStr(can), listStr(eyes)
		if cs ~= prev.snatchable then
			Who.emit(a, "snatchable", { ids = can })
		end
		if es ~= prev.eyes then
			Who.emit(a, "eyes", { ids = eyes })
			if #eyes > 0 and Ctx.S.Intro then
				pcall(Ctx.S.Intro.hint, a, "SnatchEye")
			end
		end
		if #can > 0 and Ctx.S.Intro then
			pcall(Ctx.S.Intro.hint, a, "Snatch")
		end
		pushed[key] = { snatchable = cs, eyes = es }
	end
end

function Snatch.step(now: number, dt: number)
	for i = #lunges, 1, -1 do
		local l = lunges[i]
		if l.npcReact and not l.countered and now >= l.t0 + l.npcReact then
			local b = Who.find(l.b)
			l.npcReact = nil
			if b and now <= windowEnd(l, b) and (tonumber(b.attrs.DizzyUntil) or 0) <= now then
				counter(l, now)
			end
		end
		if l.countered then
			table.remove(lunges, i)
		elseif now >= l.until_ then
			table.remove(lunges, i)
			resolve(l, now)
		end
	end
	pushAcc += dt
	if pushAcc >= 0.25 then
		pushAcc = 0
		pushEligibility(now)
	end
end

function Snatch.forget(h: any)
	pushed[Who.key(h)] = nil
end

function Snatch.reset()
	table.clear(lunges)
	table.clear(pair)
	table.clear(pushed)
	pushAcc = 0
end

function Snatch.Start()
	Ctx.S.Snatch = Snatch
	Birds.counterOpen = counterOpen
	table.insert(Birds.onDash, onDash)
end

return Snatch
