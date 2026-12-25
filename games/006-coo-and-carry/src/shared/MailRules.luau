--!strict
--[[
	Shared/MailRules: the PURE mail rules (contract §5.4; gdd §7). Same code on the server (Game/Mail) and the client
	(board cards, compass, tube). No services, no Instances: positions come from Shared/Layout via Sky.layout().

	Letter = { uid, kind: "oneoff" | "arc" | "intro" | "second" | "home", arc?, step?, from, to (RecipientId),
	           town (the recipient's place: TownId or "Roost"), dist, postage (face value), par, parcel? = { good, qty,
	           price (per unit, x ParcelMult locked) }, takenAt?, owner (UserId), carrier?, state, bi?, ri?, other? }
	  bi / ri = the template body / reaction index (one-offs), other = the {other} recipient

	MailRules.rank(satchel): number                Post Rank multiplier (1 + RankStep per tier above I)
	MailRules.postage(dist, rank): number          round((PostageBase + dist x PostagePer) x rank)
	MailRules.par(dist, wingsSpeed): number        ParBase + dist / (MaxH x wings x (1 - FillSlow x ParFill))
	MailRules.tip(letter, deliveredAt): number     TipShare x face postage within par (x ArcTipMult for story letters)
	MailRules.payPostage(letter): number           the postage actually paid (Second Copy: 0, decision 6)
	MailRules.parcelQty(cap, weight): number       max(2, round(cap x ParcelShare / weight))
	MailRules.parcelPrice(good, bubbles): number   round(ParcelMult x the best current want price, bubbles only)
	MailRules.isStory(letter): boolean             arc / intro / second (story progress, x2 tip)
	MailRules.place(rid): string?                  the recipient's place (Layout; Content as the fallback)
	MailRules.sill(rid): Vector3?                  MailRules.boardOf(place): string   "<place>.Board"
	MailRules.boardPos(boardId): Vector3?          MailRules.boardPlace(boardId): string?
	MailRules.recipients(): { RecipientId }        sorted ids      MailRules.inPlace(place): { RecipientId }
	MailRules.arc(id): Arc?      MailRules.arcLetter(id, step): ArcLetter?      MailRules.arcBoard(id, step): string?
	MailRules.children(arcId): { arcId }           arcs unlocked by this arc's 2nd delivery
	MailRules.pickOne(fromPlace, origin, rng, opts): Spec?   a one-off offer (gdd 7.1 pick rules); opts = { cap,
	                                               wings, rank, bubbles, satchel, avoid: { [rid]: true }?, from: rid? }
	MailRules.arcSpec(id, step, origin, opts): Spec?         a story letter (opts = { wings, rank, satchel, kind? })
	  Parcels (one-off or story) only from Satchel Letters.ParcelSatchel (decision 49)
	MailRules.text(letter): (text, say, react)     the filled letter body, the recipient's line and Theme.Reactions key
	MailRules.fill(template, params): string       {key} substitution
	MailRules.transition(letter, event): (state?, { string })   the gdd 7.3 table as data (nil state = an exit)
	MailRules.stolenSay(letter): string            the recipient's sniff for a STOLEN letter (Content.StolenBy)
	MailRules.Rows                                 the table itself (tests walk every M1 row)
]]
local Config = require(script.Parent.Config)
local Content = require(script.Parent.Content) :: any
local Sky = require(script.Parent.Sky)
local Market = require(script.Parent.Market)

local L = Config.Letters
local G = Config.Goods :: any

local MailRules = {}

export type Parcel = { good: string, qty: number, price: number }
export type Letter = {
	uid: number,
	kind: string,
	arc: string?,
	step: number?,
	from: string,
	to: string,
	town: string,
	dist: number,
	postage: number,
	par: number,
	parcel: Parcel?,
	takenAt: number?,
	owner: number,
	carrier: number?,
	state: string,
	bi: number?,
	ri: number?,
	other: string?,
	stolen: boolean?, -- caught by another bird once (stays stolen: postage only for every later carrier)
	held: boolean?, -- the owner's saved Second Copy flag is up while it's out of the tube
	prevSecond: boolean?,
}

