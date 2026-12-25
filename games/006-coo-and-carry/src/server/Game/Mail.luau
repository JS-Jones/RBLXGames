--!strict
--[[
	Game/Mail: person-to-person mail (contract §5.4; gdd §7). Pure rules in Shared/MailRules; this module keeps the
	per-player state and applies the §7.3 table (MailRules.transition) on every change.

	Per player (not saved): boards[boardId] = { slots[3] = { letter?, refillAt, expireAt } } generated lazily on the
	first look (perch, GameSync or a test), tube[1..tubes], lock[key] = until (RETURN lock), arcOffer[arcId] (cache).
	Saved (data.game.arcs[id] = { step, done, second }): story progress. Story letters are DERIVED, never stored: an
	unlocked arc with no live copy is OFFERED in its sender's board (slots 1..Letters.ArcSlots, never expires), so a
	logout drops one-offs and the arcs come back from the saved step.

	Mail.Start()  Mail.reset()  Mail.forget(h)  Mail.step(now, dt)
	Mail.view(h, boardId): { Letter | false }         the 3 visible offers (story overlays first, then the slots)
	Mail.take(h, slot): (ok, reason?)                 TakeLetter: PerchAt a Board; offer; free tube; lock; 1 per arc
	Mail.returnLetter(h, tube): (ok, reason?)         ReturnLetter: PerchAt any Board; the tube holds a letter
	Mail.give(h, spec, origin?): Letter?              into the first free tube slot (intro letter, replies, tests)
	Mail.offer(h, boardId, spec, slot?): Letter       tests: put a letter (partial spec ok) into a stored board slot
	Mail.tube(h): { Letter | false }   Mail.tubes(h): string ("10" public attr)   Mail.arcs(h): saved arcs table
	Mail.unlock(h, arcId)                             arcs[arcId] = { step = 1 } if absent
	Mail.markDirty(h)                                 re-push the owner's mail state on the next step
	Mail.sync(h): table                               the private snapshot (GameSync)
	Mail.publicView(letter): table                    what the owner's client gets (text, say, react, deadline, tip)
	Mail.onDelivered: { (h, letter, info) -> () }     late-bound listeners (Intro; never for a STOLEN letter)
	Letter stealing (decisions 34, 44; gdd 7.3; advice 12):
	Mail.letters(h): number   Mail.canCatch(h): boolean (a free tube)
	Mail.knock(h, opts?): boolean   the Snatch hit a crate-less bird: its last letter -> FALLING (Loose letter item).
	    The victim's own story letter sets the saved arcs[id].second at once (so a leave or crash keeps the Second
	    Copy) and hides the arc's offer while it falls.
	Mail.caught(x, letter): boolean   Loose: the owner gets it back (IN_TUBE, the Second Copy flag restored; refused if
	    that arc is already live in the tube), anyone else -> STOLEN in their tube (the owner's Second Copy shows on the
	    sender's board after Letters.SecondCopyDelay s). A stolen letter stays stolen for every later catcher.
	Mail.letterGone(letter, how)      Loose: landed / expired -> LOST (story: the Second Copy after the delay)
	STOLEN delivery: postage only (MailRules.payPostage: a stolen Second Copy pays 0), no tip, parcel, Full Delivery,
	Loft, story progress, reply or stat; the recipient sniffs (MailRules.stolenSay, react "Sniff").
	GameEvents: delivered adds stolen = true, stolenSay; letterKnocked { uid, by } (victim); letterBack { uid } (owner);
	letterStolen { uid, by (key), name } (owner); letterGot { uid, letter (publicView) } (thief); letterLost { uid,
	second } (owner); secondCopy { arc, board, town, at } (owner). publicView adds stolen.
	GameEvents (owner only): mail { tube, board, offers, arcs }, delivered { uid, to, town, text, say, react, coins,
	lines, parcel?, reply?, finale? }; to others near the sill: reading { to, text, say, react }; to everyone:
	finale { arc, town, by }.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(ReplicatedStorage.Lib.Kit.Server) :: any
local Config = require(ReplicatedStorage.Shared.Config)
local Content = require(ReplicatedStorage.Shared.Content) :: any
local Cargo = require(ReplicatedStorage.Shared.Cargo)
local Rules = require(ReplicatedStorage.Shared.Rules)
local MailRules = require(ReplicatedStorage.Shared.MailRules)

local Ctx = require(script.Parent.Ctx)
local Actors = require(script.Parent.Actors)
local Birds = require(script.Parent.Birds)
local Pay = require(script.Parent.Pay)
local Market = require(script.Parent.Market)
local Full = require(script.Parent.Full)

local L = Config.Letters
local G = Config.Goods :: any

type Letter = MailRules.Letter
type Slot = { letter: Letter?, refillAt: number, expireAt: number }
type P = {
	boards: { [string]: { Slot } },
	tube: { [number]: Letter? },
	lock: { [string]: number },
	arcOffer: { [string]: Letter },
	lastT: number?,
	perch: string,
	dirty: boolean,
	refreshAcc: number,
	away: { [string]: number }, -- arcId -> until: the story letter is falling (math.huge) or its Second Copy is due
}

local Mail = {}

Mail.onDelivered = {} :: { (any, any, any) -> () }

local players: { [number]: P } = {}
local uidSeq = 0

local function nextUid(): number
	uidSeq += 1
	return uidSeq
end

local function st(h: any): P
	local p = players[h.id]
	if not p then
		p = { boards = {}, tube = {}, lock = {}, arcOffer = {}, lastT = nil, perch = "", dirty = true, refreshAcc = 0, away = {} }
		players[h.id] = p
	end
	return p :: P
end

local function gameData(h: any): any
	local d = Kit.Store.get(h)
	return d and d.game
end

function Mail.arcs(h: any): { [string]: any }
	local g = gameData(h)
	return if g and type(g.arcs) == "table" then g.arcs else {}
end

local function slots(h: any): number
	return Config.Satchel[Birds.tier(h, "satchel")].tubes
end

local function opts(h: any): { [string]: any }
	return {
		cap = Birds.cap(h),
		wings = Config.Wings[Birds.tier(h, "wings")].speed,
		rank = MailRules.rank(Birds.tier(h, "satchel")),
		satchel = Birds.tier(h, "satchel"),
		bubbles = Market.levels().bubbles,
	}
end

local function keyOf(l: any): string
	if MailRules.isStory(l) and l.arc then
		return "a" .. l.arc .. ":" .. tostring(l.step)
	end
	return "u" .. tostring(l.uid)
end

local function build(h: any, spec: any, state: string): Letter
	local l = table.clone(spec)
	l.uid = nextUid()
	l.owner = h.id
	l.state = state
	return l :: any
end

function Mail.tubes(h: any): string
	local p = players[h.id]
	local n = slots(h)
	local s = table.create(n, "0")
	if p then
		for i = 1, n do
			if p.tube[i] then
				s[i] = "1"
			end
		end
	end
	return table.concat(s)
end

local function publishTubes(h: any)
	Ctx.attr(h, "Tubes", Mail.tubes(h))
end

local function liveArc(p: P, arcId: string): boolean
	for _, l in p.tube do
		if l and l.arc == arcId and l.state ~= "STOLEN" then
			return true
		end
	end
	return false
end

local function freeTube(h: any, p: P): number?
	for i = 1, slots(h) do
		if not p.tube[i] then
			return i
		end
	end
	return nil
end

function Mail.unlock(h: any, arcId: string)
	if not MailRules.arc(arcId) then
		return
	end
	Kit.Store.update(h, function(d: any)
		local arcs = d.game.arcs
		if type(arcs[arcId]) ~= "table" then
			arcs[arcId] = { step = 1, done = false, second = false }
		end
	end)
	st(h).dirty = true
end

function Mail.markDirty(h: any)
	st(h).dirty = true
end

---------------------------------------------------------------- boards
local function newOffer(h: any, boardId: string, avoid: { [string]: boolean }?): Letter?
	local place = MailRules.boardPlace(boardId)
	local origin = MailRules.boardPos(boardId)
	if not place or not origin then
		return nil
	end
	local o = opts(h)
	o.avoid = avoid
	local spec = MailRules.pickOne(place, origin, Ctx.rng("mail"), o)
	if not spec then
		return nil
	end
	return build(h, spec, "OFFERED")
end

local function board(h: any, boardId: string): { Slot }?
	if not MailRules.boardPlace(boardId) then
		return nil
	end
	local p = st(h)
	local b = p.boards[boardId]
	if b then
		return b
	end
	local now = Ctx.now()
	local list: { Slot } = {}
	local avoid: { [string]: boolean } = {}
	for i = 1, 3 do
		local l = newOffer(h, boardId, avoid)
		if l then
			avoid[l.to] = true
		end
		list[i] = { letter = l, refillAt = now, expireAt = now + L.OfferLife }
	end
	p.boards[boardId] = list
	return list
end

-- story letters due at this board (slots 1..ArcSlots); cached per (arc, step, rank) so the uid stays stable
local function arcsDue(h: any, p: P, boardId: string): { Letter }
	local out = {}
	local arcs = Mail.arcs(h)
	for _, a in Content.Arcs do
		if #out >= L.ArcSlots then
			break
		end
		local s = arcs[a.Id]
		if type(s) == "table" and not s.done and type(s.step) == "number" and s.step >= 1 and s.step <= #a.Letters then
			if MailRules.arcBoard(a.Id, s.step) == boardId and not liveArc(p, a.Id) and (p.away[a.Id] or 0) <= Ctx.now() then
				local cached = p.arcOffer[a.Id]
				local kind = if s.second then "second" else "arc"
				local o = opts(h)
				if not cached or cached.step ~= s.step or cached.kind ~= kind or cached.postage ~= MailRules.postage(cached.dist, o.rank) then
					local origin = MailRules.boardPos(boardId) or Vector3.zero
					o.kind = kind
					local spec = MailRules.arcSpec(a.Id, s.step, origin, o)
					if spec then
						cached = build(h, spec, "OFFERED")
						p.arcOffer[a.Id] = cached :: Letter
					end
				end
				if cached then
					table.insert(out, cached)
				end
			end
		end
	end
	return out
end

type Entry = { letter: Letter?, src: string, idx: number }

local function entries(h: any, boardId: string): { Entry }
	local b = board(h, boardId)
	if not b then
		return {}
	end
	local p = st(h)
	local due = arcsDue(h, p, boardId)
	local out = {}
	for i = 1, 3 do
		if due[i] then
			out[i] = { letter = due[i], src = "arc", idx = i }
		else
			out[i] = { letter = b[i].letter, src = "slot", idx = i }
		end
	end
	return out
end

function Mail.view(h: any, boardId: string): { any }
	local out = {}
	for i, e in entries(h, boardId) do
		out[i] = e.letter or false
	end
	return out
end

local function refreshBoards(h: any, p: P, now: number)
	for boardId, b in p.boards do
		local avoid = {}
		for _, s in b do
			if s.letter then
				avoid[s.letter.to] = true
			end
		end
		for _, s in b do
			local l = s.letter
			if l and now >= s.expireAt then
				local state = MailRules.transition(l, "expire")
				if state == nil then
					s.letter = newOffer(h, boardId, avoid)
					s.expireAt = now + L.OfferLife
					if boardId == p.perch then
						p.dirty = true
					end
				end
			elseif not l and now >= s.refillAt then
				s.letter = newOffer(h, boardId, avoid)
				s.expireAt = now + L.OfferLife
				if s.letter then
					avoid[(s.letter :: Letter).to] = true
				end
				if boardId == p.perch then
					p.dirty = true
				end
			end
		end
	end
end

---------------------------------------------------------------- views and pushes
function Mail.publicView(l: any): { [string]: any }
	local text, say, react = MailRules.text(l)
	local v = {
		uid = l.uid,
		kind = l.kind,
		arc = l.arc,
		step = l.step,
		from = l.from,
		to = l.to,
		town = l.town,
		dist = math.floor(l.dist),
		postage = MailRules.payPostage(l),
		tip = math.round(l.postage * L.TipShare * (if MailRules.isStory(l) then L.ArcTipMult else 1)),
		par = l.par,
		takenAt = l.takenAt,
		deadline = if l.takenAt then l.takenAt + l.par else nil,
		parcel = if l.parcel then table.clone(l.parcel) else nil,
		state = l.state,
		story = MailRules.isStory(l),
		newArc = l.kind == "arc" and l.step == 1,
		second = l.kind == "second",
		stolen = if l.state == "STOLEN" or (l :: any).stolen then true else nil,
		text = text,
		say = say,
		react = react,
	}
	if l.arc then
		local a = MailRules.arc(l.arc)
		v.title = a and a.Title
		v.of = a and #a.Letters
	end
	return v
end

local function viewList(list: { any }, n: number): { any }
	local out = {}
	for i = 1, n do
		local l = list[i]
		out[i] = if l then Mail.publicView(l) else false
	end
	return out
end

function Mail.tube(h: any): { any }
	local p = st(h)
	local out = {}
	for i = 1, slots(h) do
		out[i] = p.tube[i] or false
	end
	return out
end

function Mail.sync(h: any): { [string]: any }
	local p = st(h)
	local boardId = if MailRules.boardPlace(p.perch) then p.perch else nil
	local now = Ctx.now()
	local locks = {}
	for k, t in p.lock do
		if t > now then
			locks[k] = t
		end
	end
	return {
		tube = viewList(p.tube, slots(h)),
		board = boardId,
		offers = if boardId then viewList(Mail.view(h, boardId), 3) else nil,
		arcs = table.clone(Mail.arcs(h)),
		locks = locks,
	}
end

local function push(h: any)
	local p = st(h)
	p.dirty = false
	publishTubes(h)
	Ctx.emit(h, "mail", Mail.sync(h))
end

---------------------------------------------------------------- take / return / give
function Mail.give(h: any, spec: any, origin: Vector3?): Letter?
	local p = st(h)
	local i = freeTube(h, p)
	if not i then
		return nil
	end
	local s = table.clone(spec)
	if origin and s.to then
		local sill = MailRules.sill(s.to)
		if sill then
			s.dist = (sill - origin).Magnitude
		end
	end
	local l = build(h, s, "IN_TUBE")
	if l.takenAt == nil then
		l.takenAt = Ctx.now()
	end
	l.carrier = h.id
	p.tube[i] = l
	p.dirty = true
	push(h)
	return l
end

function Mail.take(h: any, slot: number): (boolean, string?)
	if type(slot) ~= "number" or slot ~= slot or slot < 1 or slot > 3 or slot % 1 ~= 0 then
		return false, "bad"
	end
	local boardId = h.attrs.PerchAt
	if type(boardId) ~= "string" or not MailRules.boardPlace(boardId) then
		return false, "perch"
	end
	local p = st(h)
	local e = entries(h, boardId)[slot]
	local l = e and e.letter
	if not e or not l then
		return false, "empty"
	end
	local now = Ctx.now()
	if (p.lock[keyOf(l)] or 0) > now then
		return false, "lock"
	end
	if l.arc and liveArc(p, l.arc) then
		return false, "arc"
	end
	local i = freeTube(h, p)
	if not i then
		return false, "full"
	end
	local state = MailRules.transition(l, "take")
	if state ~= "IN_TUBE" then
		return false, "state"
	end
	l.state = "IN_TUBE"
	l.takenAt = now
	l.carrier = h.id
	-- the par clock uses the taker's Wings at take time
	l.par = MailRules.par(l.dist, Config.Wings[Birds.tier(h, "wings")].speed)
	p.tube[i] = l
	if e.src == "slot" then
		local b = (p.boards[boardId] :: { Slot })[e.idx]
		b.letter = nil
		b.refillAt = now + L.OfferRefill
	elseif l.arc then
		p.arcOffer[l.arc] = nil
	end
	if l.parcel and Ctx.S.Intro then
		pcall(Ctx.S.Intro.hint, h, "Parcel")
	end
	push(h)
	return true, nil
end

function Mail.returnLetter(h: any, tube: number): (boolean, string?)
	if type(tube) ~= "number" or tube ~= tube or tube < 1 or tube > 3 or tube % 1 ~= 0 then
		return false, "bad"
	end
	local boardId = h.attrs.PerchAt
	if type(boardId) ~= "string" or not MailRules.boardPlace(boardId) then
		return false, "perch"
	end
	local p = st(h)
	local l = p.tube[tube]
	if not l then
		return false, "empty"
	end
	local _, effects = MailRules.transition(l, "return")
	p.tube[tube] = nil
	if table.find(effects, "lock") then
		p.lock[keyOf(l)] = Ctx.now() + L.ReturnLock
	end
	-- "sender": a story letter goes back to OFFERED at its sender's board (derived again from the saved step)
	push(h)
	return true, nil
end

function Mail.offer(h: any, boardId: string, spec: { [string]: any }, slot: number?): Letter
	local b = board(h, boardId) :: { Slot }
	assert(b, "no board " .. tostring(boardId))
	local s = table.clone(spec)
	local place = MailRules.boardPlace(boardId) :: string
	s.kind = s.kind or "oneoff"
	s.from = s.from or MailRules.inPlace(place)[1]
	assert(s.to, "offer needs a recipient")
	s.town = s.town or MailRules.place(s.to)
	local origin = MailRules.boardPos(boardId) :: Vector3
	s.dist = s.dist or ((MailRules.sill(s.to) :: Vector3) - origin).Magnitude
	local o = opts(h)
	s.postage = s.postage or MailRules.postage(s.dist, o.rank)
	s.par = s.par or MailRules.par(s.dist, o.wings)
	if s.parcel then
		local pc = table.clone(s.parcel)
		pc.qty = pc.qty or MailRules.parcelQty(o.cap, G[pc.good].weight)
		pc.price = pc.price or MailRules.parcelPrice(pc.good, o.bubbles)
		s.parcel = pc
	end
	s.bi = s.bi or 1
	s.ri = s.ri or 1
	local l = build(h, s, "OFFERED")
	local i = slot or 1
	b[i].letter = l
	b[i].expireAt = Ctx.now() + L.OfferLife
	st(h).dirty = true
	return l
end

---------------------------------------------------------------- delivery
local function reply(h: any, p: P, l: Letter, now: number): Letter?
	local sill = MailRules.sill(l.to) :: Vector3
	local o = opts(h)
	local spec: any = nil
	if MailRules.isStory(l) and l.arc then
		local s = Mail.arcs(h)[l.arc]
		if type(s) == "table" and not s.done then
			o.kind = "arc"
			spec = MailRules.arcSpec(l.arc, s.step, sill, o)
		end
	elseif Ctx.rng("reply"):NextNumber() < L.ReplyChance then
		local place = MailRules.place(l.to)
		if place then
			o.from = l.to
			spec = MailRules.pickOne(place, sill, Ctx.rng("reply"), o)
		end
	end
	if not spec then
		return nil
	end
	local i = freeTube(h, p)
	if i then
		local r = build(h, spec, "IN_TUBE")
		r.takenAt = now
		r.carrier = h.id
		p.tube[i] = r
		return r
	end
	if spec.kind == "oneoff" then
		-- no free tube: the reply waits as slot 1 on that town's board
		local place = MailRules.place(l.to)
		local b = place and board(h, MailRules.boardOf(place))
		if b then
			local r = build(h, spec, "OFFERED")
			b[1].letter = r
			b[1].expireAt = now + L.OfferLife
		end
	end
	-- a story reply with no room is derived on its sender's board automatically
	return nil
end

-- a STOLEN letter: postage only, and the recipient sniffs
local function deliverStolen(h: any, p: P, i: number, l: Letter)
	p.tube[i] = nil
	l.state = "DELIVERED"
	local lines = {}
	local postage = MailRules.payPostage(l)
	if postage > 0 then
		table.insert(lines, { key = "Postage", amount = postage })
	end
	local total = if #lines > 0 then Pay.credit(h, "stolenLetter", lines) else 0
	local text = MailRules.text(l)
	local sniff = MailRules.stolenSay(l)
	Ctx.emit(h, "delivered", {
		uid = l.uid,
		to = l.to,
		town = l.town,
		text = text,
		say = sniff,
		react = "Sniff",
		coins = total,
		lines = lines,
		second = l.kind == "second",
		stolen = true,
		stolenSay = sniff,
	})
	local sill = MailRules.sill(l.to)
	if sill then
		for _, o in Ctx.handles() do
			if o ~= h then
				local op = Actors.pos(o)
				if op and (op - sill).Magnitude <= L.ReadingRange then
					Ctx.emit(o, "reading", { to = l.to, text = text, say = sniff, react = "Sniff", stolen = true })
				end
			end
		end
	end
	p.dirty = true
end

local function deliver(h: any, p: P, i: number, now: number)
	local l = p.tube[i] :: Letter
	local _, effects = MailRules.transition(l, "deliver")
	if table.find(effects, "payPostageOnly") then
		deliverStolen(h, p, i, l)
		return
	end
	if not table.find(effects, "pay") then
		return
	end
	p.tube[i] = nil
	local lines = {}
	local postage = MailRules.payPostage(l)
	if postage > 0 then
		table.insert(lines, { key = "Postage", amount = postage })
	end
	local tip = MailRules.tip(l, now)
	if tip > 0 then
		table.insert(lines, { key = "Tip", amount = tip })
	end
	local parcelInfo = nil
	local parcelPay = 0
	local parcelW = 0
	if l.parcel then
		local pc = l.parcel :: MailRules.Parcel
		local c = Birds.cargo(h)
		local have = Cargo.units(c, pc.good)
		local n = math.min(pc.qty, have)
		local own = 0
		for _, s in c do
			if s.g == pc.good and not s.npc then
				own += s.n
			end
		end
		own = math.min(own, n)
		local npc = n - own
		if n > 0 then
			local c2 = Cargo.take(c, pc.good, n, true)
			Birds.setCargo(h, c2)
			if own > 0 then
				table.insert(lines, { key = "Parcel", amount = own * pc.price })
				parcelPay += own * pc.price
			end
			if npc > 0 then
				local each = math.max(1, math.round(pc.price * Config.Loose.NpcSellMult))
				table.insert(lines, { key = "ParcelNpc", amount = npc * each })
				parcelPay += npc * each
			end
			Market.note(h, l.town, pc.good, n)
			parcelW = n * (Config.Goods :: any)[pc.good].weight
		end
		parcelInfo = { good = pc.good, n = n, need = pc.qty }
	end
	-- FULL DELIVERY (decision 42): goods sold here in the window (or the parcel's) double postage + tip
	local full = Full.onLetter(h, l, postage + tip, parcelW, parcelInfo ~= nil and parcelInfo.n >= parcelInfo.need)
	if full > 0 then
		table.insert(lines, { key = "Full", amount = full })
	end
	if Birds.tier(h, "roost") >= 3 then
		local bonus = math.floor((postage + tip + parcelPay) * (Config.Roost[3].letterPay or 0))
		if bonus > 0 then
			table.insert(lines, { key = "Loft", amount = bonus })
		end
	end
	-- story progress (saved): step + 1; the 2nd delivery unlocks the child arcs; the last is the finale
	local finale = false
	if MailRules.isStory(l) and l.arc then
		local a = MailRules.arc(l.arc)
		local arcId = l.arc :: string
		local step = l.step or 1
		Kit.Store.update(h, function(d: any)
			local arcs = d.game.arcs
			local s = arcs[arcId]
			if type(s) ~= "table" then
				s = { step = 1, done = false, second = false }
				arcs[arcId] = s
			end
			if s.step == step then
				s.step = step + 1
				s.second = false
				if a and step >= #a.Letters then
					s.done = true
					finale = true
				end
			end
		end)
		if step == 2 then
			for _, child in MailRules.children(arcId) do
				Mail.unlock(h, child)
			end
		end
		if finale then
			table.insert(lines, { key = "Finale", amount = math.round(L.ArcFinale * MailRules.rank(Birds.tier(h, "satchel"))) })
			Pay.stat(h, "arcsDone", 1)
		end
	end
	local total = Pay.credit(h, "letter", lines)
	Pay.stat(h, "lettersDelivered", 1)
	local r = reply(h, p, l, now)
	local text, say, react = MailRules.text(l)
	Ctx.emit(h, "delivered", {
		uid = l.uid,
		to = l.to,
		town = l.town,
		text = text,
		say = say,
		react = react,
		coins = total,
		lines = lines,
		parcel = parcelInfo,
		reply = if r then Mail.publicView(r) else nil,
		finale = if finale then l.arc else nil,
		second = l.kind == "second",
	})
	local sill = MailRules.sill(l.to)
	if sill then
		for _, o in Ctx.handles() do
			if o ~= h then
				local op = Actors.pos(o)
				if op and (op - sill).Magnitude <= L.ReadingRange then
					Ctx.emit(o, "reading", { to = l.to, text = text, say = say, react = react })
				end
			end
		end
	end
	if finale then
		Ctx.emitAll("finale", { arc = l.arc, town = l.town, by = h.id })
	end
	for _, fn in Mail.onDelivered do
		pcall(fn, h, l, { total = total, finale = finale })
	end
	p.dirty = true
end

local function sweep(h: any, p: P, now: number)
	local t0 = p.lastT
	p.lastT = now
	local any = false
	for i = 1, 3 do
		if p.tube[i] then
			any = true
		end
	end
	if not any then
		return
	end
	local pts = Actors.since(h, (t0 or now) - 1e-6)
	if #pts == 0 then
		local pos = Actors.pos(h)
		if not pos then
			return
		end
		pts = { { t = now, pos = pos } }
	end
	for i = 1, 3 do
		local l = p.tube[i]
		local sill = l and MailRules.sill(l.to)
		if l and sill then
			local hit = false
			if #pts == 1 then
				hit = (pts[1].pos - sill).Magnitude <= L.SillRadius
			else
				for k = 2, #pts do
					if Rules.segDist(pts[k - 1].pos, pts[k].pos, sill) <= L.SillRadius then
						hit = true
						break
					end
				end
			end
			if hit then
				deliver(h, p, i, now)
			end
		end
	end
end

---------------------------------------------------------------- letter stealing (decisions 34, 44)
function Mail.letters(h: any): number
	local p = players[h.id]
	local n = 0
	if p then
		for _, l in p.tube do
			if l then
				n += 1
			end
		end
	end
	return n
end

function Mail.canCatch(h: any): boolean
	local p = players[h.id]
	return p ~= nil and freeTube(h, p) ~= nil
end

local function ownerOf(l: any): any
	local h = Kit.Handles.get(l.owner)
	if h and h.present and players[h.id] then
		return h
	end
	return nil
end

-- the owner's own story letter is out of the tube: the saved Second Copy flag goes up now (leave / crash safe)
local function hold(h: any, p: P, l: any)
	if not (MailRules.isStory(l) and l.arc) then
		return
	end
	local arcId = l.arc :: string
	Kit.Store.update(h, function(d: any)
		local s = d.game.arcs[arcId]
		if type(s) == "table" and s.step == (l.step or 1) and not s.done then
			l.prevSecond = s.second == true
			l.held = true
			s.second = true
		end
	end)
	p.away[arcId] = math.huge
end

local function unhold(h: any, p: P, l: any)
	if not l.held then
		return
	end
	local arcId = l.arc :: string
	Kit.Store.update(h, function(d: any)
		local s = d.game.arcs[arcId]
		if type(s) == "table" and s.step == (l.step or 1) then
			s.second = l.prevSecond == true
		end
	end)
	l.held = nil
	p.away[arcId] = nil
	p.arcOffer[arcId] = nil
end

-- the owner's Second Copy appears on the sender's board after Letters.SecondCopyDelay
local function dueSecond(l: any)
	if not (l.held and l.arc) then
		return
	end
	local h = ownerOf(l)
	if not h then
		return -- left: the saved flag already holds the Second Copy for the next visit
	end
	local p = st(h)
	local at = Ctx.now() + L.SecondCopyDelay
	p.away[l.arc] = at
	p.arcOffer[l.arc] = nil
	local boardId = MailRules.arcBoard(l.arc, l.step or 1)
	Ctx.emit(h, "secondCopy", { arc = l.arc, board = boardId, town = boardId and MailRules.boardPlace(boardId), at = at })
end

function Mail.knock(h: any, how: { [string]: any }?): boolean
	local p = players[h.id]
	local loose = Ctx.S.Loose
	if not p or not loose then
		return false
	end
	for i = slots(h), 1, -1 do
		local l = p.tube[i]
		if l then
			local to = MailRules.transition(l, "snatch")
			if to ~= "FALLING" then
				continue
			end
			local own = l.state == "IN_TUBE" and l.owner == h.id and not (l :: any).stolen
			p.tube[i] = nil
			l.state = "FALLING"
			l.carrier = nil
			if own then
				hold(h, p, l)
			end
			loose.spawnLetter(h, l, how)
			Ctx.emit(h, "letterKnocked", { uid = l.uid, by = how and how.by })
			push(h)
			return true
		end
	end
	return false
end

function Mail.caught(x: any, l: any): boolean
	if x.npc or l.state ~= "FALLING" then
		return false
	end
	local p = players[x.id]
	if not p then
		return false
	end
	local i = freeTube(x, p)
	if not i then
		return false
	end
	local back = not l.stolen and l.owner == x.id
	if back and l.arc and liveArc(p, l.arc) then
		return false -- its Second Copy is already in the tube: never two copies of one step
	end
	local to = MailRules.transition(l, if back then "catchOwner" else "catchOther")
	if to ~= "IN_TUBE" and to ~= "STOLEN" then
		return false
	end
	l.state = to :: string
	l.carrier = x.id
	p.tube[i] = l
	if back then
		unhold(x, p, l)
		Ctx.emit(x, "letterBack", { uid = l.uid })
	else
		local first = not l.stolen
		l.stolen = true
		if first then
			local owner = ownerOf(l)
			if owner then
				Ctx.emit(owner, "letterStolen", { uid = l.uid, by = "p" .. tostring(x.id), name = x.name })
			end
			dueSecond(l)
		end
		Ctx.emit(x, "letterGot", { uid = l.uid, letter = Mail.publicView(l) })
	end
	push(x)
	return true
end

function Mail.letterGone(l: any, _how: string?)
	if l.state ~= "FALLING" then
		return
	end
	MailRules.transition(l, "land")
	l.state = "LOST"
	if l.stolen then
		return -- its Second Copy was due when it was first stolen
	end
	local owner = ownerOf(l)
	if owner then
		Ctx.emit(owner, "letterLost", { uid = l.uid, second = l.held == true })
	end
	dueSecond(l)
end

---------------------------------------------------------------- lifecycle
function Mail.step(now: number, dt: number)
	for _, h in Ctx.handles() do
		if not Kit.Store.isLoaded(h) or h.attrs.Ready == false then
			continue
		end
		local p = st(h)
		sweep(h, p, now)
		p.refreshAcc += dt
		if p.refreshAcc >= 0.5 then
			p.refreshAcc = 0
			refreshBoards(h, p, now)
			for arcId, t in p.away do
				if t <= now then
					p.away[arcId] = nil
					p.dirty = true
				end
			end
			for k, t in p.lock do
				if t <= now then
					p.lock[k] = nil
				end
			end
		end
		local perch = if type(h.attrs.PerchAt) == "string" then h.attrs.PerchAt else ""
		if perch ~= p.perch then
			p.perch = perch
			if MailRules.boardPlace(perch) then
				board(h, perch)
				p.dirty = true
			end
		end
		if #Mail.tubes(h) ~= #(h.attrs.Tubes or "") then
			p.dirty = true
		end
		if p.dirty then
			push(h)
		end
	end
end

-- logout: the §7.3 "logout" rows (one-offs dropped; story letters back to OFFERED from the saved step)
function Mail.forget(h: any)
	local p = players[h.id]
	if p then
		for i, l in p.tube do
			if l then
				MailRules.transition(l, "logout")
				p.tube[i] = nil
			end
		end
	end
	players[h.id] = nil
end

function Mail.reset()
	table.clear(players)
	uidSeq = 0
end

function Mail.Start()
	Ctx.S.Mail = Mail
end

return Mail
