--!strict
--[[
	Game/Loose: loose crates and letters (contract §5.5; gdd §8; advice 8; decision 44: a Snatch on a crate-less bird
	knocks a letter loose: kind "letter", falls at Loose.LetterFall, catchable for LetterWindow s, victim's head start;
	players only, the catcher needs a free tube; Game/Mail decides IN_TUBE / STOLEN and the Second Copy). Each item flies a deterministic path, Rules.loosePos(item, t), so the network carries only
	GameEvent "loose" { item } (everyone) and "looseEnd" { id, how, by } (how = "caught" | "ground" | "sea" | "expire" |
	"shatter"; by = the catcher's key).
	Item = { id, kind = "crate" | "letter", g, n, npc, p0, v0, t0, victim (key), head (key with the head start), headUntil,
	expireAt, letter? (server only) }; the public item of a letter adds letter = { uid, to, town, story, second, stolen }   (t0 etc. are Kit Clock = workspace:GetServerTimeNow() on the client)

	A popped crate leaves sideways at Loose.PopSpeed (plus Tower.PopUp upward), AWAY from the attacker; with no
	attacker (reset) the direction is seeded. Catches at Loose.CatchHz: each bird's swept segment (Actors ring) against
	the item at t - lag (lag rewind capped Loose.LagCap; the relative motion is swept, so 360 studs/s can't tunnel),
	radius CatchRadius + min(relSpeed x SlackPerSpeed, SlackCap). Only `head` may catch until headUntil; in the same
	check the head-start bird wins, else the closest. A full bird gets "full" {} once per item and the item falls on.
	A bird flagged by the Guard in the last SuspectSecs can't catch.

	Loose.Start()  Loose.reset()  Loose.step(now, dt)
	Loose.spawnCrates(x, list, cause, opts?)   list = { { g, n, npc } } popped off bird x; opts = { from: Vector3?
	                                           (attacker position), head: key? (default: the victim) }
	Loose.spawn(spec): Item                    tests: { g, n, npc?, p0, v0?, victim?, head?, headFor?, kind?, letter? }
	Loose.spawnLetter(x, letter, opts?)        a letter knocked out of x's tube (opts = { from: Vector3? })
	Loose.items(): { Item }                    Loose.pos(item, t?): Vector3
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Cargo = require(ReplicatedStorage.Shared.Cargo)
local Rules = require(ReplicatedStorage.Shared.Rules)
local Sky = require(ReplicatedStorage.Shared.Sky)

local Ctx = require(script.Parent.Ctx)
local Actors = require(script.Parent.Actors)
local Guard = require(script.Parent.Guard)
local Who = require(script.Parent.Who)

local LC = Config.Loose
local G = Config.Goods :: any

local Loose = {}

local items: { any } = {}
local idSeq = 0
local acc = 0
local lastT: number? = nil
local fullSent: { [string]: boolean } = {}

function Loose.items(): { any }
	return items
end

function Loose.pos(item: any, t: number?): Vector3
	return Rules.loosePos(item, t or Ctx.now())
end

local function public(it: any): { [string]: any }
	return {
		id = it.id,
		kind = it.kind,
		g = it.g,
		n = it.n,
		npc = it.npc,
		p0 = it.p0,
		v0 = it.v0,
		t0 = it.t0,
		victim = it.victim,
		head = it.head,
		headUntil = it.headUntil,
		expireAt = it.expireAt,
		letter = if it.kind == "letter" and it.letter
			then {
				uid = it.letter.uid,
				to = it.letter.to,
				town = it.letter.town,
				story = it.letter.kind ~= "oneoff",
				second = it.letter.kind == "second",
				stolen = it.letter.stolen == true,
			}
			else nil,
	}
end

local function finish(i: number, how: string, by: string?)
	local it = table.remove(items, i)
	if it then
		if how ~= "caught" and G[it.g] and G[it.g].fragile and how == "ground" then
			how = "shatter"
		end
		Ctx.emitAll("looseEnd", { id = it.id, how = how, by = by })
		if it.kind == "letter" and how ~= "caught" and Ctx.S.Mail then
			pcall(Ctx.S.Mail.letterGone, it.letter, how)
		end
	end
end

function Loose.spawn(spec: { [string]: any }): any
	idSeq += 1
	local now = Ctx.now()
	local it = {
		id = idSeq,
		kind = spec.kind or "crate",
		letter = spec.letter,
		g = spec.g,
		n = spec.n,
		npc = spec.npc == true,
		p0 = spec.p0,
		v0 = spec.v0 or Vector3.zero,
		t0 = now,
		victim = spec.victim,
		head = spec.head or spec.victim,
		headUntil = now + (spec.headFor or LC.HeadStart),
		expireAt = now + (if spec.kind == "letter" then LC.LetterWindow else LC.CrateWindow),
	}
	table.insert(items, it)
	while #items > LC.Max do
		finish(1, "expire", nil)
	end
	Ctx.emitAll("loose", { item = public(it) })
	return it
end

function Loose.spawnCrates(x: any, list: { any }, cause: string, opts: { [string]: any }?)
	local o = opts or {}
	local p = Who.pos(x)
	if not p then
		return
	end
	local away: Vector3
	if typeof(o.from) == "Vector3" then
		local d = Vector3.new(p.X - o.from.X, 0, p.Z - o.from.Z)
		away = if d.Magnitude > 0.1 then d.Unit else Who.heading(x)
	elseif typeof(o.dir) == "Vector3" and Vector3.new(o.dir.X, 0, o.dir.Z).Magnitude > 0.1 then
		away = Vector3.new(o.dir.X, 0, o.dir.Z).Unit
	else
		local a = Ctx.rng("loose"):NextNumber() * math.pi * 2
		away = Vector3.new(math.cos(a), 0, math.sin(a))
	end
	local key = Who.key(x)
	local rng = Ctx.rng("loose")
	local up = Config.Tower.PopUp * LC.PopDecay
	for i, c in list do
		-- a small fan so 2 crates don't overlap
		local spread = (i - (#list + 1) / 2) * 0.35 + (rng:NextNumber() - 0.5) * 0.2
		local cs, sn = math.cos(spread), math.sin(spread)
		local dir = Vector3.new(away.X * cs - away.Z * sn, 0, away.X * sn + away.Z * cs)
		-- it leaves from the tower's side, already out of the victim's reach (advice 8: a still victim can't recatch)
		local top = p
			+ Vector3.new(0, 1.5 + (Cargo.crates(Who.cargo(x)) + i) * Config.Tower.CrateHeight, 0)
			+ dir * (LC.CatchRadius + 1.5)
		Loose.spawn({
			g = c.g,
			n = c.n,
			npc = c.npc or x.npc == true,
			p0 = top,
			v0 = dir * LC.PopSpeed + Vector3.new(0, up, 0),
			victim = key,
			head = o.head or key,
		})
	end
	if cause ~= "reset" then
		Who.emit(x, "popped", { n = #list, cause = cause })
	end
end

function Loose.spawnLetter(x: any, letter: any, opts: { [string]: any }?): any
	local o = opts or {}
	local p = Who.pos(x)
	if not p then
		return nil
	end
	local away: Vector3
	if typeof(o.from) == "Vector3" and Vector3.new(p.X - o.from.X, 0, p.Z - o.from.Z).Magnitude > 0.1 then
		away = Vector3.new(p.X - o.from.X, 0, p.Z - o.from.Z).Unit
	else
		local a = Ctx.rng("loose"):NextNumber() * math.pi * 2
		away = Vector3.new(math.cos(a), 0, math.sin(a))
	end
	local key = Who.key(x)
	return Loose.spawn({
		kind = "letter",
		letter = letter,
		g = "",
		n = 0,
		p0 = p + Vector3.new(0, 2, 0) + away * (LC.CatchRadius + 1.5),
		v0 = away * LC.PopSpeed + Vector3.new(0, Config.Tower.PopUp * LC.PopDecay, 0),
		victim = key,
		head = key, -- the victim's head start (decision 44)
	})
end

-- the closest approach of bird x to item it over the samples since t0 (relative motion swept, lag-rewound)
local function approach(x: any, it: any, t0: number, now: number): (number?, number)
	local pts = Actors.since(x, t0 - 1e-6)
	if #pts == 0 then
		local p = Who.pos(x)
		if not p then
			return nil, 0
		end
		pts = { { t = now, pos = p } }
	end
	local lag = math.min(Who.lag(x), LC.LagCap)
	local best = math.huge
	local relSpeed = 0
	local prev: Vector3? = nil
	local prevT = 0
	for _, s in pts do
		local tt = math.max(it.t0, s.t - lag)
		local rel = s.pos - Rules.loosePos(it, tt)
		if prev then
			local d = Rules.segDist(prev, rel, Vector3.zero)
			if d < best then
				best = d
			end
			local dtt = math.max(1e-3, s.t - prevT)
			relSpeed = math.max(relSpeed, (rel - prev).Magnitude / dtt)
		else
			best = math.min(best, rel.Magnitude)
		end
		prev = rel
		prevT = s.t
	end
	return best, relSpeed
end

local function catchStep(now: number)
	local t0 = lastT or now
	lastT = now
	local birds = Who.all()
	-- broad phase: a bird this far from the crate now can't have touched it since t0 (rewind included)
	local reach = LC.CatchRadius + LC.SlackCap + LC.CullSpeed * (now - t0 + LC.LagCap) + 25
	for i = #items, 1, -1 do
		local it = items[i]
		local winner, winD, winHead = nil, math.huge, false
		local ip = Rules.loosePos(it, now)
		local isLetter = it.kind == "letter"
		for _, x in birds do
			local key = Who.key(x)
			if now < it.headUntil and key ~= it.head then
				continue
			end
			if isLetter and x.npc then
				continue -- Postbirds never carry letters
			end
			local cur = Who.pos(x)
			if cur and (cur - ip).Magnitude > reach then
				continue
			end
			local d, rs = approach(x, it, t0, now)
			if not d then
				continue
			end
			local r = LC.CatchRadius + math.min(rs * LC.SlackPerSpeed, LC.SlackCap)
			if d <= r then
				local w = if isLetter then 0 else (G[it.g] and G[it.g].weight or 1) * it.n
				local full = if isLetter then not (Ctx.S.Mail and Ctx.S.Mail.canCatch(x)) else Who.room(x) < w
				if full then
					local fk = key .. ":" .. it.id
					if not fullSent[fk] then
						fullSent[fk] = true
						Who.emit(x, "full", { id = it.id })
					end
					continue
				end
				if not x.npc and Guard.suspect(x, now) then
					continue
				end
				local isHead = key == it.head and now < it.headUntil
				if isHead or (not winHead and d < winD) then
					winner, winD, winHead = x, d, isHead
				end
			end
		end
		if winner and isLetter then
			if not (Ctx.S.Mail and Ctx.S.Mail.caught(winner, it.letter)) then
				continue
			end
			Who.stat(winner, "catches", 1)
			finish(i, "caught", Who.key(winner))
		elseif winner then
			local c = Cargo.add(Who.cargo(winner), it.g, it.n, it.npc)
			Who.setCargo(winner, c)
			Who.stat(winner, "catches", 1)
			if winner.npc then
				winner.caught = (winner.caught or 0) + it.n
			end
			finish(i, "caught", Who.key(winner))
			for _, x in birds do
				if x ~= winner and not x.npc then
					local p = Who.pos(x)
					if p and (p - Rules.loosePos(it, now)).Magnitude <= LC.CatchRadius * 3 then
						Who.emit(x, "missed", { id = it.id, by = Who.key(winner) })
					end
				end
			end
		end
	end
end

function Loose.step(now: number, dt: number)
	acc += dt
	if acc < 1 / LC.CatchHz then
		return
	end
	acc = 0
	if #items == 0 then
		lastT = now
		return
	end
	catchStep(now)
	for i = #items, 1, -1 do
		local it = items[i]
		local p = Rules.loosePos(it, now)
		if Sky.isSea(p) then
			finish(i, "sea", nil)
		elseif p.Y <= Sky.groundY(p.X, p.Z) then
			finish(i, "ground", nil)
		elseif now >= it.expireAt then
			finish(i, "expire", nil)
		end
	end
end

function Loose.reset()
	table.clear(items)
	table.clear(fullSent)
	idSeq = 0
	acc = 0
	lastT = nil
end

function Loose.Start()
	Ctx.S.Loose = Loose
end

return Loose