local function vec(v: any): Vector3?
	if typeof(v) == "Vector3" then
		return v
	elseif typeof(v) == "CFrame" then
		return v.Position
	end
	return nil
end

---------------------------------------------------------------- pay
function MailRules.rank(satchel: number?): number
	local s = math.clamp(math.floor(tonumber(satchel) or 1), 1, #Config.Satchel)
	return 1 + Config.RankStep * (s - 1)
end

function MailRules.postage(dist: number, rank: number): number
	return math.round((L.PostageBase + dist * L.PostagePer) * rank)
end

function MailRules.par(dist: number, wingsSpeed: number?): number
	local v = Config.Flight.MaxH * (wingsSpeed or 1) * (1 - Config.Flight.FillSlow * L.ParFill)
	return L.ParBase + dist / v
end

function MailRules.isStory(letter: any): boolean
	return letter.kind == "arc" or letter.kind == "intro" or letter.kind == "second"
end

function MailRules.tip(letter: any, deliveredAt: number): number
	local t0 = letter.takenAt
	if type(t0) ~= "number" or deliveredAt - t0 > letter.par + 1e-6 then
		return 0
	end
	local mult = if MailRules.isStory(letter) then L.ArcTipMult else 1
	return math.round(letter.postage * L.TipShare * mult)
end

function MailRules.payPostage(letter: any): number
	if letter.kind == "second" then
		return 0
	end
	return letter.postage
end

function MailRules.parcelQty(cap: number, weight: number): number
	return math.max(2, math.round(cap * L.ParcelShare / weight))
end

function MailRules.parcelPrice(good: string, bubbles: { [string]: { [string]: number } }): number
	local best = 0
	for _, town in Config.World.TownOrder do
		if Market.wanted(town, good) then
			local lv = (bubbles[town] or {})[good] or 0
			best = math.max(best, Market.sellPrice(town, good, lv))
		end
	end
	if best <= 0 then
		best = G[good].V * G.SellMult[1]
	end
	return math.max(1, math.round(best * L.ParcelMult))
end

---------------------------------------------------------------- places
local function recipientsRaw(): { [string]: any }
	local Lay = Sky.layout()
	return (Lay and Lay.Recipients) or {}
end

local sortedIds: { string }? = nil
function MailRules.recipients(): { string }
	local cached = sortedIds
	if cached then
		return cached
	end
	local out = {}
	for id in Content.Recipients do
		table.insert(out, id)
	end
	table.sort(out)
	sortedIds = out
	return out
end

function MailRules.place(rid: string): string?
	local r = recipientsRaw()[rid]
	if r and type(r.town) == "string" then
		return r.town
	end
	local c = Content.Recipients[rid]
	if not c then
		return nil
	end
	return if rid == "PostmasterGus" then "Roost" else c.Town
end

function MailRules.sill(rid: string): Vector3?
	local r = recipientsRaw()[rid]
	local s = r and vec(r.sill)
	if s then
		return s
	end
	local place = MailRules.place(rid)
	return place and Sky.center(place)
end

function MailRules.inPlace(place: string): { string }
	local out = {}
	for _, id in MailRules.recipients() do
		if MailRules.place(id) == place then
			table.insert(out, id)
		end
	end
	return out
end

function MailRules.boardOf(place: string): string
	return place .. ".Board"
end

function MailRules.boardPlace(boardId: string): string?
	local place = string.match(boardId, "^(%a+)%.Board$")
	if place and (place == "Roost" or Config.World.Towns[place]) then
		return place
	end
	return nil
end

function MailRules.boardPos(boardId: string): Vector3?
	local p = Sky.pads()[boardId]
	if p then
		return p
	end
	local place = MailRules.boardPlace(boardId)
	return place and Sky.center(place)
end

---------------------------------------------------------------- arcs
function MailRules.arc(id: string): any
	for _, a in Content.Arcs do
		if a.Id == id then
			return a
		end
	end
	return nil
end

function MailRules.arcLetter(id: string, step: number): any
	local a = MailRules.arc(id)
	return a and a.Letters[step]
end

-- where a story letter waits as an offer: its sender's board (the intro letter: Crumbsby, next to Pip)
function MailRules.arcBoard(id: string, step: number): string?
	local row = MailRules.arcLetter(id, step)
	if not row then
		return nil
	end
	if id == Content.IntroArc and step == 1 then
		return "Crumbsby.Board"
	end
	local place = MailRules.place(row.From)
	return place and MailRules.boardOf(place)
end

function MailRules.children(arcId: string): { string }
	local out = {}
	for _, a in Content.Arcs do
		if a.Unlock == arcId then
			table.insert(out, a.Id)
		end
	end
	return out
end

---------------------------------------------------------------- picking offers (gdd 7.1)
export type Spec = {
	kind: string,
	arc: string?,
	step: number?,
	from: string,
	to: string,
	town: string,
	dist: number,
	postage: number,
	par: number,
	parcel: Parcel?,
	bi: number?,
	ri: number?,
	other: string?,
}

local function wantsGoodOf(place: string, good: string?): boolean
	return good ~= nil and Config.World.Towns[place] ~= nil and Market.wanted(place, good)
end

local function pickFrom(list: { string }, rng: Random): string?
	if #list == 0 then
		return nil
	end
	return list[rng:NextInteger(1, #list)]
end

function MailRules.pickOne(fromPlace: string, origin: Vector3, rng: Random, opts: { [string]: any }): Spec?
	local senders = MailRules.inPlace(fromPlace)
	local from = opts.from or pickFrom(senders, rng)
	if not from then
		return nil
	end
	local made = Market.makes(fromPlace)
	local far, liked = {}, {}
	for _, id in MailRules.recipients() do
		local pl = MailRules.place(id)
		local s = MailRules.sill(id)
		if id ~= from and pl and pl ~= fromPlace and s and (s - origin).Magnitude >= L.MinDistance then
			if not (opts.avoid and opts.avoid[id]) then
				table.insert(far, id)
				if wantsGoodOf(pl, made) then
					table.insert(liked, id)
				end
			end
		end
	end
	if #far == 0 then
		-- every far recipient is avoided: allow repeats rather than an empty board
		for _, id in MailRules.recipients() do
			local pl = MailRules.place(id)
			local s = MailRules.sill(id)
			if id ~= from and pl and pl ~= fromPlace and s and (s - origin).Magnitude >= L.MinDistance then
				table.insert(far, id)
			end
		end
	end
	local useLiked = #liked > 0 and rng:NextNumber() < L.OnWay
	local to = pickFrom(if useLiked then liked else far, rng)
	if not to then
		return nil
	end
	local toPlace = MailRules.place(to) :: string
	local sill = MailRules.sill(to) :: Vector3
	local dist = (sill - origin).Magnitude
	local rank = opts.rank or 1
	local parcel: Parcel? = nil
	-- decision 49: parcel letters only from Satchel II (the roll still happens, so the rng stream is unchanged)
	if rng:NextNumber() < L.ParcelChance and (opts.satchel or 1) >= L.ParcelSatchel then
		local g = made
		if not g or rng:NextNumber() >= L.ParcelLocal then
			g = G.Order[rng:NextInteger(1, #G.Order)]
		end
		local gg = g :: string
		parcel = {
			good = gg,
			qty = MailRules.parcelQty(opts.cap or Config.Satchel[1].cap, G[gg].weight),
			price = MailRules.parcelPrice(gg, opts.bubbles or {}),
		}
	end
	local fromP = (Content.Recipients[from] or {}).Personality or "deadpan"
	local toP = (Content.Recipients[to] or {}).Personality or "deadpan"
	local bodies = if parcel then Content.OneOffs.Parcel[fromP] else Content.OneOffs.Bodies[fromP]
	local reacts = Content.OneOffs.Reactions[toP]
	local others = {}
	for _, id in MailRules.recipients() do
		if id ~= from and id ~= to then
			table.insert(others, id)
		end
	end
	return {
		kind = "oneoff",
		from = from,
		to = to,
		town = toPlace,
		dist = dist,
		postage = MailRules.postage(dist, rank),
		par = MailRules.par(dist, opts.wings),
		parcel = parcel,
		bi = rng:NextInteger(1, math.max(1, #(bodies or {}))),
		ri = rng:NextInteger(1, math.max(1, #(reacts or {}))),
		other = pickFrom(others, rng),
	}
end

function MailRules.arcSpec(id: string, step: number, origin: Vector3, opts: { [string]: any }): Spec?
	local row = MailRules.arcLetter(id, step)
	if not row then
		return nil
	end
	local place = MailRules.place(row.To)
	local sill = MailRules.sill(row.To)
	if not place or not sill then
		return nil
	end
	local dist = (sill - origin).Magnitude
	local parcel: Parcel? = nil
	if type(row.Parcel) == "string" and G[row.Parcel] and (opts.satchel or 1) >= L.ParcelSatchel then
		parcel = {
			good = row.Parcel,
			qty = MailRules.parcelQty(opts.cap or Config.Satchel[1].cap, G[row.Parcel].weight),
			price = MailRules.parcelPrice(row.Parcel, opts.bubbles or {}),
		}
	end
	return {
		kind = opts.kind or "arc",
		arc = id,
		step = step,
		from = row.From,
		to = row.To,
		town = place,
		dist = dist,
		postage = MailRules.postage(dist, opts.rank or 1),
		par = MailRules.par(dist, opts.wings),
		parcel = parcel,
	}
end

---------------------------------------------------------------- text
function MailRules.fill(template: string, params: { [string]: any }): string
	return (string.gsub(template, "{(%w+)}", function(k: string): string?
		local v = params[k]
		if v == nil then
			return nil
		end
		return tostring(v)
	end))
end

local function nameOf(rid: string?): string
	local c = rid and Content.Recipients[rid]
	return if c then c.Name else ""
end

local function placeName(place: string?): string
	if not place then
		return ""
	end
	local t = Content.Towns[place]
	if t then
		return t.Name
	end
	if place == "Roost" then
		return Content.Places.RoostRow.Name
	end
	return place
end

function MailRules.text(letter: any): (string, string, string)
	if MailRules.isStory(letter) and letter.arc then
		local row = MailRules.arcLetter(letter.arc, letter.step or 1)
		if row then
			if letter.kind == "second" then
				return row.Second, row.Say, row.React
			end
			return row.Text, row.Say, row.React
		end
	end
	local fromP = (Content.Recipients[letter.from] or {}).Personality or "deadpan"
	local toP = (Content.Recipients[letter.to] or {}).Personality or "deadpan"
	local p = letter.parcel
	local bodies = if p then Content.OneOffs.Parcel[fromP] else Content.OneOffs.Bodies[fromP]
	local reacts = Content.OneOffs.Reactions[toP] or {}
	local body = (bodies or {})[letter.bi or 1] or ""
	local re = reacts[letter.ri or 1] or { Say = "", React = "Cheer" }
	local params = {
		to = nameOf(letter.to),
		from = nameOf(letter.from),
		other = nameOf(letter.other),
		town = placeName(MailRules.place(letter.from)),
		good = if p then ((Content.Goods[p.good] or {}).Name or p.good) else "",
		qty = if p then p.qty else "",
	}
	if not p then
		params.good = (Content.Goods[G.Order[((letter.bi or 1) - 1) % #G.Order + 1]] or {}).Name or ""
	end
	return MailRules.fill(body, params), re.Say, re.React
end

---------------------------------------------------------------- the letter state machine (gdd 7.3)
-- Each row: from state, event, which letters (story = arc/intro/second, oneoff = one-offs, any), to state (nil =
-- an exit: DELIVERED / LOST / gone) and the effects the server applies. Every row is live (letter stealing: decision 44).
export type Row = { from: string, event: string, who: string, to: string?, effects: { string }, m1: boolean }

MailRules.Rows = {
	{ from = "OFFERED", event = "take", who = "any", to = "IN_TUBE", effects = { "tube", "refill", "clock" }, m1 = true },
	{ from = "OFFERED", event = "expire", who = "oneoff", to = nil, effects = { "reroll" }, m1 = true },
	{ from = "OFFERED", event = "expire", who = "story", to = "OFFERED", effects = {}, m1 = true }, -- slot 1 never expires
	{ from = "IN_TUBE", event = "deliver", who = "any", to = nil, effects = { "pay", "read", "reply" }, m1 = true },
	{ from = "IN_TUBE", event = "return", who = "oneoff", to = nil, effects = { "drop", "lock" }, m1 = true },
	{ from = "IN_TUBE", event = "return", who = "story", to = "OFFERED", effects = { "sender", "lock" }, m1 = true },
	{ from = "IN_TUBE", event = "logout", who = "oneoff", to = nil, effects = { "drop" }, m1 = true },
	{ from = "IN_TUBE", event = "logout", who = "story", to = "OFFERED", effects = { "sender" }, m1 = true },
	-- letter stealing (decisions 19, 34, 44): the Snatch knocks a letter loose; hawks never take letters
	{ from = "IN_TUBE", event = "snatch", who = "any", to = "FALLING", effects = { "loose" }, m1 = true },
	{ from = "STOLEN", event = "snatch", who = "any", to = "FALLING", effects = { "loose" }, m1 = true },
	{ from = "FALLING", event = "catchOwner", who = "any", to = "IN_TUBE", effects = { "tube" }, m1 = true },
	{ from = "FALLING", event = "catchOther", who = "any", to = "STOLEN", effects = { "tube", "secondCopy" }, m1 = true },
	{ from = "FALLING", event = "land", who = "oneoff", to = nil, effects = { "drop" }, m1 = true },
	{ from = "FALLING", event = "land", who = "story", to = nil, effects = { "secondCopy" }, m1 = true },
	{ from = "STOLEN", event = "deliver", who = "any", to = nil, effects = { "payPostageOnly", "read", "sniff" }, m1 = true },
	{ from = "STOLEN", event = "return", who = "any", to = nil, effects = { "drop" }, m1 = true },
	-- the victim's Second Copy was already set when it was stolen: a thief who leaves just drops it
	{ from = "STOLEN", event = "logout", who = "any", to = nil, effects = { "drop" }, m1 = true },
} :: { Row }

-- the recipient's sniff when a STOLEN letter arrives (Content.StolenBy by personality, else Content.Stolen)
function MailRules.stolenSay(letter: any): string
	local per = (Content.Recipients[letter.to] or {}).Personality
	local line = per and (Content.StolenBy or {})[per]
	if type(line) == "string" then
		return line
	end
	local list = Content.Stolen or {}
	return list[((letter.uid or 1) - 1) % math.max(1, #list) + 1] or ""
end

function MailRules.transition(letter: any, event: string): (string?, { string })
	local story = MailRules.isStory(letter)
	for _, r in MailRules.Rows do
		if r.from == letter.state and r.event == event then
			if r.who == "any" or (r.who == "story") == story then
				return r.to, r.effects
			end
		end
	end
	return letter.state, { "refused" }
end

return MailRules
