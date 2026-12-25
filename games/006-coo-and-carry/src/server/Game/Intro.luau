--!strict
--[[
	Game/Intro: the first minute and the just-in-time hints (contract §5.10; gdd §15).

	First join (data.game.introDone false): the bird starts at Layout.Intro.start (the basket on Windy Hill), gets
	GameEvent "intro" { lines, letter }, and Gus's letter (Whistle1, kind "intro") clicks into tube 1. Its par clock
	starts when the bird leaves the basket (Intro.LeaveRadius). The 3 rings (Layout.Intro.rings, swept, radius
	Intro.RingRadius) send "introRing" { i, of }. At Intro.HawkAt the scripted dive runs (Ctx.S.Hawks.introDive, G4).
	Delivering the intro letter (or IntroDone) saves introDone = true.
	Hints: server-decided first-time events, GameEvent "hint" { id } (Content.Hints keys), at most once per session
	and never again once the client acks HintSeen(id) (saved in data.game.hintsSeen).

	Intro.Start()  Intro.reset()  Intro.forget(h)  Intro.step(now, dt)
	Intro.pending(h): boolean            the saved introDone is false
	Intro.onReady(h)                     after Profile.ready: begins the intro when pending (once per session)
	Intro.begin(h)                       place at the basket, give the letter, "intro" event
	Intro.skip(h): (ok, reason?)         IntroDone remote: gives the letter if not yet, saves introDone
	Intro.hint(h, id): boolean           sends a hint if it's the first time
	Intro.hintSeen(h, id): (ok, reason?) HintSeen remote (known key; set once)
	Intro.running(h): boolean            the intro script is running for this bird
	Intro.spawnFor(h): CFrame            where a character spawns: the basket while the intro is pending, else
	                                     your Roost Row plot's perch (Game/Home; plot 0 = Layout.Spawn)
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(ReplicatedStorage.Lib.Kit.Server) :: any
local Config = require(ReplicatedStorage.Shared.Config)
local Content = require(ReplicatedStorage.Shared.Content) :: any
local Rules = require(ReplicatedStorage.Shared.Rules)
local Sky = require(ReplicatedStorage.Shared.Sky)
local MailRules = require(ReplicatedStorage.Shared.MailRules)

local Ctx = require(script.Parent.Ctx)
local Actors = require(script.Parent.Actors)
local Guard = require(script.Parent.Guard)
local Birds = require(script.Parent.Birds)
local Pay = require(script.Parent.Pay)
local Mail = require(script.Parent.Mail)

local I = Config.Intro

type Rec = { t0: number, ring: number, left: boolean, uid: number?, dive: boolean, lastT: number }

local Intro = {}

local recs: { [number]: Rec } = {}
local begun: { [number]: boolean } = {}
local sent: { [number]: { [string]: boolean } } = {}
local watch: { [number]: { [string]: any } } = {}
local watchAcc = 0

local function gameData(h: any): any
	local d = Kit.Store.get(h)
	return d and d.game
end

local function introData(): any
	local L = Sky.layout()
	return L and L.Intro
end

local function startPos(): Vector3
	return Sky.spawn().Position
end

function Intro.pending(h: any): boolean
	local g = gameData(h)
	return g ~= nil and g.introDone ~= true
end

function Intro.running(h: any): boolean
	return recs[h.id] ~= nil
end

function Intro.spawnFor(h: any): CFrame
	local g = gameData(h)
	if g and g.introDone == true then
		local home = Ctx.S.Home
		if home then
			return home.spawnCF(h) -- your roost plot's perch (plot 0: the Post Office)
		end
		local L = Sky.layout()
		if L and typeof(L.Spawn) == "CFrame" then
			return L.Spawn
		end
	end
	return Sky.spawn()
end

---------------------------------------------------------------- hints
function Intro.hint(h: any, id: string): boolean
	if type(id) ~= "string" or Content.Hints[id] == nil then
		return false
	end
	local g = gameData(h)
	if not g or (type(g.hintsSeen) == "table" and g.hintsSeen[id]) then
		return false
	end
	local s = sent[h.id]
	if not s then
		s = {}
		sent[h.id] = s
	end
	if (s :: any)[id] then
		return false
	end
	(s :: any)[id] = true
	Ctx.emit(h, "hint", { id = id })
	return true
end

function Intro.hintSeen(h: any, id: string): (boolean, string?)
	if type(id) ~= "string" or Content.Hints[id] == nil then
		return false, "bad"
	end
	local g = gameData(h)
	if g and type(g.hintsSeen) == "table" and g.hintsSeen[id] then
		return true, nil
	end
	Kit.Store.update(h, function(d: any)
		if type(d.game.hintsSeen) ~= "table" then
			d.game.hintsSeen = {}
		end
		d.game.hintsSeen[id] = true
	end)
	return true, nil
end

---------------------------------------------------------------- the script
local function introLetter(h: any): any
	for _, l in Mail.tube(h) do
		if l and l.arc == Content.IntroArc and l.step == 1 then
			return l
		end
	end
	return nil
end

local function giveLetter(h: any): any
	local have = introLetter(h)
	if have then
		return have
	end
	Mail.unlock(h, Content.IntroArc)
	local s = Mail.arcs(h)[Content.IntroArc]
	if type(s) ~= "table" or s.step ~= 1 or s.done then
		return nil
	end
	local origin = startPos()
	local spec = MailRules.arcSpec(Content.IntroArc, 1, origin, {
		kind = "intro",
		cap = Birds.cap(h),
		wings = Config.Wings[Birds.tier(h, "wings")].speed,
		rank = MailRules.rank(Birds.tier(h, "satchel")),
	})
	if not spec then
		return nil
	end
	local l = Mail.give(h, spec)
	if l then
		l.takenAt = nil -- the par clock starts when the bird leaves the basket
		Mail.markDirty(h)
	end
	return l
end

local function finish(h: any)
	if Intro.pending(h) then
		Kit.Store.update(h, function(d: any)
			d.game.introDone = true
		end)
	end
end

function Intro.begin(h: any)
	begun[h.id] = true
	local now = Ctx.now()
	local start = startPos()
	local look = Sky.spawn().LookVector
	Actors.setPos(h, start, Vector3.zero, look)
	Guard.teleported(h, start)
	local l = giveLetter(h)
	recs[h.id] = { t0 = now, ring = 1, left = false, uid = l and l.uid, dive = false, lastT = now }
	Ctx.emit(h, "intro", {
		lines = Content.Intro.Lines,
		letter = if l then Mail.publicView(l) else nil,
		rings = #((introData() or {}).rings or {}),
	})
	Intro.hint(h, "Flap")
end

function Intro.onReady(h: any)
	if Intro.pending(h) and not begun[h.id] then
		Intro.begin(h)
	end
end

function Intro.skip(h: any): (boolean, string?)
	if not Intro.pending(h) then
		return false, "done"
	end
	local l = giveLetter(h)
	if l and l.takenAt == nil then
		l.takenAt = Ctx.now()
		Mail.markDirty(h)
	end
	local r = recs[h.id]
	if r then
		r.left = true
	end
	finish(h)
	Ctx.emit(h, "introEnd", {})
	return true, nil
end

local function stepRec(h: any, r: Rec, now: number)
	local pos = Actors.pos(h)
	if not pos then
		return
	end
	if not r.left and (pos - startPos()).Magnitude > I.LeaveRadius then
		r.left = true
		local l = introLetter(h)
		if l and l.takenAt == nil then
			l.takenAt = now
			Mail.markDirty(h)
		end
		Intro.hint(h, "Rings")
	end
	local rings = (introData() or {}).rings
	if type(rings) == "table" and r.ring <= #rings then
		local pts = Actors.since(h, r.lastT - 1e-6)
		for i = r.ring, #rings do
			local c = (rings[i] :: CFrame).Position
			local hit = false
			if #pts == 1 then
				hit = (pts[1].pos - c).Magnitude <= I.RingRadius
			end
			for k = 2, #pts do
				if Rules.segDist(pts[k - 1].pos, pts[k].pos, c) <= I.RingRadius then
					hit = true
					break
				end
			end
			if hit then
				r.ring = i + 1
				Ctx.emit(h, "introRing", { i = i, of = #rings })
				if r.ring > #rings then
					Intro.hint(h, "Deliver")
				end
			end
		end
	end
	r.lastT = now
	if not r.dive and now - r.t0 >= I.HawkAt then
		r.dive = true
		local hawks = Ctx.S.Hawks
		if hawks and type(hawks.introDive) == "function" then
			local ok, did = pcall(hawks.introDive, h)
			if ok and did then
				Intro.hint(h, "Hawks")
			end
		end
	end
	if now - r.t0 >= I.Length then
		recs[h.id] = nil
	end
end

-- just-in-time hint triggers, read from the public attributes (cheap, 2 Hz)
local function watchHints(h: any)
	local w = watch[h.id]
	if not w then
		w = {}
		watch[h.id] = w
	end
	local a = h.attrs
	if a.Zone == "high" then
		Intro.hint(h, "HighSky")
	end
	local perch = if type(a.PerchAt) == "string" then a.PerchAt else ""
	if string.match(perch, "%.Stall$") then
		Intro.hint(h, "Buy")
	elseif string.match(perch, "%.Chute$") then
		Intro.hint(h, "Chute")
	end
	if Birds.tier(h, "satchel") == 1 and Pay.balance(h) >= Config.Satchel[2].cost then
		Intro.hint(h, "Upgrade")
	end
	local tubes = Config.Satchel[Birds.tier(h, "satchel")].tubes
	if w.tubes and tubes > w.tubes then
		Intro.hint(h, if tubes >= 3 then "Tube3" else "Tube2")
	end
	w.tubes = tubes
	if w.fledgling == true and a.Fledgling == false then
		Intro.hint(h, "Fledged")
	end
	w.fledgling = a.Fledgling
	local ft = workspace:GetAttribute("FlashTown")
	if type(ft) == "string" and ft ~= "" then
		Intro.hint(h, "Flash")
	end
	local ot = workspace:GetAttribute("OrderTown")
	if type(ot) == "string" and ot ~= "" then
		Intro.hint(h, "BigOrder")
	end
end

function Intro.step(now: number, dt: number)
	for id, r in recs do
		local h = Kit.Handles.get(id)
		if h then
			stepRec(h, r, now)
		else
			recs[id] = nil
		end
	end
	watchAcc += dt
	if watchAcc >= 1 / I.WatchHz then
		watchAcc = 0
		for _, h in Ctx.handles() do
			if Kit.Store.isLoaded(h) then
				watchHints(h)
			end
		end
	end
end

function Intro.forget(h: any)
	recs[h.id] = nil
	begun[h.id] = nil
	sent[h.id] = nil
	watch[h.id] = nil
end

function Intro.reset()
	table.clear(recs)
	table.clear(begun)
	table.clear(sent)
	table.clear(watch)
	watchAcc = 0
end

function Intro.Start()
	Ctx.S.Intro = Intro
	table.insert(Mail.onDelivered, function(h: any, l: any)
		if l.arc == Content.IntroArc and l.step == 1 then
			finish(h)
		end
	end)
end

return Intro
